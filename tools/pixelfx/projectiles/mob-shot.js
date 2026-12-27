import { Rng, hex, clamp, TAU, WHITE } from "../../core/index.js";

// 그림자 성 몬스터가 쏘고 던지는 것: 빙글빙글 도는 뼈, 독 묻은 단검, 하피 깃털, 얼음 검기, 불타는 해골 혼. 오른쪽으로 난다
// 도형을 픽셀마다 안팎으로 따져 찍어서 어느 각도로 돌아도 윤곽선이 또렷하다 (sub-throw 와 같은 방법)
export const meta = {
  name: "Mob Shot",
  desc: "A monster's shot in flight: a whirling bone, a venom-dripping knife, a harpy's feather, an ice crescent or a burning soul skull.",
  tags: ["projectile", "enemy", "bone", "knife", "feather", "ice", "skull", "loop"],
  size: [120, 80],
  origin: [80, 40],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { kind: "bone", seed: 5 },
};

const OUT = hex("#0c0a14");
const RAMP = Object.fromEntries(Object.entries({
  bone: ["#4a4048", "#8c7f78", "#c8bca4", "#ece4cc", "#ffffff"], steel: ["#2b3148", "#5a6684", "#9aa9c4", "#dfe8f6", "#ffffff"],
  venom: ["#0e2a14", "#1f6a28", "#46b43a", "#a2ec5a", "#f0ffc0"], slate: ["#23263a", "#434a68", "#707a9c", "#aab6d4", "#eef4ff"],
  ice: ["#10285c", "#2360b4", "#4cb0ee", "#a8ecff", "#ffffff"], soul: ["#260a44", "#5a1c98", "#9c46e0", "#d696ff", "#fbeaff"],
  dark: ["#0c0a14", "#1c1428", "#2c2038", "#40304e", "#584468"],
}).map(([k, v]) => [k, v.map(hex)]));

// (x, y) → [색 묶음, 밝기 0..4] 또는 null
const SHAPES = {
  bone(x, y) {
    const ax = Math.abs(x);
    for (const s of [-1, 1]) if (Math.hypot(ax - 11, y - s * 3.2) <= 3.6) return ["bone", y - s * 3.2 < -1 ? 4 : y - s * 3.2 < 1.2 ? 3 : 2];
    if (ax <= 10 && Math.abs(y) <= 2.4 + (ax > 7 ? 0.7 : 0)) return ["bone", y < -0.8 ? 4 : y < 0.8 ? 3 : 1];
    return null;
  },
  knife(x, y) { // 날끝 +x, 날에 독이 묻어 있다
    const a = Math.abs(y);
    if (x >= -2 && x <= 16) { const w = x > 8 ? 3.1 * (1 - (x - 8) / 8.6) : 3.1; if (a <= w) return y > 0.4 ? ["venom", x > 8 ? 4 : 3] : ["steel", y < -w + 1.2 ? 4 : 3]; }
    if (x >= -4.5 && x < -2 && a <= 5) return ["steel", y < 0 ? 2 : 1];
    if (x >= -12 && x < -4.5 && a <= 1.8) return ["dark", y < 0 ? 4 : 2];
    return null;
  },
  feather(x, y) { // 깃촉 +x
    if (x > 9 && x <= 17 && Math.abs(y) <= 1) return ["slate", 4];
    if (x < -16 || x > 11) return null;
    const c = Math.sin((x + 16) / 27 * Math.PI), up = 4.6 * Math.pow(c, 0.6), dn = 3.6 * Math.pow(c, 0.7), yy = y + (x + 4) * (x + 4) * 0.008;
    if (Math.abs(yy) < 0.7) return ["slate", 4];
    if (yy < 0 && -yy <= up) return (Math.floor(x + yy + 60) % 7 === 0) ? ["slate", 1] : ["slate", x < -9 ? 1 : 3];
    if (yy > 0 && yy <= dn) return (Math.floor(x - yy + 60) % 7 === 0) ? ["slate", 0] : ["slate", x < -9 ? 0 : 2];
    return null;
  },
  crescent(x, y) { // 앞으로 볼록한 초승달
    const o = Math.hypot(x + 9, y * 0.92), i = Math.hypot(x + 17, y * 0.86);
    if (o > 20 || i < 20.5) return null;
    return ["ice", o > 18 ? 4 : o > 16 ? 3 : o > 13.5 ? 2 : 1];
  },
  skull(x, y) { // 앞(+x)을 보는 해골: 움푹한 눈구멍 속에 혼불
    const e = Math.hypot(x - 4.6, (y + 0.4) * 0.95);
    if (e <= 3.3) return e <= 1.3 ? ["soul", 4] : ["dark", 0];
    if (Math.abs(x - 9) <= 1 && y > 1.6 && y <= 4.4) return ["dark", 0];
    if (Math.hypot(x + 0.5, (y + 2) * 1.05) <= 10 && y <= 4.6) return ["bone", y < -7.5 ? 4 : x > -4 && y < -3 ? 3 : x < -6 ? 1 : 2];
    if (x > -1 && x <= 9.6 && y > 4 && y <= 7) return ["bone", x > 3 ? 3 : 1];
    if (x > 0 && x <= 9 && y > 7 && y <= 8.2) return Math.floor(x + 20) % 2 ? ["bone", 4] : ["dark", 0];
    if (x > -2 && x <= 8 && y > 8.2 && y <= 11.4) return ["bone", y > 10 ? 1 : 2];
    return null;
  },
};
const TRAIL = { bone: "bone", knife: "venom", feather: "slate", crescent: "ice", skull: "soul" };

