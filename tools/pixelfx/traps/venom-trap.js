// Shadow Castle: Ian's poison trap. A sprung iron plate slaps open on the floor, five barbed spikes snap up out of it wet
// with venom, drip and simmer in their own puddle, then fold away. The middle part loops, so a game can hold it there:
// OPEN seconds of springing, LOOP seconds of simmering, CLOSE seconds of folding.
// kind "bite" is the splash when the spikes catch something.
import { Particles, P, Rng, cycle, fit, clamp, ease, hex, TAU } from "../../core/index.js";

export const meta = {
  name: "Venom trap",
  desc: "An iron plate springs open on the floor, five barbed spikes snap up dripping venom over a simmering puddle, then fold away.",
  tags: ["trap", "poison", "spikes", "iron", "rogue", "ground"],
  size: [96, 72],
  origin: [48, 60],
  duration: 1.6,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { kind: "trap", palette: ["#0c1f12", "#1b4520", "#35782a", "#66b336", "#a8e34f", "#eaffb4"], steel: ["#0b0c14", "#1e212e", "#3a3f50", "#646c80", "#9aa4b6", "#dde5ee"], seed: 4 },
};

export const OPEN = 0.4, LOOP = 0.8, CLOSE = 0.4;
// x, height, half width, lean
const SPIKES = [[-23, 17, 3.2, -5], [-12, 23, 3.6, -2], [0, 28, 4, 0.5], [12, 22, 3.6, 2.5], [23, 18, 3.2, 5]];

// how far the spikes stand out (0..1.12) and how wide the plate has opened (0..1)
function state(t) {
  if (t < OPEN) {
    const u = clamp((t - 0.1) / 0.1, 0, 1);
    return { wide: ease.outQuart(clamp(t / 0.1, 0, 1)), up: t < 0.1 ? 0 : t < 0.2 ? u * 1.14 : 1 + 0.14 * Math.cos((t - 0.2) * 32) * Math.max(0, 1 - (t - 0.2) / 0.16), wet: clamp((t - 0.12) / 0.26, 0, 1) };
  }
  if (t < OPEN + LOOP) return { wide: 1, up: 1, wet: 1 };
  const u = (t - OPEN - LOOP) / CLOSE;
  return { wide: 1 - clamp((u - 0.5) / 0.45, 0, 1), up: 1 - clamp(u / 0.5, 0, 1) ** 2, wet: 1 - clamp(u / 0.9, 0, 1) };
}

function spike(p, i, up, lt, C, S) {
  const [x0, h, w, lean] = SPIKES[i], n = Math.round(h * up), sunk = h - n;
  if (n < 2) return;
  const cx = (j) => x0 + lean * Math.max(0, (j + sunk) / h) ** 1.6;                 // j: rows above the plate
  const half = (j) => { const k = Math.max(0, (j + sunk) / h); let v = w * (1 - k) ** 0.8; if (k > 0.5 && k < 0.66) v += (0.66 - k) * 13; return v; };
  const row = (j) => [Math.round(cx(j) - half(j)), Math.round(cx(j) + half(j))];
  for (let j = 0; j <= n; j++) { const [a, b] = row(Math.min(j, n - 1)); for (let x = a - 1; x <= b + 1; x++) p.px(x, -4 - j, S[0]); }
  for (let j = 0; j < n; j++) {
    const [a, b] = row(j), k = (j + sunk) / h, mid = Math.round(cx(j));
    for (let x = a; x <= b; x++) {
      const d = x - a, wet = k > 0.48 + 0.1 * Math.sin(x * 2.3 + i * 1.7);
      let c = b === a ? S[4] : d === 0 ? S[4] : x <= mid ? S[3] : x === b ? S[1] : S[2];
      if (wet) c = b === a ? C[4] : d === 0 ? C[4] : x <= mid ? C[3] : C[2];
      if (k > 0.93) c = C[5];
      if (j < 2) c = x <= mid ? S[2] : S[1];                              // shaded where it leaves the plate
      p.px(x, -4 - j, c);
    }
  }
  // a glint runs up the lit edge once a loop
  const g = ((lt / LOOP + i * 0.23) % 1) * 3;
  if (g < 1) { const j = Math.round(g * n * 0.45), [a] = row(j); p.px(a, -4 - j, S[5]); p.px(a, -5 - j, S[5]); }
  p.glow(cx(n), -4 - n, 5, C[3], 0.3);
}

