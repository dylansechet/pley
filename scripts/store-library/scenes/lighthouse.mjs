// The Last Lighthouse's poster: a worn old book face in the sky over the beam, as a keeper's logbook is lettered.
export default ({ title, tagline, year, label }) => {
  const words = title.split(" "), last = words.pop();
  return {
    fonts: ["IM Fell Double Pica:ital@0;1", "IM Fell Double Pica SC"],
    style: `
  .poster{background:linear-gradient(to bottom,rgba(3,9,24,.55),transparent 30%,transparent 82%,rgba(2,6,16,.7));font-family:"IM Fell Double Pica",serif;text-align:center;color:#f6ead2}
  .first{position:absolute;top:84px;left:0;right:0;font-size:62px;font-style:italic;letter-spacing:.04em;text-shadow:0 2px 24px rgba(2,6,20,.8)}
  .first:before,.first:after{content:"";display:inline-block;width:150px;height:2px;margin:0 30px;vertical-align:.32em;background:#f6ead2;opacity:.55}
  .title{position:absolute;top:142px;left:0;right:0;font-family:"IM Fell Double Pica SC",serif;font-size:170px;line-height:1;letter-spacing:.01em;text-transform:lowercase;text-shadow:0 4px 40px rgba(2,6,20,.75)}
  .title:first-letter{text-transform:uppercase}
  .tag{position:absolute;left:0;right:0;bottom:96px;font-size:40px;font-style:italic;letter-spacing:.02em;text-shadow:0 2px 16px rgba(0,0,0,.8)}
  .sub{position:absolute;left:0;right:0;bottom:48px;font-size:26px;letter-spacing:.42em;text-indent:.42em;opacity:.8}`,
    body: `<div class="first">${words.join(" ")}</div><div class="title">${last}</div><div class="tag">${tagline}</div><div class="sub">${label || year}</div>`,
  };
};
