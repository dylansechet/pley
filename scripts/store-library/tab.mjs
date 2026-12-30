// A tab with the web app in it, for web.mjs: it signs in as a profile, clicks and types as a person does, answers for
// what the server can't, and takes a picture once everything has come.
import { existsSync, readFileSync } from "node:fs";
import { hostname, networkInterfaces, userInfo } from "node:os";
import { join } from "node:path";
import { launch } from "./chrome.mjs";

// Every time shown is in the evening, 8 something, in a zone of whole hours where that is the time.
const HOURS = 20 - new Date().getUTCHours();
/** Hours ahead of UTC: from 12 behind to 14 ahead. */
export const AHEAD = HOURS < -12 ? HOURS + 24 : HOURS > 14 ? HOURS - 24 : HOURS;
// Named the other way around: Etc/GMT-5 is five hours ahead.
const ZONE = AHEAD === 0 ? "Etc/GMT" : `Etc/GMT${AHEAD > 0 ? "-" : "+"}${Math.abs(AHEAD)}`;

// Everything stands still, and nothing that comes and goes is in a picture: the pointer, a message, a caret.
const STILL = `*,*::before,*::after{animation-duration:0s!important;animation-delay:0s!important;transition:none!important;caret-color:transparent!important;scroll-behavior:auto!important}
[data-toasts],.pointer-events-none.fixed.bottom-4{display:none!important}`;

// Runs in the page. pley.find(name) is what a person would call [name]: a button, a tab, a field, a line of text.
const IN_PAGE = `(() => {
  const shown = (e) => e.checkVisibility({ visibilityProperty: true }) && e.getClientRects().length > 0;
  const said = (e) => (e.getAttribute("aria-label") ?? e.innerText ?? e.textContent ?? "").replace(/\\s+/g, " ").trim();
  const CONTROLS = 'button,a[href],[role=menuitem],[role=menuitemradio],[role=tab],[role=radio],[role=switch],[role=checkbox],[role=option],label,summary,select,input,textarea';
  /** The dialog on top, if one is open: what is behind it can't be meant. */
  const front = () => [...document.querySelectorAll('[role=dialog][aria-modal=true]')].at(-1) ?? document;
  function find(what, within) {
    const root = within ? find(within) : front();
    if (!root) return null;
    if (what.startsWith("card:")) return find(what.slice(5), within)?.closest('[class*="rounded-lg"][class*="border"]') ?? null;
    if (what.startsWith("css:")) return [...(within ? root : document).querySelectorAll(what.slice(4))].find(shown) ?? null;
    const controls = [...root.querySelectorAll(CONTROLS)].filter(shown);
    const texts = () => [...root.querySelectorAll("h1,h2,h3,h4,p,span,div,li,td,dt,dd,legend")].filter((e) => shown(e) && ![...e.children].some((c) => said(c) === said(e)));
    for (const list of [() => controls, texts])
      for (const same of [(s) => s === what, (s) => s.startsWith(what), (s) => s.includes(what)]) {
        const found = list().find((e) => same(said(e)));
        if (found) return found;
      }
    return null;
  }
  /** The field [label] names. */
  function field(label, within) {
    const root = within ? find(within) : front();
    const fields = [...root.querySelectorAll("input,textarea,select,[contenteditable=true]")].filter(shown);
    const names = (e) => [e.getAttribute("aria-label"), ...[...(e.labels ?? [])].map((l) => l.innerText), ...(e.getAttribute("aria-labelledby") ?? "").split(" ").map((id) => id && document.getElementById(id)?.innerText), e.placeholder].filter(Boolean).map((s) => s.replace(/\\s+/g, " ").trim());
    return fields.find((e) => names(e).includes(label)) ?? fields.find((e) => names(e).some((n) => n.startsWith(label))) ?? null;
  }
  /** What hasn't come yet, or null. */
  function waiting() {
    if (document.readyState !== "complete") return "the page";
    if (document.fonts.status !== "loaded") return "the fonts";
    const inView = (e) => { const r = e.getBoundingClientRect(); return r.bottom > 0 && r.top < innerHeight && r.right > 0 && r.left < innerWidth; };
    const picture = [...document.images].find((i) => shown(i) && inView(i) && !(i.complete && i.naturalWidth));
    if (picture) return "the picture " + picture.src;
    const spinner = [...document.querySelectorAll(".animate-spin,.animate-pulse:not(svg),.animate-shimmer,.skeleton")].find((e) => shown(e) && inView(e));
    if (spinner) return "what is loading";
    return null;
  }
  // What plays, once it does: the app keeps its music out of the page.
  let playing = null;
  const play = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function () { return play.call((playing = this)); };
  /** Holds what plays once it is at [seconds], looking as if it went on. */
  const hold = (seconds) => new Promise((held) => {
    const look = setInterval(() => {
      if (!playing || playing.seeking || playing.readyState < 3 || playing.currentTime < seconds) return;
      playing.playbackRate = 0;
      clearInterval(look);
      held(playing.currentTime);
    }, 10);
  });
  window.pley = { find, field, waiting, shown, said, front, hold, seek: (seconds) => playing && (playing.currentTime = seconds) };
})()`;

