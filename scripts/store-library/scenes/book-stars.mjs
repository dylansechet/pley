// A Field Guide to Falling Stars' jacket: a naturalist's plate, each meteor named by the metal that colors it.
const plates = [
  { n: 1, x: 706, y: 628, name: "sodium" },
  { n: 2, x: 768, y: 524, name: "magnesium" },
  { n: 3, x: 196, y: 598, name: "calcium" },
  { n: 4, x: 296, y: 704, name: "nitrogen" },
  { n: 5, x: 858, y: 398, name: "iron" },
];
export default ({ title, author }) => {
  const at = title.toLowerCase().indexOf(" to ");
  const [first, second] = at > 0 ? [title.slice(0, at + 3), title.slice(at + 4)] : ["", title];
  return {
    fonts: ["Goudy Bookletter 1911", "IM Fell DW Pica:ital@1"],
    style: `
    .poster{font-family:"Goudy Bookletter 1911",serif;color:#fbf0d9;text-align:center}
    .first{position:absolute;top:58px;left:0;right:0;font-size:47px;letter-spacing:.02em}
    .title{position:absolute;top:104px;left:0;right:0;font-size:166px;line-height:1;letter-spacing:-.025em}
    .author{position:absolute;bottom:50px;left:0;right:0;font-size:46px;letter-spacing:.03em}
    .plate{position:absolute;font-family:"IM Fell DW Pica",serif;font-style:italic;font-size:25px;opacity:.85;white-space:nowrap}`,
    body: `<div class="first">${first}</div><div class="title">${second}</div>${plates.map((f) => `<div class="plate" style="left:${f.x}px;top:${f.y}px">fig. ${f.n}, ${f.name}</div>`).join("")}<div class="author">${author}</div>`,
  };
};
