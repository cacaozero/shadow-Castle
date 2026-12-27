// Shadow Castle: the underwater half of a tidal wave - a wall of churning water that sweeps a deep tank to the right.
// The bubble shading follows water/bubble-stream (adapted from Sprite Fusion's bubbles, MIT, Hugo Duprez).
import { fit, cycle, clamp, rng, TAU, WHITE } from "../../core/index.js";
import { WATER } from "./_lib.js";

export const meta = {
  name: "Undertow",
  desc: "A wall of churning water sweeps right through a deep tank: a bulging foam front, long current streaks and a wake of torn bubbles.",
  tags: ["water", "underwater", "wave", "current", "loop"],
  size: [168, 168],
  origin: [140, 4],
  duration: 0.8,
  loop: true,
  fps: 15,
  options: { palette: WATER, seed: 7, height: 158 },
};

const D = meta.duration;

// leading edge: slow bulges that roll downwards, whole turns per loop
const edge = (y, ph) => 7 * Math.sin(y * 0.075 - TAU * ph) + 4 * Math.sin(y * 0.17 - TAU * ph * 2 + 1.3) - 9 * Math.pow(Math.abs(y / 158 - 0.45) * 2, 2);

function bubble(p, C, x, y, r) {
  if (r < 1.2) return p.px(x, y, C[6]);
  p.shade(x - r - 1, y - r - 1, x + r + 1, y + r + 1, (px, py, out) => {
    const dx = px - x, dy = py - y, d = Math.hypot(dx, dy);
    if (d > r + 0.5) return;
    const l = (-dx - dy) / Math.SQRT2 / Math.max(0.01, d);
    if (d > r - 0.8) out.c = l > 0.4 ? C[7] : l < -0.5 ? C[3] : C[5];
    else p.blend(px, py, C[4], 0.35);
  });
  p.px(Math.round(x - r * 0.4), Math.round(y - r * 0.4), WHITE);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), H = o.height, ph = t / D;
  // body of the surge: hard steps from the bright lip back into dark water
  for (let y = 0; y < H; y++) {
    const e = edge(y, ph), tear = 5 * Math.sin(y * 0.31 + TAU * ph) + 3 * Math.sin(y * 0.83 - TAU * ph * 2);
    for (let i = 0; i < 120; i++) {
      const d = i + (i > 6 ? tear * Math.min(1, i / 30) : 0), x = Math.round(e - i);
      if (d < 2) p.blend(x, y, C[7], 0.95);
      else if (d < 6) p.blend(x, y, C[6], 0.85);
      else if (d < 13) p.blend(x, y, C[5], 0.7);
      else if (d < 28) p.blend(x, y, C[4], 0.52);
      else if (d < 56) p.blend(x, y, C[3], 0.36);
      else if (d < 100) p.blend(x, y, C[2], 0.2);
    }
  }
  // current streaks racing back through the body
  cycle(t, D, 34, o.seed, () => D, (age, life, r) => {
    const k = clamp(age / life), y = r.range(3, H - 4), len = r.range(10, 30) * Math.sin(Math.PI * k), x = edge(y, ph) - 8 - 96 * k;
    const c = r.next() < 0.4 ? C[7] : C[5];
    for (let i = 0; i < len; i++) p.px(Math.round(x - i), Math.round(y + 1.6 * Math.sin((x - i) * 0.09 + y)), i < len * 0.35 ? c : C[4]);
  });
  // foam knots rolling along the lip
  const R = rng(o.seed + 3);
  for (let i = 0; i < 26; i++) {
    const y = ((i + R.next() * 0.6) / 26) * H, ph0 = R.range(0, TAU), rr = R.range(2.2, 4.6);
    const x = edge(y, ph) - 3 + 2.5 * Math.sin(TAU * ph + ph0), rad = rr * (0.8 + 0.25 * Math.sin(TAU * ph + ph0 * 2));
    p.shade(x - rad - 1, y - rad - 1, x + rad + 1, y + rad + 1, (px, py, out) => {
      const dx = px - x, dy = py - y, d = Math.hypot(dx, dy);
      if (d <= rad) out.c = dx * -0.3 + dy > rad * 0.45 ? C[5] : dy > -rad * 0.1 ? C[6] : C[7];
    });
  }
  // torn bubbles: some thrown ahead, most left in the wake
  cycle(t, D, 30, o.seed + 9, () => D, (age, life, r) => {
    const k = clamp(age / life), y0 = r.range(8, H - 6), ahead = r.next() < 0.3, r0 = ahead ? r.range(0.8, 1.8) : r.range(1, 3.2);
    const x = edge(y0, ph) + (ahead ? 4 + 16 * k : -10 - r.range(50, 95) * k), y = y0 - r.range(2, 12) * k;
    const g = Math.sin(Math.PI * Math.min(1, k * 1.05));
    if (r0 * g > 0.5 && y > 2) bubble(p, C, x, y, r0 * g);
  });
}
