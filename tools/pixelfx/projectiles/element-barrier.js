// Shadow Castle: a standing barrier of an element, left behind on the floor where a wall has passed. One segment
// stands on the origin; segments are set side by side. Tongue layers follow projectiles/element-wall.
import { cycle, fit, noise2, bolt, crystal, rng, sparkle, TAU, WHITE, PAL } from "../../core/index.js";

export const meta = {
  name: "Element barrier",
  desc: "A standing barrier of fire, ice spikes, a lightning fence or arcane light holds its ground on the floor: segments set side by side make a wall.",
  tags: ["fire", "ice", "lightning", "arcane", "barrier", "wall", "ground", "loop", "magic"],
  size: [84, 104],
  origin: [42, 94],
  duration: 0.8,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { kind: "fire", palette: PAL.fire, seed: 5 }, // kind: fire | ice | volt | arcane
};

const D = 0.8, W = 80, H = 88, X0 = 40;
const ln = (t, v, s, sp = 2) => noise2(Math.cos((TAU * t) / D) * sp + v, Math.sin((TAU * t) / D) * sp, s);

export function drawBack(p, t, o) {
  const C = fit(o.palette, 8);
  p.shade(-36, -1, 36, 5, (x, y, q) => {
    const a = (1 - Math.abs(x) / 38) * (1 - Math.abs(y - 1) / 4);
    if (a > 0.12) { q.c = a > 0.55 ? C[4] : C[2]; q.a = Math.min(1, a * 1.4); }
  });
  p.glow(0, -26, 42, C[4], 0.3);
}

function flames(p, t, o, C) {
  const heat = new Float32Array(W * H);
  // seven tongues rooted in the floor, tall ones between short ones, each licking up at its own beat
  for (let k = 0; k < 7; k++) {
    const r = rng(o.seed, k), x0 = -27 + k * 9 + r.range(-2, 2), top = (k % 2 ? 40 : 60) + r.range(-5, 8) + ln(t, k * 3, 5) * 13, w = r.range(7, 9.5);
    for (let j = 0; j <= top; j++) {
      const u = j / top, half = w * Math.pow(1 - u, 0.75) * Math.min(1, (j + 4) / 6) + ln(t, j * 0.2 - k, k + 20) * 2;
      const cx = x0 + ln(t, j * 0.08 + k * 3, k + 40) * 9 * u;
      for (let x = Math.round(cx - half); x <= Math.round(cx + half); x++) {
        const i = x + X0, y = H - 1 - j;
        if (i < 0 || i >= W || y < 0) continue;
        const v = (1 - Math.abs(x - cx) / (half + 0.6)) * (1.12 - u * 0.85) + 0.12;
        if (v > heat[y * W + i]) heat[y * W + i] = v;
      }
    }
  }
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const h = heat[j * W + i];
    if (h > 0) p.px(i - X0 + 0.5, j - H + 1.5, h > 0.98 ? WHITE : h > 0.84 ? C[7] : h > 0.68 ? C[6] : h > 0.5 ? C[5] : h > 0.33 ? C[4] : h > 0.2 ? C[3] : C[2]);
  }
  cycle(t, D, 16, o.seed + 1, (r) => r.range(0.35, 0.7), (age, L, r) => {
    const u = age / L, x = r.range(-28, 28) + Math.sin(u * 5 + r.range(0, 6)) * 4, y = -r.range(26, 52) - u * 26;
    p.circle(x, y, r.range(0.6, 1.8) * (1 - u) + 0.4, u < 0.45 ? C[6] : C[4]);
    p.glow(x, y, 4, C[5], 0.3 * (1 - u));
  });
}

function ice(p, t, o, C) {
  const S = [[-25, 34, 15, -9], [22, 40, 16, 9], [-12, 58, 20, -5], [11, 66, 22, 4], [-29, 20, 12, -11], [29, 22, 12, 11], [0, 44, 20, 0], [-18, 24, 14, -3], [17, 22, 14, 5]];
  S.forEach(([x, h, w, lean], i) => crystal(p, x, i > 5 ? 2 : 1, h, w, lean, C, { glint: (t / D + i * 0.37) % 1 }));
  cycle(t, D, 10, o.seed, (r) => r.range(0.5, 0.79), (age, L, r) => {
    const u = age / L;
    p.disc(r.range(-30, 30) + u * r.range(-6, 6), -3 - u * 8, 4 + u * 4, C[6], 0.3 * Math.sin(u * Math.PI));
  });
  cycle(t, D, 9, o.seed + 1, (r) => r.range(0.4, 0.7), (age, L, r) => {
    const u = age / L, x = r.range(-26, 26), y = -r.range(20, 66) + u * 12;
    if (r.chance(0.35)) sparkle(p, x, y, 4 * Math.sin(u * Math.PI), WHITE, C[6], 0.6); else p.px(x, y, C[7]);
  });
}