function plate(p, wide, C, S) {
  const w = Math.round(31 * wide);
  if (w < 2) return;
  for (let x = -w; x <= w; x++) {
    const e = w - Math.abs(x), top = e < 2 ? -2 : -4;
    for (let y = top; y <= 0; y++) p.px(x, y, y === top ? S[4 - (x > w * 0.4 ? 1 : 0)] : y === 0 || e === 0 ? S[0] : y === top + 1 ? S[2] : S[1]);
    p.px(x, top - 1, S[0]);
  }
  for (const x of [-28, -18, -6, 6, 18, 28]) if (Math.abs(x) < w - 1) { p.px(x, -2, S[4]); p.px(x + 1, -1, S[0]); }   // rivets
  for (const s of [-1, 1]) if (w > 28) {                                                                             // hinge teeth biting the floor
    p.px(s * (w + 1), -1, S[3]); p.px(s * (w + 1), 0, S[1]); p.px(s * (w + 2), 0, S[2]); p.px(s * (w + 3), 1, S[0]);
  }
}

function puddle(p, lt, wet, C) {
  if (wet <= 0) return;
  const L = 37 * wet, ph = (TAU * lt) / LOOP;
  for (let x = -Math.ceil(L); x <= L; x++) {
    const e = 1 - Math.abs(x) / L, deep = e < 0.06 ? 1 : e < 0.2 ? 2 : 3;
    const r = Math.sin(x * 0.9 + ph) + Math.sin(x * 0.37 - ph) + Math.sin(x * 1.7 + 2);
    for (let y = 0; y < deep; y++) p.px(x, y, y === deep - 1 ? C[1] : y === 0 ? (r > 1.5 ? C[5] : r > 0.3 ? C[4] : C[3]) : r > -0.6 ? C[3] : C[2]);
  }
  // it runs over the lip of the floor in a few slow trails
  for (const [x, n] of [[-25, 5], [-9, 3], [7, 6], [28, 4]]) {
    const m = Math.round(n * clamp(wet * 1.4 - 0.4, 0, 1)) + (wet === 1 && Math.sin(ph + x) > 0.4 ? 1 : 0);
    for (let j = 0; j < m; j++) p.px(x, 3 + j, j === m - 1 ? C[4] : C[2]);
  }
  p.glow(0, 0, 40, C[3], 0.3 * wet);
}

function simmer(p, lt, wet, up, C, o) {
  // venom beads run off the barbs and fall
  cycle(lt, LOOP, 7, o.seed, (r) => r.range(0.4, 0.7), (age, L, r, k) => {
    const [x0, h, , lean] = SPIKES[(k ?? r.int(0, 4)) % 5], u = age / L, x = x0 + lean * 0.4 + r.range(-3, 3), y0 = -4 - h * 0.55 * up;
    if (up < 0.8) return;
    const y = u < 0.35 ? y0 + u * 6 : y0 + 2 + (u - 0.35) ** 2 * 2.37 * (-y0 - 2);
    p.px(x, y, C[4]); p.px(x, y - 1, C[3]);
    if (u > 0.9) { p.px(x - 2, -5, C[4]); p.px(x + 2, -5, C[4]); }
  });
  // bubbles swell on the puddle and burst
  cycle(lt, LOOP, 9, o.seed + 1, (r) => r.range(0.35, 0.7), (age, L, r) => {
    const u = age / L, s = r.chance(0.5) ? -1 : 1, x = Math.round(s * r.range(12, 38) * Math.max(wet, 0.3)), y = 1;
    if (wet < 0.5) return;
    if (u < 0.75) { const q = r.range(1.2, 2.6) * (u / 0.75); p.circle(x, y - q, q, C[3]); p.px(x - q * 0.4, y - q * 1.6, C[5]); }
    else { const q = 2 + (u - 0.75) * 12; p.px(x - q, y - 3, C[4]); p.px(x + q, y - 3, C[4]); p.px(x, y - 2 - q, C[5]); }
  });
}

