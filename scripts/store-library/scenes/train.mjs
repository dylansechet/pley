// The Night Train's poster: the lettering of an old railway poster, in the color of the lit windows.
export default ({ title, tagline, year, label }) => {
  const [first, ...rest] = title.split(" ");
  return {
    fonts: ["Limelight", "Josefin Sans:wght@400;600"],
    style: `
  .poster{background:linear-gradient(to bottom,rgba(3,8,24,.62),transparent 17%,transparent 56%,rgba(3,7,20,.92) 86%);font-family:"Josefin Sans",sans-serif;text-align:center;color:#ffe9bd}
  .tag{position:absolute;top:70px;left:0;right:0;font-size:33px;letter-spacing:.1em;color:#fff}
  .first{position:absolute;left:128px;right:128px;bottom:452px;display:flex;align-items:center;gap:22px;font-weight:600;font-size:34px;line-height:1;letter-spacing:.5em;text-transform:uppercase}
  .first span{margin-right:-.5em;padding-top:.16em}
  .first::before,.first::after{content:"";flex:1;height:6px;border:solid;border-width:2px 0}
  .title{position:absolute;left:0;right:0;bottom:122px;font:400 192px/.84 Limelight,serif;text-transform:uppercase;text-shadow:0 8px 60px rgba(0,6,26,.8)}
  .sub{position:absolute;left:0;right:0;bottom:60px;font-size:29px;letter-spacing:.6em;text-indent:.6em;opacity:.9}`,
    body: `<div class="tag">${tagline}</div><div class="first"><span>${first}</span></div><div class="title">${rest.join("<br>")}</div><div class="sub">${label || year}</div>`,
  };
};
