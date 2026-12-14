// The soft lit smoke trails, the creeping stain and the glitching skull are taken from status/cursed
// (itself adapted from Sprite Fusion's open-source poison, https://www.spritefusion.com/pixel-art-vfx/poison,
// MIT License, Copyright (c) 2026 Hugo Duprez), without the body, so it can sit under any monster.
import { fit, rand, mix, smooth, TAU } from "../../core/index.js";
import { icon, bitmap } from "./_lib.js";

export const meta = {
  name: "Curse aura",
  desc: "A cursed monster's mark without a body: a violet stain breathes on the floor, smoke winds up both sides, a skull glitches in overhead.",
  tags: ["status", "curse", "hex", "aura", "dark", "shadow", "loop", "overlay"],
  size: [56, 72],
  origin: [28, 64],
  duration: 2.4,
  loop: true,
  fps: 24,
  bg: "ground",
  options: { palette: ["#0c0612", "#1f0f2e", "#3a1a55", "#5e2a85", "#8a3fc0", "#b86ef0", "#e0b0ff", "#ffffff"], seed: 9, halfWidth: 7, height: 28 },
};

const D = meta.duration;
const SKULL = bitmap([
  "..#####..",
  ".#######.",
  "#########",
  "#ee###ee#",
  "#eE###Ee#",
  "####.####",
  ".###.###.",
  "..#####..",
  "..#.#.#..",
]);
const IN = 0.4, HOLD = 0.6, OUT = 1.9, GONE = 2.15;

function trails(p, C, t, hw, H, front) {
  const spots = [[0.1, -1], [0.12, 1], [0.5, -1], [0.45, 1], [0.8, 1]];
  spots.forEach(([q, side], j) => {
    if ((j % 2 === 0) !== front) return;
    const x0 = side * (hw + 1), y0 = -Math.round(H * q), life = 1.5, n = 16;
    for (let i = n - 1; i >= 0; i--) {
      const age = (((t - (i / n) * D - j * 0.41) % D) + D) % D, tb = t - age, u = age / life;
      if (u >= 1) continue;
      const sway = Math.sin((tb / D) * TAU * 2 + j * 1.7) * 3.5 * Math.min(1, u * 1.6);
      const x = x0 + side * u * 6 + sway + (rand(i, j, 71) - 0.5) * 2.5 * u, y = y0 - age * 18 - 5 * u * u;
      const rad = (1.2 + 3.2 * (1 - Math.pow(1 - u, 3))) * (0.7 + 0.6 * rand(i, j, 72));
      const k = smooth(0, 0.12, u) * (1 - smooth(0.45, 1, u)) * (front ? 0.5 : 0.62);
      const c = mix(rand(i, j, 70) < 0.5 ? C[4] : mix(C[4], C[3], 0.4), C[1], u * 0.85);
      p.disc(x, y, rad * 1.08, c, k * 0.4);
      p.disc(x + rad * 0.05, y + rad * 0.08, rad * 0.76, c, k * 0.55);
      p.disc(x - rad * 0.22, y - rad * 0.3, rad * 0.48, mix(c, C[6], 0.25), k * 0.38 * (1 - u * 0.6));
      if (i % 3 === 0) p.glow(x, y, rad * 1.6, C[4], 0.08 * k);
    }
  });
}

export function drawBack(p, t, o) {
  const C = fit(o.palette, 8), hw = o.halfWidth, H = o.height;
  // the stain pooling round the feet, its rim glowing and breathing
  const rx = hw + 6 + 2 * Math.sin((t / D) * TAU);
  for (let x = Math.floor(-rx - 1); x <= rx + 1; x++) {
    const q = Math.abs(x + 0.5) / rx, n = rand(x, 31);
    if (q > 1 + n * 0.12) continue;
    p.px(x, 0, q > 0.8 ? C[5] : n < 0.2 ? C[3] : C[2]);
    if (q < 0.85) p.px(x, 1, q > 0.7 ? C[3] : C[1]);
    if (q < 0.55 && n < 0.7) p.px(x, 2, C[1]);
  }
  // runes ticking along the rim
  for (let k = 0; k < 4; k++) {
    const ph = ((t / D) + k / 4) % 1, x = Math.round(Math.cos(ph * TAU) * (rx - 1));
    if (Math.sin(ph * TAU) > 0) p.px(x, 1, C[6]);
  }
  p.shade(-rx - 6, -6, rx + 6, 5, (x, y, out) => {
    const d = Math.hypot(x / (rx + 6), y / 5);
    if (d < 1) (out.l = C[4]), (out.k = 0.24 * (1 - d) * (1 - d));
  });
  // a dim violet column where the body stands, so the monster reads as steeped in it
  p.glow(0, -H * 0.4, H * 0.6, C[3], 0.1 + 0.04 * Math.sin((t / D) * TAU * 2));
  trails(p, C, t, hw, H, false);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), hw = o.halfWidth, H = o.height;
  trails(p, C, t, hw, H, true);
  // the skull glitches in over the head, hangs there bobbing, and glitches out
  if (t >= IN && t < GONE) {
    const glitch = t < HOLD ? 1 - (t - IN) / (HOLD - IN) : t > OUT ? (t - OUT) / (GONE - OUT) : 0;
    const f = Math.floor(t * 24), on = glitch < 0.15 || rand(f, 3) > glitch * 0.6;
    const x = 0, y = -H - 10 + Math.sin((t / D) * TAU * 2) * 1.2;
    if (on) {
      const tear = (dx, dy) => {
        const row = dy + 5, shift = glitch > 0 && rand(f, row >> 1, 7) < glitch * 0.8 ? Math.round((rand(f, row, 9) - 0.5) * 6 * glitch) : 0;
        return SKULL(dx - shift, dy);
      };
      if (glitch > 0) {
        icon(p, x - 2, y, 6, tear, [0, C[2], C[2], C[3]], 0.7 * glitch);
        icon(p, x + 2, y, 6, tear, [0, C[6], C[6], C[6]], 0.5 * glitch);
      }
      icon(p, x, y, 7, tear, [C[0], C[4], C[6], C[7]], 1, { e: C[0], E: C[7] });
      p.glow(x - 2, y - 1, 4, C[5], 0.55);
      p.glow(x + 2, y - 1, 4, C[5], 0.55);
      p.glow(x, y, 12, C[4], 0.2 + 0.3 * glitch);
    }
    if (glitch > 0.1)
      for (let k = 0; k < 3; k++) {
        const ly = y - 4 + Math.floor(rand(f, k, 11) * 9), lx = Math.round((rand(f, k, 12) - 0.5) * 8), len = 3 + Math.floor(rand(f, k, 13) * 6);
        p.line(lx - len / 2, ly, lx + len / 2, ly, k % 2 ? C[6] : C[4], glitch);
      }
  }
}
