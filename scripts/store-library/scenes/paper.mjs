// Paper Moons' poster: the title in letters cut from card, each a little askew, with moons for its O's.
const TILT = [-4, 3, -2, 4, -3, 3, -5, 2, -3, 4];
const LIFT = [6, -4, 5, -6, 4, -2, 0, -4, 5, -3];
const full = `<svg class="moon" viewBox="0 0 100 100"><circle class="back" cx="50" cy="50" r="50"/><circle class="card" cx="50" cy="50" r="44"/><g class="dent"><circle cx="36" cy="36" r="10"/><circle cx="64" cy="58" r="8"/><circle cx="42" cy="68" r="5"/><circle cx="62" cy="30" r="4"/></g></svg>`;
const crescent = `<svg class="moon" viewBox="0 0 100 100"><circle class="back" cx="50" cy="50" r="50"/><circle class="night" cx="50" cy="50" r="44"/><path class="gold" d="M52 13 A37 37 0 1 0 86 60 A31 31 0 1 1 52 13 Z"/><path class="card" d="M66 30l3 7 7.500.600-5.700 4.900 1.800 7.300-6.600-3.900-6.600 3.900 1.800-7.300-5.700-4.900 7.500-.600z"/></svg>`;

export default ({ title, tagline, year, label }) => {
  let n = 0, moons = 0;
  const letter = (c) => {
    const at = `style="--tilt:${TILT[n % TILT.length]}deg;--lift:${LIFT[n++ % LIFT.length]}px"`;
    return c === "O" ? `<i ${at}>${moons++ ? crescent : full}</i>` : `<i ${at} data-c="${c}">${c}</i>`;
  };
  return {
    fonts: ["Londrina Solid:wght@400;900"],
    style: `
  .poster{background:linear-gradient(to bottom,transparent 60%,rgba(18,10,64,.55));font-family:"Londrina Solid",sans-serif;text-align:center}
  .title{position:absolute;left:0;right:0;top:962px;font-weight:900;font-size:232px;line-height:.86;text-transform:uppercase;color:#fff0d2;filter:url(#card)}
  .title div{display:flex;justify-content:center;gap:9px}
  .title i{position:relative;z-index:0;display:block;font-style:normal;transform:translateY(var(--lift)) rotate(var(--tilt));filter:drop-shadow(0 3px 0 #a82a63) drop-shadow(0 3px 0 #a82a63) drop-shadow(0 3px 0 #8c2058) drop-shadow(6px 12px 7px rgba(10,4,50,.6))}
  .title i::before{content:attr(data-c);position:absolute;inset:0;z-index:-1;color:#f0567f;-webkit-text-stroke:26px #f0567f;stroke-linejoin:round;paint-order:stroke}
  .moon{display:block;width:184px;height:184px;margin:8px 2px 0;overflow:visible}
  .moon .back{fill:#f0567f}.moon .card{fill:#fff0d2}.moon .gold{fill:#ffd25e}.moon .night{fill:#4326a6}.moon .dent{fill:#f3cf9c}
  .tag{position:absolute;left:0;right:0;top:1376px;font-size:42px;letter-spacing:.05em;color:#ffe3e6;text-shadow:0 3px 8px rgba(10,4,50,.6)}
  .sub{position:absolute;left:0;right:0;top:1438px;font-size:24px;letter-spacing:.42em;text-indent:.42em;color:#c9a8ff}`,
    // The filter gives the letters the tooth of the card they are cut from.
    body: `<svg width="0" height="0" style="position:absolute"><filter id="card" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="4" seed="4" result="n"/><feDiffuseLighting in="n" surfaceScale=".55" lighting-color="#fff" result="l"><feDistantLight azimuth="225" elevation="58"/></feDiffuseLighting><feComposite in="SourceGraphic" in2="l" operator="arithmetic" k1="1.12" k2="0" k3="0" k4="0" result="lit"/><feComposite in="lit" in2="SourceAlpha" operator="in"/></filter></svg>
<div class="title">${title.toUpperCase().split(" ").map((w) => `<div>${[...w].map(letter).join("")}</div>`).join("")}</div><div class="tag">${tagline}</div><div class="sub">${label || year}</div>`,
  };
};
