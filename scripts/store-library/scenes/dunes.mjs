// Red Desert's poster: tall poster grotesque in the sky, the color of the sun.
export default ({ title, tagline, year, label }) => ({
  fonts: ["League Gothic:wdth@75..100", "Barlow Condensed:wght@500;600"],
  style: `
  .poster{background:linear-gradient(to bottom,rgba(40,4,10,.45),transparent 34%,transparent 76%,rgba(30,4,4,.72));font-family:"League Gothic",sans-serif;color:#ffe3bd;text-align:center}
  .title{position:absolute;left:0;right:0;top:70px;font-size:272px;white-space:nowrap;line-height:.86;text-transform:uppercase;letter-spacing:.012em}
  .tag{position:absolute;left:0;right:0;bottom:84px;font:600 34px "Barlow Condensed",sans-serif;letter-spacing:.26em;text-indent:.26em;text-transform:uppercase}
  .sub{position:absolute;left:0;right:0;bottom:40px;font:500 26px "Barlow Condensed",sans-serif;letter-spacing:.4em;text-indent:.4em;opacity:.75}`,
  body: `<div class="title">${title}</div><div class="tag">${tagline || label}</div><div class="sub">${year}</div>`,
});