function volt(p, t, o, C) {
  const step = Math.floor((t / D) * 12 + 1e-6) % 12;
  const rnd = (n) => rng(o.seed, step, n);
  // three upright bolts, lashed together by arcs that jump every step
  const up = [-26, 0, 26].map((x, i) => {
    const r = rnd(i), pts = bolt(r, x, 0, x + r.range(-5, 5), -(i === 1 ? 74 : 62) - r.range(0, 8), { jag: 0.22, depth: 5 });
    p.polyline(pts.map(([a, b]) => [a + 1, b]), C[5]); p.polyline(pts, WHITE);
    for (let k = 0; k < pts.length; k += 3) p.glow(pts[k][0], pts[k][1], 11, C[4], 0.32);
    p.glow(x, 0, 12, C[5], 0.5);
    return pts;
  });
  for (let k = 0; k < 7; k++) {
    const r = rnd(20 + k), a = up[k % 2], b = up[(k % 2) + 1], u = 3 + k * 4, A = a[Math.min(a.length - 1, u)], B = b[Math.min(b.length - 1, Math.max(0, u + r.int(-3, 3)))];
    p.polyline(bolt(r, A[0], A[1], B[0], B[1], { jag: 0.22, depth: 4 }), k % 3 === 0 ? C[6] : C[5]);
  }
  for (const s of [-1, 1]) { const r = rnd(50 + s), A = up[s < 0 ? 0 : 2][r.int(6, 24)]; p.polyline(bolt(r, A[0], A[1], s * 39, A[1] + r.range(-8, 8), { jag: 0.3, depth: 3 }), C[5]); }
  p.polyline(bolt(rnd(77), -39, -1, 39, -1, { jag: 0.06, depth: 5 }), C[6]);
  cycle(t, D, 14, o.seed + 1, (r) => r.range(0.2, 0.45), (age, L, r) => {
    const u = age / L, x = r.range(-30, 30) + u * r.range(-14, 14), y = -r.range(4, 60) - Math.sin(u * 3) * 8;
    p.px(x, y, u < 0.5 ? WHITE : C[5]); p.glow(x, y, 4, C[5], 0.4 * (1 - u));
  });
}

const RUNES = [["#.#", "###", ".#.", ".#.", "###"], [".#.", "#.#", ".#.", "#.#", ".#."], ["##.", "#.#", "##.", "#..", "#.#"], ["#.#", ".#.", "###", ".#.", "#.#"]];
function arcane(p, t, o, C) {
  // a curtain of light, folded like cloth: bright pleats, a wavering hem at the top that dissolves into motes
  for (let x = -40; x <= 40; x++) {
    const fold = Math.sin(x * 0.42 + Math.sin((TAU * t) / D) * 0.7), top = 52 + Math.sin(x * 0.21 + (TAU * t) / D) * 7 + ln(t, x * 0.12, 8, 1.2) * 12, edge = Math.min(1, (42 - Math.abs(x)) / 7);
    for (let y = 0; y < top; y++) {
      const u = y / top, v = (1 - u) * 0.62 + fold * 0.24 + 0.12;
      p.dot(x, -y, v > 0.82 ? C[7] : v > 0.62 ? C[6] : v > 0.42 ? C[5] : v > 0.2 ? C[4] : C[3], Math.min(1, (1.25 - u * 0.95) * edge));
    }
    p.dot(x, 0, WHITE, edge);
  }
  for (const [x, h] of [[-27, 60], [0, 74], [27, 64]]) { // three posts of light hold it up
    for (let y = 0; y < h; y++) { const u = y / h; p.dot(x, -y, u < 0.6 ? WHITE : C[7], 1.3 - u); if (u < 0.45) { p.px(x - 1, -y, C[7]); p.px(x + 1, -y, C[6]); } }
    p.glow(x, -h * 0.5, 20, C[5], 0.3); sparkle(p, x, -h, 4 + Math.sin((TAU * t) / D + x), WHITE, C[6], 0.7);
  }
  cycle(t, D, 6, o.seed, (r) => r.range(0.6, 0.79), (age, L, r, i) => {
    const u = age / L, g = RUNES[(i ?? r.int(0, 3)) % 4], x = Math.round(r.range(-30, 27)), y = Math.round(-12 - u * r.range(30, 52)), c = u < 0.2 || u > 0.75 ? C[5] : WHITE;
    g.forEach((row, j) => [...row].forEach((ch, k) => { if (ch === "#") p.rect(x + k * 2, y + j * 2, 2, 2, c); }));
    p.glow(x + 3, y + 5, 9, C[5], 0.4 * Math.sin(u * Math.PI));
  });
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8);
  ({ ice, volt, arcane }[o.kind] ?? flames)(p, t, o, C);
}
