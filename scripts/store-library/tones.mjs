// Quiet synthesized music for the screenshot library: slow chords that fade into each other and loop without a seam.
const RATE = 44100;
const CHORD_SECONDS = 5;
// Four chords as steps from the key, in half tones.
const PROGRESSIONS = [
  [[0, 7, 12, 16], [9, 16, 21, 24], [5, 12, 17, 21], [7, 14, 19, 23]],
  [[0, 7, 15, 19], [8, 15, 20, 24], [3, 10, 15, 22], [10, 17, 22, 26]],
  [[0, 7, 14, 16], [4, 11, 16, 19], [9, 16, 19, 24], [5, 12, 16, 21]],
];

/** A 20-second stereo WAV, different for each [seed]. */
export function tones(seed) {
  const chords = PROGRESSIONS[seed % PROGRESSIONS.length];
  const key = 98 * 2 ** (((seed * 5) % 12) / 12);
  const span = RATE * CHORD_SECONDS;
  const length = span * chords.length;
  const sound = new Float32Array(length);
  chords.forEach((steps, c) => {
    for (const [i, step] of steps.entries()) {
      const turn = (2 * Math.PI * key * 2 ** (step / 12)) / RATE;
      for (let s = 0; s < 2 * span; s++) {
        const swell = Math.sin((Math.PI * s) / (2 * span)) ** 2;
        const at = (c * span + s) % length;
        sound[at] += (swell * (Math.sin(turn * s) + 0.25 * Math.sin(2 * turn * s))) / (3 + i);
      }
    }
  });
  const wav = Buffer.alloc(44 + length * 4);
  wav.write("RIFF", 0);
  wav.writeUInt32LE(wav.length - 8, 4);
  wav.write("WAVEfmt ", 8);
  for (const [value, at] of [[1, 20], [2, 22], [4, 32], [16, 34]]) wav.writeUInt16LE(value, at);
  for (const [value, at] of [[16, 16], [RATE, 24], [RATE * 4, 28], [length * 4, 40]]) wav.writeUInt32LE(value, at);
  wav.write("data", 36);
  // The right side runs a little behind the left, which spreads the sound out.
  const behind = Math.round(RATE * 0.017);
  for (let s = 0; s < length; s++) {
    wav.writeInt16LE(Math.round(sound[s] * 2200), 44 + s * 4);
    wav.writeInt16LE(Math.round(sound[(s + length - behind) % length] * 2200), 46 + s * 4);
  }
  return wav;
}
