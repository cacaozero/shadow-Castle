#!/usr/bin/env python3
# 리젤 지팡이 속성 기술 이펙트 (2026-12-27): pixelfx 로 뽑은 시트를 잘라 assets/fx/spell_*.png 로 만든다.
#   1) pixelfx 저장소에 tools/pixelfx/projectiles/element-wall.js·element-barrier.js 를 src/fx/projectiles/ 로 복사
#   2) python3 tools/element_fx.py <pixelfx 저장소 경로> [이름 ...]
# 끝에 room.gd FX_SHEETS 에 넣을 줄을 찍어 준다
import json, math, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/fx")
FIRE = ["#1f0b10", "#4a1118", "#8c1d1c", "#cc3a1a", "#f2701f", "#ffae35", "#ffe27a", "#fff8d6"]
ICE = ["#0c1430", "#162c5c", "#1f4f94", "#2f7fcc", "#58b4ec", "#9bdcff", "#d8f4ff", "#ffffff"]
VOLT = ["#24160a", "#5e3a0c", "#a8680f", "#e8a218", "#ffd23c", "#fff08a", "#ffffff"]
ARCANE = ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"]
WALL = "projectiles/element-wall"
# 이름: (pixelfx 번호, 옵션, 첫 칸, 끝 칸, 얼음 색으로 바꾸기)
SHEETS = {
	"spell_wall_fire": (WALL, {"palette": FIRE}, 0, None, False),
	"spell_wall_ice": (WALL, {"kind": "ice", "palette": ICE}, 0, None, False),
	"spell_wall_volt": (WALL, {"kind": "volt", "palette": VOLT}, 0, None, False),
	"spell_wall_arcane": (WALL, {"palette": ARCANE}, 0, None, False),
	"spell_fall_fire": ("fire/meteor", {}, 0, 72, False),
	"spell_fall_ice": ("fire/meteor", {"seed": 21, "stone": "#5a86b8", "rock": ["#101c38", "#2c5a94", "#7cc4f0", "#e4f8ff"]}, 0, 72, True),
	"spell_fall_volt": ("lightning/lightning-strike", {"palette": VOLT, "sparks": VOLT}, 14, 62, False),
	"spell_fall_arcane": ("arcane/star-fall", {}, 0, 66, False),
}
# 리젤 영창 (K 를 오래 누르기): 모으는 빛 · 커진 탄 · 터짐 · 월이 남기는 방어벽
BIG = {"fire": ("fire/fireball", {"radius": 12}), "ice": ("ice/ice-lance", {"length": 70, "palette": ICE}),
	"volt": ("projectiles/plasma-shot", {"size": 14, "palette": VOLT}), "arcane": ("arcane/arcane-orb", {"palette": ARCANE})}
for _el, _pal in (("fire", FIRE), ("ice", ICE), ("volt", VOLT), ("arcane", ARCANE)):
	SHEETS["spell_charge_" + _el] = ("arcane/spell-charge", {"palette": _pal}, 0, None, False)
	SHEETS["spell_big_" + _el] = (*BIG[_el], 0, None, False)
	SHEETS["spell_burst_" + _el] = ("explosions/plasma-explosion", {"palette": _pal, "accent": _pal[1:]}, 0, 34, False)
	SHEETS["spell_barrier_" + _el] = ("projectiles/element-barrier", {"kind": _el, "palette": _pal}, 0, None, False)
# 떨어지는 동안만 촘촘하게(초당 60장) 뽑을 시트 → 60장/초로 볼 칸 수. 나머지는 30장/초
FALL60 = {"spell_fall_arcane": 96}
# 메테오는 불덩이를 따로 떼어(spell_drop_*, 초당 60장) 게임이 화면 주사율에 맞춰 움직인다.
# 불덩이 머리가 늘 칸의 기준점에 오게 옮겨 담고, spell_fall_* 의 앞 칸에는 바닥에 비친 빛만 남긴다
METEOR = {"spell_fall_fire": "spell_drop_fire", "spell_fall_ice": "spell_drop_ice"}
HIT, FROM = 0.62, (-112, -142)      # meteor.js 와 같은 값 (player.gd SpellFall 도)
DROP_BOX = (170, 192, 124, 146)     # 칸 크기와 그 안의 머리 자리
# 기준점을 구슬 한가운데로 옮길 시트 (원본은 발밑이 기준)
PIVOT = {"arcane/spell-charge": None, "arcane/arcane-orb": None}


def freeze(a):
	"""따뜻한 색을 같은 밝기의 얼음 색으로 (연기의 잿빛은 푸르스름하게)"""
	ramp = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for h in ICE], float)
	rgb = a[..., :3].astype(float)
	v = np.clip((rgb @ [0.45, 0.4, 0.15]) / 255.0 * 1.15, 0, 1) * (len(ICE) - 1)
	i = np.minimum(v.astype(int), len(ICE) - 2); f = (v - i)[..., None]
	a[..., :3] = (ramp[i] * (1 - f) + ramp[i + 1] * f).round().astype(np.uint8)
	return a


