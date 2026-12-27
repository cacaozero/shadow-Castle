#!/usr/bin/env python3
"""보르크·리젤·이안의 공격·점프·방어 동작을 관절 인형처럼 움직여 새로 찍는다.   python3 tools/hero_rig.py [borg] [lisel] [ian]

아르덴(arden_rig.py)과 같은 칸(144x112, 16열, 몸 가운데 x72, 발 y86)과 같은 행 순서를 쓴다.
  0~2 콤보 · 3 올려베기 · 4 방어 마법 쓰기 · 5 방어 태세 · 6 막기 · 7 받아치기 자세 · 8 튕겨내기 · 9 내려찍기 · 10 점프 · 11 착지 · 12 공중제비 · 13 이안 4타(회전 베기) · 14 이안 달리기(16장 = 두 걸음, 되풀이)
머리·몸통은 HD 시트의 서기 그림에서 자르고 팔다리·무기·망토는 같은 색으로 그린다. 조각마다 검은 테두리를 둘러 원래 그림체와 맞춘다.
자세 값은 arden_rig.py 와 같고(발 사이 땅이 원점) oa = 왼손(먼 손) 무기 각도가 더 있다.
"""
import math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
import arden_rig as A
from arden_rig import limb, bend2, px, play, W, H, COLS, CX, FY, HD, STEEL, GOLD
from boss_rig import Part, T, R, hx, poly_mask

A.BASE["oa"] = 48
INK = (10, 8, 14, 255)


def pal(*c): return [hx(x) for x in c]


WOOD = pal("2a1712", "4a2c1c", "6e4529", "8f5f38")
IRON = pal("4a4c54", "7d8088", "b4b8bc", "e6e8e6")
SPEC = {
	"borg": dict(hip=(46, 54), hip0=-24, near=(38, 42), far=(53, 42), neck=(47, 39), root=(39, 36), center=46,
		head=[(39, 20), (55, 20), (55, 34), (52, 41), (46, 41), (42, 36), (39, 32)],
		pad=[(29, 36), (33, 30), (39, 29), (44, 34), (44, 39), (42, 44), (30, 44)],
		torso=[(41, 38), (52, 38), (55, 42), (55, 56), (54, 63), (43, 63), (41, 54)], patch=((40, 40, 46, 54), pal("4a2e1c", "6b4228")),
		thigh=11.5, shin=11.0, upper=9.5, fore=9.5, lw=1.32, ar=(3.4, 2.9, 2.9, 2.4),
		leg=pal("23130d", "3a2116", "5a3520", "7a4b2c"), shinc=pal("23130d", "3a2116", "5a3520", "7a4b2c"), knee=pal("33353c", "4a4c54", "6e7078", "a2a6aa"), boot=pal("23130d", "3a2116", "5a3520", "7a4b2c"),
		arm=pal("8a4a22", "b56a30", "e0944c", "f4b878"), fore_c=pal("33353c", "565860", "84888e", "b4b8bc"), hand=pal("8a4a22", "c87c3c", "f0ac62", "ffd09a"),
		cape=(pal("0d080a", "160d0e", "24140f", "3a2218"), pal("0d080a", "120a0b", "1c100e", "2a1812")), cw=(9, 9), cl=0.95),
	"lisel": dict(hip=(49, 55), hip0=-23, near=(45, 43), far=(53.5, 43), neck=(49, 40), root=(46, 41), center=48.5,
		head=[(32, 20), (52, 20), (57, 27), (62, 28), (60, 32), (55, 36), (55, 40), (51, 41), (44, 41), (43, 37), (33, 38), (32, 34)],
		pad=None, torso=[(44, 40), (54, 40), (54, 55), (54, 60), (44, 60), (44, 50)], patch=((43, 44, 47, 60), pal("1a1022", "2b1a38")),
		thigh=11.0, shin=11.0, upper=8.5, fore=8.5, lw=0.9, ar=(2.6, 2.4, 3.0, 2.2),
		leg=pal("120c18", "1f1628", "2d2138", "3d3050"), shinc=pal("1c1a24", "34323e", "4c4a5a", "66647a"), knee=None, boot=pal("1c1a24", "34323e", "4c4a5a", "66647a"),
		arm=pal("140c1c", "231530", "382248", "4e3066"), fore_c=pal("140c1c", "231530", "382248", "4e3066"), hand=pal("8c8ca6", "b8b8cc", "dcdcea", "ffffff"),
		cape=(pal("0b0e10", "14181a", "1e2426", "2c3436"), pal("221038", "321a52", "4a2678", "6a38a4")), cw=(9, 15), cl=1.15),
	"ian": dict(hip=(48, 57), hip0=-21.5, near=(41, 43.5), far=(52, 44), neck=(48.5, 41), root=(41, 40), center=47,
		head=[(43, 22), (55, 22), (56, 36), (53, 40), (46, 41), (42, 38), (41, 30)],
		pad=None, torso=[(35, 26), (41, 26), (43, 38), (54, 38), (54, 54), (55, 63), (44, 63), (42, 52), (42, 42), (38, 36)], patch=((41, 44, 44, 62), pal("24242c", "3a3a42")),
		thigh=10.5, shin=10.0, upper=8.5, fore=8.5, lw=1.0, ar=(2.9, 2.4, 2.3, 2.0),
		leg=pal("15151c", "24242c", "34343e", "484852"), shinc=pal("2e170c", "4c2814", "6e3e1e", "8a5228"), knee=None, boot=pal("2e170c", "4c2814", "6e3e1e", "8a5228"),
		arm=pal("1c1c24", "2c2c36", "42424c", "56565e"), fore_c=pal("4c2814", "6e3e1e", "9a5c2c", "c47c40"), hand=pal("8a4a22", "c87c3c", "f0ac62", "ffd09a"),
		cape=(pal("0c0b12", "16151d", "24242c", "34343c"), pal("08070d", "0d0c14", "14131b", "1c1b24")), cw=(6, 8), cl=0.72),
}


