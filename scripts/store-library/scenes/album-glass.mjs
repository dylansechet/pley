// Glass Weather's cover: set as Low Harbor's other record is, the title light on the dark water.
import tide from "./album-tide.mjs";

export default (album) => {
  const { fonts, style, body } = tide(album);
  return { fonts, style: `${style}.artist{color:#1d2a3d}.title{color:#eef3fb}`, body };
};
