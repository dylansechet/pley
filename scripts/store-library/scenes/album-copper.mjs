// Copper Sun's cover: fat, soft seventies letters, the band's name over the sun.
export default ({ title, artist }) => ({
  fonts: ["Caprasimo"],
  style: `
  .poster{font-family:Caprasimo,serif;text-align:center;color:#ffe9c4}
  .artist{position:absolute;top:44px;left:0;right:0;font-size:50px;letter-spacing:.01em}
  .title{position:absolute;left:0;right:0;bottom:44px;font-size:150px;line-height:.9;letter-spacing:-.015em;text-shadow:0 3px 26px rgba(60,18,0,.45)}`,
  body: `<div class="artist">${artist}</div><div class="title">${title}</div>`,
});
