import { Rng, hex, clamp, TAU, WHITE } from "../../core/index.js";

// 그림자 성 보스 기술에 쓰는 물건들 (sub-throw.js 와 같은 방식: 도형을 픽셀마다 안팎으로 따져 윤곽선과 명암을 찍는다)
// 날아가는 것은 오른쪽으로 난다. 떨어지는 것(sword cage coffin)은 아래가 +y, 기준점은 그림 한가운데
export const meta = {
  name: "Boss Throw",
  desc: "Things bosses throw or drop: bones, grimoires, pages, a spiked iron ball, shadow swords, clock bombs, gears, a scythe, feathers, a falling star, soul skulls, cages, coffins, a bell, a pendulum and a clock hand.",
  tags: ["projectile", "boss", "bone", "book", "scythe", "cage", "coffin", "gear", "loop"],
  size: [240, 240],
  origin: [120, 120],
  duration: 0.8,
  loop: true,
  fps: 15,
  bg: "dark",
  options: { kind: "bone", seed: 4 },
};

const OUT = hex("#0c0a14");
const S = {
  steel: ["#1c2134", "#3f4a68", "#7482a6", "#b6c3dc", "#f2f7ff"], iron: ["#15151c", "#2c2d38", "#4b4d5c", "#767a8a", "#b9bfcb"],
  gold: ["#4a2808", "#94581a", "#d8982c", "#ffd66e", "#fffbe0"], bone: ["#4a3f3a", "#83735f", "#b9a888", "#e2d6b6", "#fffbea"],
  wood: ["#1c0f10", "#3a2018", "#5c3624", "#855238", "#b27a52"], red: ["#2c0812", "#5e1222", "#962430", "#d04440", "#ff9a78"],
  violet: ["#1c0c34", "#3e1c6c", "#7038b0", "#ab72ec", "#ecd4ff"], page: ["#6a5a48", "#a8967a", "#d8c8a4", "#f2e8cc", "#fffdf0"],
  soul: ["#0c2a30", "#166058", "#2ba88c", "#7cecc0", "#eafff4"], sky: ["#1a2c50", "#36598e", "#6b9cd0", "#b4dcf8", "#ffffff"],
  venom: ["#08140f", "#1c4a2c", "#3f8f4c", "#8fd46a", "#eaffb4"],
};
const C = Object.fromEntries(Object.entries(S).map(([k, v]) => [k, v.map(hex)]));
const lit = (v, hi, mid, lo) => (v < hi ? 4 : v < mid ? 3 : v < lo ? 2 : 1);
const { abs, hypot, sin, cos, max, min, floor, PI } = Math;

