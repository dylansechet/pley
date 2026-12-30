// Saltwater's poster: one lowercase word, wide and quiet, lying on the water under the boat.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Fraunces:ital,opsz,wght@0,144,300;1,144,300"],
  style: `
  .poster{background:linear-gradient(to bottom,transparent 60%,rgba(2,14,28,.62) 88%);font-family:"Fraunces",serif;font-weight:300;font-optical-sizing:none;font-variation-settings:"opsz" 144;color:#fdf6ea;text-align:center}
  .title{position:absolute;left:0;right:0;top:1062px;font-size:272px;line-height:1;letter-spacing:-.035em;text-transform:lowercase;text-shadow:0 4px 50px rgba(0,14,30,.75)}
  .tag{position:absolute;left:0;right:0;top:1352px;font-size:37px;font-style:italic;letter-spacing:.01em;text-shadow:0 2px 14px rgba(0,14,30,.9)}
  .sub{position:absolute;left:0;right:0;top:1416px;font-size:25px;letter-spacing:.34em;text-indent:.34em;opacity:.82}`,
  body: `<div class="title">${title}</div><div class="tag">${tagline}</div><div class="sub">${label || year}</div>`,
});
