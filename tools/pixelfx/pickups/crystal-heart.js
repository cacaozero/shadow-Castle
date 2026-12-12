// pixelfx 효과 원본 (pixelfx 저장소 src/fx/pickups/ 에 넣고 `node tools/render.mjs pickups/crystal-heart --sheet` -> assets/fx/heart.png/json)
// A faceted ruby heart: one heart only, no satellites. Built on the heart pickup's hover and shadow.
import { fit, rand, TAU, WHITE, hex } from "../../core/index.js";
import { Layer, heartSdf, glint, blobShadow } from "./_lib.js";

export const meta = {
  name: "Crystal heart",
  desc: "A single faceted ruby heart hovering over its shadow: flat cut facets catch the light, a gleam sweeps across the glass, a soft beat of inner light and a star glint on its shoulder.",
  tags: ["pickup", "heart", "crystal", "gem", "health", "loop"],
  size: [56, 60],
  origin: [28, 52],
  duration: 1.2,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { palette: ["#1a0410", "#4a0a1e", "#86102e", "#c81e44", "#f04a68", "#ff8aa0", "#ffd0da", "#ffffff"], seed: 4 },
};

const L = new Layer(40, 40), HOVER = 18, W = 7.6, INK = hex("#12060c");
// facet layout: a table (flat top face) round a point up-left of centre, then 7 crown facets round it
const TX = -1.2, TY = -1.6, NF = 7;

export function drawBack(p, t, o) {
  const ph = t / meta.duration;
  blobShadow(p, 0, 8 + 0.8 * Math.sin(ph * TAU), 0.8);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), ph = t / meta.duration, cy = Math.round(-HOVER - 1.5 * Math.sin(ph * TAU));
  const beat = Math.max(0, Math.cos(ph * TAU)) ** 6;   // one soft beat per loop
  p.glow(0, cy, 20 + 4 * beat, C[4], 0.22 + 0.2 * beat);
  const shade = [];   // each facet's flat brightness (0..1): facing the light up-left = bright
  for (let i = 0; i < NF; i++) {
    const a = ((i + 0.5) / NF) * TAU - Math.PI / 2;
    const lit = 0.5 + 0.45 * (-Math.cos(a) * 0.6 - Math.sin(a) * 0.8);
    shade.push(Math.min(1, Math.max(0, lit + (rand(o.seed, i) - 0.5) * 0.16)));
  }
  // a gleam band sweeps diagonally across once per loop
  const sweep = -16 + 32 * ((ph * 1.0 + 0.15) % 1);
  L.begin(-20, cy - 20);
  L.fill(-12, cy - 12, 12, cy + 12, (x, y) => {
    const d = heartSdf(x, y, 0, cy, W, W);
    if (d > 0) return 0;
    const lx = x - TX, ly = y - cy - TY;
    const e = -d;
    let lv;
    if (Math.abs(lx) + Math.abs(ly) * 1.2 < 3.2) lv = 0.78;           // table
    else if (e < 1.3) lv = 0.18;                                        // dark girdle rim
    else {
      const a = Math.atan2(ly, lx) + Math.PI / 2;
      const i = Math.floor((((a / TAU) % 1) + 1) % 1 * NF);
      lv = shade[i];
    }
    lv += 0.08 * beat;
    const band = x + y - cy - sweep;
    if (Math.abs(band) < 1.6) lv += 0.35;
    if (lv > 0.95) return C[7];
    return lv > 0.82 ? C[6] : lv > 0.66 ? C[5] : lv > 0.48 ? C[4] : lv > 0.3 ? C[3] : lv > 0.15 ? C[2] : C[1];
  });
  L.outline(INK).draw(p);
  // star glint on the shoulder, twice a loop
  const g = (ph * 2) % 1;
  if (g < 0.16) glint(p, -4, cy - 4, 3 * Math.sin((g / 0.16) * Math.PI), WHITE, 0.5);
}