def lay(d, fn, ink=True):
	"""조각 하나를 따로 그려 검은 테두리를 두르고 얹는다"""
	o = np.zeros_like(d); fn(o); m = o[..., 3] > 0
	if ink:
		e = ndimage.binary_dilation(m) & ~m; d[e] = INK
	d[m] = o[m]


def load(S, name):
	im = np.array(Image.open(os.path.join(HD, "player_%s.png" % name)).convert("RGBA"))[:96, :96]; im[im[..., 3] < 200] = 0; P = {}
	for k in ("torso", "pad", "head"):
		if S[k] is None: continue
		o = im.copy(); o[~poly_mask(S[k], 96)] = 0
		if k == "torso":      # 팔이 가리던 옆구리는 옷 색으로 메운다
			(x0, y0, x1, y1), c = S["patch"]
			for y in range(y0, y1):
				for x in range(x0, x1): o[y, x] = c[0 if x < x0 + 2 else 1] + (255,)
		if k == "head" and name == "lisel":      # 모자챙에 겹친 구슬 빛을 지운다
			r = o[..., :3].astype(int); o[(r[..., 2] > 150) & (r[..., 1] > 110) & (r[..., 0] < 150)] = 0
		lab, n = ndimage.label(o[..., 3] > 0, np.ones((3, 3)))
		if n > 1: o[lab != 1 + int(np.argmax(ndimage.sum(o[..., 3] > 0, lab, range(1, n + 1))))] = 0
		P[k] = Part(o)
	t = P["torso"].src; r = t[..., :3].astype(int); w = (t[..., 3] > 0) & (r.min(-1) > 105)      # 몸통에 남은 단검·장갑 조각
	if name != "borg":
		w = ndimage.binary_dilation(w) & (t[..., 3] > 0) & (r.min(-1) > 60); t = t.copy(); t[w] = S["patch"][1][1] + (255,); P["torso"] = Part(t)
	b = P["head"].src.copy(); r = b[..., :3].astype(int)      # 뒤통수: 살색·수염·얼굴을 두건·머리카락·투구 색으로 덮는다
	face = (b[..., 3] > 0) & ((r[..., 0] > r[..., 2] + 55) | ((r.min(-1) > 170) & (name == "lisel")))
	if name == "lisel": face[:33] = False; face |= (b[..., 3] > 0) & (np.arange(96)[:, None] >= 34)
	if name == "borg": face[:31] = False
	c = {"borg": pal("23130d", "3a2116"), "lisel": pal("8c8ca6", "c4c4d6"), "ian": pal("2c2c34", "3a3a42")}[name]
	for y, x in zip(*np.nonzero(face)): b[y, x] = c[int(x % 4 > 0)] + (255,)
	if name == "ian":      # 화살통만 따로 (달릴 때 머리 뒤에 숨지 않게)
		o = im.copy(); o[~poly_mask([(35, 26), (41, 26), (42, 38), (38, 38)], 96)] = 0; P["quiver"] = Part(o)
	P["back"] = Part(b); return P


