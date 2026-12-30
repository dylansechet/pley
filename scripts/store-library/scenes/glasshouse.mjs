// The Glasshouse's poster: a fine, tall serif in the dark above the dome; ink on the pale morning of a season's.
export default ({ title, year, label }) => {
  const [article, name] = [title.split(" ")[0], title.split(" ").slice(1).join(" ")];
  const ink = label ? "#10291d" : "#eafbe6";
  return {
    fonts: ["Instrument Serif:ital@0;1"],
    style: `
  .poster{background:${label ? "linear-gradient(to bottom,rgba(226,238,232,.5),transparent 34%,transparent 78%,rgba(8,22,16,.6))" : "linear-gradient(to bottom,rgba(2,10,22,.55),transparent 38%,transparent 74%,rgba(1,10,10,.7))"};font-family:"Instrument Serif",serif;text-align:center;color:${ink}}
  .title{position:absolute;left:0;right:0;top:76px;line-height:.86}
  .title i{display:block;font-size:104px;margin-bottom:2px;opacity:.92}
  .title b{display:block;font-weight:400;font-size:220px;letter-spacing:-.022em;margin-left:-.02em;${label ? "" : "text-shadow:0 0 70px rgba(120,255,170,.35)"}}
  .sub{position:absolute;left:0;right:0;bottom:70px;font-size:40px;letter-spacing:.04em;color:#eafbe6;opacity:.9}`,
    body: `<div class="title"><i>${article}</i><b>${name}</b></div><div class="sub">${label ? `<i>${label}</i>` : year}</div>`,
  };
};
