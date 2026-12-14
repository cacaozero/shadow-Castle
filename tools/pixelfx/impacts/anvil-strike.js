// A smith's hammer meeting hot steel on an anvil: the spark spray is built like hit-spark's.
import { Particles, Lights, P, Rng, fit, WHITE } from "../../core/index.js";

export const meta = {
  name: "Anvil strike",
  desc: "A hammer rings on hot steel: a flat white flash on the anvil, a fountain of forge sparks that arc and bounce, hot scale chips and a gold ring of light.",
  tags: ["impact", "forge", "anvil", "spark", "craft", "upgrade", "one-shot"],
  size: [264, 136],
  origin: [132, 104],
  duration: 1.4,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#3a1408", "#8a2410", "#d8501a", "#ff8a2a", "#ffc04a", "#fff0a0", "#ffffff"], height: 14, ring: true, seed: 7 },
};

export function create(o) {
  const C = fit(o.palette, 7), R = new Rng(o.seed), X = 0, Y = -o.height, floor = () => 0;
  const ps = new Particles({ rng: R, ground: floor, sparks: [C[6], C[5], C[4], C[2]] });
  const lights = new Lights();
  lights.add(X, Y, 46, C[4], 0.55, 0.3);
  lights.add(X, Y - 6, 20, C[5], 0.5, 0.12);
  // the fountain: sparks fan up both ways, a few streak high
  for (let i = 0; i < 52; i++) {
    const side = i % 2 ? 1 : -1;
    const a = -Math.PI / 2 + side * R.range(0.25, 1.25), v = R.range(140, 340) * (i < 8 ? 1.3 : 1);
    ps.spawn(P.SPARK, X + side * R.range(0, 3), Y, Math.cos(a) * v, Math.sin(a) * v, R.range(0.4, 1.0), WHITE, 1, R.range(0, 0.08));
  }
  // flat sparks skidding along the anvil face
  for (let i = 0; i < 8; i++) {
    const side = i % 2 ? 1 : -1;
    ps.spawn(P.SPARK, X, Y, side * R.range(180, 260), R.range(-50, -10), R.range(0.2, 0.35), WHITE, 1, 0);
  }
  // hot scale knocked off the steel
  for (let i = 0; i < 9; i++) {
    const a = -Math.PI / 2 + R.range(-1.2, 1.2), v = R.range(60, 150);
    ps.spawn(P.GRIT, X + R.range(-3, 3), Y, Math.cos(a) * v, Math.sin(a) * v - 40, R.range(0.6, 0.9), R.pick([C[5], C[4], C[3], C[3]]), 1);
  }
  // embers drifting up afterwards
  for (let i = 0; i < 7; i++) {
    ps.spawn(P.EMBER, X + R.range(-8, 8), Y - R.range(0, 6), R.range(-18, 18), R.range(-55, -25), R.range(0.5, 0.8), C[5], 1, R.range(0.05, 0.3));
  }

  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      // the ring of light: an upgrade taking hold
      if (o.ring && t > 0.05 && t < 0.9) {
        const u = (t - 0.05) / 0.85, r = 6 + 40 * (1 - Math.pow(1 - u, 3));
        const col = u < 0.3 ? C[5] : u < 0.65 ? C[4] : C[3];
        // a ring of light flat on the floor round the anvil (perspective ellipse), breaking up as it fades
        const n = Math.round(r * 5);
        for (let i = 0; i < n; i++) {
          const a = (i / n) * Math.PI * 2;
          if (u > 0.45 && ((i * 7 + Math.floor(t * 30)) % 5) < (u - 0.45) * 9) continue;
          p.px(X + Math.cos(a) * r * 1.3, -1 + Math.sin(a) * r * 0.28, col);
        }
        p.glow(X, -1, r * 1.1, C[4], 0.12 * (1 - u));
      }
      // the flash: a flat bar along the anvil face and a short upward cross
      if (t < 0.035) {
        p.rect(X - 22, Y - 1, 45, 3, WHITE);
        p.rect(X - 30, Y, 61, 1, C[5]);
        p.rect(X - 1, Y - 14, 3, 14, WHITE);
        p.rect(X - 3, Y - 5, 7, 5, WHITE);
      } else if (t < 0.075) {
        p.rect(X - 30, Y, 61, 1, C[5]);
        p.rect(X - 14, Y - 1, 29, 2, C[6]);
        p.rect(X, Y - 18, 1, 14, C[5]);
      } else if (t < 0.12) {
        p.rect(X - 36, Y, 10, 1, C[3]);
        p.rect(X + 27, Y, 10, 1, C[3]);
        p.rect(X - 6, Y, 13, 1, C[4]);
      }
      // the steel stays hot a while
      const hot = Math.max(0, 1 - t / 0.9);
      if (hot > 0) {
        const hc = hot > 0.66 ? C[5] : hot > 0.33 ? C[4] : C[2];
        p.rect(X - 5, Y + 1, 11, 1, hc);
        if (hot > 0.4) p.rect(X - 3, Y + 1, 7, 1, hot > 0.8 ? WHITE : C[5]);
      }
      ps.draw(p);
      const pop = Math.exp(-t / 0.06);
      if (pop > 0.02) {
        p.glow(X, Y, 30, C[4], 0.35 * pop);
        p.glow(X, Y, 9, WHITE, 0.2 * pop);
      }
      lights.draw(p);
    },
  };
}