// (x, y, 위상 0..1) → [색 묶음, 밝기 0..4] 또는 null
const SHAPES = {
  bone(x, y) {
    const a = abs(x), k = min(hypot(a - 17, y - 4.6), hypot(a - 17, y + 4.6));
    if (k <= 5.4) return ["bone", lit(y + (a - 17) * 0.4, -5, 1, 6)];
    if (a < 16 && abs(y) <= 3.4 - 0.8 * cos(x / 16 * PI / 2)) return ["bone", y < -1 ? 4 : y < 1 ? 3 : 1];
    return null;
  },
  book(x, y, ph) { // 펼쳐서 날갯짓하는 마도서
    const f = sin(ph * TAU * 2), ax = abs(x), lift = -ax * (0.25 + 0.55 * f) - 3 * sin(ax / 24 * PI), yy = y - lift;
    if (ax > 25) return null;
    if (yy >= -9 && yy < 3 && ax < 23) { if (ax < 1.2) return ["page", 0]; const ln = floor(yy + 9) % 3 === 1 && ax > 4 && ax < 19 && floor(ax) % 7 !== 0; return ln ? ["violet", 2] : ["page", ax < 4 ? 2 : yy < -6 ? 4 : 3]; }
    if (yy >= 3 && yy < 5 && ax < 23) return ["page", 1];
    if (yy >= -10 && yy < 8 && (yy >= 5 || ax >= 23)) return (ax > 20 && yy > 4) ? ["gold", 3] : ["violet", yy < 6 ? 2 : 1];
    return null;
  },
  page(x, y, ph) { // 팔랑이는 낱장
    const w = 5 + 9 * abs(cos(ph * TAU)), b = 3 * sin(x / 9 + ph * TAU), yy = y - b;
    if (abs(x) > w || abs(yy) > 11) return null;
    if (abs(x) > w - 3 && yy < -8) return ["page", 1];
    return floor(yy + 11) % 4 === 2 && abs(x) < w - 2.5 ? ["violet", 2] : ["page", cos(ph * TAU) > 0 ? (yy < -4 ? 4 : 3) : 2];
  },
  ironball(x, y) {
    const r = hypot(x, y), a = Math.atan2(y, x), s = abs(((a / TAU * 8 + 8.5) % 1) - 0.5) * TAU / 8 * r;
    if (r <= 15) { if (hypot(x + 5, y + 5) < 3) return ["iron", 4]; return ["iron", lit(x + y, -11, 0, 12)]; }
    if (r <= 24 && s <= (24 - r) * 0.42) return ["steel", x + y < -4 ? 3 : 2];
    return null;
  },
  sword(x, y) { // 그림자 검: 날끝이 아래
    const a = abs(x);
    if (y > -22 && y <= 40) { const w = y > 28 ? 5 * (1 - (y - 28) / 12.5) : 5; if (a <= w) return ["violet", a < 0.8 ? 1 : x < 0 ? (a > w - 1.5 ? 4 : 3) : a > w - 1.5 ? 3 : 2]; }
    if (y > -27 && y <= -22 && a <= 14 - abs(y + 24.5)) return ["gold", x < -4 ? 4 : x < 4 ? 3 : 1];
    if (y > -39 && y <= -27 && a <= 2.4) return ["red", floor(y + 60) % 3 === 0 ? 1 : 3];
    if (hypot(x, y + 41) <= 3.8) return ["gold", x < 0 ? 4 : 2];
    return null;
  },
  bomb(x, y, ph) { // 시한폭탄: 태엽 시계
    const r = hypot(x, y);
    if (r <= 17) { if (r > 13.6) return ["gold", lit(x + y, -13, 2, 14)]; const a = ph * TAU, u = x * sin(a) - y * cos(a), v = abs(x * cos(a) + y * sin(a));
      if (u > -2 && u < 11 && v < 1.1) return ["red", 3]; if (abs(x) < 1.1 && y > -7 && y < 2) return ["iron", 1]; if (r > 10 && (abs(x) < 1 || abs(y) < 1)) return ["iron", 0]; return ["page", x + y < 0 ? 4 : 3]; }
    if (hypot(abs(x) - 11, y + 17) <= 6.2 && y < -11) return ["gold", x < 0 ? 4 : 2];
    if (abs(x) < 2 && y < -16 && y > -25) return ["iron", 3];
    if (abs(abs(x) - 11 - (y - 15) * 0.4) < 2 && y > 13 && y < 21) return ["gold", 1];
    return null;
  },
  gear(x, y) {
    const r = hypot(x, y), a = Math.atan2(y, x), t = ((a / TAU * 10 + 20) % 1), R = t > 0.22 && t < 0.78 ? 27 : 21;
    if (r > R || r < 5) return null;
    if (r > 19) return ["gold", lit(x + y, -18, 6, 24)];
    if (r > 14) return ["gold", r > 17.5 ? 1 : lit(x + y, -12, 4, 14)];
    if (r < 9.5) return ["gold", r < 6.4 ? 1 : lit(x + y, -6, 2, 8)];
    const sp = abs(((a / TAU * 4 + 8.5) % 1) - 0.5) * TAU / 4 * r; return sp < 2.6 ? ["gold", sp < 1 ? 3 : 2] : null;
  },
  scythe(x, y) {
    const u = y; // 자루는 세로
    const d1 = hypot(x + 2, y + 6), d2 = hypot(x + 6, y - 6);
    if (x > -2 && d1 <= 32 && d2 >= 31 && y < 6) return ["steel", d1 > 29.5 ? 4 : d1 > 27 ? 3 : 2];
    if (abs(x + 1 + 2 * sin(u / 18)) <= 2 && u > -36 && u < 40) return ["wood", x < -1.5 ? 4 : floor(u + 50) % 9 < 2 ? 1 : 2];
    if (hypot(x + 1, y + 33) < 5.4) return ["soul", x < -1 ? 4 : 2];
    return null;
  },
  feather(x, y) { // 깃촉이 왼쪽, 끝이 오른쪽
    const b = y - 2.5 * sin(x / 14), w = x > 14 ? 6 * (1 - (x - 14) / 9) : x > -12 ? 6 * min(1, (x + 14) / 9) : 0;
    if (abs(b) < 0.9 && x > -23 && x < 19) return ["sky", 4];
    if (x > -13 && x < 23 && abs(b) <= w && !((floor(x + 40) + floor(abs(b))) % 8 === 0 && abs(b) > 2.5)) return ["sky", b < 0 ? (b < -w + 1.6 ? 3 : 2) : b > w - 1.6 ? 2 : 1];
    return null;
  },
  skull(x, y, ph) { // 떠도는 원혼 해골
    const j = 1.5 + 1.5 * sin(ph * TAU * 2);
    if (hypot(x + 4, y - 1) < 3.2 || hypot(x - 6, y - 1) < 3.4) return ["soul", hypot(x + 4, y - 1) < 1.4 || hypot(x - 6, y - 1) < 1.5 ? 4 : 0];
    if (abs(x - 1) < 1.6 && y > 4 && y < 7) return ["soul", 0];
    if (hypot(x * 0.95, y + 2) <= 13) return ["bone", lit(-x * 0.4 + y, -8, 0, 7)];
    if (abs(x) < 8 && y > 6 && y < 13) return floor(x + 20) % 4 === 0 ? ["bone", 0] : ["bone", 3];
    if (abs(x) < 7 && y >= 13 + j && y < 17 + j) return ["bone", 2];
    return null;
  },
  cage(x, y) { // 감옥 우리
    const a = abs(x), top = -46, bot = 46;
    if (y < top && hypot(x, y + 53) <= 7 && hypot(x, y + 53) > 3.6) return ["iron", 3];
    if (y >= top - 2 && y < -34) { const w = 34 * ((y + 50) / 16) + 2; return a <= min(w, 34) ? ["iron", y < -44 ? 4 : a > w - 3 ? 3 : (floor(a) % 9 < 2 ? 1 : 2)] : null; }
    if ((y >= -34 && y < -29) || (y > 38 && y < bot) || (y > 2 && y < 6)) return a <= 35 ? ["iron", floor(a + 4) % 12 < 2 ? 4 : (y + 100) % 1 < 0.5 && y < -32 ? 3 : 2] : null;
    if (y >= -29 && y <= 38 && a <= 34 && abs(((x + 34) % 11.3) - 1.6) <= 1.7) return ["iron", (x + 34) % 11.3 < 1.2 ? 4 : 2];
    if (y >= bot && y < bot + 8 && a <= 34) { const q = (x + 34) % 11.3; return abs(q - 1.6) < (bot + 8 - y) * 0.35 ? ["steel", 3] : null; }
    return null;
  },
  gate(x, y) { // 떨어지는 쇠창살 문
    const a = abs(x);
    if (y < -40 || y > 44 || a > 30) return null;
    if (y > 36) { const q = (x + 30) % 12; return abs(q - 6) < (44 - y) * 0.4 ? ["steel", q < 6 ? 4 : 2] : null; }
    const bar = abs(((x + 30) % 12) - 6) <= 2, row = [-38, -14, 10, 32].some((r) => abs(y - r) <= 2.4);
    if (bar && row) return ["gold", (x + 30) % 12 < 6 ? 4 : 2];
    if (row) return ["iron", (y + 40) % 24 < 2.5 ? 4 : 2];
    return bar ? ["iron", (x + 30) % 12 < 5 ? 4 : (x + 30) % 12 < 7 ? 3 : 1] : null;
  },
  coffin(x, y) {
    const w = y < -22 ? 13 + (y + 46) * 0.42 : 23 - (y + 22) * 0.16, a = abs(x);
    if (y < -46 || y > 46 || a > w) return null;
    if (a > w - 3 || y < -43 || y > 43) return ["wood", x < 0 || y < -43 ? 4 : 2];
    if ((abs(x) < 2.6 && y > -30 && y < 18) || (abs(y + 14) < 2.6 && a < 10)) return ["gold", x + y < -14 ? 4 : 2];
    return ["wood", floor(x + 40) % 7 === 0 ? 0 : x < 0 ? 2 : 1];
  },
  bell(x, y) {
    const a = abs(x), w = y < -10 ? 9 + (y + 24) * 0.55 : 16.5 + pow2(y + 10) * 0.011;
    if (hypot(x, y - 27) <= 5) return ["iron", 3];
    if (hypot(x, y + 29) <= 6 && hypot(x, y + 29) > 2.8) return ["gold", 3];
    if (y < -24 || y > 24 || a > w) return null;
    if (y > 18) return ["gold", x < -8 ? 4 : x < 8 ? 3 : 1];
    if (abs(y - 6) < 1.4 || abs(y + 12) < 1) return ["gold", 1];
    return ["gold", x < -w * 0.45 ? (x < -w * 0.7 ? 3 : 4) : x < w * 0.25 ? 3 : x < w * 0.7 ? 2 : 1];
  },
  pendulum(x, y) { // 추: 아래가 도끼날처럼 휜 시계추
    const a = abs(x), r = hypot(x, y - 2);
    if (r < 9) return ["red", hypot(x + 2.5, y - 0.5) < 3 ? 4 : 2];
    if (r < 13) return ["gold", x + y < -3 ? 4 : 2];
    if (hypot(x, y + 16) <= 46 && y > 2 && a <= 40 && y > 8 + pow2(a) * 0.004) { const e = 46 - hypot(x, y + 16); return ["steel", e < 3 ? 4 : e < 7 ? 3 : e < 12 ? 2 : 1]; }
    if (a < 3.4 && y < -8 && y > -52) return ["gold", x < 0 ? 4 : 2];
    if (a < 16 && r < 22 && y > -2) return ["gold", x < 0 ? 3 : 1];
    return null;
  },
  clockhand(x, y) { // 시곗바늘: 회전축이 왼쪽 끝(-88), 끝이 오른쪽
    const u = x + 88, a = abs(y);
    if (u < -8 || u > 192) return null;
    if (hypot(u, y) <= 9) return hypot(u, y) < 4 ? ["red", 3] : ["gold", u + y < 0 ? 4 : 2];
    if (hypot(u - 120, y) <= 13 && hypot(u - 120, y) > 7.5) return ["gold", y < 0 ? 4 : 2];
    if (u > 132) return a <= (192 - u) * 0.14 + 0.6 ? ["gold", y < 0 ? 4 : 2] : null;
    if (u > 8 && a <= 3 && hypot(u - 120, y) > 7.5) return ["gold", y < -1 ? 4 : y < 1 ? 3 : 1];
    return null;
  },
  // --- 2027-01-03 보스 새 기술 ---
  key(x, y) { // 문지기의 큰 열쇠: 이가 아래
    const r = hypot(x, y + 28);
    if (r <= 15 && r > 8) return ["gold", lit(x + y + 28, -11, 2, 13)];
    if (r <= 8 && r > 6.4) return ["gold", 1];
    if (abs(y + 11) <= 3 && abs(x) <= 7) return ["gold", x < -2 ? 4 : 2];
    if (abs(x) <= 3.2 && y > -13 && y < 42) return ["gold", x < -1.2 ? 4 : x < 1.4 ? 3 : 1];
    if (x > 2 && x < 17 && y > 18 && y < 40 && !(y > 26 && y < 31) && !(x > 11 && y > 34)) return ["gold", y < 20 || (y > 31 && y < 33) ? 4 : x > 14 ? 1 : 2];
    return null;
  },
  tomb(x, y) { // 묘비: 바닥이 +40
    const a = abs(x), w = y < -18 ? Math.sqrt(max(0, 22 * 22 - pow2(y + 18))) : 22;
    if (y > 34 && y <= 40 && a <= 27) return ["iron", y < 36 ? 4 : 2];
    if (y < -40 || y > 34 || a > w) return null;
    if ((a < 2.4 && y > -28 && y < 2) || (a < 9 && abs(y + 18) < 2.4)) return ["soul", x + y < -16 ? 4 : 3];
    if (abs(y - 12) < 1 && a < 13 || abs(y - 19) < 1 && a < 10) return ["iron", 0];
    if (abs(x - 9 - 3 * sin(y / 4)) < 0.9 && y > 4 && y < 34) return ["iron", 0];
    if (a > w - 3) return ["iron", x < 0 ? 4 : 1];
    return ["iron", (floor(x * 0.37 + 50) * 7 + floor(y * 0.3 + 50) * 13) % 11 === 0 ? 2 : 3];
  },
  bigskull(x, y) { // 굴러오는 거대한 해골: 넓은 머리통과 좁은 턱
    const a = abs(x), dome = hypot(x / 28, (y + 7) / 22) <= 1, cheek = y > 2 && y <= 13 && a <= 22 - (y - 2) * 0.55, jaw = y > 13 && y <= 27 && a <= 15.5 - max(0, y - 23);
    if (!dome && !cheek && !jaw) return null;
    if (hypot((a - 11.5) / 8, (y + 1) / 6.8) < 1) return hypot(a - 11, y + 1) < 2.8 ? ["soul", 4] : hypot(a - 11, y + 1) < 4.2 ? ["soul", 2] : ["bone", 0];
    if (y > 5 && y < 12 && a < (y - 4) * 0.55) return ["bone", 0];
    if (y > 14.5 && y < 25) return abs(y - 19.5) < 1 || floor(x + 42) % 6 < 1 ? ["bone", 0] : ["bone", y < 19 ? 4 : 3];
    if (y < -8 && abs(x - 7 - 4 * sin(y / 3.4)) < 1) return ["bone", 0];
    if (hypot(x + 16, y + 16) < 3) return ["bone", 1];
    return ["bone", lit(x * 0.55 + y, -23, -3, 10)];
  },
  trap(x, y) { // 벌어진 족쇄 덫: 바닥이 +8
    const a = abs(x);
    if (y > 4 && y <= 8 && a <= 27) return ["iron", y < 5.5 ? 4 : 1];
    const e = hypot(x / 25, (y - 6) / 18);
    if (y < 5 && e <= 1 && e > 0.78) return ["iron", x < 0 ? 4 : 2];
    if (y < 5 && e <= 0.78 && e > 0.78 - 0.26 * max(0, 1 - abs(((Math.atan2(y - 6, x) / PI * 9 + 18) % 1) - 0.5) * 2.6)) return ["steel", 4];
    if (hypot(x, y - 3) < 4.5) return ["red", x + y < 2 ? 4 : 2];
    return null;
  },
  cannonball(x, y) {
    const r = hypot(x, y);
    if (r > 13) return null;
    if (hypot(x + 5, y + 5) < 2.6) return ["steel", 4];
    return ["iron", lit(x + y, -9, 0, 10)];
  },
  jaw(x, y) { // 세워진 거대한 마도서의 한쪽 표지: 오른쪽이 안쪽(책장), 바닥이 +66
    if (abs(y) > 66 || x < -15 || x > 15) return null;
    if (x > 2) return abs(y) > 61 ? null : x > 12.5 ? ["page", 4] : floor(x + 40) % 3 === 0 ? ["page", 1] : ["page", 3];
    if (x > 0) return ["violet", 0];
    if (abs(abs(y) - 58) < 7.5 && x < -6 || x < -12.5) return ["gold", y < -50 || x < -13.6 ? 4 : 2];
    if (abs(y) < 13 && x < -7 && abs(y) > 9 - (x + 12)) return ["gold", 3];
    if (abs(y) < 8 && x < -8) return ["red", y < -2 ? 4 : 2];
    return ["violet", x < -9 ? 3 : floor(y + 80) % 13 === 0 ? 1 : 2];
  },
  bubble(x, y, ph) { // 거품 기뢰: 가운데 가시 돋은 씨
    const q = 1 + 0.05 * sin(ph * TAU), r = hypot(x / q, y * q);
    if (r > 20) return null;
    if (r > 18) return ["sky", x + y < -6 ? 4 : 3];
    if (hypot(x + 9, y + 9) < 3.4) return ["sky", 4];
    if (r > 15.5) return x + y > 8 ? ["sky", 2] : ["sky", 1];
    const t = Math.atan2(y, x), s = abs(((t / TAU * 6 + 6.5) % 1) - 0.5) * TAU / 6 * r;
    if (r < 5.5) return ["red", x + y < -1 ? 4 : 3];
    if (r < 11 && s < (11 - r) * 0.45) return ["red", 2];
    return ["sky", 0];
  },
};
function pow2(v) { return v * v; }
const SPIN = { bone: 1, gear: 1, scythe: 1, ironball: 0.25, bigskull: 1 };   // 되풀이 한 번에 도는 바퀴 수 (모양이 겹치는 만큼)
const TRAIL = { bone: "bone", book: "violet", page: "page", feather: "sky", skull: "soul", scythe: "soul", sword: "violet", ironball: "iron", gear: "gold" };
const HALF = { gate: [32, 40], cage: [40, 66], coffin: [30, 50], pendulum: [48, 58], clockhand: [100, 16], sword: [18, 50], key: [20, 46], tomb: [30, 44], bigskull: [34, 34], trap: [30, 16], jaw: [18, 70], scythe: [46, 46] };

