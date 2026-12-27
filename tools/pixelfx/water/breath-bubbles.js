// A diver's breath: a little puff of bubbles that wobble up, swell, fade and pop. Bubble shading from
// water/bubbles (adapted from Sprite Fusion's open-source bubbles, MIT, Hugo Duprez).
import { fit, clamp, rng, TAU, WHITE } from "../../core/index.js";
import { WATER } from "./_lib.js";

export const meta = {
  name: "Breath bubbles",
  desc: "A diver's breath: a puff of six or seven bubbles leaves the mouth, wobbles upward swelling as it goes, and each one pops into a ring of light and is gone.",
  tags: ["water", "bubbles", "underwater", "breath", "swim", "once"],
  size: [40, 120],
  origin: [20, 112],
  duration: 1.4,
  loop: false,
  fps: 30,
  options: { palette: WATER, seed: 3, count: 7 },
};

function bubble(p, C, x, y, r) {
  if (r < 1.2) { p.px(x, y, WHITE); p.glow(x, y, 2, C[5], 0.15); return; }
  if (r < 1.8) {
    const X = Math.floor(x), Y = Math.floor(y);
    p.px(X, Y, WHITE); p.px(X + 1, Y, C[6]); p.px(X, Y + 1, C[5]); p.px(X + 1, Y + 1, C[4]);
    p.glow(x + 0.5, y + 0.5, 3, C[5], 0.18);
    return;
  }
  p.shade(x - r - 1, y - r - 1, x + r + 1, y + r + 1, (px, py, out) => {
    const dx = (px - x) / r, dy = (py - y) / r, d = Math.hypot(dx, dy) * r;
    if (d > r + 0.5) return;
    const l = (-dx - dy) / Math.SQRT2 / Math.max(0.01, d / r);
    if (d > r - 0.7) out.c = l > 0.45 ? C[6] : l < -0.55 ? C[3] : C[4];
    else p.blend(px, py, C[5], 0.18);
  });
  p.px(Math.round(x - r * 0.45), Math.round(y - r * 0.45), WHITE);
  p.glow(x, y, r * 2.2 + 2, C[5], 0.18);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8);
  for (let i = 0; i < o.count; i++) {
    const g = rng(o.seed, i, 17);
    const delay = g.next() * 0.35, life = 0.6 + g.next() * 0.28, r0 = g.next() < 0.6 ? 0.8 + g.next() * 0.8 : 1.8 + g.next() * 1.2;
    const age = t - delay;
    if (age < 0) continue;
    const vy = 34 + 10 * r0 + g.next() * 8, wf = 6 + g.next() * 5, ph = g.next() * TAU, dx = (g.next() - 0.5) * 16;
    const y = -2 - vy * age - 20 * age * age, k = clamp(age / life);
    const x = dx * (0.3 + 0.7 * k) + Math.sin(age * wf + ph) * (0.8 + r0 * 0.6);
    const r = r0 * (1 + 0.5 * k);
    if (age < life) bubble(p, C, x, y, r);
    else if (age < life + 0.14) {
      // pop: a ring that opens and fades
      const s = (age - life) / 0.14, w = r + 1 + s * 3;
      for (let a = 0; a < TAU; a += 0.6 / w) p.dot(x + Math.cos(a) * w, y + Math.sin(a) * w, s < 0.5 ? WHITE : C[5], 1 - s);
    }
  }
}
