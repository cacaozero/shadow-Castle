// Shadow Castle: the surface of a poison bog, two 32 px floor cells wide. It tiles sideways with itself and loops in time,
// so any width of bog is the same cell repeated. kind "deep" is the cell that goes below another bog cell.
import { fit, clamp, TAU } from "../../core/index.js";

export const meta = {
  name: "Bog surface",
  desc: "A tileable cell of poison bog: a slow lit swell with foam and scum drifting on it, murk and rising bubbles below.",
  tags: ["poison", "bog", "swamp", "tile", "surface", "loop"],
  size: [64, 32],
  origin: [0, 0],
  duration: 2.4,
  loop: true,
  fps: 10,
  bg: "ground",
  options: { kind: "top", palette: ["#0a1409", "#13260d", "#224012", "#3a6418", "#5f9222", "#98c936", "#dcf27c"] },
};

const W = 64, D = 2.4, REST = 6;
const w = (x, n, ph) => Math.sin((TAU * x * n) / W + ph);

export function draw(p, t, o) {
  const C = fit(o.palette, 7), ph = (TAU * t) / D, top = o.kind !== "deep";
  for (let x = 0; x < W; x++) {
    const y0 = top ? REST + Math.round(1.0 * w(x, 2, ph) + 0.8 * w(x, 3, -ph + 1)) : 0;
    for (let y = y0; y < 32; y++) {
      const d = y - (top ? y0 : -26);
      // slow bands of murk, wider and darker further down
      const n = w(x, 1, ph + y * 0.9) * 0.7 + w(x, 2, 1 - ph + Math.sin(y * 0.7) * 2) * 0.8 + Math.sin(y * 1.3 + w(x, 3, ph)) * 0.6;
      let c = d < 4 ? C[3] : d < 10 ? C[2] : d < 19 ? C[1] : C[0], a = clamp(0.62 + d * 0.012, 0, 0.92);
      if (n > 1.05 && d > 2) c = d < 6 ? C[4] : d < 13 ? C[3] : d < 23 ? C[2] : C[1];
      if (top && d === 0) { c = w(x, 2, ph + 0.8) > 0.6 ? C[6] : C[5]; a = 1; }
      if (top && d === 1) { c = C[4]; a = 0.95; }
      p.blend(x, y, c, a);
    }
  }
  if (top) {
    // scum rafts drift right across the tile in one loop, riding the swell
    for (const [s, len] of [[3, 5], [30, 8], [49, 4]]) for (let i = 0; i < len; i++) {
      const x = (((Math.floor(s + i + (t / D) * W + 1e-6)) % W) + W) % W, y = REST + Math.round(1.0 * w(x, 2, ph) + 0.8 * w(x, 3, -ph + 1));
      p.px(x, y - (i > 0 && i < len - 1 ? 1 : 0), i % 3 === 1 ? C[3] : C[2]); if (i > 0 && i < len - 1) p.px(x, y, C[1]);
    }
  }
  for (const [x, off] of [[9, 0], [22, 0.55], [41, 0.8], [57, 0.3]]) {
    const u = ((t / D + off) % 1 + 1) % 1, y = Math.round((top ? 31 : 32) - u * (top ? 23 : 32)), sx = Math.round(x + Math.sin(u * TAU * 2));
    p.px(sx, y, C[4]); if (u > 0.4) { p.px(sx + 1, y, C[3]); p.px(sx, y - 1, C[5]); }
  }
}
