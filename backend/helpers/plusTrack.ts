// Original sixteen-second instrumental, rendered once into a mono PCM WAV.
// Keep the score and the audio out of Flutter's public asset bundle.
let track: Buffer | undefined;
export function nightGarden() {
  if (track) return track;
  const rate = 32000;
  const frames = 16 * rate,
    out = Buffer.alloc(44 + 2 * frames);
  out.write("RIFF");
  out.writeUInt32LE(out.length - 8, 4);
  out.write("WAVEfmt ", 8);
  out.writeUInt32LE(16, 16);
  out.writeUInt16LE(1, 20);
  out.writeUInt16LE(1, 22);
  out.writeUInt32LE(rate, 24);
  out.writeUInt32LE(rate * 2, 28);
  out.writeUInt16LE(2, 32);
  out.writeUInt16LE(16, 34);
  out.write("data", 36);
  out.writeUInt32LE(2 * frames, 40);
  const chords = [
    [41, 57, 60, 64, 67],
    [40, 55, 59, 62, 67],
    [38, 53, 57, 60, 64],
    [43, 53, 57, 60, 62],
  ];
  const melody = [2, 4, 3, 1, 4, 2, 3, 2, 1, 3, 2, 4, 3, 4, 2, 1];
  const hz = Array.from({ length: 100 }, (_, i) => 2 * Math.PI * 440 * 2 ** ((i - 69) / 12));
  let noise = 72;
  for (let n = 0; n < frames; n++) {
    const t = n / rate,
      beat = t % 0.5,
      bar = t % 2,
      k = Math.floor(t / 2) % 4,
      chord = chords[k];
    const key = chord[melody[Math.floor(t * 2) % 16]] + 12;
    const pulse = hz[key] * beat;
    let x = 0.22 * Math.sin(hz[chord[0]] * bar) * Math.exp(-bar * 1.1) * (1 - Math.exp(-bar * 25));
    for (const note of chord.slice(1))
      x +=
        0.08 *
        Math.sin(hz[note] * bar + 0.18 * Math.sin(16 * bar)) *
        (1 - Math.exp(-bar * 9)) *
        Math.exp(-bar) *
        Math.min(1, (2 - bar) * 10);
    x +=
      0.19 *
      Math.sin(pulse + Math.exp(-beat * 25) * 1.4 * Math.sin(2 * pulse)) *
      Math.exp(-beat * 10) *
      Math.min(1, beat * 110);
    if (Math.floor(t * 2) % 2 === 0)
      x += 0.26 * Math.sin(310 * beat + 7 * (1 - Math.exp(-beat * 55))) * Math.exp(-beat * 13);
    noise = (1664525 * noise + 1013904223) >>> 0;
    x += 0.05 * (noise / 2147483648 - 1) * Math.exp(-((beat + 0.25) % 0.5) * 55);
    out.writeInt16LE(Math.round(31500 * Math.tanh(x) * Math.min(1, t * 15, (16 - t) * 2)), 44 + n * 2);
  }
  return (track = out);
}