def render(px, fx, opts, fps=0):
	"""pixelfx 로 뽑아 (칸 목록, 정보) 로"""
	with tempfile.TemporaryDirectory() as d:
		subprocess.run(["node", "tools/render.mjs", fx, "--opts", json.dumps(opts), "--sheet", "--out", d] + (["--fps", str(fps)] if fps else []), cwd=px, check=True, stdout=subprocess.DEVNULL)
		base = os.path.join(d, fx, fx.split("/")[1])
		m = json.load(open(base + ".json"))["meta"]["pixelfx"]
		im = np.array(Image.open(base + ".png").convert("RGBA"))
	(w, h), cols = m["frameSize"], m["columns"]
	fr = [im[(i // cols) * h:(i // cols + 1) * h, (i % cols) * w:(i % cols + 1) * w].copy() for i in range(m["frames"])]
	return fr, m


def pack(name, fr, fps, loop, pivot, note, fast=0):
	h, w = fr[0].shape[:2]
	n = len(fr); c = max(1, min(int(math.ceil(math.sqrt(n * h / w))), 4096 // w))
	sheet = np.zeros((math.ceil(n / c) * h, c * w, 4), np.uint8)
	for i, a in enumerate(fr): sheet[(i // c) * h:(i // c + 1) * h, (i % c) * w:(i % c + 1) * w] = a
	Image.fromarray(sheet).save(os.path.join(OUT, name + ".png"))
	return '\t"%s": [%d, %d, %d, %d, %d, %s, %d, %d%s],  # %s' % (name, w, h, c, n, fps, str(loop).lower(), *pivot, ", %d" % fast if fast else "", note)


def meteor(px, name):
	"""떨어지는 불덩이(spell_drop_*)와 바닥에서 일어나는 폭발(spell_fall_*)로 나눠 뽑는다"""
	fx, opts, _, last, cold = SHEETS[name]
	src = os.path.join(px, "src/fx/fire/meteor.js"); js = open(src).read()
	light = "floorLight(p, 0, 0.5, 30 + 40 * (t / HIT), 7, GLOW, 0.5 * (t / HIT) ** 2);"
	assert light in js
	parts = {"drop": js.replace(light, ""),
		"floor": js.replace(light, light + " return;").replace('simDraw(p, ps, H, "back");', 'if (t >= HIT) simDraw(p, ps, H, "back");')}
	out = {}
	for k, code in parts.items():
		tmp = "%s-%s" % (name.replace("_", "-"), k); path = os.path.join(px, "src/fx/fire", tmp + ".js")
		open(path, "w").write(code)
		try: out[k], m = render(px, "fire/" + tmp, opts, 60)
		finally: os.remove(path)
	(ox, oy), hit = m["pivot"], int(math.ceil(HIT * 60))
	w, h, hx, hy = DROP_BOX; drop = []
	for i in range(hit):
		q = i / 60.0 / HIT; k = q * q * 0.35 + q * 0.65
		x, y = int(round(ox + FROM[0] * (1 - k))) - hx, int(round(oy + FROM[1] * (1 - k))) - hy
		big = np.pad(out["drop"][i], ((h, h), (w, w), (0, 0)))
		drop.append(big[y + h:y + 2 * h, x + w:x + 2 * w].copy())
	floor = out["floor"][::2][:last]
	for k in range(12): floor[-1 - k][..., 3] = (floor[-1 - k][..., 3] * (k / 12.0)).astype(np.uint8)
	if cold: drop, floor = [freeze(a) for a in drop], [freeze(a) for a in floor]
	return pack(METEOR[name], drop, 60, False, (hx, hy), fx + " 의 떨어지는 불덩이") + "\n" + pack(name, floor, 30, False, m["pivot"], fx + " 의 폭발")


def build(px, name):
	if name in METEOR: return meteor(px, name)
	fx, opts, f0, f1, cold = SHEETS[name]
	fast = FALL60.get(name, 0)
	fr, m = render(px, fx, opts, 60 if fast else 0)
	w, h = m["frameSize"]
	if fast: fr = fr[:fast] + fr[fast:f1 * 2:2]
	else: fr = fr[f0:f1]
	if fx == "arcane/arcane-orb": fr, h = [a[:98] for a in fr], 98   # 날아가는 탄이라 바닥에 비친 빛은 뺀다
	if cold: fr = [freeze(c) for c in fr]
	if not m["loop"]:   # 잘라 낸 끝은 12칸에 걸쳐 사라진다
		for k in range(12): fr[-1 - k][..., 3] = (fr[-1 - k][..., 3] * (k / 12.0)).astype(np.uint8)
	pivot = m["pivot"]
	if fx in PIVOT:   # 가장 밝은 점들의 가운데 = 구슬
		lum = sum(a[..., :3].sum(2) * (a[..., 3] / 255.0) for a in fr)
		ys, xs = np.nonzero(lum > lum.max() * 0.8)
		pivot = [int(round(xs.mean())), int(round(ys.mean()))]
	return pack(name, fr, 30 if fast else m["fps"], m["loop"], pivot, fx, fast)


if __name__ == "__main__":
	with ThreadPoolExecutor(4) as ex: print("\n".join(ex.map(lambda n: build(sys.argv[1], n), sys.argv[2:] or SHEETS)))
