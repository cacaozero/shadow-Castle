// The grit and dust are adapted from Sprite Fusion's open-source explosion
// (https://www.spritefusion.com/pixel-art-vfx/explosion), MIT License, Copyright (c) 2026 Hugo Duprez.
import { Particles, Bits, P, B, Rng, fit, clamp, smooth, ease, TAU, WHITE, mix } from "../../core/index.js";
import { stone, rock, rockShape } from "./_lib.js";

// A portcullis column 64 px tall stands on y = 0, 16 px wide (x -8..8).
// mode "slam": it drops shut. A flat flash and sparks where the iron bites the floor, dust bursts out
//   both ways along it, grit shakes loose and rains down the column.
// mode "rise": it grinds open. Grit and flakes of rust sift down from the top as it lifts, a little dust
//   lifts from the floor, a few chips drop.
export const meta = {
  name: "Gate slam",
  desc: "A narrow iron gate slams shut or grinds open: sparks and dust burst out along the floor, grit rains down its 64 px column (mode slam or rise).",
  tags: ["impact", "gate", "door", "portcullis", "dust", "grit", "one-shot"],
  size: [128, 96],
  origin: [64, 84],
  duration: 1.4,
  loop: false,
  fps: 30,
  bg: "ground",
  options: { palette: ["#1c1a24", "#2f2a3a", "#4a4258", "#6b6280", "#9088a4", "#bdb6cc", "#e6e1ee"], stone: "#4a3f69", spark: ["#ffb347", "#ffe6a0"], mode: "slam", seed: 21 },
};

const H = 64;

export function create(o) {
  const C = fit(o.palette, 7), st = stone(o.stone), R = new Rng(o.seed), floor = () => 0, D = meta.duration;
  const slam = o.mode !== "rise";
  const sp = fit(o.spark, 2);
  const back = new Particles({ rng: R, ground: floor }), front = new Particles({ rng: R, ground: floor, sparks: [sp[1], sp[0]] });
  const bits = new Bits({ ground: floor });
  const DUST = mix(st.dust, C[5], 0.4), LIT = mix(DUST, WHITE, 0.3);
  if (slam) {
    // sparks where the bars bite the floor
    for (let i = 0; i < 16; i++) {
      const s = R.sign(), a = -Math.PI / 2 + s * R.range(0.5, 1.35), v = R.range(70, 190);
      front.spawn(P.SPARK, s * R.range(1, 6), -1, Math.cos(a) * v, Math.sin(a) * v, R.range(0.2, 0.45));
    }
    // dust bursting out along the floor both ways, then a low cloud that hangs
    for (let i = 0; i < 26; i++) {
      const s = R.sign(), v = R.range(60, 150);
      (i % 3 ? front : back).spawn(P.DUST, s * R.range(4, 9), -R.range(1, 5), s * v, -R.range(4, 22), R.range(0.45, 0.85), R.chance(0.45) ? LIT : DUST, R.range(2.4, 4.6), R.range(0, 0.05));
    }
    for (let i = 0; i < 10; i++) {
      const s = R.sign();
      back.spawn(P.DUST, s * R.range(2, 9), -R.range(3, 14), s * R.range(6, 20), -R.range(10, 30), R.range(0.6, 1.0), DUST, R.range(3.5, 5.5), R.range(0.04, 0.12));
    }
    // grit shaken loose, raining down the column
    for (let i = 0; i < 40; i++) {
      front.spawn(P.GRIT, R.range(-8, 8), -H + R.range(-2, 24), R.range(-14, 14), R.range(20, 60), R.range(0.6, 1.0), R.pick([st.light, st.lip, DUST]), R.chance(0.45) ? 2 : 1, R.range(0.02, 0.3));
    }
    for (let i = 0; i < 6; i++) {
      const s = R.sign();
      bits.add({ kind: B.CHUNK, x: s * R.range(2, 7), y: -1, vx: s * R.range(30, 90), vy: -R.range(90, 170), g: 1, drag: 0.5, bounce: 0.5, life: R.range(0.9, 1.25), a: R.range(0, TAU), va: s * R.range(8, 16), s: 1, pts: rockShape(R) });
    }
  } else {
    // grit and rust sifting down from the top as it lifts
    for (let i = 0; i < 40; i++) {
      front.spawn(P.GRIT, R.range(-8, 8), -H + R.range(-4, 10), R.range(-10, 10), R.range(0, 30), R.range(0.7, 1.1), R.pick([st.light, st.body, st.lip, sp[0]]), R.chance(0.2) ? 2 : 1, R.range(0, 0.7));
    }
    for (let i = 0; i < 10; i++) {
      back.spawn(P.DUST, R.range(-8, 8), -H + R.range(0, 8), R.range(-10, 10), R.range(10, 30), R.range(0.6, 0.9), DUST, R.range(2.5, 4), R.range(0, 0.5));
    }
    // dust lifting off the floor where the bars stood
    for (let i = 0; i < 14; i++) {
      const s = R.sign();
      (i % 2 ? front : back).spawn(P.DUST, s * R.range(1, 8), -R.range(1, 4), s * R.range(10, 45), -R.range(8, 26), R.range(0.5, 0.9), R.chance(0.4) ? LIT : DUST, R.range(2.4, 4.2), R.range(0, 0.2));
    }
  }
  let t = 0;
  return {
    update(dt) {
      t += dt;
      bits.update(dt);
      back.update(dt);
      front.update(dt);
    },
    drawBack(p) {
      back.draw(p);
    },
    draw(p) {
      front.draw(p);
      for (const b of bits.list) rock(p, b, st);
      if (slam) {
        if (t < 0.04) p.ellipse(0, 0, 14, 2.5, (d) => (d < 0.55 ? WHITE : C[6]));
        else if (t < 0.08) for (let x = -18; x <= 18; x++) p.dot(x, 0, Math.abs(x) < 8 ? WHITE : C[5], 1 - Math.abs(x) / 20);
        if (t < 0.14) p.glowLine(-16, 0, 16, 0, 8, sp[1], 0.5 * (1 - t / 0.14));
      } else {
        // a faint shimmer where the top grinds against the stone
        const k = clamp(1 - t / 0.9) * 0.35;
        if (k > 0) p.glowLine(-8, -H, 8, -H, 5, sp[0], k * (0.6 + 0.4 * Math.sin(t * 40)));
      }
    },
  };
}