def cloth(d, root, a0, a1, L, ph, w0, w1, out, inn, edge=0.2):
	"""망토·머리채. a0→a1 로 휘며 흘러내리고 끝이 너덜거린다"""
	a0, a1 = math.radians(a0), math.radians(a1); n = 90; x, y = root
	for i in range(n + 1):
		u = i / n; th = a0 + (a1 - a0) * u + 0.30 * u * math.sin(u * 5.2 - ph); w = w0 + (w1 - w0) * min(1.0, u * 1.3); nx, ny = math.sin(th), -math.cos(th)
		for j in range(60):
			v = j / 59
			if u > 0.90 + 0.10 * math.sin(v * 9 + ph * 0.6) - 0.10 * v: continue
			s = math.sin(v * 13 + u * 2.4 - ph * 0.8)
			if v < edge: c = out[3] if v < edge * 0.5 else out[2]
			else: c = inn[3] if s > 0.62 and u > 0.35 else inn[2] if s > 0.1 else inn[1]
			px(d, x + nx * (v - 0.35) * w, y + ny * (v - 0.35) * w, c)
		x += math.cos(th) * L / n; y += math.sin(th) * L / n


def line(d, h, ang, a, b, r, c):
	t = math.radians(ang); limb(d, (h[0] + math.cos(t) * a, h[1] + math.sin(t) * a), (h[0] + math.cos(t) * b, h[1] + math.sin(t) * b), r, r, c)


def axe(d, h, ang, l, glow):
	"""긴 자루 + 양날 도끼. l 이 짧으면 날이 비스듬히 보인다"""
	t = math.radians(ang); cx, cy = math.cos(t), math.sin(t); nx, ny = -cy, cx; L = 27 * l
	lay(d, lambda o: line(o, h, ang, -9, L + 3, 1.15, WOOD))
	def blade(o):
		for i in range(-34, 35):
			for j in range(0, 27):
				s, v = i / 34, j / 26      # v 0 = 자루, 1 = 날 끝. 날 끝으로 갈수록 넓게 벌어진 초승달
				for side in (1, -1):
					dep = (10.5 if side > 0 else 7.0) * (0.55 + 0.45 * l); q = v * dep * (1 - 0.18 * s * s); al = s * (2.6 + 6.4 * v ** 1.5)
					edge = v > 0.80
					c = IRON[3] if edge else IRON[2] if v > 0.42 and s * side < 0.35 else IRON[1]
					if glow > 0.6 and edge: c = (255, 214, 140)
					px(o, h[0] + cx * (L - 2 + al) + nx * side * (q + 1), h[1] + cy * (L - 2 + al) + ny * side * (q + 1), c)
	lay(d, blade); lay(d, lambda o: line(o, h, ang, L - 5, L + 1, 1.3, IRON), False)


