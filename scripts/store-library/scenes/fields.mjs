// Golden Hour's poster: a warm, old-style italic in the evening sky.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Fraunces:ital,opsz,wght,SOFT@1,144,500,100", "Fraunces:opsz,wght@36,500"],
  style: `
  .poster{background:linear-gradient(to bottom,rgba(60,40,90,.22),transparent 40%,transparent 74%,rgba(50,18,4,.6));font-family:"Fraunces",serif;color:#fff6e2;text-align:center}
  .title{position:absolute;left:0;right:0;top:58px;font-style:italic;font-weight:500;font-size:226px;line-height:.80;letter-spacing:-.035em;font-variation-settings:"opsz" 144,"SOFT" 100;text-shadow:0 4px 40px rgba(110,50,30,.35)}
  .title span{display:block}.title span:first-child{margin-left:-90px}.title span:last-child{margin-left:150px}
  .tag{position:absolute;left:0;right:0;bottom:96px;font-size:40px;font-weight:500}
  .sub{position:absolute;left:0;right:0;bottom:52px;font-size:24px;letter-spacing:.3em;text-indent:.3em;opacity:.8}`,
  body: `<div class="title">${title.split(" ").map((w) => `<span>${w}</span>`).join("")}</div><div class="tag">${tagline || label}</div><div class="sub">${year}</div>`,
});
