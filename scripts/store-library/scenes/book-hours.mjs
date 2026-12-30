// Small Hours' jacket: a quiet literary serif in the night sky over the house, the author on the wet street.
export default ({ title, author }) => ({
  fonts: ["Instrument Serif:ital@0;1"],
  style: `
  .poster{font-family:"Instrument Serif",serif;color:#f3e6cf;text-align:center;background:linear-gradient(to top,rgba(3,8,16,.72),transparent 13%)}
  .title{position:absolute;top:34px;left:0;right:0;font-size:214px;line-height:1;letter-spacing:-.025em}
  .kind{position:absolute;top:246px;left:0;right:0;font-size:34px;font-style:italic;color:#ffc77d}
  .author{position:absolute;bottom:26px;left:0;right:0;font-size:58px;line-height:1;letter-spacing:.01em;text-shadow:0 0 18px rgba(3,8,16,.9)}`,
  body: `<div class="title">${title}</div><div class="kind">a novel</div><div class="author">${author}</div>`,
});
