// Embers and ash rising over a dark scene: three depths of glowing sparks that climb, sway on a slow breeze,
// flicker and cool from white-gold to deep red as they rise, with grey ash flakes tumbling among them.
// Made for Shadow Castle's title screen (a castle under a blood moon).
import { fit, rand, mix, TAU, cycle } from "../../core/index.js";
import { clip } from "./_lib.js";

export const meta = {
  name: "Ember Drift",
  desc: "Embers and ash rise across the screen at three depths, swaying on a slow breeze, flickering and cooling from white-gold to red as they climb.",
  tags: ["weather", "embers", "ash", "fire", "ambient", "night", "loop", "title"],
  size: [384, 216],
  origin: [192, 216],
  duration: 6,
  loop: true,
  fps: 12,
  bg: "dark",
  options: {
    palette: ["#3a0a12", "#7a1a1a", "#c8401c", "#f08a2a", "#ffd070", "#fff4d0"],
    ash: ["#2a2434", "#4a4258", "#7a7088"],
    seed: 4,
  },
};

const D = 6;

export function draw(p, t, o) {
  const q = clip(p, meta), C = fit(o.palette, 6), A = fit(o.ash, 3), S = o.seed;
  // depth 0 far (small, slow, dim) .. 2 near (bright, fast, a glow and a short trail)
  const layers = [
    { n: 70, life: D, rise: 180, sway: 6, k: 0.5 },
    { n: 40, life: D / 2, rise: 240, sway: 10, k: 0.8 },
    { n: 16, life: D / 3, rise: 260, sway: 16, k: 1 },
  ];
  layers.forEach((L, d) => {
    cycle(t, D, L.n, S * 7 + d, L.life, (age, life, r, i) => {
      const R = (k) => rand(S + d * 31, i, k), u = age / life;
      const x0 = -192 + R(1) * 384, y0 = 4 + R(2) * 10;
      const ph = R(3) * TAU, w = 1 + Math.floor(R(4) * 2);
      const x = x0 + L.sway * Math.sin((TAU * w * age) / life + ph) + 8 * L.k * u;
      const y = y0 - L.rise * u;
      if (y < -218) return;
      const fl = 0.6 + 0.4 * Math.sin(age * (9 + R(5) * 7) + ph);
      const fade = u < 0.1 ? u / 0.1 : u > 0.75 ? (1 - u) / 0.25 : 1;
      const ashy = R(6) < 0.22;
      if (ashy) {
        // a grey flake that turns over as it climbs
        const flip = Math.floor(age * 6 + R(7) * 4) % 2;
        q.dot(x, y, A[d === 0 ? 0 : 1], 0.9 * fade);
        if (d > 0 && flip) q.dot(x + 1, y, A[2], 0.8 * fade);
        return;
      }
      const heat = Math.max(0, 1 - u * 0.85) * (0.55 + 0.45 * fl);
      const c = heat > 0.75 ? C[5] : heat > 0.5 ? C[4] : heat > 0.3 ? C[3] : heat > 0.12 ? C[2] : C[1];
      if (d === 0) {
        q.dot(x, y, c, 0.85 * fade);
        q.glow(x, y, 4, C[2], 0.35 * fade * fl);
        return;
      }
      q.dot(x, y, c, fade);
      if (d === 2) {
        q.dot(x + 1, y, c, fade);
        q.dot(x, y + 1, C[Math.max(1, (heat > 0.5 ? 3 : 2))], 0.8 * fade);
        q.dot(x - 0.6, y + 2.5, C[1], 0.5 * fade);
        q.glow(x, y, 9, C[2], 0.35 * fade * fl);
        q.glow(x, y, 3, C[4], 0.4 * fade * fl);
      } else {
        q.dot(x, y + 1, C[1], 0.6 * fade);
        q.glow(x, y, 6, C[2], 0.4 * fade * fl);
      }
    });
  });
}
