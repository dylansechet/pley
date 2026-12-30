// The Salt Road's jacket: engraved capitals in a thin gold frame, the same for every book of the series.
export default ({ title, author, series, index = 1 }) => {
  const [first, ...rest] = title.split(" ");
  return {
    fonts: ["Cinzel:wght@500;700", "Cormorant SC:wght@500;600"],
    style: `
    .poster{font-family:"Cormorant SC",serif;text-align:center;color:#ffe6bd;background:linear-gradient(to bottom,rgba(40,6,12,.32),transparent 45%,transparent 72%,rgba(40,8,10,.72))}
    .frame{position:absolute;inset:30px;border:2px solid rgba(255,222,170,.75);outline:1px solid rgba(255,222,170,.45);outline-offset:-9px}
    .series{position:absolute;top:58px;left:0;right:0;font-size:27px;font-weight:600;letter-spacing:.16em}
    .first{position:absolute;top:101px;left:0;right:0;font-size:38px;font-weight:500;letter-spacing:.4em;text-indent:.4em}
    .title{position:absolute;top:148px;left:0;right:0;font-family:Cinzel,serif;font-weight:700;font-size:136px;line-height:.94;letter-spacing:.01em;text-transform:uppercase;text-shadow:0 4px 34px rgba(50,6,6,.55)}
    .author{position:absolute;bottom:62px;left:0;right:0;font-size:52px;font-weight:600;letter-spacing:.13em;text-shadow:0 2px 18px rgba(30,6,6,.8)}`,
    body: `<div class="frame"></div><div class="series">${series ? `${series}, Book ${index}` : ""}</div><div class="first">${first}</div><div class="title">${rest.join("<br>")}</div><div class="author">${author}</div>`,
  };
};