def staff(d, h, ang, l, glow):
	t = math.radians(ang); L = 21 * l; c = (h[0] + math.cos(t) * (L + 5), h[1] + math.sin(t) * (L + 5))
	wood = pal("1c1226", "2e1f3a", "432e52", "5a4070")
	lay(d, lambda o: line(o, h, ang, -17, L, 0.9, wood)); lay(d, lambda o: line(o, h, ang, L - 1, L + 2, 2.2, wood))
	r = 4.2 + glow * 0.8
	for y in range(int(c[1] - 9), int(c[1] + 10)):      # 바깥 빛은 몸을 가리지 않게 반투명으로
		for x in range(int(c[0] - 9), int(c[0] + 10)):
			if not (0 <= x < W and 0 <= y < H): continue
			q = math.hypot(x + 0.5 - c[0], y + 0.5 - c[1])
			if q <= r: d[y, x] = ((230, 255, 255) if math.hypot(x - c[0] + 1.8, y - c[1] + 2.0) < 1.7 else (90, 232, 255) if q < r - 1.1 else (62, 170, 240)) + (255,)
			elif q <= r + 2.4:
				b = d[y, x]; k = 0.45
				d[y, x] = (tuple(int(b[i] * (1 - k) + (96, 150, 230)[i] * k) for i in range(3)) + (255,)) if b[3] else (96, 150, 230, 150)


def dagger(d, h, ang, l, glow):
	t = math.radians(ang); cx, cy = math.cos(t), math.sin(t); nx, ny = -cy, cx
	if ny > 0: nx, ny = -nx, -ny
	def f(o):
		line(o, h, ang, -3.5, 1, 0.9, WOOD); L = 15 * l
		for i in range(-6, 7): px(o, h[0] + cx * 2 + nx * i * 0.4, h[1] + cy * 2 + ny * i * 0.4, IRON[1])
		for i in range(int(L * 3)):
			q = 2.6 + i / 3; k = i / (L * 3); w = 1.0 if k < 0.75 else 0.4
			px(o, h[0] + cx * q - nx * w * 0.6, h[1] + cy * q - ny * w * 0.6, IRON[2]); px(o, h[0] + cx * q + nx * w * 0.6, h[1] + cy * q + ny * w * 0.6, IRON[3] if glow < 0.6 else (190, 240, 255))
	lay(d, f)


def arm(d, S, sh, hand, far):
	k = lambda c: [c[0], c[0], c[1], c[2]] if far else c; r0, r1, r2, r3 = S["ar"]
	el, hand = min((bend2(sh, hand, S["upper"], S["fore"], s) for s in (1, -1)), key=lambda e: e[0][0] - e[0][1])
	lay(d, lambda o: limb(o, sh, el, r0, r1, k(S["arm"]))); lay(d, lambda o: limb(o, el, hand, r2, r3, k(S["fore_c"])))
	return hand


