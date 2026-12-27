// Shadow Castle: water/bubbles without its own surface line, water body or pebbles - only the rising bubbles, for a
// tank of any depth (the game clips the top at the water surface). The bubble shading is adapted from Sprite Fusion's
// open-source bubbles (https://www.spritefusion.com/pixel-art-vfx/bubbles), MIT License, Copyright (c) 2026 Hugo Duprez.
import { fit, cycle, clamp, TAU, WHITE } from "../../core/index.js";
import { WATER } from "./_lib.js";

export const meta = {
  name: "Bubble stream",
  desc: "A thin stream of bubbles wobbles up through deep water in loose clusters, swelling as it rises.",
  tags: ["water", "bubbles", "underwater", "ambient", "loop"],
  size: [48, 176],
  origin: [24, 172],
  duration: 4,
  loop: true,
  fps: 20,
  options: { palette: WATER, seed: 4, height: 164 },
};

const D = meta.duration;

function bubble(p, C, x, y, r, q) {
  if (r < 0.9) return p.px(x, y, r < 0.7 ? C[4] : C[5]);
  if (r < 1.5) {
    const X = Math.floor(x), Y = Math.floor(y);
    p.px(X, Y, C[6]);
    p.px(X + 1, Y, C[5]);
    p.px(X, Y + 1, C[4]);
    p.px(X + 1, Y + 1, C[3]);
    return;
  }
  const rx = r * (1 + q), ry = r * (1 - q);
  p.shade(x - rx - 1, y - ry - 1, x + rx + 1, y + ry + 1, (px, py, out) => {
    const dx = (px - x) / rx, dy = (py - y) / ry, d = Math.hypot(dx, dy) * r;
    if (d > r + 0.5) return;
    const l = (-dx - dy) / Math.SQRT2 / Math.max(0.01, d / r);
    if (d > r - 0.6) out.c = l > 0.45 ? C[6] : l < -0.55 ? C[2] : C[4];
    else p.blend(px, py, C[4], 0.14);
  });
  p.px(Math.round(x - rx * 0.45), Math.round(y - ry * 0.45), WHITE);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), H = o.height;
  // three loose puffs per loop: bubbles leave together, the big ones pull ahead
  cycle(t, D, 27, o.seed, (g) => g.range(3.0, 3.9), (age, life, r, i) => {
    const r0 = r.next() < 0.72 ? r.range(0.5, 1.4) : r.range(1.6, 2.9);
    const k = clamp(age / life), y = -2 - H * k, wf = r.range(2.5, 5), ph0 = r.range(0, TAU);
    const x = r.range(-3, 3) + r.range(-9, 9) * k + Math.sin(age * wf + ph0) * (0.8 + r0 * 1.3) * Math.min(1, k * 4);
    const grow = Math.min(1, age * 5) * (1 + 0.4 * k) * (k > 0.94 ? (1 - k) / 0.06 : 1);
    if (r0 * grow > 0.35) bubble(p, C, x, y, r0 * grow, 0.12 * Math.sin(age * wf * 2 + ph0) * Math.min(1, r0 / 2));
  });
}
