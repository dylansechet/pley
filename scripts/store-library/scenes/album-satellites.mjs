// Satellites' cover: one very wide word under the great ball, with Ada Vale's name in thin letters.
export default ({ title, artist }) => ({
  fonts: ["Unbounded:wght@300;800"],
  style: `
  .poster{font-family:Unbounded,sans-serif;text-align:center;color:#fff4ea}
  .artist{position:absolute;top:58px;left:0;right:0;font-weight:300;font-size:27px;letter-spacing:.62em;text-indent:.62em;text-transform:uppercase}
  .title{position:absolute;left:0;right:0;bottom:58px;font-weight:800;font-size:124px;line-height:1;letter-spacing:-.045em;text-transform:lowercase}`,
  body: `<div class="artist">${artist}</div><div class="title">${title}</div>`,
});
