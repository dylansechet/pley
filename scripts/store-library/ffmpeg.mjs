// Runs ffmpeg for the screenshot library, several at once, and keeps what an earlier run made.
import { spawn } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, renameSync, statSync, writeFileSync } from "node:fs";
import { availableParallelism } from "node:os";
import { dirname, extname, join } from "node:path";

const AT_ONCE = Math.max(2, Math.min(8, Math.floor(availableParallelism() / 3)));
let running = 0;
const waiting = [];

/** Runs ffmpeg with [args], once fewer than AT_ONCE others run. */
export async function ffmpeg(args) {
  if (running === AT_ONCE) await new Promise((r) => waiting.push(r));
  else running++;
  try {
    await new Promise((resolve, reject) => {
      const p = spawn("ffmpeg", ["-v", "error", "-nostdin", "-y", ...args], { stdio: ["ignore", "ignore", "pipe"] });
      let said = "";
      p.stderr.on("data", (d) => (said = (said + d).slice(-2000)));
      p.on("error", () => reject(new Error("ffmpeg isn't on PATH")));
      p.on("close", (code) => (code === 0 ? resolve() : reject(new Error(`ffmpeg ${args.join(" ")}\n${said}`))));
    });
  } finally {
    const next = waiting.shift();
    if (next) next();
    else running--;
  }
}

/** Writes [text] to [file] unless that is what it says, so its time tells when it changed. Answers [file]. */
export function write(file, text) {
  if (!existsSync(file) || readFileSync(file, "utf8") !== text) writeFileSync(file, text);
  return file;
}

/** What makes files in [dir], and remembers there how each was made. */
export function maker(dir) {
  mkdirSync(dir, { recursive: true });
  const list = join(dir, "made.json");
  const made = existsSync(list) ? JSON.parse(readFileSync(list, "utf8")) : {};
  let count = 0;
  return {
    /** How many files this run made. */
    count: () => count,
    /**
     * Makes [target] with ffmpeg's [args] (without the output) from the files [from], then [finish]es it, unless it
     * is there, made the same way from the same files. Answers [target].
     */
    async make(target, args, from, finish = () => {}) {
      const times = from.map((f) => [f, statSync(f).mtimeMs]);
      const how = createHash("sha1").update(JSON.stringify([args, times, String(finish)])).digest("hex");
      if (made[target] === how && existsSync(target)) return target;
      const part = join(dir, `${createHash("sha1").update(target).digest("hex")}.part${extname(target)}`);
      await ffmpeg([...args, part]);
      finish(part);
      mkdirSync(dirname(target), { recursive: true });
      renameSync(part, target);
      made[target] = how;
      writeFileSync(list, JSON.stringify(made, null, 1));
      count++;
      return target;
    },
  };
}
