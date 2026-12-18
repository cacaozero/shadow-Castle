import { fit, mix, clamp, WHITE } from "../../core/index.js";
import { noiseFor, hotFirst, flameTongue, looped } from "../fire/_lib.js";

export const meta = {
  name: "Hand lantern",
  desc: "An iron hand lantern hanging from its ring: it sways gently, a small flame flickers behind four amber panes, light spills through the slats and a few motes drift in the halo.",
  tags: ["pickups", "lantern", "light", "prop", "fire", "held", "loop"],
  size: [40, 40],
  origin: [20, 6],
  duration: 3,
  loop: true,
  fps: 30,
  bg: "dark",
  options: {
    palette: ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
    iron: ["#120e10", "#2a2226", "#4a3e40", "#6e5e58", "#9a8676"],
    glass: ["#5a2a10", "#a85a1e", "#e8a040", "#ffd27a"],
    seed: 3,
  },
};

const D = meta.duration, NL = noiseFor(D);
// layers of the small flame: rim, body, heart, core
const SMALL = [[1, 1, 5], [0.75, 0.85, 3], [0.5, 0.65, 1], [0.25, 0.35, 0]];

export function draw(p, t, o) {
  const F = fit(o.palette, 9), H = hotFirst(F), I = fit(o.iron, 5), G = fit(o.glass, 4), S = o.seed;
  const N = (rate, seed = 0, off = 0) => NL(t, rate * 0.4, seed, off);
  const fl = 0.85 + 0.09 * NL(t, 3, S + 1) + 0.06 * NL(t, 9, S + 2);
  // the swing: the lantern pivots on its ring at (0, 0), a whole number of swings per loop
  const sw = Math.round(Math.sin((t / D) * Math.PI * 2) * 1.2);
  const cx = sw, top = 4, body = 8, bot = top + body + 4;
  const fy = top + 9, GLOW = mix(mix(H[3], H[4], 0.5), WHITE, 0.25);

  // the halo round the lantern
  p.glow(cx, fy - 2, 20 * fl, GLOW, 0.4 * fl);


  // the ring and the bail
  p.px(0, -1, I[3]);
  p.px(-1, 0, I[3]);
  p.px(1, 0, I[2]);
  p.px(0, 1, I[1]);
  p.line(0, 1, cx, 2, I[2]);
  // the cap: a little pointed roof with a lit rim
  p.rect(cx - 2, top - 1, 5, 1, I[3]);
  p.rect(cx - 4, top, 9, 1, I[1]);
  p.px(cx, top - 2, I[3]);
  p.px(cx - 2, top - 1, I[4]);
  // the glass box between four iron posts
  for (let y = top + 1; y < top + 1 + body; y++) {
    for (let x = -3; x <= 3; x++) {
      const d = Math.hypot(x * 1.1, (y - fy) * 0.9);
      const k = clamp(1.2 - d / 3.6) * fl;
      const c = k > 0.8 ? G[3] : k > 0.5 ? G[2] : k > 0.25 ? G[1] : G[0];
      p.px(cx + x, y, c);
    }
    p.px(cx - 4, y, I[3]);
    p.px(cx + 4, y, I[1]);
  }
  // the middle slats
  p.rect(cx - 3, top + 3, 7, 1, I[2]);
  // the base
  p.rect(cx - 4, top + 1 + body, 9, 1, I[2]);
  p.rect(cx - 2, top + 2 + body, 5, 1, I[0]);
  p.px(cx - 4, top + 1 + body, I[4]);

  // the flame inside, on a tiny wick
  const sway = NL(t, 0.8, S + 4) * 0.8;
  p.px(cx, top + body, I[0]);
  flameTongue(p, cx, top + body - 1, 4 * fl, 1.2, sway, N, S * 17, H, SMALL, 0.2, 0.5);
  p.glow(cx, top + body - 3, 5, H[1], 0.45 * fl);

  // light through the slats: short soft rays left and right
  for (const side of [-1, 1]) {
    p.glow(cx + side * 7, fy - 1, 4, GLOW, 0.14 * fl);
  }
  // a few motes drifting in the halo, rising slowly
  looped(t, D, 6, S + 200, (r) => ({ x: r.range(-10, 10), y: r.range(fy - 6, bot + 6), vy: -r.range(3, 6), life: r.range(1.6, 2.8), ph: r.range(0, 6.3) }), (q, age) => {
    const x = cx + q.x + Math.sin(age * 1.7 + q.ph) * 1.5, y = q.y + q.vy * age;
    const d = Math.hypot(x - cx, y - fy);
    const k = Math.min(1, age * 2, (q.life - age) * 2) * clamp(1.3 - d / 16);
    if (k > 0.2) p.dot(x, y, k > 0.6 ? H[1] : H[3], k);
  });
}
