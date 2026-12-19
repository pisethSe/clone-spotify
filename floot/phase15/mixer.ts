// Shared by Flutter web and the Floot guest player. All time values are
// milliseconds, except for the sample-frame offsets inside render().
type MixPlan = {
  urls: string[];
  ids: string[];
  fade: number;
  at: number;
  speed: number;
  bands: number[];
};
class SidewaveMixer {
  private ctx = new AudioContext();
  private filters: [BiquadFilterNode, BiquadFilterNode, BiquadFilterNode];
  private trim = this.ctx.createGain();
  private decoded = new Map<string, Promise<AudioBuffer>>();
  private sequence = 0;
  private buffer: AudioBuffer | null = null;
  private source: AudioBufferSourceNode | null = null;
  private offset = 0;
  private began = 0;
  private speed = 1;
  constructor() {
    const filter = (type: BiquadFilterType, hz: number) => {
      const f = this.ctx.createBiquadFilter();
      f.frequency.value = hz;
      f.type = type;
      f.Q.value = 0.8;
      return f;
    };
    this.filters = [
      filter("lowshelf", 180),
      filter("peaking", 1000),
      filter("highshelf", 5000),
    ];
    this.trim
      .connect(this.filters[0])
      .connect(this.filters[1])
      .connect(this.filters[2])
      .connect(this.ctx.destination);
  }
  private decode(url: string) {
    let result = this.decoded.get(url);
    if (!result) {
      result = fetch(url)
        .then((r) => {
          if (!r.ok) throw Error("Sample unavailable");
          return r.arrayBuffer();
        })
        .then((bytes) => this.ctx.decodeAudioData(bytes))
        .catch((e) => {
          this.decoded.delete(url);
          throw e;
        });
      this.decoded.set(url, result);
    }
    return result;
  }
  private render(tracks: AudioBuffer[], fade: number) {
    const rate = this.ctx.sampleRate;
    const starts: number[] = [];
    let frames = 0;
    const overlaps = tracks.map((track, i) => {
      const overlap =
        i === 0
          ? 0
          : Math.floor(
              Math.min(
                (rate * fade) / 1000,
                track.length / 2,
                tracks[i - 1].length / 2,
              ),
            );
      starts.push(frames - overlap);
      frames += track.length - overlap;
      return overlap;
    });
    const mix = this.ctx.createBuffer(1, frames, rate);
    const output = mix.getChannelData(0);
    tracks.forEach((track, i) => {
      const input = track.getChannelData(0),
        start = starts[i],
        overlap = overlaps[i];
      for (let j = 0; j < overlap; j++) {
        const t = j / overlap;
        output[start + j] = output[start + j] * (1 - t) + input[j] * t;
      }
      output.set(input.subarray(overlap), start + overlap);
    });
    this.buffer = mix;
    return tracks.map((track, i) => [
      (starts[i] * 1000) / rate,
      track.duration * 1000,
    ]);
  }
  private run() {
    if (!this.buffer) return;
    this.source?.stop();
    const source = this.ctx.createBufferSource();
    source.buffer = this.buffer;
    source.playbackRate.value = this.speed;
    source.connect(this.trim);
    this.began = this.ctx.currentTime;
    source.start(
      this.began,
      Math.min(this.offset / 1000, this.buffer.duration),
    );
    this.source = source;
  }
  position() {
    return (
      this.offset +
      (this.source
        ? (this.ctx.currentTime - this.began) * 1000 * this.speed
        : 0)
    );
  }
  tone(bands: number[]) {
    const time = this.ctx.currentTime;
    this.trim.gain.setTargetAtTime(
      Math.pow(10, -Math.max(0, ...bands) / 20),
      time,
      0.012,
    );
    this.filters.forEach((f, i) =>
      f.gain.setTargetAtTime(bands[i], time, 0.012),
    );
  }
  stop() {
    ++this.sequence;
    this.source?.stop();
    this.source = null;
    this.buffer = null;
    this.offset = 0;
  }
  async load(data: MixPlan) {
    this.stop();
    const generation = this.sequence;
    await this.ctx.resume();
    const tracks = await Promise.all(data.urls.map((url) => this.decode(url)));
    if (generation !== this.sequence) return [];
    const spans = this.render(tracks, data.fade);
    this.offset = Math.max(0, Math.min(data.at, spans[0][1]));
    this.speed = data.speed;
    this.tone(data.bands);
    this.run();
    return spans;
  }
  async command(method: string, encoded: string) {
    const p = JSON.parse(encoded);
    switch (method) {
      case "load":
        return JSON.stringify(await this.load(p));
      case "read":
        return JSON.stringify(this.position());
      case "tone":
        this.tone(p.bands);
        break;
      case "rate":
        this.offset = this.position();
        this.speed = p.speed;
        this.run();
        break;
      case "stop":
        this.stop();
        break;
      case "close":
        this.stop();
        await this.ctx.close();
        break;
    }
    return "null";
  }
}
