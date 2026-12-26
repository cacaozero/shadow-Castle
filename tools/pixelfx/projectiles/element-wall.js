// Shadow Castle: a wall of an element rushing right along the floor. Drawn in the wall's own moving frame, so
// everything is born at the front (x = 0) and is left behind to the left, dying down. Tongue layers follow
// shadow/shadow-flames.
import { cycle, fit, noise2, bolt, crystal, rng, sparkle, TAU, WHITE, PAL } from "../../core/index.js";

export const meta = {
  name: "Element wall",
  desc: "A tall wall of fire, ice, lightning or dark flame rushes right along the floor: white-hot front, a torn tail dying down behind it, sparks streaming off.",
  tags: ["fire", "ice", "lightning", "wall", "wave", "ground", "projectile", "loop", "magic"],
  size: [148, 112],
  origin: [104, 100],
  duration: 0.8,
  loop: true,
  fps: 30,
  bg: "ground",
  options: { kind: "fire", palette: PAL.fire, seed: 3 }, // kind: fire | ice | volt
};

const D = 0.8, GX0 = 98, GW = 134, GY = 92;
const ln = (t, v, s, sp = 2) => noise2(Math.cos((TAU * t) / D) * sp + v, Math.sin((TAU * t) / D) * sp, s);
// height along the tail: rears up right behind the front, dies away behind
const rise = (u) => Math.min(1, u * 7 + 0.35) * Math.pow(1 - u, 0.75);

// births spread evenly over the loop, so the wall never clumps or gaps
function run(t, n, seed, life, fn) {
  for (let i = 0; i < n; i++) {
    const r = rng(seed, i), L = life(r), born = ((i + r.next() * 0.5) / n) * D;
    const age = (((t - born) % D) + D) % D;
    if (age < L) fn(age, L, r, i);
  }
}

export function drawBack(p, t, o) {
  const C = fit(o.palette, 8);
  p.shade(-92, -1, 20, 5, (x, y, q) => {
    const a = (x < 0 ? 1 + x / 92 : 1 - x / 20) * (1 - Math.abs(y - 1) / 4);
    if (a > 0.12) { q.c = a > 0.6 ? C[4] : C[2]; q.a = Math.min(1, a * 1.3); }
  });
  p.glow(-14, -26, 60, C[4], 0.28);
  p.glow(-2, -14, 28, C[4], 0.22);
}

function flames(p, t, o, C) {
  const heat = new Float32Array(GW * GY);
  const tongue = (x0, H, w, lean, n) => {
    for (let r = 0; r <= H; r++) {
      const u = r / H, half = w * Math.pow(1 - u, 0.7) * Math.min(1, (r + 3) / 5) + ln(t, r * 0.22 + n, n + 20) * 1.8;
      const cx = x0 - lean * u * u + ln(t, r * 0.09 + n * 3, n + 40) * 5 * u;
      if (half < 0.4) continue;
      for (let x = Math.round(cx - half); x <= Math.round(cx + half); x++) {
        const i = x + GX0, j = GY - 1 - r;
        if (i < 0 || i >= GW || j < 0) continue;
        const v = (1 - Math.abs(x - cx) / (half + 0.6)) * (1.15 - u * 0.75) + 0.12;
        if (v > heat[j * GW + i]) heat[j * GW + i] = v;
      }
    }
  };
  // the front curls forward; the tail is a run of tongues left behind
  tongue(-4, 62 + ln(t, 3, 5) * 6, 9, 4, 1);
  tongue(3, 40 + ln(t, 9, 6) * 7, 6, -5, 2);
  run(t, 15, o.seed, (r) => r.range(0.6, 0.79), (age, L, r, i) => {
    const u = age / L;
    tongue(4 - u * 78, r.range(34, 72) * rise(u) + 2, r.range(5, 9) * (1 - u * 0.5), 10 + u * 12, 7 + i);
  });
  for (let j = 0; j < GY; j++) for (let i = 0; i < GW; i++) {
    const v = heat[j * GW + i];
    if (v <= 0) continue;
    const x = i - GX0, front = Math.max(0, 1 + x / 60), h = v * (0.42 + 0.5 * front) * (0.8 + 0.2 * Math.min(1, (GY - j) / 26));
    const c = h > 0.9 ? WHITE : h > 0.78 ? C[7] : h > 0.62 ? C[6] : h > 0.44 ? C[5] : h > 0.27 ? C[4] : h > 0.15 ? C[3] : C[2];
    p.px(x + 0.5, j - GY + 0.5, c);
  }
  // torn licks and embers
  cycle(t, D, 30, o.seed + 1, (r) => r.range(0.25, 0.6), (age, L, r) => {
    const u = age / L, x = r.range(-34, 4) - u * r.range(20, 44), y = -r.range(26, 60) * (1 + x / 120) - u * r.range(6, 22), rad = r.range(0.8, 2.4) * (1 - u);
    p.circle(x, y, rad + 0.5, u < 0.4 ? C[6] : u < 0.7 ? C[5] : C[3]);
    p.glow(x, y, 5, C[5], 0.35 * (1 - u));
  });
}