def frame(name, S, P, k):
	p = dict(A.BASE); p.update(k); d = np.zeros((H, W, 4), np.uint8); dy = S["hip0"] + 28; at = lambda x, y: (CX + x, FY + y)
	leg_k = (S["thigh"] + S["shin"]) / 26.5
	hip = at(p["hx"], S["hip0"] + (p["hy"] + 28) * leg_k); back = p["turn"] > 0.5; hx0, hy0 = S["hip"]
	M = T(hip[0] - hx0, hip[1] - hy0) @ R(p["lean"], S["hip"])
	flip = lambda c: np.array([[-1, 0, c * 2], [0, 1, 0], [0, 0, 1]], float)
	if back: M = M @ flip(hx0)
	pt = lambda q: tuple((M @ np.array([q[0], q[1], 1.0]))[:2])
	near, far, neck = pt(S["near"]), pt(S["far"]), pt(S["neck"])
	Hm = T(round(neck[0] - S["neck"][0]), round(neck[1] - S["neck"][1])) @ R(p["head"], S["neck"])
	if back: Hm = Hm @ flip(S["neck"][0])
	drop = dy + (p["hy"] + 28) * (leg_k - 1); hand, off = at(p["sx"], p["sy"] + drop), at(p["ox"], p["oy"] + drop); a = math.radians(p["a"])
	hand = bend2(near, hand, S["upper"], S["fore"], 1)[1]; two = p["two"] > 0.5; oa = p["oa"]
	if two and name == "ian": off, oa, two = (hand[0] + 2.5, hand[1] + 2.5), p["a"] + 62, False      # 두 단검을 엇갈려 세운다
	elif two: g = 7.0 if name == "borg" else -6.0; off = (hand[0] + math.cos(a) * g, hand[1] + math.sin(a) * g)
	wp = {"borg": axe, "lisel": staff, "ian": dagger}[name]; weapon = lambda: wp(d, hand, p["a"], p["l"], p["glow"])
	fist = lambda q, fr: lay(d, lambda o: limb(o, q, (q[0] + 0.1, q[1]), 2.3 if name == "borg" else 1.9, 2.3 if name == "borg" else 1.9, [S["hand"][0]] + S["hand"][:3] if fr else S["hand"]))
	cape = lambda r: lay(d, lambda o: cloth(o, r, p["ca"], p["cb"], p["cl"] * S["cl"], p["cw"], *S["cw"], *S["cape"]))
	hair = lambda: name == "lisel" and lay(d, lambda o: cloth(o, (neck[0] - 3, neck[1] - 1) if not back else (neck[0], neck[1] - 1), p["ca"] + 6, p["cb"] + 18, 19, p["cw"] + 1, 4, 6, pal("8c8ca6", "a8a8c0", "c4c4d6", "dedeea"), pal("8c8ca6", "a0a0b8", "bcbcd0", "e6e6f0")))
	high = hand[1] < near[1] - 7
	def far_arm():
		q = arm(d, S, far, off, True)
		if name == "ian": dagger(d, q, oa, 1.0, p["glow"])
		return q
	if not back: cape(pt(S["root"])); hair()
	if p.get("qv"): lay(d, lambda o: P["quiver"].draw(o, M @ R(p["qv"], (40, 40))))
	if p["behind"] > 0.5: weapon()
	if not two: fist(far_arm(), True)
	over = p["over"] > 0.5
	LS = dict(thigh=S["leg"], shin=S["shinc"], knee=S["knee"], boot=S["boot"], trim=None, w=S["lw"], lt=S["thigh"], ls=S["shin"]); sd = -1 if back else 1
	leg = lambda hx1, q, fr: A.leg(d, (hip[0] + hx1 * sd, hip[1]), q, fr, p["toe"], sd, LS, INK)
	if not over: leg(2.5, at(p["fx"], p["fy"]), True)
	leg(-2, at(p["bx"], p["by"]), False)
	if over: leg(2.5, at(p["fx"], p["fy"]), False)
	lay(d, lambda o: P["torso"].draw(o, M))
	if back: cape(pt((S["hip"][0], S["root"][1])))
	if high:
		if two: arm(d, S, far, off, True)
		arm(d, S, near, hand, False)
	lay(d, lambda o: P["back" if back else "head"].draw(o, Hm))
	if back: hair()
	if two and not high: arm(d, S, far, off, True)
	if p["behind"] <= 0.5: weapon()
	if two: fist(off, True)
	if not high: arm(d, S, near, hand, False)
	if "pad" in P: lay(d, lambda o: P["pad"].draw(o, M))
	fist(hand, False)
	if 0.5 < p["spin"] < 359.5:
		o = np.zeros_like(d); Part(d).draw(o, R(p["spin"], at(1, -30))); d = o
	if p["mir"] > 0.5:
		o = np.zeros_like(d); c = int(round(2 * (CX + p["hx"]))); xs = np.arange(W); ok = (c - xs >= 0) & (c - xs < W); o[:, xs[ok]] = d[:, c - xs[ok]]; d = o
	return d


def put(rows, r, **k):
	for f in rows[r]: f.update(k)


