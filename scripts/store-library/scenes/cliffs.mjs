// Wild Coast's poster: two words of wide, heavy grotesque set to one measure and one weight of stroke, low over the water.
export default ({ title, year, label }) => {
  const [first, ...rest] = title.toUpperCase().split(" ");
  return {
    fonts: ["Archivo:wdth,wght@112,500;125,640;125,860"],
    style: `
  .poster{background:linear-gradient(to bottom,transparent 52%,rgba(2,14,34,.72) 88%);font-family:"Archivo",sans-serif;font-stretch:125%}
  .title{position:absolute;left:70px;right:70px;bottom:150px;fill:#fff;filter:drop-shadow(0 4px 26px rgba(2,14,34,.45))}
  .title svg{display:block;width:860px;overflow:visible;font-family:"Archivo",sans-serif;font-stretch:125%}
  .foot{position:absolute;left:74px;right:74px;bottom:78px;padding-top:22px;border-top:3px solid rgba(255,255,255,.85);font-size:30px;font-weight:500;font-stretch:112%;letter-spacing:.16em;text-transform:uppercase}`,
    body: `<div class="title"><svg viewBox="0 0 860 232"><text x="-8" y="222" font-size="300" font-weight="640" textLength="872" lengthAdjust="spacingAndGlyphs">${first}</text></svg><svg viewBox="0 0 860 196"><text x="-6" y="186" font-size="226" font-weight="860" textLength="870" lengthAdjust="spacingAndGlyphs">${rest.join(" ")}</text></svg></div>
<div class="foot">${label || year}</div>`,
  };
};
