// Northern Lights' poster: a tall, wide-set serif under the lights.
export default ({ title, tagline, year, label }) => ({
  fonts: ["Cormorant Garamond:ital,wght@0,600;1,500"],
  style: `
  .poster{background:linear-gradient(to bottom,rgba(1,6,14,.35),transparent 24%,transparent 58%,rgba(1,6,14,.82));font-family:"Cormorant Garamond",serif;text-align:center}
  .tag{position:absolute;top:74px;left:0;right:0;font-size:30px;font-weight:500;letter-spacing:.06em;font-style:italic;opacity:.92}
  .title{position:absolute;left:0;right:0;bottom:150px;font-weight:600;font-size:150px;line-height:.86;letter-spacing:.02em;text-transform:uppercase;text-shadow:0 6px 50px rgba(0,10,20,.7)}
  .sub{position:absolute;left:0;right:0;bottom:82px;font-size:28px;letter-spacing:.5em;text-indent:.5em;opacity:.8}`,
  body: `<div class="tag">${tagline}</div><div class="title">${title.split(" ").join("<br>")}</div><div class="sub">${label || year}</div>`,
});
