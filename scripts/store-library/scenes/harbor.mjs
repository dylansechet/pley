// Harbor Town's poster: broad sans letters like a boat's name, each word stretched to fill its line.
export default ({ title, year, label }) => {
  // How wide the font is set for each word to fill the line, by its length.
  const stretch = { 6: 63.5, 4: 96 };
  return {
    fonts: ["Archivo:wdth,wght@62..125,500..800"],
    style: `
  .poster{background:linear-gradient(to bottom,rgba(10,12,40,.5),transparent 40%,transparent 80%,rgba(3,8,18,.6));font-family:Archivo,sans-serif;text-transform:uppercase;color:#fdeed8}
  .title{position:absolute;left:80px;top:78px;font-weight:800;font-size:280px;letter-spacing:-.015em;white-space:nowrap;filter:drop-shadow(0 4px 40px rgba(10,10,36,.35))}
  .line{height:209px;line-height:193px;margin-left:-3px}
  .line:first-child{margin-left:-8px}
  .sub{position:absolute;left:84px;right:84px;bottom:66px;display:flex;justify-content:space-between;font-weight:600;font-stretch:88%;font-size:25px;letter-spacing:.34em;opacity:.92}
  .sub span:last-child{margin-right:-.34em}`,
    body: `<div class="title">${title.split(" ").map((w) => `<div class="line" style="font-stretch:${stretch[w.length] ?? 75}%">${w}</div>`).join("")}</div>
<div class="sub"><span>${label || "The series"}</span><span>${year}</span></div>`,
  };
};
