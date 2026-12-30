// Deep Blue's poster: a wide, heavy grotesque sunk into the dark below the diver, as an ocean documentary sets it.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Archivo:wdth,wght@125,300;125,800"],
  style: `
  .poster{background:linear-gradient(to bottom,transparent 62%,rgba(0,8,30,.55) 92%);font-family:"Archivo",sans-serif;font-stretch:125%;color:#eafaff}
  .title{position:absolute;left:62px;bottom:178px;font-weight:800;font-size:200px;line-height:.82;letter-spacing:-.045em;text-transform:uppercase;text-shadow:0 0 60px rgba(0,18,60,.55)}
  .title span{display:block}
  .tag{position:absolute;left:74px;right:60px;bottom:106px;font-weight:300;font-size:29px;letter-spacing:.005em}
  .sub{position:absolute;left:74px;bottom:62px;font-weight:300;font-size:23px;letter-spacing:.24em;opacity:.8}`,
  body: `<div class="title">${title.split(" ").map((w) => `<span>${w}</span>`).join("")}</div><div class="tag">${tagline}</div><div class="sub">${label || year}</div>`,
});
