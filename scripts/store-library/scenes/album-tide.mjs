// Tidal Memory's cover: Low Harbor's wide capitals along the top and bottom, the picture left alone between.
export default ({ title, artist }) => ({
  fonts: ["Syncopate:wght@400;700"],
  style: `
  .poster{font-family:Syncopate,sans-serif;text-transform:uppercase;font-weight:700;color:#f6ece8}
  .poster div{position:absolute;left:56px;right:56px;display:flex;justify-content:space-between;line-height:1}
  .artist{top:56px;font-size:23px}
  .title{bottom:52px;font-size:49px}`,
  body: `<div class="artist">${[...artist].map((c) => `<span>${c === " " ? "&nbsp;" : c}</span>`).join("")}</div><div class="title">${[...title].map((c) => `<span>${c === " " ? "&nbsp;" : c}</span>`).join("")}</div>`,
});