/** [text] of a JSON answer, with nothing of this computer in it: its folders are /media and /config, its addresses 192.168.1.10. */
function tidy(text, { media, data }) {
  const folder = (path) => path.replaceAll("\\\\", "/").replace(/\/+$/, "");
  const known = [[media, "/media"], [data, "/config"]].map(([from, to]) => [folder(from.replaceAll("\\", "/")).toLowerCase(), to]);
  return text
    .replace(/[A-Za-z]:(?:\\\\|\/)[^"\n]*/g, (path) => {
      const plain = folder(path);
      const [from, to] = known.find(([start]) => plain.toLowerCase().startsWith(start)) ?? [];
      // A library's own folder is written as one on a NAS is: /media/movies.
      return from === undefined ? path : to + plain.slice(from.length).replace(/^\/[^/]+/, (top) => (to === "/media" ? top.toLowerCase() : top));
    })
    .replace(/(?<!\/)\b(127\.0\.0\.1|localhost)(?=["\s])/g, "192.168.1.24")
    .replace(/\b(127\.0\.0\.1|localhost):\d+/g, "192.168.1.10:7539");
}

// All a page changes on the server is its own session and what it plays: the rest is told it went well, so that the
// next picture finds the library as this one did.
const LET_THROUGH = /^\/api\/(auth|playback|sessions|live\/sessions|live\/channels\/\d+\/watch)\b/;

/** The guide's own example folders, which a picture may show. */
const EXAMPLES = /D:\\(Movies|TV Shows)$/gm;
/** What a picture must not show: this computer's name, its account, addresses and folders. */
const PRIVATE = [
  hostname(),
  userInfo().username,
  ...Object.values(networkInterfaces()).flat().filter((a) => a.family === "IPv4" && a.address !== "127.0.0.1").map((a) => a.address),
].filter((s) => s.length > 2);

/**
 * Chrome, showing the server at [base]. [folders] are the library's media and the server's data, which its answers
 * name, and where artwork is: /api/art/<name> is a picture of it, for an answer that needs one.
 */
export async function browser(base, folders) {
  const { send, on, close } = await launch();
  const sessions = new Map();
  on(({ method, params, sessionId }) => sessions.get(sessionId)?.(method, params));
  const signedIn = new Map();

  /**
   * A tab of its own, [size] wide and high at [scale], signed in with [cookies]. [answers] are given instead of the
   * server's, by "METHOD /path" (a * stands for a part of it): a value is the answer, and a function makes it from the
   * server's. [storage] is what this browser remembers, and [before] runs ahead of the app's own code.
   */
  async function open({ size: [width, height], scale = 2, phone = false, cookies = [], answers = {}, storage = {}, before = "", dark = true }) {
    const { browserContextId } = await send("Target.createBrowserContext");
    const { targetId } = await send("Target.createTarget", { url: "about:blank", browserContextId });
    const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
    const ask = (method, params = {}) => send(method, params, sessionId);
    const inFlight = new Map();
    const problems = [];
    const rules = Object.entries(answers).map(([key, answer]) => [new RegExp(`^${key.replace(/[.?+()[\]]/g, "\\$&").replaceAll("*", "[^/]*")}$`), answer]);
    const ruleFor = ({ method, url }) => {
      const { pathname, search } = new URL(url);
      return rules.find(([key]) => key.test(`${method} ${pathname}`) || key.test(`${method} ${pathname}${search}`));
    };

    async function paused({ requestId, networkId, request, responseStatusCode, responseHeaders = [], responseErrorReason }) {
      const rule = ruleFor(request);
      const give = (body, status = 200, type = "application/json") =>
        ask("Fetch.fulfillRequest", {
          requestId, responseCode: status, responseHeaders: [{ name: "content-type", value: type }],
          body: Buffer.isBuffer(body) ? body.toString("base64") : Buffer.from(body).toString("base64"),
        });
      if (responseStatusCode === undefined && !responseErrorReason) {
        const [, drawn] = new URL(request.url).pathname.match(/^\/api\/art\/([\w-]+)$/) ?? [];
        if (drawn) return give(readFileSync(folders.art.map((art) => join(art, `${drawn}.jpg`)).find(existsSync)), 200, "image/jpeg");
        if (rule && typeof rule[1] !== "function") {
          return give(tidy(JSON.stringify(rule[1]), folders));
        }
        if (!rule && request.method !== "GET" && !LET_THROUGH.test(new URL(request.url).pathname)) {
          await ask("Fetch.fulfillRequest", { requestId, responseCode: 204 });
          // Chrome doesn't say that an answer without a body is done.
          return inFlight.delete(networkId);
        }
        return ask("Fetch.continueRequest", { requestId, interceptResponse: true });
      }
      const type = responseHeaders.find((h) => h.name.toLowerCase() === "content-type")?.value ?? "";
      if (!type.includes("application/json")) return ask("Fetch.continueRequest", { requestId });
      const { body = "", base64Encoded } = await ask("Fetch.getResponseBody", { requestId });
      let text = base64Encoded ? Buffer.from(body, "base64").toString() : body;
      let status = responseStatusCode;
      if (rule) {
        const real = status < 400 && text ? JSON.parse(text) : null;
        const { pathname, searchParams } = new URL(request.url);
        text = JSON.stringify(rule[1](real, { path: pathname, query: searchParams, sent: request.postData ? JSON.parse(request.postData) : null }));
        status = 200;
      }
      return give(tidy(text, folders), status);
    }
    sessions.set(sessionId, (method, params) => {
      if (method === "Fetch.requestPaused")
        paused(params).catch((e) => {
          problems.push(`${params.request.url}: ${e.message}`);
          ask("Fetch.failRequest", { requestId: params.requestId, errorReason: "Failed" }).catch(() => {});
        });
      if (method === "Network.requestWillBeSent" && !["EventSource", "Media", "Ping"].includes(params.type)) inFlight.set(params.requestId, params.request.url);
      if (method === "Network.loadingFinished" || method === "Network.loadingFailed") inFlight.delete(params.requestId);
      if (method === "Runtime.exceptionThrown") problems.push(params.exceptionDetails.exception?.description ?? params.exceptionDetails.text);
    });

    await Promise.all([ask("Page.enable"), ask("Runtime.enable"), ask("Network.enable")]);
    await ask("Fetch.enable", { patterns: [["*/api/*", "Fetch"], ["*/api/*", "Image"], ["*/.well-known/*", "Fetch"]].map(([urlPattern, resourceType]) => ({ urlPattern, resourceType, requestStage: "Request" })) });
    await ask("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: scale, mobile: phone });
    if (phone) await ask("Emulation.setTouchEmulationEnabled", { enabled: true });
    await ask("Emulation.setTimezoneOverride", { timezoneId: ZONE });
    await ask("Emulation.setEmulatedMedia", { features: [{ name: "prefers-reduced-motion", value: "reduce" }, { name: "prefers-color-scheme", value: dark ? "dark" : "light" }] });
    if (cookies.length) await ask("Network.setCookies", { cookies });
    const kept = { "pley.notice.tmdbKey": "true", ...storage };
    await ask("Page.addScriptToEvaluateOnNewDocument", {
      source: `try{for(const [k,v] of Object.entries(${JSON.stringify(kept)}))localStorage.setItem(k,v)}catch{}
document.addEventListener("DOMContentLoaded",()=>{const s=document.createElement("style");s.textContent=${JSON.stringify(STILL)};document.head.append(s)});
${IN_PAGE};
${before}`,
    });

    /** What [expression] is in the page. */
    async function js(expression) {
      const { result, exceptionDetails } = await ask("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true });
      if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
      return result.value;
    }
    /** Waits until [expression] is true in the page. */
    async function until(expression, what = expression, seconds = 60) {
      for (const end = Date.now() + seconds * 1000; ; await Bun.sleep(100)) {
        const answer = await js(expression).catch(() => false);
        if (answer) return answer;
        if (Date.now() > end) throw new Error(`Waited ${seconds} seconds for ${what}`);
      }
    }
    const asked = (what, within) => `pley.find(${JSON.stringify(what)},${JSON.stringify(within ?? null)})`;
    /** Waits for the page to be whole: nothing on its way, every picture and font there, no spinner. */
    async function settled(seconds = 60) {
      let calm = 0;
      for (const end = Date.now() + seconds * 1000; calm < 4; await Bun.sleep(120)) {
        const why = inFlight.size ? `the answer to ${[...inFlight.values()].at(-1)}` : await js("pley.waiting()").catch(() => "the page");
        calm = why ? 0 : calm + 1;
        if (Date.now() > end) throw new Error(`Waited ${seconds} seconds for ${why}`);
      }
      await js("new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))");
    }
    /** Where the middle of [what] is, scrolled to if it is out of sight. */
    async function middle(what, within) {
      await until(`!!${asked(what, within)}`, `“${what}”`);
      return js(`(() => {
        const e = ${asked(what, within)};
        let r = e.getBoundingClientRect();
        const seen = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2);
        if (!seen || !(e.contains(seen) || seen.contains(e))) { e.scrollIntoView({ block: "center", inline: "center" }); r = e.getBoundingClientRect(); }
        return [r.x + r.width / 2, r.y + r.height / 2];
      })()`);
    }
    const mouse = (type, [x, y], more = {}) => ask("Input.dispatchMouseEvent", { type, x, y, ...more });

    const page = {
      js, until, settled, problems,
      /** Opens [path] and waits for it. */
      async go(path) {
        await ask("Page.navigate", { url: base + path });
        await until("document.readyState === 'complete' && !!document.querySelector('#root')?.children.length", path, 120);
        await settled();
      },
      /** Clicks [what]: a control or text by its words, or css:selector. The pointer leaves again. */
      async click(what, within) {
        const at = await middle(what, within);
        await mouse("mouseMoved", at);
        await mouse("mousePressed", at, { button: "left", clickCount: 1 });
        await mouse("mouseReleased", at, { button: "left", clickCount: 1 });
        await mouse("mouseMoved", [1, height - 1]);
        await settled();
      },
      /** Waits for what plays to be at [seconds], and holds it there. [jump] goes ahead to it first. */
      async playing(seconds, jump = false) {
        if (jump) await until(`pley.seek(${seconds - 2})`, "something to play");
        await Promise.race([js(`pley.hold(${seconds})`), Bun.sleep(120_000).then(() => { throw new Error(`Waited 120 seconds for ${seconds} seconds of what plays`); })]);
        await settled();
      },
      /** Leaves the pointer on [what], or at [x, y]. */
      async hover(what, within) {
        await mouse("mouseMoved", Array.isArray(what) ? what : await middle(what, within));
        await settled();
      },
      /** Right-clicks [what], for its menu. */
      async menu(what, within) {
        const at = await middle(what, within);
        for (const type of ["mousePressed", "mouseReleased"]) await mouse(type, at, { button: "right", clickCount: 1 });
        await mouse("mouseMoved", [1, height - 1]);
        await settled();
      },
      /** Puts [value] in the field [label] names: typed, or picked where it is a list. */
      async fill(label, value, within) {
        const at = `pley.field(${JSON.stringify(label)},${JSON.stringify(within ?? null)})`;
        await until(`!!${at}`, `the field “${label}”`);
        const typed = await js(`(() => {
          const e = ${at};
          e.scrollIntoView({ block: "nearest" });
          if (e.tagName !== "SELECT") { e.focus(); e.select?.(); return true; }
          const option = [...e.options].find((o) => o.text === ${JSON.stringify(value)} || o.value === ${JSON.stringify(value)}) ?? [...e.options].find((o) => o.text.startsWith(${JSON.stringify(value)}));
          if (!option) throw new Error("No " + ${JSON.stringify(value)} + " among " + [...e.options].map((o) => o.text).join(", "));
          Object.getOwnPropertyDescriptor(HTMLSelectElement.prototype, "value").set.call(e, option.value);
          e.dispatchEvent(new Event("change", { bubbles: true }));
          return false;
        })()`);
        if (typed) await ask("Input.insertText", { text: value });
        await settled();
      },
      async press(key) {
        const codes = { Enter: 13, Escape: 27, ArrowDown: 40, ArrowRight: 39, " ": 32 };
        for (const type of ["keyDown", "keyUp"]) await ask("Input.dispatchKeyEvent", { type, key, code: key === " " ? "Space" : key, windowsVirtualKeyCode: codes[key], ...(key === "Enter" && type === "keyDown" ? { text: "\r" } : {}) });
        await settled();
      },
      /** Scrolls [what] to [top] pixels below the top of what it scrolls in, the page or a dialog. */
      async scrollTo(what, top = 24) {
        await until(`!!${asked(what)}`, `“${what}”`);
        await js(`(() => {
          const e = ${asked(what)};
          let box = e.parentElement;
          while (box && !(/auto|scroll/.test(getComputedStyle(box).overflowY) && box.scrollHeight > box.clientHeight)) box = box.parentElement;
          const from = box ? box.getBoundingClientRect().top : 0;
          (box ?? document.scrollingElement).scrollBy(0, e.getBoundingClientRect().top - from - ${top});
        })()`);
        await settled();
      },
      /** Puts [to] wherever the page says [from]. */
      say: (from, to) => js(`(() => { const all = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT); while (all.nextNode()) all.currentNode.data = all.currentNode.data.replaceAll(${JSON.stringify(from)}, ${JSON.stringify(to)}); })()`),
      /** Nothing has the focus's ring. */
      blur: () => js("document.activeElement?.blur()"),
      /** Where [what] is: x, y, width and height. */
      async box(what) {
        await until(`!!${asked(what)}`, `“${what}”`);
        return js(`(({ x, y, width, height }) => ({ x, y, width, height }))(${asked(what)}.getBoundingClientRect())`);
      },
      /** The picture as a PNG: the window, or [clip] of it. Refuses to show anything of this computer. */
      async picture(clip = { x: 0, y: 0, width, height }) {
        await settled();
        const all = await js("document.body.innerText + '\\n' + [...document.querySelectorAll('input,textarea')].map((e) => e.value).join('\\n')");
        const seen = all.replace(EXAMPLES, "");
        const leak = PRIVATE.find((s) => seen.includes(s)) ?? seen.match(/[A-Z]:[\\/][^\s]*|\b127\.0\.0\.1\b[:\d]*/)?.[0];
        if (leak) throw new Error(`The page shows ${leak}`);
        return page.shown(clip);
      },
      /** What is on the page now, whole or not. */
      async shown(clip = { x: 0, y: 0, width, height }) {
        // A clip is of the page, and what steps and boxes go by is what is in view.
        const [left, top] = await js("[scrollX, scrollY]");
        const { data } = await ask("Page.captureScreenshot", { format: "png", clip: { ...clip, x: clip.x + left, y: clip.y + top, scale: 1 } });
        return Buffer.from(data, "base64");
      },
      async close() {
        // A page that goes says how far what it played got, past [answers]: this one says nothing.
        await js("window.fetch = () => new Promise(() => {}), navigator.sendBeacon = () => true").catch(() => {});
        sessions.delete(sessionId);
        await send("Target.closeTarget", { targetId }).catch(() => {});
        await send("Target.disposeBrowserContext", { browserContextId }).catch(() => {});
      },
    };
    /** Signs in, which only sets this tab's cookies. */
    page.cookies = async () => (await ask("Network.getCookies", { urls: [base] })).cookies.map(({ name, value, domain, path, httpOnly, sameSite }) => ({ name, value, domain, path, httpOnly, sameSite }));
    page.plain = (path) => ask("Page.navigate", { url: base + path });
    return page;
  }

  return {
    open,
    /** The cookies of [name]'s session, signed in once: [enter] does it in a page of the server's. */
    async session(name, enter) {
      if (!signedIn.has(name)) {
        const page = await open({ size: [400, 300] });
        await page.plain("/favicon.svg");
        await page.until("location.pathname === '/favicon.svg'");
        await enter((method, path, body) =>
          page.js(`fetch(${JSON.stringify(path)}, { method: "${method}", headers: { "content-type": "application/json" }, body: ${JSON.stringify(body && JSON.stringify(body))} }).then(async (r) => { const t = await r.text(); if (!r.ok) throw new Error(t); return t ? JSON.parse(t) : null; })`),
        );
        signedIn.set(name, await page.cookies());
        await page.close();
      }
      return signedIn.get(name);
    },
    close,
  };
}