export function draw(p, t, o) {
  const ph = (t / meta.duration) % 1, k = o.kind;
  if (k === "star") return star(p, ph, o);
  if (k === "flask") return flask(p, ph);
  const f = SHAPES[k], ang = ph * TAU * (SPIN[k] ?? 0), ca = cos(ang), sa = sin(ang);
  const at = (x, y) => f(x * ca + y * sa, -x * sa + y * ca, ph);
  const tr = C[TRAIL[k]], rng = new Rng(o.seed);
  if (k === "scythe") { // 휘도는 날의 잔상
    for (const a0 of [0]) for (let u = 0; u < 1; u += 0.008) { const a = ang - 0.3 - u * 3.4, w = 15 * Math.pow(1 - u, 1.1) + 0.5;
      for (let s = 0; s <= w; s += 0.5) p.dot(cos(a + a0) * (33 - s), sin(a + a0) * (33 - s), tr[s < 1.2 ? 4 : u < 0.3 ? 3 : u < 0.65 ? 2 : 1], u > 0.7 ? 0.55 : 0.9); }
    p.glow(0, 0, 48, tr[2], 0.4);
  } else if (k === "sword") { // 위로 길게 피어오르는 그림자
    for (let i = 0; i < 9; i++) { const x0 = -5 + i * 1.25, L = 24 + 14 * sin(ph * TAU + i * 1.9); for (let y = 0; y < L; y += 0.5) p.dot(x0 + sin(y / 6 + ph * TAU) * 1.5, -24 - y, tr[y < L * 0.3 ? 3 : y < L * 0.7 ? 2 : 1], 0.8 * (1 - y / L)); }
    p.glow(0, 8, 34, tr[2], 0.5);
  } else if (k === "skull") { // 초록 혼불 꼬리
    for (let i = 0; i < 70; i++) { const q = i / 70, x = -6 - q * 44, h = 12 * Math.pow(1 - q, 0.8), w = sin(q * 9 - ph * TAU * 2) * 5 * q;
      for (let s = -h; s <= h; s += 0.5) { const e = abs(s) / h; p.dot(x, s + w - 2, tr[e > 0.8 ? 1 : e > 0.45 ? 2 : q < 0.45 ? 4 : 3], q > 0.65 ? 0.6 : 0.95); } }
    p.glow(-4, 0, 34, tr[2], 0.6);
  } else if (k === "feather") { for (const oy of [-4, 0, 4]) for (let x = 0; x < 40; x += 0.5) if ((x + ph * 40 + oy * 5 + 40) % 20 < 11) p.dot(-20 - x, oy, tr[x < 14 ? 3 : x < 26 ? 2 : 1], 0.8 * (1 - x / 44)); p.glow(0, 0, 24, tr[2], 0.4);
  } else if (k === "book") p.glow(0, 0, 34, tr[2], 0.55);
  else if (k === "bomb") p.glow(0, 0, 30, C.red[3], 0.25 + 0.4 * (ph < 0.25 || (ph > 0.5 && ph < 0.75) ? 1 : 0));
  else if (k === "gear" || k === "clockhand" || k === "bell") p.glow(0, 0, 40, C.gold[2], 0.25);
  else if (k === "tomb" || k === "bigskull") p.glow(0, -4, 34, C.soul[2], 0.45);
  else if (k === "bubble") p.glow(0, 0, 26, C.sky[2], 0.35);
  else if (k === "key") p.glow(0, -10, 40, C.gold[2], 0.35);
  else if (k === "bone") p.glow(0, 0, 24, C.venom[2], 0.35);
  if (["bone", "book", "scythe", "skull", "gear"].includes(k)) for (let i = 0; i < 9; i++) { // 흩날리는 조각
    const off = rng.next(), y0 = rng.range(-14, 14), len = rng.range(24, 52), u = (ph + off) % 1, x = -10 - u * len, y = y0 * (1 + 0.4 * u), c = tr[u < 0.35 ? 4 : u < 0.7 ? 3 : 2];
    p.px(x, y, c); if (u < 0.6) p.px(x + 1, y, c); }
  const [bw, bh] = HALF[k] ?? [32, 32], W = SPIN[k] ? max(bw, bh) + 6 : bw, H = SPIN[k] ? W : bh + 10;
  for (let y = -H; y <= H; y++) for (let x = -W - 8; x <= W + 8; x++) {
    const X = x + 0.5, Y = y + 0.5, h = at(X, Y);
    if (h) p.px(x, y, C[h[0]][clamp(h[1], 0, 4)]);
    else if (at(X + 1, Y) || at(X - 1, Y) || at(X, Y + 1) || at(X, Y - 1)) p.px(x, y, OUT);
  }
}

