// The Glass Harbor's jacket: The Salt Road's, in silver and sea green.
import salt from "./book-salt.mjs";

export default (book) => {
  const { fonts, style, body } = salt({ index: 2, ...book });
  return {
    fonts,
    style: `${style}
    .poster{color:#eafff4;background:linear-gradient(to bottom,rgba(2,18,36,.34),transparent 45%,transparent 78%,rgba(1,14,22,.6))}
    .frame{border-color:rgba(214,255,240,.7);outline-color:rgba(214,255,240,.42)}
    .title{text-shadow:0 4px 34px rgba(0,24,40,.6)}
    .author{text-shadow:0 2px 18px rgba(0,16,26,.85)}`,
    body,
  };
};