def rows_borg():
	S = A.sheet(); row = lambda i: play(S[i]) if isinstance(S[i][0], tuple) else S[i]; o = [[dict(f) for f in row(i)] for i in range(13)]
	o[0], o[1] = o[1], play([      # 1타 머리 위에서 내려찍기, 2타 몸을 틀어 온몸으로 가로 휘두르기 (마무리)
		(0, dict(two=1, sx=4, sy=-28, a=130, hy=-26, lean=-2, bx=-7)),
		(2, dict(hx=-4, hy=-23, lean=-10, sx=-10, sy=-33, a=190, behind=1, fx=7, bx=-11, ca=112, cb=118)),
		(4, dict(hx=-5, hy=-21.5, lean=-13, sx=-13, sy=-35, a=200, fx=9, bx=-12, cw=1)),
		(5, dict(hx=0, hy=-22, lean=0, sx=2, sy=-28, a=118, l=0.8, behind=0, fx=13, ca=128, cb=150, cw=2)),
		(6, dict(hx=5, hy=-22, lean=11, sx=14, sy=-29, a=36, l=0.95, ca=145, cb=178)),
		(7, dict(hx=8, hy=-21.5, lean=16, sx=21, sy=-33, a=2, l=1, fx=17, bx=-13, ca=156, cb=196, cw=3)),
		(9, dict(hx=9, hy=-21, lean=16, sx=17, sy=-40, a=-40, l=0.95, ca=162, cb=200, cw=4)),
		(11, dict(hx=8, lean=10, sx=9, sy=-44, a=-95, l=0.9, ca=148, cb=166, cw=5)),
		(15, dict(hx=2, hy=-26, lean=2, sx=11, sy=-30, a=-24, l=1, fx=9, bx=-7, ca=122, cb=132, cw=6.3))])
	put(o, 3, two=1); put(o, 2, two=1)
	for f in o[10] + o[11] + o[12]:      # 공중에서는 도끼를 뒤로 늘어뜨려 얼굴을 가리지 않는다
		f["sx"] = min(f["sx"], 0) - 1; f["a"] = 158 + (f["a"] - 158) * 0.4
	for f in o[11][11:]: f.update(sx=8, sy=-25, a=-24, two=1, behind=0)
	return o


def rows_lisel():
	o = [[dict(f) for f in r] for r in A.sheet()]
	o[0] = play([      # 1타 지팡이를 당겼다가 구슬을 앞으로 내밀어 쏘기
		(0, dict(sx=6, sy=-32, a=-70, hy=-27.5, ox=6, oy=-26)),
		(2, dict(hx=-2, hy=-25.5, lean=-5, sx=-3, sy=-32, a=-28, ox=9, oy=-34, fx=6, bx=-8, ca=114, cb=120, cw=1)),
		(4, dict(hx=-3, hy=-25, lean=-7, sx=-6, sy=-31, a=-14, glow=1, fx=8)),
		(5, dict(hx=4, hy=-25, lean=8, sx=14, sy=-35, a=-6, fx=12, ox=-6, oy=-32, ca=134, cb=160, cw=2)),
		(7, dict(hx=6, hy=-24, lean=11, sx=18, sy=-36, a=-4, fx=14, bx=-9, ox=-10, oy=-34, ca=146, cb=178, cw=3)),
		(10, dict(sx=16, sy=-37, a=-12, lean=8, glow=0.4, ca=138, cb=156, cw=4)),
		(15, dict(hx=1, hy=-27, lean=1, sx=9, sy=-32, a=-72, glow=0, fx=7, bx=-6, ox=-5, oy=-24, ca=120, cb=130, cw=6))])
	o[1] = play([      # 2타 머리 위로 들어 올렸다가 앞으로 내려 쏘기
		(0, dict(sx=8, sy=-36, a=-84, hy=-28)),
		(2, dict(hx=-1, hy=-28.5, lean=-6, head=-5, sx=4, sy=-51, a=-98, ox=-8, oy=-28, ca=108, cb=100, cw=1)),
		(4, dict(hx=-2, hy=-29, lean=-8, head=-7, sx=1, sy=-53, a=-122, glow=1, fx=6, bx=-6)),
		(5, dict(hx=3, hy=-26, lean=4, head=0, sx=15, sy=-46, a=-46, fx=11, ca=126, cb=150, cw=2)),
		(7, dict(hx=5, hy=-23.5, lean=13, head=4, sx=18, sy=-33, a=8, fx=14, bx=-9, ox=-9, oy=-32, ca=148, cb=184, cw=3)),
		(10, dict(sx=17, sy=-32, a=12, glow=0.4, ca=140, cb=160, cw=4)),
		(15, dict(hx=1, hy=-27, lean=1, head=0, sx=9, sy=-32, a=-72, glow=0, fx=7, bx=-6, ox=-5, oy=-24, ca=120, cb=130, cw=6))])
	for f in o[2]: f["glow"] = 1.0
	for f in o[3]: f["glow"] = 0.8
	for r, cut in ((10, 16), (11, 11), (12, 16)):      # 공중에서는 지팡이를 비껴 들고 난다
		for i, f in enumerate(o[r]):
			if i < cut: f.update(sx=8 if r != 12 else 5, sy=f["hy"] - 6, a=-52 if r != 12 else -20, behind=0, two=0)
			else: f.update(sx=9, sy=-32, a=-72, behind=0)
	put(o, 9, sy=-31)
	return o


