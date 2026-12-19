import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { mkdtemp, readFile, rm, stat, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { SharedFailure as Failure } from "./sharedSession";

const run = promisify(execFile);
export const maxUpload = 24 * 1024 * 1024;
export const maxAsset = 20 * 1024 * 1024;
const formats = "mov,mp4,m4a,3gp,3g2,mj2,matroska,webm,wav,mp3,ogg,aac,flac";
const inputFlags = [
  "-protocol_whitelist",
  "file",
  "-format_whitelist",
  formats,
  "-probesize",
  "4000000",
  "-analyzeduration",
  "4000000",
];
const options = { timeout: 45000, maxBuffer: 128 * 1024, killSignal: "SIGKILL" as const };
type Stream = {
  codec_type: string;
  width?: number;
  height?: number;
  disposition?: { attached_pic?: number };
};
async function probe(file: string) {
  const { stdout } = await run(
    "ffprobe",
    [
      "-v",
      "error",
      ...inputFlags,
      "-show_entries",
      "stream=codec_type,width,height:stream_disposition=attached_pic:format=duration",
      "-of",
      "json",
      file,
    ],
    options,
  );
  const data = JSON.parse(stdout) as { streams: Stream[]; format?: { duration?: string } };
  const video = data.streams.find((s) => s.codec_type === "video" && !s.disposition?.attached_pic);
  const audio = data.streams.some((s) => s.codec_type === "audio");
  if (!video && !audio) throw new Failure(422, "Choose a recording with audio or video.");
  if (video && (!video.width || !video.height || video.width * video.height > 4096 * 2160))
    throw new Failure(422, "Choose a video up to 4K.");
  return {
    kind: video ? ("video" as const) : ("audio" as const),
    ms: Math.round(Number(data.format?.duration) * 1000),
  };
}

// Process only local, bounded media. No client-provided file names or shell arguments.
let active = 0;
export async function renderClip(bytes: Uint8Array, cut?: { startMs: number; endMs: number }) {
  if (!bytes.length) throw new Failure(422, "The recording is empty.");
  if (bytes.length > maxUpload) throw new Failure(413, "Choose a recording up to 24 MB.");
  if (active >= 2) throw new Failure(429, "The studio is busy. Try again shortly.");
  active++;
  let dir: string | undefined;
  try {
    dir = await mkdtemp(join(tmpdir(), "sidewave-clip-"));
    const input = join(dir, "take");
    await writeFile(input, bytes, { mode: 0o600 });
    const source = await probe(input);
    if (!cut && source.ms > 90500) throw new Failure(422, "Choose a clip up to 90 seconds.");
    const video = source.kind === "video",
      out = join(dir, video ? "clip.mp4" : "clip.mp3");
    const length = cut ? (cut.endMs - cut.startMs) / 1000 : 91;
    const transcode = video
      ? [
          "-map",
          "0:V:0",
          "-map",
          "0:a:0?",
          "-vf",
          "scale=w='min(960,iw)':h='min(960,ih)':force_original_aspect_ratio=decrease:force_divisible_by=2,fps=24,setsar=1",
          "-pix_fmt",
          "yuv420p",
          "-c:v",
          "libx264",
          "-preset",
          "veryfast",
          "-crf",
          "24",
          "-maxrate",
          "1200k",
          "-bufsize",
          "2400k",
          "-threads",
          "2",
          "-movflags",
          "+faststart",
          "-c:a",
          "aac",
        ]
      : ["-map", "0:a:0", "-vn", "-c:a", "libmp3lame"];
    await run(
      "ffmpeg",
      [
        "-nostdin",
        "-hide_banner",
        "-loglevel",
        "error",
        "-xerror",
        "-filter_threads",
        "1",
        "-threads",
        "2",
        ...inputFlags,
        "-i",
        input,
        "-ss",
        String((cut?.startMs ?? 0) / 1000),
        "-t",
        String(length),
        "-map_metadata",
        "-1",
        "-map_chapters",
        "-1",
        "-sn",
        "-dn",
        ...transcode,
        "-ar",
        "44100",
        "-ac",
        "2",
        "-b:a",
        "128k",
        "-fs",
        String(maxAsset + 1024),
        out,
      ],
      options,
    );
    if ((await stat(out)).size > maxAsset) throw new Failure(413, "Try a shorter recording.");
    const result = await probe(out);
    if (!Number.isFinite(result.ms) || result.ms < 450 || result.ms > 90500 || result.kind !== source.kind)
      throw new Failure(422, "Choose a playable recording between 0.5 and 90 seconds.");
    return { kind: result.kind, ms: result.ms, bytes: new Uint8Array(await readFile(out)) };
  } catch (error) {
    if (error instanceof Failure) throw error;
    if ((error as NodeJS.ErrnoException).code === "ENOENT")
      throw new Failure(503, "The media processor is unavailable. Check FFmpeg on the server.");
    throw new Failure(422, "Could not read this recording. Try an MP3, WAV, M4A, MP4, MOV or WebM file.");
  } finally {
    active--;
    if (dir) await rm(dir, { recursive: true, force: true });
  }
}
