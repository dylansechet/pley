// Starfall's poster: thin, open letters, the last two trailing light down from the sky.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Josefin Sans:wght@300;400"],
  style: `
  .poster{background:linear-gradient(to bottom,transparent 58%,rgba(9,4,20,.55) 78%,rgba(9,4,20,.88));font-family:"Josefin Sans",sans-serif;text-transform:uppercase}
  .title{position:absolute;left:0;right:0;bottom:208px;display:flex;justify-content:space-between;padding:0 92px;font-weight:300;font-size:158px;line-height:1;color:#fdf6ff;text-shadow:0 0 44px rgba(200,150,255,.45)}
  .title span{position:relative}
  .fall::before{content:"";position:absolute;left:calc(.095em + 3px);bottom:.80em;width:8px;clip-path:polygon(0 100%,100% 100%,62% 0,38% 0);height:var(--h);background:linear-gradient(to top,#fdf6ff,rgba(214,176,255,.7) 14%,rgba(190,140,255,.22) 50%,rgba(180,130,255,0))}
  .sub{position:absolute;left:0;right:0;bottom:136px;text-align:center;font-size:29px;font-weight:400;letter-spacing:.6em;text-indent:.6em;color:#e6d4ff}`,
  body: `<div class="title">${[...title].map((c, i, all) => `<span${i >= all.length - 2 ? ` class="fall" style="--h:${i === all.length - 1 ? 520 : 300}px"` : ""}>${c}</span>`).join("")}</div><div class="sub">${label || tagline || year}</div>`,
});
