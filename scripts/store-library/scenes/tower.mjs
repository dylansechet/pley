// Signal Lost's poster: a receiver's readout, its second word breaking up.
export default ({ title, tagline, year, label }) => {
  const [first, ...rest] = title.split(" ");
  const last = rest.join(" ");
  // The last word tears where the signal drops: one slice slips, and leaves its red behind.
  const cuts = [[0, 45, 0, ""], [57, 100, 0, ""], [45, 57, -13, "#ff4a36"], [45, 57, 12, ""]];
  const slices = cuts.map(([a, b, x, color]) => `<span style="clip-path:inset(${a}% -10% ${100 - b}% -10%);transform:translateX(${x}px)${color && `;color:${color}`}">${last}</span>`).join("");
  return {
    fonts: ["Chakra Petch:wght@600", "IBM Plex Mono:wght@400;500"],
    style: `
  .poster{background:linear-gradient(to bottom,rgba(1,5,12,.5),transparent 18%,transparent 60%,rgba(1,5,12,.55) 82%,rgba(1,5,12,.86));font-family:"IBM Plex Mono",monospace}
  .tag{position:absolute;top:70px;left:78px;right:78px;font-size:25px;font-weight:500;letter-spacing:.02em;color:#c9f1ff}
  .title{position:absolute;left:70px;right:0;bottom:150px;font-family:"Chakra Petch",sans-serif;font-weight:600;font-size:212px;line-height:.84;letter-spacing:.005em;text-transform:uppercase;color:#eefaff;text-shadow:0 0 40px rgba(120,220,255,.28)}
  .lost{position:relative;display:block;height:.84em}
  .lost span{position:absolute;left:0;top:0;white-space:nowrap;text-shadow:none}
  .sub{position:absolute;left:78px;right:78px;bottom:78px;font-size:25px;letter-spacing:.02em;display:flex;justify-content:space-between;color:#ff6a55}`,
    body: `<div class="tag">${tagline}</div><div class="title">${first}<span class="lost">${slices}</span></div><div class="sub"><span>1420.406 MHz</span><span>${label || year}</span></div>`,
  };
};
