// A headless Chrome, for the screenshot library: it turns HTML into the artwork, and shows web.mjs the web app.
import { spawn } from "node:child_process";
import { existsSync, mkdtempSync, writeFileSync } from "node:fs";
import { rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

/** Chrome or Edge: $CHROME, else the usual place on Windows, macOS or Linux. */
function chrome() {
  const candidates = [
    process.env.CHROME,
    "C:/Program Files/Google/Chrome/Application/chrome.exe",
    "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/usr/bin/google-chrome",
    "/usr/bin/chromium",
  ];
  const found = candidates.find((p) => p && existsSync(p));
  if (!found) throw new Error("No Chrome or Edge found: set CHROME to one.");
  return found;
}

// The page's stylesheets have come, its fonts are loaded, and what it draws is drawn.
const READY = `(async () => {
  if (document.readyState !== "complete") await new Promise((r) => addEventListener("load", r, { once: true }));
  await Promise.all([...document.querySelectorAll("link")].map((l) => l.sheet ?? new Promise((r) => l.addEventListener("load", r, { once: true }))));
  await Promise.all([...document.fonts].map((f) => f.load()));
  await window.done;
  return true;
})()`;

const FLAGS = [
  "--headless=new",
  "--remote-debugging-port=0",
  "--no-first-run",
  "--hide-scrollbars",
  "--force-color-profile=srgb",
  // The scenes are heavy shaders: the real graphics card, and no watchdog while it works.
  "--use-angle=default",
  "--ignore-gpu-blocklist",
  "--enable-gpu",
  "--disable-gpu-watchdog",
  // What the web app plays starts by itself, and nobody hears it.
  "--autoplay-policy=no-user-gesture-required",
  "--mute-audio",
];

/** Starts Chrome. [send] asks it something over the DevTools protocol, and [on] hears its events. */
export async function launch() {
  const profile = mkdtempSync(join(tmpdir(), "pley-shots-"));
  const browser = spawn(chrome(), [...FLAGS, `--user-data-dir=${profile}`, "about:blank"], { stdio: ["ignore", "ignore", "pipe"] });
  const stopped = new Promise((resolve) => browser.once("exit", resolve));
  const url = await new Promise((resolve) => {
    let said = "";
    browser.stderr.on("data", (d) => {
      said += d;
      const m = said.match(/DevTools listening on (ws:\/\/\S+)/);
      if (m) resolve(m[1]);
    });
  });
  const socket = new WebSocket(url);
  await new Promise((r) => socket.addEventListener("open", r, { once: true }));
  let next = 0;
  const waiting = new Map();
  const listeners = new Set();
  socket.addEventListener("message", (e) => {
    const m = JSON.parse(e.data);
    if (m.method) for (const listener of listeners) listener(m);
    const c = waiting.get(m.id);
    if (!c) return;
    waiting.delete(m.id);
    m.error ? c.reject(new Error(m.error.message)) : c.resolve(m.result);
  });
  const send = (method, params = {}, sessionId) =>
    new Promise((resolve, reject) => {
      const id = ++next;
      waiting.set(id, { resolve, reject });
      socket.send(JSON.stringify({ id, method, params, sessionId }));
    });
  return {
    send,
    on: (listener) => listeners.add(listener),
    /** Stops Chrome and deletes its profile, about 50 MB. Wait for it: an exit before it's done leaves the profile. */
    async close() {
      send("Browser.close").catch(() => {});
      const kill = setTimeout(() => browser.kill(), 5000);
      await stopped;
      clearTimeout(kill);
      socket.close();
      // Windows can hold a file for a moment after Chrome has gone.
      for (let tries = 0; tries < 25; tries++) {
        try {
          return await rm(profile, { recursive: true, force: true });
        } catch {
          await new Promise((resolve) => setTimeout(resolve, 200));
        }
      }
    },
  };
}

export async function renderer() {
  const { send, close } = await launch();
  const { targetId } = await send("Target.createTarget", { url: "about:blank" });
  const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
  const { frameTree } = await send("Page.getFrameTree", {}, sessionId);
  async function draw(html, w, h, file, picture) {
    await send("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: 1, mobile: false }, sessionId);
    await send("Runtime.evaluate", { expression: "delete window.done" }, sessionId);
    await send("Page.setDocumentContent", { frameId: frameTree.frame.id, html }, sessionId);
    const said = await send(
      "Runtime.evaluate",
      { expression: READY, awaitPromise: true },
      sessionId,
    );
    if (said.exceptionDetails) throw new Error(said.exceptionDetails.exception?.description ?? said.exceptionDetails.text);
    const { data } = await send("Page.captureScreenshot", { ...picture, clip: { x: 0, y: 0, width: w, height: h, scale: 1 } }, sessionId);
    writeFileSync(file, Buffer.from(data, "base64"));
  }
  return {
    /** Draws [html] at w × h into [file]. A page that sets window.done (a promise) is waited for. */
    jpeg: (html, w, h, file, quality = 90) => draw(html, w, h, file, { format: "jpeg", quality }),
    /** The same as a PNG, see-through where the page draws nothing. */
    async png(html, w, h, file) {
      await send("Emulation.setDefaultBackgroundColorOverride", { color: { r: 0, g: 0, b: 0, a: 0 } }, sessionId);
      try {
        await draw(html, w, h, file, { format: "png" });
      } finally {
        await send("Emulation.setDefaultBackgroundColorOverride", {}, sessionId);
      }
    },
    close,
  };
}
