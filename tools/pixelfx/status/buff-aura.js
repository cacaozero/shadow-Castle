// A potion buff's mark without a body, so it sits on any hero: a breathing ring on the floor, thin streaks of
// light rising up both sides, and a little shaded icon (sword, shield or wing) bobbing over the head.
// The shaded, outlined icon uses status/_lib.js icon (adapted from Sprite Fusion's open-source heal,
// https://www.spritefusion.com/pixel-art-vfx/heal, MIT License, Copyright (c) 2026 Hugo Duprez).
import { fit, rand, mix, smooth, TAU, WHITE } from "../../core/index.js";
import { icon, bitmap } from "./_lib.js";

export const meta = {
  name: "Buff aura",
  desc: "A potion buff on a hero, without the body: a ring breathes on the floor, thin streaks of light rise up both sides and a small sword, shield or wing bobs over the head.",
  tags: ["status", "buff", "aura", "potion", "power", "defense", "speed", "loop", "overlay"],
  size: [56, 72],
  origin: [28, 64],
  duration: 1.6,
  loop: true,
  fps: 24,
  bg: "ground",
  options: {
    palette: ["#1a0806", "#3e120a", "#7a2410", "#c0441a", "#f07a2a", "#ffb04a", "#ffe0a0", "#ffffff"],
    seed: 3,
    halfWidth: 8,
    height: 30,
    mark: "sword",
  },
};

const D = meta.duration;
const MARKS = {
  sword: bitmap([
    "......#",
    ".....##",
    "....##.",
    ".#.##..",
    "..##...",
    ".#.#...",
    "#......",
  ]),
  shield: bitmap([
    "#######",
    "#######",
    "#######",
    "#######",
    ".#####.",
    ".#####.",
    "..###..",
    "...#...",
  ]),
  wing: bitmap([
    "#....",
    "##...",
    "###..",
    ".####",
    "..###",
    "...#.",
  ]),
};

function streaks(p, C, t, hw, H, seed, front) {
  const n = 7;
  for (let i = 0; i < n; i++) {
    if ((i % 2 === 0) !== front) continue;
    const life = 0.9 + rand(i, seed, 1) * 0.4, age = (((t - (i / n) * D) % D) + D) % D;
    if (age > life) continue;
    const u = age / life, side = i % 3 === 0 ? -1 : 1;
    const x = Math.round(side * (hw - 2 + rand(i, seed, 2) * 6) + Math.sin(u * TAU + i) * 1.2);
    const y = -2 - Math.round(u * (H + 6));
    const len = 3 + Math.round(rand(i, seed, 3) * 4), k = smooth(0, 0.15, u) * (1 - smooth(0.6, 1, u));
    for (let j = 0; j < len; j++) p.dot(x, y + j, j === 0 ? C[6] : j < 2 ? C[5] : C[4], k * (1 - j / (len + 1)));
    p.glow(x, y, 3, C[5], 0.25 * k);
  }
}

export function drawBack(p, t, o) {
  const C = fit(o.palette, 8), hw = o.halfWidth, H = o.height, ph = t / D;
  // the ring on the floor: its rim breathes in and out with a light running round it
  const rx = hw + 5 + Math.sin(ph * TAU) * 1.5;
  for (let x = Math.floor(-rx - 1); x <= rx + 1; x++) {
    const q = Math.abs(x + 0.5) / rx;
    if (q > 1) continue;
    p.px(x, 0, q > 0.82 ? C[5] : C[3], q > 0.82 ? 1 : 0.55);
    if (q < 0.8) p.px(x, 1, C[2], 0.6);
  }
  const run = Math.round(Math.cos(ph * TAU) * (rx - 1));
  p.dot(run, 0, C[7], 0.9);
  p.shade(-rx - 6, -6, rx + 6, 5, (x, y, out) => {
    const d = Math.hypot(x / (rx + 6), y / 5);
    if (d < 1) (out.l = C[4]), (out.k = 0.22 * (1 - d) * (1 - d));
  });
  p.glow(0, -H * 0.45, H * 0.55, C[3], 0.08 + 0.03 * Math.sin(ph * TAU * 2));
  streaks(p, C, t, hw, H, o.seed, false);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), hw = o.halfWidth, H = o.height, ph = t / D;
  streaks(p, C, t, hw, H, o.seed, true);
  // the mark over the head, bobbing, with a pulse of light twice a loop
  const shape = MARKS[o.mark] ?? MARKS.sword;
  const y = -H - 10 + Math.round(Math.sin(ph * TAU) * 1.5);
  const pulse = Math.max(0, Math.sin(ph * TAU * 2));
  p.glow(0, y, 9, C[4], 0.18 + 0.2 * pulse);
  icon(p, 0, y, 4, shape, [C[1], C[4], C[5], mix(C[6], WHITE, 0.3 * pulse)], 0.95);
  if (pulse > 0.8) p.dot(2, y - 2, WHITE, (pulse - 0.8) * 4);
}