// 떨어지는 별: 오른쪽이 앞, 뒤로 긴 꼬리
function star(p, ph, o) {
  const c = C.violet, rng = new Rng(o.seed);
  for (let x = 0; x < 84; x += 0.5) { const q = x / 84, h = 5.5 * Math.pow(1 - q, 1.3) + 0.3, w = sin(q * 14 - ph * TAU * 2) * 1.6 * q;
    for (let s = -h; s <= h; s += 0.5) { const e = abs(s) / h; p.dot(-x, s + w, q < 0.12 && e < 0.7 ? WHITE : c[e > 0.75 ? 1 : q < 0.35 ? 4 : q < 0.65 ? 3 : 2], q > 0.7 ? 0.55 : 1); } }
  const L = 13 + 3 * sin(ph * TAU * 2);
  for (let d = 0; d < L; d += 0.5) { const w = 2.6 * (1 - d / L); for (let s = -w; s <= w; s += 0.5) for (const [x, y] of [[d, s], [-d, s], [s, d], [s, -d]]) p.dot(x, y, d < L * 0.6 ? WHITE : c[4], 1); }
  for (let i = 0; i < 12; i++) { const off = rng.next(), y0 = rng.range(-9, 9), u = (ph + off) % 1; p.px(-8 - u * 66, y0 * (1 + u), c[u < 0.4 ? 4 : 3]); }
  p.glow(0, 0, 30, c[3], 0.8); p.glowLine(-60, 0, 0, 0, 9, c[2], 0.5);
}

// 독병: 빙글 도는 초록 플라스크
function flask(p, ph) {
  const a = ph * TAU, ca = cos(a), sa = sin(a);
  const at = (x0, y0) => { const x = x0 * ca + y0 * sa, y = -x0 * sa + y0 * ca, d = hypot(x, y - 3);
    if (d <= 9) return d > 7.6 ? ["sky", x + y < 2 ? 3 : 1] : hypot(x + 3, y) < 2 ? ["venom", 4] : ["venom", y0 > 0 ? 2 : 3];
    if (abs(x) <= 2.6 && y >= -12 && y < -4) return ["sky", x < 0 ? 4 : 2];
    if (abs(x) <= 3.2 && y >= -16 && y < -12) return ["wood", 3];
    return null; };
  p.glow(0, 0, 22, C.venom[2], 0.5);
  for (let y = -20; y <= 20; y++) for (let x = -20; x <= 20; x++) { const X = x + 0.5, Y = y + 0.5, h = at(X, Y);
    if (h) p.px(x, y, C[h[0]][h[1]]); else if (at(X + 1, Y) || at(X - 1, Y) || at(X, Y + 1) || at(X, Y - 1)) p.px(x, y, OUT); }
}