function ice(p, t, o, C) {
  const list = [];
  run(t, 12, o.seed, (r) => r.range(0.65, 0.79), (age, L, r) => {
    const u = age / L, up = Math.min(1, u * 9), H = r.range(26, 66) * (u < 0.75 ? 1 : 1 - (u - 0.75) * 4) * (1 - u * 0.45);
    list.push([4 - u * 78, H * up, r.range(15, 22) * (1 - u * 0.3), r.range(4, 16), u, r.range(-2, 2)]);
  });
  list.sort((a, b) => b[4] - a[4]);
  for (const [x, h, w, lean, u, y] of list) crystal(p, x, y + 1, h, w, lean, C, { white: u < 0.05, glint: u < 0.4 ? u * 2.5 : -1 });
  crystal(p, 1, 1, 62 + 3 * Math.sin((TAU * t) / D), 22, 15, C, { glint: (t / D) % 1 });
  crystal(p, 9, 2, 30, 14, 12, C);
  // cold mist and chips
  cycle(t, D, 16, o.seed + 1, (r) => r.range(0.4, 0.75), (age, L, r) => {
    const u = age / L;
    p.disc(2 - u * 72, -3 - r.range(0, 8) * u, 4 + u * 6, C[6], 0.32 * (1 - u));
  });
  cycle(t, D, 30, o.seed + 2, (r) => r.range(0.25, 0.5), (age, L, r) => {
    const u = age / L, x = r.range(-6, 14) - u * r.range(20, 60), y = -r.range(8, 50) - Math.sin(u * Math.PI) * 10;
    p.px(x, y, u < 0.5 ? WHITE : C[5]);
    if (r.chance(0.4)) p.px(x + 1, y, C[6]);
    p.glow(x, y, 3, C[5], 0.4 * (1 - u));
  });
}

function volt(p, t, o, C) {
  const step = Math.floor((t / D) * 12 + 1e-6) % 12; // the arcs jump twelve times a loop
  const arc = (x0, h, k, w, n) => {
    const r = rng(o.seed, step, n), pts = bolt(r, x0 + r.range(-3, 3), 0, x0 + r.range(-10, 6), -h, { jag: 0.3, depth: 5 });
    if (w > 1) p.polyline(pts.map(([x, y]) => [x + 1, y]), C[5], k);
    p.polyline(pts, w > 1 ? WHITE : k > 0.6 ? C[6] : C[4], k);
    for (let i = 0; i < pts.length; i += 3) p.glow(pts[i][0], pts[i][1], 7 + w * 3, C[4], 0.3 * k);
    p.glow(x0, 0, 10, C[5], 0.5 * k);
    return pts;
  };
  run(t, 9, o.seed, (r) => r.range(0.6, 0.79), (age, L, r, i) => {
    const u = age / L;
    arc(4 - u * 76, r.range(36, 68) * rise(u) + 4, 1 - u * 0.75, u < 0.3 ? 2 : 1, 40 + i);
  });
  const a = arc(0, 74, 1, 2, 1), b = arc(7, 56, 1, 2, 2);
  // rungs between the front arcs and a crackling line along the floor
  const r = rng(o.seed, step, 77);
  for (let k = 0; k < 4; k++) {
    const u = r.int(4, 24), [x0, y0] = a[u], [x1, y1] = b[Math.min(b.length - 1, u + r.int(-3, 3))];
    p.polyline(bolt(r, x0, y0, x1, y1, { jag: 0.3, depth: 3 }), C[6]);
  }
  p.polyline(bolt(r, -74, -1, 10, -1, { jag: 0.06, depth: 5 }), (u) => (u < 0.4 ? C[4] : C[6]));
  sparkle(p, 5, -r.range(10, 50), 5, WHITE, C[5], 0.8);
  cycle(t, D, 26, o.seed + 1, (r) => r.range(0.2, 0.5), (age, L, r) => {
    const u = age / L, x = r.range(-30, 8) - u * r.range(18, 60), y = -r.range(2, 50) - Math.sin(u * 3) * 12;
    p.line(x, y, x + 3, y, u < 0.5 ? WHITE : C[5]);
    p.glow(x, y, 4, C[5], 0.4 * (1 - u));
  });
}

export function draw(p, t, o) {
  const C = fit(o.palette, 8);
  (o.kind === "ice" ? ice : o.kind === "volt" ? volt : flames)(p, t, o, C);
}
