// Night Swim's cover: the title painted on the pool's floor, bent by the water over it.
export default ({ title, artist }) => ({
  fonts: ["Unbounded:wght@300", "Dela Gothic One"],
  style: `
  .poster{font-family:"Dela Gothic One",sans-serif;color:#fff}
  .artist{position:absolute;top:58px;left:0;right:0;font-family:Unbounded,sans-serif;font-weight:300;font-size:27px;letter-spacing:.62em;text-indent:.62em;text-align:center;text-transform:uppercase}
  .title{position:absolute;left:70px;top:288px;font-size:196px;line-height:.98;letter-spacing:-.01em;text-transform:uppercase;transform:rotate(-14deg);transform-origin:0 50%;mix-blend-mode:soft-light;filter:url(#water)}
  .again{mix-blend-mode:screen;color:#2a9ec4}`,
  body: `<svg width="0" height="0"><filter id="water" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".011 .014" numOctaves="2" seed="8"/><feDisplacementMap in="SourceGraphic" scale="46" xChannelSelector="R" yChannelSelector="G"/><feGaussianBlur stdDeviation=".9"/></filter></svg>
  <div class="title">${title.split(" ").join("<br>")}</div><div class="title again">${title.split(" ").join("<br>")}</div><div class="artist">${artist}</div>`,
});