def run_ian(n=COLS):
	"""달리기: 몸을 앞으로 깊이 숙이고 보폭을 크게. 두 발이 다 뜨는 순간이 있고, 단검 든 두 팔은 다리와 엇갈려 앞뒤로 젓는다"""
	#      (때 0~1, 발 x, 발 y): 0 앞발 딛기 → 0.36 뒤로 차기 → 뒤꿈치 걷어 올리기 → 무릎 앞으로 → 다시 딛기
	foot = [(0, 10, 0), (0.18, -3, 0), (0.36, -16, 0), (0.48, -20, -8), (0.60, -12, -13), (0.72, 0, -12), (0.84, 11, -9), (0.93, 14, -4), (1, 10, 0)]
	ts = [q[0] for q in foot]; at = lambda u, i: float(np.interp(u % 1.0, ts, [q[i] for q in foot])); out = []
	for i in range(n):
		u = i / n; w = 2 * math.pi * u; s = math.cos(w); f = dict(A.BASE)      # u 0 = 가까운 발이 앞에 닿는 순간
		up = 1.6 * math.cos(2 * w - 2 * math.pi * 0.88)      # 두 발이 뜰 때 몸이 가장 높다 (한 바퀴에 두 번)
		f.update(hx=-1, hy=-25.5 - up, lean=35, head=-2, bx=at(u, 1), by=at(u, 2), fx=at(u + 0.5, 1), fy=at(u + 0.5, 2),
			sx=3 - 11 * s, sy=-29 - 3.0 * abs(s) - up * 0.5, a=52 + 50 * s, ox=8 + 11 * s, oy=-30 - 3.0 * abs(s) - up * 0.5, oa=52 - 50 * s,
			qv=-48, ca=168, cb=184 + 5 * math.sin(w), cl=30, cw=w * 2)
		out.append(f)
	return out


