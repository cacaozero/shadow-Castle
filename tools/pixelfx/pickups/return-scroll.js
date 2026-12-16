// A sibling of pickups/diary-page (Shadow Castle): the same hover, rock, glint and twinkles, on a rolled scroll.
// The hover, floor shadow and twinkles follow Sprite Fusion's open-source pickup and sparkle
// (https://www.spritefusion.com/pixel-art-vfx/pickup), MIT License, Copyright (c) 2026 Hugo Duprez.
import { fit, clamp, ease, rand, hex, TAU, WHITE } from "../../core/index.js";
import { Layer, glint, blobShadow } from "./_lib.js";

export const meta = {
  name: "Return scroll",
  desc: "A parchment scroll open between two rolled ends floats and rocks in a cold blue haze; a ring rune pulses on it, a glint sweeps across and motes drift up.",
  tags: ["pickup", "scroll", "rune", "teleport", "recall", "magic", "loop"],
  size: [72, 76],
  origin: [36, 70],
  duration: 2.4,
  loop: true,
  fps: 30,
  bg: "ground",
  options: {
    palette: ["#060c1c", "#0e1c38", "#1a3460", "#2a5490", "#4a84c8", "#80b8f0", "#c8e6ff", "#ffffff"],
    paper: ["#3a2a1c", "#6b5236", "#a4865c", "#cfb58a", "#eadbb6", "#fbf2da"],
    roll: ["#2a1a10", "#5a3a22", "#8a6038", "#c09060"],
    seed: 7,
  },
};

const L = new Layer(56, 56), HOVER = 25, W = 12, H = 8; // half width, half height of the open sheet
const G0 = 0.12, G1 = 0.42;

const pose = (ph) => ({
  y: -HOVER - 2 * Math.sin(ph * TAU),
  a: 0.12 * Math.sin(ph * TAU + 0.6),
});

function scroll(p, P, R, rune, pulse, outline, cx, cy, a, gu) {
  const ca = Math.cos(a), sa = Math.sin(a);
  const x0 = Math.floor(cx) - 26, y0 = Math.floor(cy) - 26;
  L.begin(x0, y0);
  L.fill(x0, y0, x0 + 55, y0 + 55, (px, py) => {
    const dx = px - cx, dy = py - cy, u = dx * ca + dy * sa, v = -dx * sa + dy * ca;
    const au = Math.abs(u);
    // the rolled ends: short cylinders a little taller than the sheet, lit on top
    if (au >= W - 3 && au <= W + 1 && Math.abs(v) <= H + 2) {
      const s = (v + H + 2) / (2 * H + 4);
      if (Math.abs(v) > H + 1 && (au < W - 2 || au > W)) return 0; // rounded caps
      return s < 0.2 ? R[3] : s < 0.55 ? R[2] : s < 0.85 ? R[1] : R[0];
    }
    if (au > W - 3 || Math.abs(v) > H) return 0;
    const shadeV = (v + H) / (2 * H);
    let c = shadeV < 0.2 ? P[5] : shadeV < 0.75 ? P[4] : P[3];
    // the ring rune in the middle: a circle, a dot and four ticks, glowing in time with the pulse
    const d = Math.hypot(u, v * 1.1);
    const tick = (Math.abs(u) < 0.6 && Math.abs(v) > 4.6 && Math.abs(v) < 6.6) || (Math.abs(v) < 0.6 && Math.abs(u) > 4.6 && Math.abs(u) < 6.6);
    if ((d > 3.1 && d < 4.3) || d < 1.2 || tick) c = pulse > 0.6 ? rune[2] : pulse > 0.25 ? rune[1] : rune[0];
    // the glint: a slanted band of light running across the paper
    const g = Math.abs(u - v * 0.6 - gu);
    if (g < 0.7) return WHITE;
    if (g < 1.8) c = P[5];
    return c;
  });
  L.outline(outline).draw(p);
}

export function drawBack(p, t, o) {
  const { y } = pose(t / meta.duration);
  blobShadow(p, 0, 11, 0.7 - (-y - HOVER + 2) * 0.05);
  const C = fit(o.palette, 8);
  p.disc(0, y, 16, C[2], 0.2);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), P = fit(o.paper, 6), R = fit(o.roll, 4);
  const T = meta.duration, ph = t / T, { y, a } = pose(ph);
  const pulse = 0.5 + 0.5 * Math.sin(ph * TAU * 2);
  const rune = [C[3], C[4], C[6]];
  const q = (ph - G0) / (G1 - G0), gu = q > 0 && q < 1 ? -18 + 36 * ease.inOutSine(q) : -100;
  p.glow(0, y, 26, C[3], 0.3);
  p.glow(0, y, 12, C[5], 0.16 + 0.06 * pulse);
  // motes drifting up off the scroll
  for (let i = 0; i < 7; i++) {
    const life = 1.2 + rand(i, o.seed, 3) * 0.6, age = (((t - rand(i, o.seed, 4) * T) % T) + T) % T;
    if (age > life) continue;
    const k = Math.sin((age / life) * Math.PI), sx = (rand(i, o.seed, 5) - 0.5) * 18;
    const wx = sx + Math.sin(age * 3 + i) * 3, wy = y - 8 - age * 16;
    p.disc(wx, wy, 1.4 + age * 1.2, C[i % 2 ? 2 : 3], 0.3 * k);
    if (k > 0.5) p.dot(wx, wy, C[5], 0.6 * k);
  }
  scroll(p, P, R, rune, pulse, C[0], 0, y, a, gu);
  p.glow(0, y, 5, C[5], 0.12 * pulse);
  if (q > 0 && q < 1) p.glow(gu * Math.cos(a), y, 10, C[6], 0.35 * Math.sin(q * Math.PI));
  for (let i = 0; i < 4; i++) {
    const life = 0.45, age = (((t - ((i + 0.3) / 4) * T) % T) + T) % T;
    if (age > life) continue;
    const an = rand(i, o.seed, 8) * TAU, d = 14 + rand(i, o.seed, 9) * 5, k = Math.sin((age / life) * Math.PI);
    glint(p, Math.cos(an) * d, clamp(y + Math.sin(an) * d * 0.9 - age * 5, -70, -4), Math.round(1.8 * k), i % 2 ? C[6] : WHITE, 0.35 * k);
  }
}
