// Wildflower's poster: hand-cut capitals in the grass, cream as a daisy.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Amatic SC:wght@700", "Caveat:wght@600"],
  style: `
  .poster{background:linear-gradient(to bottom,transparent 56%,rgba(4,26,12,.62) 100%);font-family:"Amatic SC",cursive;color:#fff8dc;text-align:center}
  .title{position:absolute;left:0;right:0;bottom:176px;font-weight:700;font-size:288px;line-height:.9;text-shadow:0 4px 30px rgba(4,26,12,.5)}
  .tag{position:absolute;left:0;right:0;bottom:112px;font:600 56px "Caveat",cursive}
  .sub{position:absolute;left:0;right:0;bottom:56px;font-size:40px;letter-spacing:.2em;text-indent:.2em;opacity:.85}`,
  body: `<div class="title">${title}</div><div class="tag">${tagline || label}</div><div class="sub">${year}</div>`,
});