def rows_ian():
	o = [[dict(f) for f in r] for r in A.sheet()]
	o.append([dict(f) for f in o[2]])      # 13: 4타 회전 베기
	low = dict(hy=-24, fx=9, bx=-9)
	o[0] = play([      # 1타 오른손 가로 베기
		(0, dict(low, sx=-4, sy=-30, a=150, ox=9, oy=-30, oa=-30, lean=2)),
		(3, dict(hx=-3, lean=-6, sx=-13, sy=-34, a=192, behind=1, ox=11, oy=-31, ca=112, cb=116)),
		(5, dict(hx=3, lean=8, sx=6, sy=-31, a=60, behind=0, ox=4, oy=-28, fx=12, ca=134, cb=160, cw=1)),
		(6, dict(hx=6, hy=-23, lean=14, sx=18, sy=-35, a=10, ox=-5, oy=-27, oa=150, fx=15, ca=150, cb=186, cw=2)),
		(9, dict(hx=7, lean=15, sx=19, sy=-39, a=-22, ox=-9, oy=-29, oa=165, ca=156, cb=190, cw=3)),
		(15, dict(hx=3, hy=-24, lean=6, sx=6, sy=-40, a=-70, ox=-9, oy=-30, oa=176, fx=11, ca=134, cb=146, cw=5))])
	o[1] = play([      # 2타 왼손이 따라 들어가 내려 베기
		(0, dict(low, hx=2, lean=4, sx=8, sy=-34, a=-30, ox=-7, oy=-32, oa=178)),
		(3, dict(hx=1, lean=0, sx=5, sy=-27, a=20, ox=4, oy=-52, oa=-112, fx=10, ca=122, cb=126)),
		(5, dict(hx=5, lean=10, sx=-3, sy=-26, a=140, ox=17, oy=-46, oa=-40, fx=13, ca=138, cb=162, cw=1)),
		(6, dict(hx=7, hy=-22.5, lean=16, sx=-8, sy=-27, a=160, ox=21, oy=-34, oa=12, fx=16, bx=-10, ca=152, cb=190, cw=2)),
		(9, dict(hx=8, lean=18, sx=-10, sy=-28, a=168, ox=18, oy=-25, oa=46, ca=158, cb=192, cw=3)),
		(15, dict(hx=4, hy=-24, lean=8, sx=-9, sy=-28, a=170, ox=10, oy=-26, oa=40, fx=11, ca=136, cb=148, cw=5))])
	o[2] = play([      # 3타 두 단검을 모아 파고드는 찌르기
		(0, dict(low, hx=0, lean=2, sx=-8, sy=-28, a=20, ox=-3, oy=-30, oa=10)),
		(3, dict(hx=-3, hy=-21.5, lean=-2, sx=-11, sy=-31, a=4, ox=-6, oy=-33, oa=2, behind=1, ca=116, cb=112)),
		(5, dict(hx=5, hy=-22, lean=16, sx=12, sy=-33, a=2, ox=15, oy=-36, oa=0, behind=0, fx=15, bx=-11, ca=150, cb=180, cw=1)),
		(6, dict(hx=9, hy=-20, lean=24, sx=23, sy=-32, a=2, ox=25, oy=-35, oa=-2, fx=19, bx=-14, ca=164, cb=196, cw=2)),
		(9, dict(hx=10, lean=25, sx=24, sy=-32, a=0, ox=26, oy=-35, cw=3)),
		(15, dict(hx=4, hy=-24, lean=8, sx=9, sy=-28, a=28, ox=11, oy=-31, oa=-10, fx=11, bx=-9, ca=136, cb=146, cw=5))])
	for r in (3, 10, 11, 12, 13):      # 왼손 단검은 손이 가는 쪽으로
		for f in o[r]: f["oa"] = math.degrees(math.atan2(f["oy"] + 41, f["ox"] - 4)) * 0.6
	for f in o[13]: f["oa"] = f["a"] + 180
	o.append(run_ian())      # 14: 달리기
	return o


def main():
	for name in sys.argv[1:] or ["borg", "lisel", "ian"]:
		S = SPEC[name]; P = load(S, name); rows = {"borg": rows_borg, "lisel": rows_lisel, "ian": rows_ian}[name]()
		o = np.zeros((H * len(rows), W * COLS, 4), np.uint8)
		for r, row in enumerate(rows):
			for c, k in enumerate(row):
				f = frame(name, S, P, k); o[r * H:(r + 1) * H, c * W:(c + 1) * W] = f
				if f[0, :, 3].any() or f[:, 0, 3].any() or f[:, -1, 3].any(): print("잘림", name, r, c)
		Image.fromarray(o).save(os.path.join(HD, "player_%s_act.png" % name)); print(name, o.shape)


if __name__ == "__main__":
	main()
