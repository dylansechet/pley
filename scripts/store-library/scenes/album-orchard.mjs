// Slow Orchard's cover: The Marigolds' soft letters again, small in the corner of a wide field.
export default ({ title, artist }) => ({
  fonts: ["Caprasimo"],
  style: `
  .poster{font-family:Caprasimo,serif;color:#fff3da}
  .title{position:absolute;left:54px;top:40px;font-size:104px;line-height:.88;letter-spacing:-.015em;text-shadow:0 2px 24px rgba(20,35,20,.5)}
  .artist{position:absolute;right:54px;bottom:46px;font-size:44px;text-shadow:0 2px 16px rgba(20,35,20,.6)}`,
  body: `<div class="title">${title.split(" ").join("<br>")}</div><div class="artist">${artist}</div>`,
});
