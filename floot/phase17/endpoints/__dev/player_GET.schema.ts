export const samples = [
  {
    title: "Violet Skies",
    artist: "Nova Lane",
    seconds: 5.825,
    tint: "#7c6596",
    cover: [0, 43555],
    audio: [43555, 78733],
    file: "violet-skies",
    photo: 8,
  },
  {
    title: "The Long Way",
    artist: "Orchard Vale",
    seconds: 6.452,
    tint: "#846838",
    cover: [78733, 136681],
    audio: [136681, 175620],
    file: "the-long-way",
    photo: 10,
  },
  {
    title: "Glass Hours",
    artist: "Violet Relay",
    seconds: 4.702,
    tint: "#51698d",
    cover: [175620, 208786],
    audio: [208786, 237224],
    file: "glass-hours",
    photo: 9,
  },
  {
    title: "Soft Tides",
    artist: "Mar\u00e9 Sol",
    seconds: 6.792,
    tint: "#536438",
    cover: [237224, 262793],
    audio: [262793, 303770],
    file: "soft-tides",
    photo: 13,
  },
  {
    title: "Night Service",
    artist: "Saint Static",
    seconds: 5.172,
    tint: "#673a50",
    cover: [303770, 344137],
    audio: [344137, 375396],
    file: "night-service",
    photo: 12,
  },
  {
    title: "Open Window",
    artist: "June Harbor",
    seconds: 8.229,
    tint: "#456365",
    cover: [375396, 442859],
    audio: [442859, 492456],
    file: "open-window",
    photo: 14,
  },
  {
    title: "After the Bridge",
    artist: "West of Arden",
    seconds: 6.139,
    tint: "#886053",
    cover: [492456, 537299],
    audio: [537299, 574357],
    file: "after-the-bridge",
    photo: 11,
  },
  {
    title: "Blue Hour",
    artist: "Olive Coast",
    seconds: 7.105,
    tint: "#85673b",
    cover: [574357, 608777],
    audio: [608777, 651635],
    file: "blue-hour",
    photo: 15,
  },
];
export async function getMedia() {
  if (
    location.protocol === "file:" ||
    location.pathname.endsWith("/floot/messages.html")
  )
    return samples.map((t) => ({
      cover: "../assets/art/cover" + t.photo + ".jpg",
      audio: new URL("../assets/previews/" + t.file + ".mp3", location.href)
        .href,
    }));
  const r = await fetch("/_api/__dev/player", { cache: "no-store" });
  if (!r.ok) throw Error("Audio unavailable");
  const bytes = await r.arrayBuffer();
  if (bytes.byteLength !== samples[samples.length - 1].audio[1])
    throw Error("Incomplete album");
  const asset = ([a, b]: number[], type: string) =>
    URL.createObjectURL(new Blob([bytes.slice(a, b)], { type }));
  return samples.map((t) => ({
    cover: asset(t.cover, "image/jpeg"),
    audio: asset(t.audio, "audio/mpeg"),
  }));
}
