// The hover, floor shadow and twinkles follow Sprite Fusion's open-source pickup and sparkle
// (https://www.spritefusion.com/pixel-art-vfx/pickup), MIT License, Copyright (c) 2026 Hugo Duprez.
import { fit, clamp, ease, rand, hex, TAU, WHITE } from "../../core/index.js";
import { Layer, glint, blobShadow } from "./_lib.js";

export const meta = {
  name: "Diary page",
  desc: "A torn diary page floats and rocks in a cold violet haze, its corner lifting like a breath; inked lines and a red wax seal, a glint sweeps across, and shadow wisps curl up off it.",
  tags: ["pickup", "page", "diary", "lore", "note", "book", "loop"],
  size: [72, 76],
  origin: [36, 70],
  duration: 2.4,
  loop: true,
  fps: 30,
  bg: "ground",
  options: {
    palette: ["#140c1c", "#2a1a34", "#4a3156", "#6e4f7c", "#9f86a8", "#cbb9c6", "#ece0d2", "#fff8ec"],
    paper: ["#3a2a1c", "#6b5236", "#a4865c", "#cfb58a", "#eadbb6", "#fbf2da"],
    ink: "#2a1d22",
    seal: ["#3a0c12", "#7c1a22", "#b8303a", "#ee6a62"],
    seed: 11,
  },
};

const L = new Layer(56, 56), HOVER = 25, W = 10, H = 13; // half width, half height of the page
const G0 = 0.12, G1 = 0.42; // the glint's run, as loop phase

const pose = (ph) => ({
  y: -HOVER - 2 * Math.sin(ph * TAU),
  a: 0.16 * Math.sin(ph * TAU + 0.6), // rocks like a leaf
  curl: 0.5 + 0.5 * Math.sin(ph * TAU * 2 + 1.3), // the lower right corner lifts and falls
});

function page(p, P, ink, S, outline, cx, cy, a, curl, gu) {
  const ca = Math.cos(a), sa = Math.sin(a);
  const x0 = Math.floor(cx) - 26, y0 = Math.floor(cy) - 26;
  L.begin(x0, y0);
  L.fill(x0, y0, x0 + 55, y0 + 55, (px, py) => {
    const dx = px - cx, dy = py - cy, u = dx * ca + dy * sa, v = -dx * sa + dy * ca;
    // torn left edge: a ragged line
    const tear = -W + 1.2 * Math.abs(Math.sin(v * 1.9 + 0.7)) + 0.6 * Math.abs(Math.sin(v * 4.3));
    if (u < tear || u > W || v < -H || v > H) return 0;
    // folded corner, lower right: cut off a triangle that breathes with the curl
    const fold = 4 + 3 * curl;
    const cu = W - u, cv = H - v;
    if (cu + cv < fold) return 0;
    // the curled back of the corner, drawn as a darker flap just inside the cut
    let c;
    if (cu + cv < fold + 2.2 && cu < fold + 1 && cv < fold + 1) c = P[2];
    else {
      // light from top left: a gentle bend in the paper, brighter at the top
      const shadeV = (v + H) / (2 * H);
      c = shadeV < 0.25 ? P[5] : shadeV < 0.7 ? P[4] : P[3];
      if (u < tear + 1.3) c = P[3]; // the torn edge is rougher, darker
      // inked lines (handwriting): short dashes on rows
      const row = Math.round(v + H);
      if (row >= 4 && row <= 20 && row % 3 === 1 && u > -W + 3 && u < W - 2) {
        const word = Math.sin(u * 1.7 + row * 2.1) + 0.35 * Math.sin(u * 4.1 + row);
        const end = row === 19 ? W - 8 : W - 2; // the last line is short
        if (word > -0.55 && u < end) c = ink;
      }
      // a red wax seal near the bottom left
      const sd = Math.hypot(u + 3.5, v - 7.5);
      if (sd < 2.8) c = sd < 1.2 ? S[3] : (u + 3.5) + (v - 7.5) < -0.5 ? S[2] : S[1];
      else if (sd < 3.3) c = S[0];
    }
    // the glint: a slanted band of light running across
    const g = Math.abs(u - v * 0.6 - gu);
    if (g < 0.7 && c !== ink) return WHITE;
    if (g < 1.8 && c !== ink) c = P[5];
    return c;
  });
  L.outline(outline).draw(p);
}

export function drawBack(p, t, o) {
  const { y } = pose(t / meta.duration);
  blobShadow(p, 0, 10, 0.7 - (-y - HOVER + 2) * 0.05);
  const C = fit(o.palette, 8);
  // a soft violet haze behind the page
  p.disc(0, y, 15, C[2], 0.18);
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8), P = fit(o.paper, 6), S = fit(o.seal, 4), ink = hex(o.ink);
  const T = meta.duration, ph = t / T, { y, a, curl } = pose(ph);
  const q = (ph - G0) / (G1 - G0), gu = q > 0 && q < 1 ? -18 + 36 * ease.inOutSine(q) : -100;
  p.glow(0, y, 26, C[3], 0.3);
  p.glow(0, y, 12, C[5], 0.22);
  // shadow wisps curling up off the page: loop particles
  for (let i = 0; i < 7; i++) {
    const life = 1.2 + rand(i, o.seed, 3) * 0.6, age = (((t - rand(i, o.seed, 4) * T) % T) + T) % T;
    if (age > life) continue;
    const k = Math.sin((age / life) * Math.PI), sx = (rand(i, o.seed, 5) - 0.5) * 16;
    const wx = sx + Math.sin(age * 3 + i) * 3, wy = y - 8 - age * 16;
    p.disc(wx, wy, 1.6 + age * 1.4, C[i % 2 ? 2 : 3], 0.35 * k);
    if (k > 0.5) p.dot(wx, wy, C[4], 0.6 * k);
  }
  page(p, P, ink, S, C[0], 0, y, a, curl, gu);
  // light rides with the glint
  if (q > 0 && q < 1) p.glow(gu * Math.cos(a), y, 10, C[6], 0.35 * Math.sin(q * Math.PI));
  // idle twinkles round it, one after another
  for (let i = 0; i < 4; i++) {
    const life = 0.45, age = (((t - ((i + 0.3) / 4) * T) % T) + T) % T;
    if (age > life) continue;
    const an = rand(i, o.seed, 8) * TAU, d = 13 + rand(i, o.seed, 9) * 5, k = Math.sin((age / life) * Math.PI);
    glint(p, Math.cos(an) * d, clamp(y + Math.sin(an) * d * 0.9 - age * 5, -70, -4), Math.round(1.8 * k), i % 2 ? C[6] : WHITE, 0.35 * k);
  }
}