function fumes(p, lt, wet, C, o) {
  cycle(lt, LOOP, 9, o.seed + 2, (r) => r.range(0.6, 0.79), (age, L, r) => {
    const u = age / L, x = r.range(-34, 34) + Math.sin(u * 4 + r.range(0, 6)) * 3, y = -2 - u * r.range(12, 28);
    p.disc(x, y, 3 + u * 6, C[2], 0.26 * wet * Math.sin(u * Math.PI));
  });
  cycle(lt, LOOP, 6, o.seed + 3, (r) => r.range(0.5, 0.79), (age, L, r) => {
    const u = age / L, x = r.range(-30, 30) + Math.sin(u * 6 + r.range(0, 6)) * 3, y = -10 - u * r.range(18, 34);
    if (wet > 0.6) { p.px(x, y, u < 0.6 ? C[4] : C[2]); p.glow(x, y, 4, C[3], 0.3 * (1 - u)); }
  });
}

export function create(o) {
  const C = fit(o.palette, 6), S = fit(o.steel, 6), R = new Rng(o.seed);
  const ps = new Particles({ rng: R, ground: () => 0, sparks: [C[5], C[4], C[3], C[2]], haze: C[2] });
  const bite = o.kind === "bite";
  if (bite) {
    for (let i = 0; i < 20; i++) { const a = -Math.PI / 2 + R.range(-1.05, 1.05), v = R.range(70, 190); ps.spawn(P.SPARK, R.range(-5, 5), -8, Math.cos(a) * v, Math.sin(a) * v, R.range(0.16, 0.38)); }
    for (let i = 0; i < 6; i++) ps.spawn(P.VAPOUR, R.range(-10, 10), R.range(-16, -6), R.range(-16, 16), R.range(-34, -12), R.range(0.25, 0.45), C[2], R.range(3, 5));
  } else {
    for (let i = 0; i < 12; i++) ps.spawn(P.SPARK, R.range(-26, 26), -5, R.range(-70, 70), R.range(-150, -60), R.range(0.12, 0.26), 0, 1, 0.1);
    for (let i = 0; i < 8; i++) { const s = i % 2 ? 1 : -1; ps.spawn(P.DUST, s * R.range(8, 28), -1, s * R.range(16, 44), R.range(-12, -3), R.range(0.14, 0.22), hex("#565a66"), R.range(2, 3.4), 0.02); }
  }
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); },
    draw(p) {
      if (bite) {
        const u = clamp(t / 0.24, 0, 1);
        if (u < 1) {                                                       // a crown of venom thrown up round the wound
          for (let k = -3; k <= 3; k++) {
            const h = (15 - Math.abs(k) * 2.6) * Math.sin(Math.min(1, u * 1.5 + 0.12) * Math.PI), x = k * (2.2 + u * 3.2);
            for (let j = 0; j < h; j++) p.px(x + k * j * 0.12, -3 - u * 5 - j, j > h - 2 ? C[5] : j > h * 0.5 ? C[4] : C[3]);
          }
          p.glow(0, -10, 22, C[3], 0.6 * (1 - u));
        }
        ps.draw(p);
        return;
      }
      // frame-exact clock: the sheet's first loop frame and the one after its last must match
      const now = Math.round(t * 1000 + 0.5) / 1000, lt = (((now - OPEN) % LOOP) + LOOP) % LOOP, s = state(now);
      puddle(p, lt, s.wet, C);
      plate(p, s.wide, C, S);
      if (s.up > 0) SPIKES.forEach((_, i) => spike(p, i, s.up, lt, C, S));
      simmer(p, lt, s.wet, s.up, C, o);
      fumes(p, lt, s.wet, C, o);
      ps.draw(p);
    },
  };
}
