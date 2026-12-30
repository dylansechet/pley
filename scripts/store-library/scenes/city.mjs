// Neon Rain's poster: two words of four letters, set wide in a grid like signs over the water, one lit magenta and one cyan.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Syncopate:wght@400;700"],
  style: `
  .poster{background:linear-gradient(to bottom,rgba(8,0,18,.6),transparent 15%,transparent 66%,rgba(6,0,16,.86) 90%);font-family:Syncopate,sans-serif;text-align:center;text-transform:uppercase}
  .tag{position:absolute;top:66px;left:0;right:0;font-size:20px;letter-spacing:.14em;opacity:.95}
  .title{position:absolute;left:84px;right:84px;bottom:120px;font-weight:700;font-size:152px;line-height:.94;text-shadow:0 0 3px #ffd0ea,0 0 16px rgba(255,46,151,.85),0 0 60px rgba(255,20,140,.6)}
  .title div{display:flex;justify-content:space-between}
  .title div+div{text-shadow:0 0 3px #c9f6ff,0 0 16px rgba(34,211,238,.8),0 0 60px rgba(0,170,230,.55)}
  .sub{position:absolute;left:0;right:0;bottom:70px;font-size:20px;letter-spacing:1em;text-indent:1em;opacity:.85}`,
  body: `<div class="tag">${tagline}</div><div class="title">${title.split(" ").map((word) => `<div>${[...word].map((c) => `<span>${c}</span>`).join("")}</div>`).join("")}</div><div class="sub">${label || year}</div>`,
});