export function draw(p, t, o) {
  const ph = (t / meta.duration) % 1, k = o.kind, f = SHAPES[k], C = RAMP[TRAIL[k]], rng = new Rng(o.seed);
  const ang = k === "bone" ? ph * TAU : 0, ca = Math.cos(ang), sa = Math.sin(ang), at = (x, y) => f(x * ca + y * sa, -x * sa + y * ca);
  // ---- 뒤에 남는 자취
  if (k === "bone") {
    for (const a0 of [0, Math.PI]) for (let u = 0; u < 1; u += 0.02) { const a = ang + a0 - 0.2 - u * 1.5, w = 4 * (1 - u) + 0.4;
      for (let s = 0; s <= w; s += 0.5) p.dot(Math.cos(a) * (15 - s), Math.sin(a) * (15 - s), C[u < 0.3 ? 3 : u < 0.65 ? 2 : 1], u > 0.6 ? 0.55 : 0.9); }
  } else if (k === "skull") {
    // 혼불: 뒤로 휘날리는 세 가닥
    for (const [oy, len, w, q0] of [[-5, 40, 5, 0], [2, 52, 6.5, 0.37], [7, 34, 3.6, 0.7]]) for (let x = 0; x < len; x += 0.5) { const q = x / len, wob = Math.sin((q * 1.6 - ph + q0) * TAU) * 4.4 * q, h = w * Math.pow(1 - q, 0.8) * (0.8 + 0.2 * Math.sin((q * 3 - ph * 2 + q0) * TAU));
      for (let s = -h; s <= h; s += 0.5) p.dot(-2 - x, oy * (1 - q * 0.5) + wob + s, C[clamp(Math.floor(4.3 - q * 3.4 - Math.abs(s) / (h + 0.1) * 1.4), 0, 4)], q > 0.75 ? 0.6 : 1); }
    p.glow(-14, 0, 18, C[2], 0.4);
  } else if (k === "crescent") {
    for (const [oy, len] of [[-15, 22], [-9, 34], [-3, 26], [4, 38], [10, 30], [15, 20]]) for (let x = 0; x < len; x += 0.5) { const q = x / len; if ((x + ph * 24 + oy * 5 + 400) % 12 > 8) continue; const h = 1.3 * (1 - q);
      for (let s = -h; s <= h; s += 0.5) p.dot(2 - Math.abs(oy) * 0.5 - x, oy * (1 - q * 0.2) + s, C[q < 0.3 ? 3 : q < 0.65 ? 2 : 1], q > 0.6 ? 0.6 : 1); }
    p.glow(2, 0, 28, C[2], 0.45);
  } else for (const [oy, len, w] of k === "knife" ? [[0, 40, 1.9], [-4, 24, 0.7], [3, 28, 0.9]] : [[-3, 26, 0.8], [0, 36, 1.2], [4, 22, 0.7]]) for (let x = 0; x < len; x += 0.5) { const q = x / len;
      if (oy && (x + ph * 24 + 400) % 12 > 8) continue; const h = w * (1 - q) + 0.2;
      for (let s = -h; s <= h; s += 0.5) p.dot((k === "knife" ? -12 : -14) - x, oy * (1 - q * 0.4) + s, C[q < 0.25 ? 4 : q < 0.5 ? 3 : 2], q > 0.6 ? 0.55 : 0.9); }
  // 흩날리는 조각 (고리처럼 되풀이)
  for (let i = 0; i < { bone: 5, knife: 8, feather: 4, crescent: 12, skull: 9 }[k]; i++) { const off = rng.range(0, 1), y0 = rng.range(-12, 12), len = rng.range(22, 48), u = (ph + off) % 1;
    const x = -6 - u * len, y = y0 * (0.7 + 0.5 * u) + (k === "knife" ? 16 * u * u : k === "skull" ? -9 * u : 0), c = u < 0.25 ? WHITE : C[u < 0.55 ? 3 : u < 0.8 ? 2 : 1];
    p.px(x, y, c); if (u < 0.6) p.px(x + 1, y, c); if (u < 0.4) { p.px(x, y + 1, c); p.px(x + 1, y + 1, C[2]); } }
  // ---- 몸: 윤곽선 먼저, 그 위에 명암
  for (let y = -24; y <= 24; y++) for (let x = -24; x <= 24; x++) { const X = x + 0.5, Y = y + 0.5, h = at(X, Y);
    if (h) p.px(x, y, RAMP[h[0]][clamp(h[1], 0, 4)]);
    else if (k !== "crescent" && (at(X + 1, Y) || at(X - 1, Y) || at(X, Y + 1) || at(X, Y - 1))) p.px(x, y, OUT); }
}
