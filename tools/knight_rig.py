#!/usr/bin/env python3
"""문지기 기사(knight) 시트를 관절 인형처럼 움직여 새로 만든다.

쓰는 법:  python3 tools/knight_rig.py [미리보기 폴더]

기준 그림 tools/hd_src/boss/knight/base.png 에서 머리·몸통·방패·정강이·발·망토를 자르고, 팔·허벅지·검은 새로 그린다.
손과 발의 자리를 정하면 팔꿈치와 무릎은 저절로 굽는다(두 마디 계산). 디딘 발은 바닥에서 미끄러지지 않는다.

시트 assets/sprites/hd/boss_knight.png: 256x288칸 16열 11행, 발은 칸 위에서 198 (boss.gd KNIGHT_* 와 같아야 함)
  0 서기 · 1 걷기
  2 내려찍기 · 3 돌진 · 4 가로 베기 · 6 검 꽂기(쇠창살) · 7 올려 베기   (예고 8 + 타격 8. 돌진은 9~12 가 달리는 고리, 검 꽂기는 12~15 가 버티는 고리)
  5 방패 들기 8 + 포효 8
  8 거두기: 내려찍기 8 + 돌진 8 · 9 거두기: 가로 베기 8 + 검 꽂기 8 · 10 거두기: 올려 베기 8 + (빈칸)
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boss_rig import CELL, OUT, SRC, T, R, Part, biggest, cut, hx, outline, poly_mask, shape

COLS, ROWS = 16, 11
TALL, FOOT = 288, 198             # 치켜든 검이 잘리지 않게 칸이 위로 32 더 높다 (boss.gd 가 그만큼 올려 그린다)
OX, OY = 64, FOOT - 121          # 기준 그림 좌표 → 칸 좌표
INK = hx("0a0912")
ST = [hx("0a0912"), hx("020b36"), hx("343152"), hx("6d7281"), hx("9da0ae"), hx("d5d3e1"), hx("f8f6f3")]
RED = [hx("26060e"), hx("4a0510"), hx("800a1c"), hx("c01a38")]
SH_S, SH_G = (80.5, 39.0), (59.0, 37.0)     # 검 든 어깨(먼 쪽) · 방패 든 어깨(가까운 쪽)
HIP_N, HIP_F = (66.0, 69.0), (78.0, 68.0)   # 가까운 다리 · 먼 다리
ANK_N, ANK_F = (66.5, 113.0), (80.0, 111.0)
ARM, THIGH, SHIN = 17.0, 23.0, 21.5


def dim(a, k=0.78):
	o = a.copy(); o[..., :3] = (o[..., :3] * k).astype(np.uint8); return o


def plate(w0, w1, y0, y1, bands=(), cx=64.0):
	"""세로로 선 쇠 마디. bands = 밝은 테두리가 지나는 높이"""
	def f(x, y):
		if not y0 - w0 * 0.7 <= y <= y1 + w1 * 0.6: return None
		q = min(1.0, max(0.0, (y - y0) / (y1 - y0))); w = w0 + (w1 - w0) * q
		if y < y0: w *= math.sqrt(max(0.0, 1 - ((y0 - y) / (w0 * 0.7)) ** 2))
		if y > y1: w *= math.sqrt(max(0.0, 1 - ((y - y1) / (w1 * 0.6)) ** 2))
		u = (x - cx) / max(w, 0.1)
		if abs(u) > 1: return None
		for b in bands:
			if b <= y < b + 1: return ST[5 if u < 0.2 else 4]
			if b + 1 <= y < b + 2: return ST[0]
		return ST[2 if u < -0.62 else 4 if u < -0.2 else 3 if u < 0.2 else 2 if u < 0.6 else 1]
	return shape(f, col=INK)


def fist():
	"""자루를 쥔 쇠장갑. 가운데 (64, 64), 검과 함께 돈다"""
	def f(x, y):
		u, v = x - 64, y - 64
		if abs(u) > 4.6 or abs(v) > 4.6 or abs(u) + abs(v) > 7.4: return None
		if v > 1.5: return ST[1]
		return ST[5 if v < -2.5 else 3 if int(u + 10) % 3 else 2]
	return shape(f, col=INK)


BLADE = 50.0
def sword():
	"""쥔 점 (64, 64), 날은 오른쪽(+x). 끝이 살짝 휜 기준 그림의 검을 그대로 크게"""
	def f(x, y):
		u, v = x - 64, y - 64
		if -13 <= u < -10 and abs(v) < 2.6: return ST[5 if v < 0 else 3]            # 자루 끝
		if -10 <= u < 5 and abs(v) < 1.8: return ST[2] if int(u + 20) % 4 < 2 else hx("5a1420")
		if 5 <= u < 8.4 and abs(v) < 9.2 - abs(u - 6.7): return ST[6 if v < -3 else 5 if v < 3 else 4]
		if 8.4 <= u <= 8.4 + BLADE:
			q = (u - 8.4) / BLADE; bend = -5.0 * q * q; w = 3.4 + 1.5 * math.sin(min(1.0, q * 1.25) * math.pi * 0.62)
			top, bot = bend - w, bend + w
			if q > 0.8: top += (q - 0.8) * 5 * 1.4; bot -= (q - 0.8) / 0.2 * (2 * w - 1.6)
			if not top <= v <= bot: return None
			k = (v - top) / max(bot - top, 0.1)
			return ST[6] if k < 0.2 else ST[5] if k < 0.42 else ST[3] if k < 0.58 else ST[4] if k < 0.8 else ST[2]
		return None
	return shape(f, col=INK)


def ik(a, b, l0, l1, side):
	"""a → 가운데 마디 → b. side: 마디가 꺾이는 쪽. 닿지 않으면 b 를 당긴다"""
	a, b = np.array(a, float), np.array(b, float); v = b - a; d = math.hypot(*v); u = v / max(d, 1e-6)
	d = min(max(d, abs(l0 - l1) + 4.0), l0 + l1 - 0.3); b = a + u * d
	k = (l0 * l0 - l1 * l1 + d * d) / (2 * d); h = math.sqrt(max(0.0, l0 * l0 - k * k))
	return a + u * k + np.array([-u[1], u[0]]) * h * side, b


def ang(a, b): return math.degrees(math.atan2(-(b[0] - a[0]), b[1] - a[1]))   # 아래 = 0
def polar(o, deg, r): return (o[0] + math.cos(math.radians(deg)) * r, o[1] + math.sin(math.radians(deg)) * r)
def at(M, p): return tuple((M @ np.array([p[0], p[1], 1.0]))[:2])


class Knight:
	def __init__(self):
		a = np.array(Image.open(os.path.join(SRC, "knight", "base.png")).convert("RGBA"))
		a = np.where(a[..., 3:] > 127, a, 0).astype(np.uint8)
		red = (a[..., 0].astype(int) > a[..., 2].astype(int) + 25)
		P = poly_mask
		shield = P([(46, 59), (60, 55), (62, 56), (74, 60), (73, 78), (70, 90), (64.6, 95.4), (56, 88), (50, 78)])
		self.shield = Part(outline(biggest(cut(a, shield)), INK))
		pad = P([(51, 32), (55, 27), (63, 27), (68, 31), (72, 36), (71, 41), (65, 42), (64, 46), (52, 46), (51, 42)]) & ~red
		self.pad = Part(outline(biggest(cut(a, pad)), INK)); self.padF = Part(dim(self.pad.src, 0.72))
		self.head = Part(outline(biggest(cut(a, P([(64, 4), (81, 4), (84, 14), (84.5, 25), (80, 30.5), (74, 29.5), (72, 26), (66, 23), (64, 12)]))), INK))
		scarf = cut(a, P([(56, 21), (66, 21), (73, 26), (82, 29), (84, 34), (82, 45), (76, 41), (70, 32), (62, 27), (54, 27)]) & (red | (a[..., :3].max(-1) < 50)))
		self.scarf = Part(outline(biggest(scarf), INK))
		# 몸통: 팔과 방패에 가렸던 곳을 어두운 갑옷으로 채우고 원래 그림을 얹는다
		im = Image.new("RGBA", (128, 128)); d = ImageDraw.Draw(im)
		d.polygon([(55, 30), (68, 24), (80, 30), (85, 38), (84, 50), (81, 60), (62, 60), (58, 48)], fill=ST[1] + (255,))
		d.polygon([(57, 32), (67, 32), (67, 48), (61, 50)], fill=ST[2] + (255,)); d.line((60, 36, 62, 48), fill=ST[3] + (255,)); d.line((59, 49, 68, 52), fill=ST[4] + (255,))
		d.rectangle((62, 51, 78, 54), fill=RED[1] + (255,)); d.line((62, 51, 78, 51), fill=RED[3] + (255,))
		q = np.array(im); t = cut(a, P([(66, 30), (84, 33), (84, 55), (62, 57), (62, 51), (66, 50)]) & ~P([(50, 26), (72, 26), (72, 42), (64, 46), (50, 46)])); m = t[..., 3] > 0; q[m] = t[m]
		self.torso = Part(outline(q, INK))
		im = Image.new("RGBA", (128, 128)); d = ImageDraw.Draw(im)
		d.polygon([(60, 55), (84, 55), (87, 70), (80, 76), (68, 77), (58, 72)], fill=ST[1] + (255,))
		for x0, x1, y in ((60, 72, 64), (59, 72, 70), (78, 86, 64), (79, 87, 70)): d.line((x0, y, x1, y), fill=ST[3] + (255,)); d.line((x0, y + 1, x1, y + 1), fill=ST[0] + (255,))
		q = np.array(im); t = cut(a, P([(62, 55), (86, 55), (86, 63), (62, 63)])); m = t[..., 3] > 0; q[m] = t[m]
		for y, col in ((57, ST[5]), (58, ST[3]), (59, ST[2]), (60, ST[0])): q[y, 61:73] = col + (255,)   # 방패에 가렸던 허리띠
		self.pelvis = Part(outline(q, INK))
		def cloth(x, y):   # 앞치마 천
			w = 3.6 + (y - 62) * 0.09
			if not 62 <= y < 84 - abs(x - 79) * 0.9 or abs(x - 79) > w: return None
			return RED[3 if -1.5 < x - 79 < 0.6 else 2 if x < 81 else 1]
		self.tab = Part(shape(cloth, col=INK))
		def leg(knee, shin, boot, src=a):
			s = cut(src, P(shin)); b = cut(src, P(boot)); k = cut(src, P(knee)); m = k[..., 3] > 0; s[m] = k[m]
			for z in (s, b): z[red & (z[..., 3] > 0)] = 0
			return Part(outline(biggest(s), INK)), Part(outline(biggest(b), INK))
		self.shN, self.ftN = leg([(66, 88), (71, 87), (75, 90), (74.5, 97), (71, 99), (65, 98)], [(60, 95), (71, 95), (69, 115), (60, 115)], [(60, 115), (63, 112), (70, 112), (74, 118), (73.5, 121), (60, 121)])
		self.shF, self.ftF = leg([(77, 92), (82, 87), (87.5, 87), (87.5, 96), (84, 99), (77, 97)], [(72, 95), (84, 95), (82, 114), (73, 114)], [(74, 113), (77, 111), (83, 111), (88, 117), (88, 119), (75, 119)])
		self.th = Part(plate(7.0, 5.6, 64, 64 + THIGH, (76, 82))); self.thF = Part(dim(self.th.src))
		self.up = Part(plate(5.6, 4.8, 64, 64 + ARM, (75,))); self.upF = Part(dim(self.up.src))
		self.fo = Part(plate(5.4, 4.2, 64, 64 + ARM, (66, 75))); self.foF = Part(dim(self.fo.src, 0.9))
		self.fist = Part(fist()); self.sword = Part(sword())
		self.cape = self.cut_cape(a, red)

	@staticmethod
	def cut_cape(a, red):
		"""등 뒤 망토. 방패와 팔에 가렸던 안감은 어두운 주름으로 채운다"""
		c = cut(a, poly_mask([(62, 21), (62, 26), (54, 29), (51, 36), (50, 46), (47, 58), (48, 72), (52, 84), (58, 95), (58, 118), (54, 121.5), (4, 121.5), (4, 107), (20, 102), (34, 74), (44, 46), (50, 26)]))
		c[(~red) & (c[..., :3].max(-1) > 70)] = 0; c = biggest(c)
		for y in range(24, 120):
			xs = np.nonzero(c[y, :, 3])[0]
			if len(xs) == 0: continue
			for x in range(xs[0], 74 if y > 34 else 62):
				if c[y, x, 3]: continue
				v = math.sin((x - (74 - (y - 30) * 0.16)) * 0.9 + math.sin(y * 0.07) * 0.8)
				c[y, x] = (RED[1] if v > 0.62 else RED[0] if v > 0.1 else INK) + (255,)
		return outline(c, INK)

	def draw_cape(self, c, top, drift, lift, ph, amp):
		"""top = 어깨의 칸 좌표. 아래로 갈수록 몸보다 늦게 따라오고(drift), 달릴 때는 뒤로 떠오른다(lift)"""
		x0, y0 = top; ys = np.arange(CELL); bot = FOOT - lift; H = bot - y0
		o = np.zeros_like(c); xs = np.arange(CELL)
		for y in range(max(0, int(y0) - 6), int(bot)):
			q = (y - y0) / max(H, 1.0); sy = int(round(24 + q * 97))
			if not 0 <= sy < 121: continue
			qq = max(0.0, q); dx = drift * qq ** 1.5 + amp * qq * math.sin(ph - qq * 4.0)
			sx = np.round(xs - (x0 - 58) - dx).astype(int); ok = (sx >= 0) & (sx < 128); o[y, ok] = self.cape[sy, sx[ok]]
		outline(o, INK); m = o[..., 3] > 0; c[m] = o[m]

	def frame(self, k):
		g = lambda n: k[n]
		c = np.zeros((TALL, CELL, 4), np.uint8)
		root = T(OX + g("x"), OY + g("y")); tor = root @ R(g("lean"), (72, 64))
		def limb(p, a, b): p.draw(c, T(*a) @ R(ang(a, b), (0, 0)) @ T(-64, -64))
		def leg(hip, ank, fx, lift, fa, th, sh, ft, knee, thigh=THIGH):
			H = at(root, hip); A = (OX + ank[0] + fx, OY + ank[1] - lift)
			K, A2 = ik(H, A, THIGH, SHIN, -1)
			limb(th, H, K); sh.draw(c, T(*K) @ R(ang(K, A2) - knee[2], (0, 0)) @ T(-knee[0], -knee[1]))
			ft.draw(c, T(*A2) @ R(fa, (0, 0)) @ T(-ank[0], -ank[1]))
		S = at(tor, SH_S); G = at(tor, SH_G)
		def sword_arm():
			r = g("sr")
			while r > 6 and polar(polar(S, g("sa"), r), g("sw"), BLADE + 9)[1] > FOOT - 1 + g("dig"): r -= 0.5   # 칼끝이 바닥을 뚫지 않게 손을 당긴다
			E, H = ik(S, polar(S, g("sa"), r), ARM, ARM, 1)
			limb(self.upF, S, E)
			self.sword.draw(c, T(*H) @ R(g("sw"), (0, 0)) @ T(-64, -64))
			limb(self.foF, E, H); self.fist.draw(c, T(*H) @ R(g("sw"), (0, 0)) @ T(-64, -64))
			self.padF.draw(c, T(*S) @ R(max(-70, min(25, g("sa") - 70)) * 0.45, (0, 0)) @ np.diag([0.82, 0.82, 1.0]) @ T(-61, -35))
		front = g("front") > 0.5
		self.draw_cape(c, at(tor, (58, 24)), g("cx") - g("x") * 0.4, g("cl"), g("ph"), g("ca"))
		if not front: sword_arm()
		leg(HIP_F, ANK_F, g("ff"), g("ffl"), g("ffa"), self.thF, self.shF, self.ftF, (81, 92, 10))
		leg(HIP_N, ANK_N, g("fn"), g("fnl"), g("fna"), self.th, self.shN, self.ftN, (69, 92, 10))
		self.pelvis.draw(c, root @ R(g("lean") * 0.4, (72, 64)))
		self.tab.draw(c, root @ R(g("cx") * -0.35 + g("lean") * 0.2, (79, 62)))
		self.torso.draw(c, tor); self.head.draw(c, tor @ R(g("head"), (74, 27))); self.scarf.draw(c, tor)
		if front: sword_arm()
		h = polar(G, g("ga"), g("gr")); E, H = ik(G, h, ARM, ARM, 1)
		limb(self.up, G, E); limb(self.fo, E, H)
		self.shield.draw(c, T(*H) @ R(g("gt"), (0, 0)) @ T(-60, -69))
		self.pad.draw(c, tor @ R(max(-45, min(25, (g("ga") - 90) * 0.35)), (60, 34)))
		return c


BASE = dict(x=0, y=-1, lean=0, head=0, fn=-4, ff=4, fnl=0, ffl=0, fna=0, ffa=0, sa=68, sr=30, sw=-56, front=0, ga=92, gr=30, gt=0, cx=0, cl=0, ca=1.5, ph=0, dig=0)


def tween(keys, n):
	"""keys = [(칸 번호, {값}, 풀림)] → n장. 풀림: 'out' 빠르게 나가 천천히 멈춤, 'in' 천천히 나가 빨라짐, '' 고르게"""
	K = []
	for t, d, *e in keys: K.append((t, dict(K[-1][1] if K else BASE, **d), e[0] if e else "io"))
	out = []
	for i in range(n):
		j = max((j for j, k in enumerate(K) if k[0] <= i), default=0)
		if j == len(K) - 1: out.append(dict(K[j][1])); continue
		(t0, a, _), (t1, b, e) = K[j], K[j + 1]; u = (i - t0) / (t1 - t0)
		u = 1 - (1 - u) ** 2 if e == "out" else u * u if e == "in" else u if e == "" else u * u * (3 - 2 * u)
		o = {n: a[n] * (1 - u) + b[n] * u for n in a}; o["front"] = (a if u < 0.5 else b)["front"]; out.append(o)
	return out


def sheet_poses():
	s = lambda i, d=0.0, n=16: math.sin(math.tau * i / n - d)
	idle = [dict(BASE, y=-0.6 + 0.8 * s(i), lean=0.8 * s(i, 0.5), head=1.2 * s(i, 1.0), sr=30 - 0.8 * s(i), sw=-56 + 2.2 * s(i, 1.1), gr=30 - 0.8 * s(i), ph=math.tau * i / 16, ca=2.0) for i in range(16)]
	walk = []
	for i in range(16):
		p = math.tau * i / 16
		def foot(q):   # 앞 절반은 땅에 붙어 뒤로, 뒤 절반은 들어서 앞으로
			q %= math.tau
			if q < math.pi: return 19 - 38 * q / math.pi, 0.0, (-14 if q < 0.35 else 0) + (12 * max(0, q - 2.5) / 0.64)
			u = (q - math.pi) / math.pi; return -19 + 38 * (u * u * (3 - 2 * u)), 8 * math.sin(math.pi * u), 26 * (1 - u) - 14 * u
		(n, nl, na), (f, fl, fa) = foot(p), foot(p + math.pi)
		walk.append(dict(BASE, y=4.2 - 1.3 * math.cos(2 * p + 2.6), x=1, lean=4 + 1.2 * math.cos(2 * p), head=-3, fn=n + 4, fnl=nl, fna=na, ff=f - 3, ffl=fl, ffa=fa,
			sa=66 + 9 * math.sin(p + 0.6), sw=-50 + 5 * math.sin(p), ga=94 - 7 * math.sin(p + 0.6), gt=4 * math.sin(p), cx=-9 + 2 * math.cos(2 * p), cl=1, ca=3.0, ph=p))
	wide = dict(fn=-14, ff=9)
	# 내려찍기: 뒷발에 몸을 싣고 검을 머리 뒤로 → 앞발을 크게 디디며 바닥까지
	slamE = dict(x=20, y=14, lean=27, head=-14, fn=-16, ff=33, ffl=0, fna=16, fnl=4, ffa=0, sa=48, sr=33, sw=26, front=1, ga=118, gr=27, gt=22, cx=-10, cl=0)
	slam = tween([(-1, {}), (2, dict(wide, x=-2, y=3, lean=-2, sa=10, sr=26, sw=-80, cx=4), "out"), (5, dict(x=-8, y=5, lean=-11, head=6, sa=-78, sr=28, sw=-138, ga=70, gr=27, gt=-8, cx=8), "io"),
		(7, dict(x=-10, y=6, lean=-14, head=8, sa=-98, sr=27, sw=-158, ffl=5, ffa=-12, cx=9), "out")], 8)
	slam += tween([(0, dict(x=4, y=5, lean=4, head=0, fn=-15, ff=24, ffl=6, ffa=-10, sa=-52, sr=33, sw=-82, ga=95, gr=28, gt=6, cx=0)), (1, dict(x=14, y=9, lean=18, head=-8, ff=33, ffl=0, ffa=0, sa=4, sr=33.5, sw=-14, front=1, cx=-8, fna=10, fnl=2), ""),
		(2, slamE, ""), (3, dict(y=16, lean=30, sw=30), ""), (5, dict(y=13.5, lean=26, sw=25, cx=-3), "io"), (7, dict(y=14, lean=27, sw=26, cx=2), "io")], 8)
	slamR = tween([(-1, dict(slamE, cx=2)), (2, dict(x=12, y=9, lean=16, head=-6, sa=42, sr=30, sw=8, fna=8, fnl=2, ga=104, gr=28, gt=12, cx=3), "io"), (5, dict(x=4, y=4, lean=4, head=0, fn=-8, ff=12, ffl=4, fna=0, fnl=0, sa=60, sr=29, sw=-40, ga=94, gr=30, gt=2, cx=2, front=1), "io"), (8, dict(BASE, front=0), "out")], 8)
	# 돌진: 방패를 앞에 세우고 웅크렸다가 → 검을 창처럼 겨누고 내달린다
	run = dict(x=8, y=9, lean=24, head=-18, sa=20, sr=31, sw=-3, front=0, ga=42, gr=27, gt=-8, cx=-46, cl=22, ca=4)
	charge = tween([(-1, {}), (3, dict(wide, x=-3, y=6, lean=6, head=-3, sa=-30, sr=20, sw=-40, ga=60, gr=26, gt=-4, cx=4), "io"), (6, dict(x=-10, y=13, lean=14, head=-10, fn=-20, ff=12, sa=-140, sr=17, sw=-6, ga=38, gr=26, gt=-8, cx=9), "io"),
		(7, dict(x=-12, y=15, lean=16, head=-12, sa=-146, sr=19, sw=-4, cx=10), "out")], 8)
	charge += [dict(BASE, **dict(run, x=2, y=11, lean=22, fn=-26, fna=30, fnl=3, ff=26, ffl=5, ffa=-10, sa=0, sr=29, cx=-22, cl=8))]
	for i in range(4):
		p = math.tau * i / 4 + 0.5; n, f = math.cos(p), math.cos(p + math.pi)
		charge += [dict(BASE, **dict(run, y=9 - 2 * abs(math.sin(p)), fn=26 * n + 6, fnl=max(0, -math.sin(p)) * 15 + 1, fna=max(0, -n) * 40 - max(0, n) * 12, ff=26 * f, ffl=max(0, math.sin(p)) * 15 + 1, ffa=max(0, -f) * 40 - max(0, f) * 12, sw=-3 + 2 * math.sin(p), sr=31 + math.sin(p), ph=p, lean=24 + 2 * math.cos(2 * p)))]
	skid = dict(x=2, y=13, lean=2, head=-4, fn=-18, ff=34, fna=0, fnl=0, ffa=-16, ffl=0, sa=26, sr=30, sw=0, ga=64, gr=28, gt=-4, cx=-16, cl=6, front=0)
	charge += tween([(-1, dict(run, fn=-20, ff=30)), (1, skid, "out"), (2, dict(cx=4, cl=0), "")], 3)
	chargeR = tween([(-1, dict(run, fn=-20, ff=30)), (1, skid, "out"), (3, dict(x=0, y=11, lean=7, cx=14, cl=0, sa=36, sw=-8), "io"), (6, dict(x=0, y=4, lean=3, fn=-8, ff=12, ffa=0, ffl=3, sa=62, sw=-44, ga=88, gr=30, gt=0, cx=4), "io"), (8, dict(BASE), "out")], 8)
	# 가로 베기: 어깨 너머로 당겼다가 → 가슴 높이로 앞을 가로질러 몸 왼쪽 아래까지
	slashE = dict(x=13, y=9, lean=17, head=-10, fn=-18, ff=27, ffl=0, ffa=0, fna=12, fnl=3, sa=88, sr=27, sw=142, front=1, ga=140, gr=26, gt=26, cx=-8)
	slash = tween([(-1, {}), (3, dict(wide, x=-4, y=4, lean=-4, head=3, sa=-20, sr=22, sw=-120, ga=74, gr=27, gt=-6, cx=5), "io"), (6, dict(x=-9, y=7, lean=-9, head=6, sa=-150, sr=20, sw=-172, ga=52, gr=27, gt=-12, cx=8), "io"), (7, dict(x=-10, y=8, lean=-10, sr=21, sw=-176), "out")], 8)
	slash += tween([(0, dict(x=2, y=6, lean=3, head=0, fn=-16, ff=20, ffl=4, sa=-50, sr=30, sw=-88, ga=80, gr=27, cx=0)), (1, dict(x=10, y=8, lean=12, head=-6, ff=27, ffl=0, sa=2, sr=33.5, sw=-6, front=1, cx=-7, ga=112, gt=12), ""),
		(2, dict(x=12, lean=15, sa=42, sr=33, sw=62), ""), (3, slashE, ""), (4, dict(sa=94, sw=152, lean=19), "out"), (7, dict(sa=90, sw=145, lean=17, cx=2), "io")], 8)
	slashR = tween([(-1, dict(slashE, cx=2)), (3, dict(x=8, y=6, lean=9, head=-4, sa=72, sr=26, sw=78, ga=112, gr=28, gt=12, cx=5), "io"), (6, dict(x=3, y=3, lean=2, head=0, fn=-8, ff=11, ffl=4, fna=0, fnl=0, sa=64, sr=29, sw=-24, ga=94, gr=30, gt=2, cx=2), "io"), (8, dict(BASE), "out")], 8)
	# 올려 베기: 검을 몸 왼쪽 아래로 늘어뜨렸다가 → 바닥에서 하늘로 퍼 올린다
	riseE = dict(x=8, y=2, lean=-7, head=-4, fn=-18, ff=20, fna=20, fnl=5, ffl=0, ffa=0, sa=-68, sr=33, sw=-104, front=0, ga=112, gr=28, gt=14, cx=-6)
	rise = tween([(-1, {}), (3, dict(wide, x=-2, y=6, lean=7, head=-4, sa=84, sr=27, sw=40, ga=104, gr=28, gt=8, cx=3), "io"), (6, dict(x=-4, y=14, lean=18, head=-13, fn=-18, ff=12, sa=100, sr=26, sw=140, front=1, ga=132, gr=26, gt=22, cx=5), "io"), (7, dict(x=-5, y=15, lean=20, sa=104, sw=148), "out")], 8)
	rise += tween([(0, dict(x=4, y=13, lean=16, head=-10, fn=-17, ff=20, sa=70, sr=31, sw=84, front=1, ga=130, gr=26, gt=20, cx=0)), (1, dict(x=8, y=8, lean=7, sa=20, sr=33.5, sw=14, cx=-5), ""), (2, dict(y=4, lean=-2, sa=-26, sw=-48, front=0, fna=12, fnl=3, head=-6), ""), (3, riseE, ""), (4, dict(sa=-74, sw=-114, lean=-9), "out"), (7, dict(sa=-68, sw=-104, lean=-7, cx=3), "io")], 8)
	riseR = tween([(-1, dict(riseE, cx=3)), (3, dict(x=5, y=4, lean=-2, head=0, fna=6, fnl=1, sa=-20, sr=29, sw=-86, ga=100, gt=6, cx=4), "io"), (6, dict(x=1, y=3, lean=1, fn=-8, ff=10, ffl=3, fna=0, fnl=0, sa=52, sr=29, sw=-62, ga=93, gr=30, gt=1, cx=1), "io"), (8, dict(BASE), "out")], 8)
	# 검 꽂기: 검을 곧게 치켜들어 문을 부르고 → 칼끝을 발 앞 바닥에 박는다
	plantE = dict(dig=5, x=8, y=12, lean=13, head=-6, fn=-12, ff=20, ffl=0, sa=30, sr=24, sw=90, front=1, ga=118, gr=27, gt=18, cx=-6, cl=0)
	plant = tween([(-1, {}), (3, dict(wide, x=-1, y=2, lean=-2, head=-4, sa=-30, sr=27, sw=-86, ga=84, gt=-2, cx=2), "io"), (6, dict(x=-2, y=0, lean=-7, head=-12, sa=-76, sr=33, sw=-90, ga=112, gr=29, gt=12, cx=5), "out"), (7, dict(sa=-78, sr=33.5, y=-0.5), "out")], 8)
	plant += tween([(0, dict(x=3, y=3, lean=2, head=-6, fn=-12, ff=16, ffl=3, sa=-58, sr=31, sw=62, front=1, ga=106, gr=28, gt=10, cx=0)), (1, dict(x=7, y=9, lean=9, ff=20, ffl=0, sa=2, sr=27, sw=88), ""), (2, dict(plantE, y=14, lean=16), ""), (3, plantE, "out")], 4)
	plant += [dict(BASE, **dict(plantE, y=12 + 0.7 * s(i, 0, 4), lean=13 + 0.8 * s(i, 0.4, 4), cx=-14 + 2 * s(i, 0.5, 4), cl=5, ca=5, ph=math.tau * i / 4)) for i in range(4)]
	plantR = tween([(-1, dict(plantE, cx=-8, cl=2)), (3, dict(x=5, y=6, lean=5, head=-2, sa=20, sr=28, sw=70, ga=104, gr=28, gt=8, cx=3, cl=0), "io"), (6, dict(x=1, y=2, lean=0, head=0, fn=-7, ff=9, ffl=3, sa=58, sr=29, sw=-28, ga=94, gr=30, gt=1, cx=2), "io"), (8, dict(BASE, front=0), "out")], 8)
	# 방패 들기 + 포효
	guard = tween([(-1, {}), (3, dict(wide, x=1, y=8, lean=7, head=-3, fn=-16, ff=12, sa=-120, sr=17, sw=-16, ga=30, gr=27, gt=-6, cx=2), "out"), (4, dict(y=10, lean=9, ga=24, gr=28), "out")], 5)
	guard += [dict(guard[4], y=10 + v, sw=-16 + 2 * v, ph=v) for v in (0.6, 1.1, 0.6)]
	roar = tween([(-1, {}), (3, dict(wide, x=2, y=13, lean=20, head=10, sa=112, sr=24, sw=60, ga=104, gr=25, gt=14, cx=3), "io")], 4)
	roar += [dict(BASE, **dict(x=-3, y=3, lean=-13 + 0.8 * v, head=-18 + 2 * v, fn=-20, ff=16, sa=-36, sr=32, sw=-62 + 3 * v, ga=150, gr=31, gt=34, cx=-12 - 2 * v, cl=5, ca=5, ph=v * 2.0)) for v in (0, 1, 2, 1)]
	none = [None] * 8
	return [idle, walk, slam, charge, slash, guard + roar, plant, rise, slamR + chargeR, slashR + plantR, riseR + none]


def build():
	k = Knight(); return [[k.frame(p) if p else np.zeros((TALL, CELL, 4), np.uint8) for p in r] for r in sheet_poses()]


def main():
	rows = build(); sh = Image.new("RGBA", (CELL * COLS, TALL * ROWS))
	for y, r in enumerate(rows):
		assert len(r) == COLS, (y, len(r))
		for x, f in enumerate(r): sh.paste(Image.fromarray(f), (x * CELL, y * TALL))
	sh.save(os.path.join(OUT, "boss_knight.png")); print("시트 knight", sh.size)
	if len(sys.argv) > 1:   # 줄마다 살펴볼 그림
		for y, r in enumerate(rows):
			im = Image.new("RGBA", (8 * 220, 2 * 200), (84, 96, 110, 255))
			for x, f in enumerate(r):
				p = Image.fromarray(f).crop((36, 5, 256, 205)); im.alpha_composite(p, (x % 8 * 220, x // 8 * 200))
			im.save(os.path.join(sys.argv[1], "row%02d.png" % y))


if __name__ == "__main__":
	main()
