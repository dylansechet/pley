// Orbit's poster: wide, thin letters laid across the rings.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Michroma", "Jost:wght@400;500"],
  style: `
  .poster{background:linear-gradient(to bottom,rgba(3,4,14,.45),transparent 16%,transparent 56%,rgba(4,4,14,.72) 86%,rgba(4,4,14,.9));font-family:Jost,sans-serif;text-align:center;text-transform:uppercase}
  .tag{position:absolute;left:0;right:0;bottom:372px;font-size:26px;font-weight:500;letter-spacing:.48em;text-indent:.48em;color:#f6d9ab}
  .title{position:absolute;left:0;right:0;bottom:166px;font-family:Michroma,sans-serif;font-size:170px;line-height:1;letter-spacing:.09em;text-indent:.09em;color:#fff6e8;text-shadow:0 0 60px rgba(255,170,80,.35),0 4px 30px rgba(4,4,14,.7)}
  .sub{position:absolute;left:0;right:0;bottom:92px;font-size:25px;letter-spacing:.62em;text-indent:.62em;opacity:.78}`,
  body: `<div class="tag">${tagline}</div><div class="title">${title}</div><div class="sub">${label || year}</div>`,
});
