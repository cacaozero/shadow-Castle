// A thrown round shield for Shadow Castle's subweapon: it spins flat-on to edge-on as it flies right.
import { fit, rng, TAU, WHITE } from "../../core/index.js";
import { beat, spark } from "./_lib.js";
import { Layer, coin3d, glint } from "../pickups/_lib.js";

export const meta = {
  name: "Shield throw",
  desc: "A round steel shield hurled spinning: it turns face-on to edge-on and back, a gold boss flashing as it catches the light, wind streaks and sparks peel off behind it.",
  tags: ["projectile", "shield", "throw", "spin", "steel", "loop"],
  size: [96, 48],
  origin: [64, 24],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { palette: ["#0c0e14", "#262b38", "#454c5e", "#6c7488", "#9aa3b6", "#c8d0de", "#eef2f8", "#ffffff"], trim: ["#3a2208", "#8a5a12", "#e0a830", "#fff0a0"], seed: 7 },
};

const L = new Layer(40, 40), R = 11, TH = 3;

export function draw(p, t, o) {
  const C = fit(o.palette, 8), G = fit(o.trim, 4), D = meta.duration, S = o.seed, left = -meta.origin[0] + 2;
  const th = (TAU * 2 * t) / D;   // two turns per loop: fast and heavy
  // wind streaks peeling off the rim, top and bottom, stretching back
  beat(t, D, 7, S + 3, (r) => r.range(0.14, 0.24), (age, life, r) => {
    const k = age / life, side = r.chance(0.5) ? -1 : 1, x0 = -6 - age * r.range(150, 220), len = r.range(8, 18) * (0.5 + k), y = side * (R - r.range(0, 5));
    if (x0 - len < left) return;
    p.line(x0, y, x0 - len, y, k < 0.4 ? C[6] : k < 0.75 ? C[4] : C[3], (u) => (u < 0.6 ? 1 : (1 - u) / 0.4));
  });
  // a pale blur of the spin behind it
  p.disc(-6, 0, R * 0.9, C[4], 0.18);
  p.glowLine(-4, 0, -30, 0, 7, C[4], 0.22);
  // steel sparks scraping off the rim
  beat(t, D, 6, S, (r) => r.range(0.12, 0.25), (age, life, r) => {
    const a = r.range(0, TAU), x = Math.cos(a) * R - age * 180, y = Math.sin(a) * R + age * 60;
    if (x > left + 6) spark(p, x, y, -180, 60 + r.range(-40, 40), 1 - age / life, [WHITE, G[3], G[2], G[1]], 0.35, 0.02, 6);
  });
  // the shield itself: steel face with a raised diamond, then a gold rim ring and boss over it
  const flash = coin3d(L, p, 0, 0, R, TH, th, C);
  const act = Math.abs(Math.cos(th));
  if (act > 0.25) {
    // gold rim on the visible face
    p.shade(-R - 1, -R - 1, R + 1, R + 1, (x, y) => {
      const fx = x / act, d = Math.hypot(fx, y);
      if (d > R - 0.3 || d < R - 1.6) return;
      return y < -2 ? G[3] : y < 3 ? G[2] : G[1];
    });
    // the boss in the middle
    const bw = Math.max(1, Math.round(2.4 * act));
    for (let yy = -2; yy <= 2; yy++) for (let xx = -bw; xx <= bw; xx++) {
      if ((xx / Math.max(1, bw)) ** 2 + (yy / 2.4) ** 2 > 1.05) continue;
      p.px(xx, yy, xx < 0 && yy < 0 ? G[3] : yy > 0 ? G[1] : G[2]);
    }
  }
  if (flash > 0.3) glint(p, -4, -5, 1 + 3 * flash, WHITE, 0.5 * flash);
  p.glow(0, 0, 18, C[5], 0.06 + 0.08 * act);
  p.glow(0, 0, 5, G[2], 0.25 * act);
  // a flicker every frame so the turn reads at 30 fps
  const g = rng(Math.floor(t * 30 + 1e-6), 1, S);
  if (g.chance(0.35)) glint(p, g.range(-R, R) * act, g.range(-R, R), 2, G[3], 0.35);
}
