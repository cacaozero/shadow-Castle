#!/usr/bin/env python3
"""지하묘지 보스 망자의 묘지기(gravekeeper) 시트를 새로 그린다.

쓰는 법:  python3 tools/gravekeeper_rig.py [미리보기.png]

뼈·해골·수의·영혼 등불을 조각으로 그린 뒤(tools/boss_decor.py 붓) 관절을 움직여 프레임을 찍는다.
시트 assets/sprites/hd/boss_gravekeeper.png: 256칸 16열 6행, 발은 166 (tools/boss_rig.py 와 같은 규격)
  0 서기 · 1 기어 걷기 · 2 내려치기(boneslam) · 3 영혼 등불 들기(손 부르기·갈비뼈·소환) · 4 퍼 올려 던지기(뼈 비·독 안개) · 5 앞 8장은 서기, 뒤 8장은 포효
한 줄은 예고 0~7, 타격 8~12, 거두기 13~15 (boss.gd _rig_frame 이 고르는 순서)
"""
import math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boss_rig import Part, T, CELL, COLS, FOOT, save
from boss_decor import Art, ramp, IRON, GOLD

BONE = ramp("15110f", "3f362f", "6a5d4c", "978770", "c2b393", "eae0c0")
DARKB = ramp("0f0c0d", "2a2424", "463c35", "655849", "857661", "a49578")   # 먼 쪽 뼈
HORN = ramp("0b0710", "231832", "3b2a50", "584170", "7d6394", "ab93bd")
CLOTH = ramp("08060d", "16101f", "241a30", "352742", "4a3857", "655073")
MANTLE = ramp("0a060a", "24121c", "3c1c2a", "57293a", "75394a", "955264")
SOUL = [(10, 40, 30), (24, 92, 58), (52, 160, 88), (120, 226, 130), (206, 255, 190), (248, 255, 236)]


def rot(deg):
	c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
	return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], float)


def part(a): return Part(a.px)


# ---------------------------------------------------------------- 조각
def skull():
	a = Art(72, 72, 3)   # 목 붙는 점 (26, 52), 오른쪽 보기
	a.fill(a.limb([(44, 22), (52, 12), (50, 2)], 4.0, 1.0), HORN, 3, 0.08, 0.32)   # 먼 뿔
	cran = a.poly([(12, 34), (14, 22), (23, 14), (37, 13), (48, 20), (52, 30), (51, 38), (54, 45), (50, 51), (38, 52), (27, 48), (18, 46)])
	a.fill(cran, BONE, 8, 0.10, 0.52)
	
	a.fill(a.poly([(17, 38), (30, 41), (38, 44), (36, 49), (24, 47)]), BONE, 3, 0.05, 0.6)   # 광대
	for m in (a.poly([(30, 29), (42, 34), (43, 39), (37, 42), (31, 38)]), a.poly([(47, 34), (53, 30), (53, 37), (49, 40)]), a.poly([(45, 42), (48, 40), (50, 46), (46, 46)])):
		a.px[m, :3] = (10, 8, 10)
	a.fill(a.poly([(27, 25), (33, 24), (45, 31), (54, 27), (53, 31), (46, 36), (32, 30)]), BONE, 2.5, 0.05, 0.7)   # 안쪽으로 내려앉은 눈썹뼈
	a.fill(a.poly([(18, 33), (23, 30), (24, 36), (20, 38)]), BONE, 2, 0.0, 0.2, outline=False)   # 관자놀이
	a.fill(a.poly([(28, 45), (36, 46), (35, 51), (30, 50)]), BONE, 2, 0.0, 0.1, outline=False)   # 볼 그늘
	for x, h in ((34, 5), (37, 8), (40, 5), (43, 4), (46, 7), (49, 4)):   # 들쭉날쭉한 윗니
		a.fill(a.poly([(x, 48), (x + 3, 48), (x + 2, 49 + h), (x + 1, 49 + h)]), BONE, 1.5, 0.0, 0.8)
	a.line([(24, 15), (27, 21), (25, 25), (29, 30)], BONE[0])   # 금
	a.line([(25, 15), (28, 21)], BONE[5])
	a.fill(a.limb([(22, 22), (8, 16), (3, 4), (12, 0)], 5.5, 1.0), HORN, 5, 0.08, 0.5)   # 가까운 뿔
	for k in range(5):
		x, y = 19 - k * 3, 21 - k * 2 - (k * k) // 3
		a.line([(x, y - 3), (x - 1, y + 2)], HORN[1])
	return part(a)


def jaw():
	a = Art(44, 24, 4)   # 턱관절 (6, 6)
	a.fill(a.poly([(3, 3), (10, 2), (14, 11), (32, 12), (35, 18), (28, 22), (13, 20), (5, 13)]), BONE, 5, 0.08, 0.45)
	for x, h in ((14, 4), (17, 6), (20, 4), (23, 3), (26, 7), (29, 4)):
		a.fill(a.poly([(x, 13), (x + 3, 13), (x + 2, 12 - h), (x + 1, 12 - h)]), BONE, 1.5, 0.0, 0.75)
	return part(a)


def ribs_back():
	a = Art(80, 70, 5)
	m = a.poly([(16, 10), (44, 4), (62, 14), (62, 40), (50, 56), (30, 60), (15, 44)])
	a.fill(m, ramp("0a0a0e", "0f1014", "14181a", "1a2422", "203029", "28402f"), 9, 0.1, 0.3, outline=False)
	a.fill(a.limb([(20, 2), (15, 24), (20, 46), (32, 66)], 5, 4), DARKB, 4, 0.12, 0.45)   # 등뼈
	for k in range(7):
		y = 6 + k * 9
		a.line([(12, y), (22, y + 1)], DARKB[0])
	return part(a)


def ribs_front():
	a = Art(80, 70, 6)
	for k in range(5):   # 먼 쪽 짧은 갈비
		y = 13 + k * 9
		a.fill(a.limb([(50, y + 3), (62, y - 1), (66 - k, y - 7)], 2.0, 1.3), DARKB, 2, 0.05, 0.4)
	for k in range(5):   # 가까운 갈비: 등에서 가슴뼈로 휘어 내려온다
		y = 9 + k * 9
		a.fill(a.limb([(15 + k, y), (10 + k * 1.5, y + 8), (24 + k, y + 13), (49 - max(k - 3, 0) * 7, y + 6 + (k > 3) * 4)], 3.1, 2.3), BONE, 3, 0.10, 0.52)
	a.fill(a.limb([(50, 8), (53, 28), (47, 48)], 3.6, 2.2), BONE, 3, 0.1, 0.6)   # 가슴뼈
	a.fill(a.limb([(18, 5), (34, 7), (52, 6), (66, 3)], 3.6, 2.8), BONE, 3, 0.1, 0.62)   # 빗장뼈
	# 무덤 열쇠를 꿴 사슬
	for t in np.linspace(0, 1, 13):
		x, y = 22 + 34 * t, 8 + math.sin(math.pi * t) * 17
		a.fill(a.disc(x, y, 1.9), IRON, 1.5, 0.0, 0.7)
	a.fill((a.disc(39, 30, 4.4) & ~a.disc(39, 30, 1.8)) | a.rect(38, 34, 41, 44) | a.rect(41, 39, 45, 41) | a.rect(41, 42, 44, 44), GOLD, 2, 0.05, 0.6)
	return part(a)


def bone(L, pal, r=4.0, two=False, seed=1):
	"""길이 L 뼈. 위 관절 (14, 8) → 아래 관절 (14, 8+L)"""
	a = Art(28, L + 18, seed)
	if two:   # 아래팔: 뼈 두 개
		a.fill(a.limb([(10, 10), (7, 8 + L * 0.5), (11, 6 + L)], r * 0.62, r * 0.56), pal, 3, 0.1, 0.38)
		a.fill(a.limb([(16, 8), (18, 8 + L * 0.5), (16, 7 + L)], r * 0.85, r * 0.7), pal, 3, 0.1, 0.55)
	else:
		a.fill(a.limb([(14, 8), (12, 8 + L * 0.5), (14, 8 + L)], r, r * 0.8), pal, 4, 0.12, 0.52)
	a.fill(a.disc(11, 7, r * 1.15) | a.disc(17, 8, r * 1.1), pal, 4, 0.08, 0.55)
	a.fill(a.disc(10.5, 9 + L, r * 1.0) | a.disc(17, 9 + L, r * 1.1), pal, 4, 0.08, 0.5)
	for k in range(3):
		x, y = int(a.rng.integers(11, 17)), int(a.rng.integers(16, L))
		a.line([(x, y), (x + 1, y + 3)], pal[1])
	return part(a)


def hand(pal, grip=False, seed=1):
	"""손목 (24, 6), 손가락은 아래로. grip = 주먹 쥐듯 굽힌 손"""
	a = Art(52, 46, seed)
	a.fill(a.poly([(17, 4), (31, 4), (35, 14), (32, 20), (15, 20), (13, 13)]), pal, 4, 0.1, 0.5)
	for x in (18, 23, 28):
		a.line([(x, 8), (x - 1, 17)], pal[1])
	if grip:
		tips = [((15, 18), (9, 25), (17, 31)), ((21, 19), (17, 28), (24, 33)), ((27, 19), (25, 28), (31, 32)), ((32, 16), (34, 25), (36, 29))]
	else:
		tips = [((15, 18), (8, 26), (9, 38)), ((21, 19), (18, 30), (21, 42)), ((27, 19), (29, 30), (32, 41)), ((32, 16), (40, 24), (44, 34))]
	for k, (p0, p1, p2) in enumerate(tips):
		a.fill(a.limb([p0, p1], 2.7, 2.2), pal, 2.5, 0.05, 0.5)
		a.fill(a.disc(*p1, 2.7), pal, 2.5, 0.05, 0.65)
		q = (p1[0] * 0.35 + p2[0] * 0.65, p1[1] * 0.35 + p2[1] * 0.65)
		a.fill(a.limb([p1, q], 2.2, 1.8), pal, 2, 0.05, 0.55)
		a.fill(a.limb([q, p2, (p2[0] + 1, p2[1] + 2)], 2.0, 0.6), HORN, 2, 0.05, 0.55)   # 발톱
	return part(a)


def fist():
	"""등불 사슬을 움켜쥔 손. 손목 (24, 6), 쥔 자리 (24, 20)"""
	a = Art(52, 46, 9)
	a.fill(a.poly([(18, 4), (30, 4), (34, 13), (33, 24), (17, 24), (15, 13)]), DARKB, 4, 0.1, 0.45)
	for k in range(4):   # 말아 쥔 손가락
		x = 17 + k * 4.4
		a.fill(a.limb([(x, 14), (x + 0.6, 24)], 2.5, 2.2), DARKB, 2.5, 0.05, 0.6)
		a.fill(a.disc(x, 14, 2.5), DARKB, 2.5, 0.05, 0.75)
	return part(a)


def pauldron():
	a = Art(52, 44, 8)   # 어깨 관절 (25, 24)
	a.fill(a.poly([(5, 28), (7, 14), (19, 5), (34, 6), (45, 16), (47, 30), (38, 25), (31, 33), (24, 26), (15, 35), (12, 27)]), MANTLE, 6, 0.14, 0.5)
	for x, y, h in ((12, 14, 11), (22, 8, 13), (33, 9, 11)):   # 뼈 못
		a.fill(a.poly([(x - 3, y + 2), (x - 3 + (x - 22) // 5, y - h if y - h > 0 else 0), (x + 3, y + 2)]), BONE, 2.5, 0.05, 0.6)
	a.line([(9, 22), (20, 14), (34, 15), (43, 22)], GOLD[3])
	a.line([(9, 23), (20, 15), (34, 16), (43, 23)], GOLD[1])
	return part(a)


def cloth(w, h, top, bot, pal, seed, folds, tear):
	"""위 폭 top=(x0,x1) → 아래 폭 bot, 끝이 찢어진 천"""
	a = Art(w, h, seed)
	yy, xx = np.mgrid[0:h, 0:w]
	t = yy / (h - 1.0)
	e = t ** 0.8
	l, r = top[0] + (bot[0] - top[0]) * e, top[1] + (bot[1] - top[1]) * e
	u = (xx - l) / np.maximum(r - l, 1)
	m = (u >= 0) & (u <= 1)
	r1 = np.random.default_rng(seed)
	cut = np.interp(np.arange(w), np.arange(0, w + 6, 6), r1.uniform(0, 1, w // 6 + 2)[:len(np.arange(0, w + 6, 6))])
	m &= yy < h - 1 - tear * cut * (0.4 + 0.6 * (np.arange(w) % 7 < 5))
	m = nd.binary_opening(m, iterations=1)
	a.fill(m, pal, 5, 0.12, 0.42)
	# 주름: 아래로 퍼지는 골
	f = np.sin(u * folds * 2 * math.pi + np.sin(t * 3.0 + seed) * 0.8)
	inner = m & (nd.distance_transform_edt(m) > 1.5)
	idx = np.clip((2.6 + f * (0.7 + t * 1.2) - u * 0.8 + a.rng.normal(size=m.shape) * 0.10).round().astype(int), 1, 5)
	a.px[inner, :3] = pal[idx[inner]]
	for _ in range(5):   # 구멍
		x, y = int(r1.integers(w * 0.2, w * 0.8)), int(r1.integers(h * 0.55, h * 0.9))
		hole = a.disc(x, y, 1.6, r1.uniform(2.5, 6))
		a.px[hole & inner, :3] = pal[0]
	return a.px


def wave(px, ph, amp, lift=0.0):
	"""천을 줄마다 좌우로 밀어 나부끼게 한다"""
	o = np.zeros_like(px)
	h, w = px.shape[:2]
	for y in range(h):
		k = y / (h - 1.0)
		dx = int(round((math.sin(ph - k * 3.4) * amp + lift) * k ** 1.3))
		if dx >= 0: o[y, dx:] = px[y, :w - dx]
		else: o[y, :dx] = px[y, -dx:]
	return o


def lantern():
	a = Art(30, 44, 11)   # 손잡이 (15, 3)
	a.fill(a.disc(15, 4, 4) & ~a.disc(15, 4, 1.8), IRON, 2, 0.05, 0.6)
	a.fill(a.poly([(15, 7), (4, 17), (26, 17)]), IRON, 4, 0.05, 0.6)
	g = a.rect(6, 17, 25, 35)
	y, x = np.mgrid[0:44, 0:30]
	d = np.hypot((x - 15) * 1.1, y - 27)
	a.px[g, :3] = np.array(SOUL, np.uint8)[np.clip(5 - (d / 2.3).astype(int), 0, 5)][g]
	a.px[g, 3] = 255
	for x0 in (5, 14, 24):
		a.fill(a.rect(x0, 17, x0 + 2, 35), IRON, 1.5, 0.0, 0.5, outline=False)
	a.fill(a.rect(3, 34, 28, 39), IRON, 3, 0.05, 0.6)
	a.fill(a.poly([(10, 38), (20, 38), (15, 43)]), IRON, 2)
	return part(a)


L1, L2 = 44, 42
P = {}


def build():
	P.update(skull=skull(), jaw=jaw(), rb=ribs_back(), rf=ribs_front(), up=bone(L1, BONE, 4.6, False, 2), lo=bone(L2, BONE, 4.6, True, 3),
		fup=bone(L1, DARKB, 4.0, False, 4), flo=bone(L2, DARKB, 4.0, True, 5), hand=hand(BONE, False, 1), fist=hand(BONE, True, 1),
		ffist=fist(), pad=pauldron(), lan=lantern(),
		skirt=cloth(96, 66, (34, 64), (10, 86), CLOTH, 12, 4.0, 13), cape=cloth(110, 122, (52, 92), (6, 84), CLOTH, 17, 4.5, 24),
		sash=cloth(30, 48, (9, 21), (5, 23), MANTLE, 23, 1.6, 10))


BASE = dict(dx=0.0, dy=0.0, lean=10.0, head=0.0, jaw=0.05, hx=170.0, hy=150.0, ha=0.0, fist=0.0, gx=174.0, gy=92.0, sw=0.0, ph=0.0, lift=0.0, soul=0.4, bend=1.0)


def ik(sx, sy, tx, ty, bend):
	"""어깨 → 손목. 팔꿈치는 뒤(왼쪽)로 굽는다"""
	d = math.hypot(tx - sx, ty - sy)
	k = min(d, L1 + L2 - 1.0)
	base = math.atan2(ty - sy, tx - sx)
	c = max(-1.0, min(1.0, (L1 * L1 + k * k - L2 * L2) / (2 * L1 * k)))
	a1 = base + math.acos(c) * bend
	ex, ey = sx + math.cos(a1) * L1, sy + math.sin(a1) * L1
	a2 = math.atan2(sy + math.sin(base) * k - ey, sx + math.cos(base) * k - ex)
	return ex, ey, a1, a2, sx + math.cos(base) * k, sy + math.sin(base) * k


def put(dst, name, x, y, deg, px, py, sc=1.0):
	S = np.diag([sc, sc, 1.0])
	(P[name] if isinstance(name, str) else name).draw(dst, T(x, y) @ rot(deg) @ S @ T(-px, -py))


def soul_blob(dst, cx, cy, r, ph):
	"""갈비뼈 속 영혼 불: 위로 타오르는 도트 불꽃"""
	yy, xx = np.mgrid[0:CELL, 0:CELL]
	fl = np.sin(yy * 0.5 + ph * 2.0) * 1.8 + np.sin(xx * 0.7 - ph) * 1.2
	d = np.hypot((xx - cx + np.sin(yy * 0.35 + ph) * 1.6) * 1.15, np.where(yy < cy, (yy - cy) * 0.62, (yy - cy) * 1.2)) + fl
	for k, lim in enumerate((1.0, 0.82, 0.62, 0.42, 0.22)):
		m = (d < r * lim) & (dst[..., 3] > 0)
		dst[m, :3] = SOUL[k]


def frame(p):
	o = np.zeros((CELL, CELL, 4), np.uint8)
	p = {**BASE, **p}
	px0, py0 = 118 + p["dx"], 116 + p["dy"]   # 골반
	B = T(px0, py0) @ rot(p["lean"])
	def at(x, y):
		v = B @ np.array([x, y, 1.0]); return v[0], v[1]
	ph = p["ph"]
	# 망토 (등 뒤, 발치까지)
	nx, ny = at(-4, -56)
	cape = Part(wave(P["cape"], ph, 5.0, p["lift"]))
	sy = min(1.12, max(0.6, (FOOT + 1 - ny) / 121.0))
	cape.draw(o, T(nx, ny) @ rot(p["lean"] * 0.12) @ np.diag([1.0, sy, 1.0]) @ T(-72, 0))
	# 먼 팔과 영혼 등불
	sx, sy2 = at(24, -50)
	ex, ey, a1, a2, wx, wy = ik(sx, sy2, p["gx"], p["gy"], 1.0)
	put(o, "fup", sx, sy2, math.degrees(a1) - 90, 14, 8)
	put(o, "flo", ex, ey, math.degrees(a2) - 90, 14, 8)
	fx, fy = wx + math.cos(a2) * 13, wy + math.sin(a2) * 13   # 주먹이 쥔 자리
	sw = math.radians(p["sw"])
	for k in range(5):   # 사슬
		Cx, Cy = fx - math.sin(sw) * k * 3.0, fy + math.cos(sw) * k * 3.0
		for q in range(3):
			X, Y = int(Cx) + (k % 2), int(Cy) + q
			if 0 <= X < CELL - 1 and 0 <= Y < CELL: o[Y, X] = [*IRON[5 - q], 255]; o[Y, X + 1] = [*IRON[1], 255]
	put(o, "lan", fx - math.sin(sw) * 13, fy + math.cos(sw) * 13, p["sw"], 15, 3)
	put(o, "ffist", wx, wy, math.degrees(a2) - 90, 24, 6, 0.95)
	# 등뼈·가슴 안쪽·영혼 불·갈비
	M = B @ T(-34, -66)
	P["rb"].draw(o, M)
	cx, cy = at(4, -34)
	soul_blob(o, cx, cy, 9 + 9 * p["soul"], ph)
	# 치마(수의)와 허리띠
	sk = Part(wave(P["skirt"], ph + 1.3, 3.0, p["lift"] * 0.6))
	sk.draw(o, T(px0, py0 - 8) @ np.diag([1.0, max(0.55, (FOOT + 1 - py0 + 8) / 65.0), 1.0]) @ T(-50, 0))
	P["rf"].draw(o, M)
	Part(wave(P["sash"], ph + 0.6, 3.0, p["lift"] * 0.4)).draw(o, T(px0 + 8, py0 - 7) @ T(-15, 0))
	# 머리
	hx, hy = at(13, -64)
	hr = p["lean"] * 0.35 + p["head"]
	H = T(hx, hy) @ rot(hr) @ T(-26, -48)
	P["jaw"].draw(o, H @ T(25, 45) @ rot(p["jaw"] * 34) @ T(-6, -6))
	P["skull"].draw(o, H)
	for x, y, r in ((37.5, 37.5, 1.7), (50.5, 36, 1.2)):   # 눈빛
		v = H @ np.array([x, y, 1.0]); r += p["soul"] * 1.1
		yy, xx = np.mgrid[0:CELL, 0:CELL]
		d = np.hypot(xx + 0.5 - v[0], yy + 0.5 - v[1])
		for k, c in ((1.0, SOUL[2]), (0.72, SOUL[3]), (0.45, SOUL[5])):
			o[(d < r * k) & (o[..., 3] > 0), :3] = c
	# 가까운 팔
	sx, sy2 = at(-12, -54)
	ex, ey, a1, a2, wx, wy = ik(sx, sy2, p["hx"], p["hy"], p["bend"])
	put(o, "up", sx, sy2, math.degrees(a1) - 90, 14, 8)
	put(o, "lo", ex, ey, math.degrees(a2) - 90, 14, 8)
	put(o, "fist" if p["fist"] > 0.5 else "hand", wx, wy, math.degrees(a2) - 90 + p["ha"], 24, 6, 1.12)
	put(o, "pad", sx, sy2, p["lean"] + (math.degrees(a1) - 90) * 0.25, 25, 24)
	o[FOOT + 1:] = 0
	return o


def seq(keys):
	"""keys = {프레임: 자세}. 사이를 부드럽게 채운다 (0~15)"""
	ks = sorted(keys)
	full = {}
	cur = dict(BASE)
	for k in ks:
		cur = {**cur, **keys[k]}; full[k] = cur
	out = []
	for f in range(16):
		a = max([k for k in ks if k <= f]); b = min([k for k in ks if k >= f])
		u = 0.0 if a == b else (f - a) / (b - a); u = u * u * (3 - 2 * u)
		q = {n: full[a][n] * (1 - u) + full[b][n] * u for n in BASE}
		q["fist"] = full[a]["fist"]; q["ph"] = f * 2 * math.pi / 8 + 0.0; q["bend"] = full[a]["bend"]
		out.append(q)
	return out


def rows():
	S = math.sin; tau = 2 * math.pi
	IDLE = dict(hx=152.0, hy=138.0, gx=176.0, gy=92.0, lean=10.0)
	idle, walk = [], []
	for f in range(16):
		t = f / 16.0 * tau
		idle.append({**BASE, **IDLE, "dy": S(t) * 1.8, "lean": 10 + S(t - 0.5) * 1.6, "head": S(t - 1.1) * 2.5, "jaw": 0.06 + 0.06 * S(t), "hy": 138 + S(t - 0.6) * 2.6, "hx": 152 + S(t - 1.0) * 1.8,
			"gy": 91 + S(t - 0.8) * 2.4, "sw": S(t) * 7, "ph": t, "soul": 0.4 + 0.18 * S(t * 2)})
		# 걷기: 가까운 손으로 땅을 짚어 몸을 끌고 간다. 앞반은 딛고 밀기, 뒷반은 들어 앞으로
		if f < 9:
			u = f / 9.0; hx, hy = 186 - 62 * u, 144.0
		else:
			u = (f - 9) / 7.0; hx, hy = 124 + 62 * u, 144 - 26 * S(math.pi * u)
		walk.append({**BASE, "hx": hx, "hy": hy, "lean": 19 + S(t) * 5, "dy": 4 - S(t + 0.6) * 3, "dx": S(t) * 3, "head": -7 + S(t - 0.5) * 3, "jaw": 0.12, "gx": 182 + S(t) * 5, "gy": 93 + S(2 * t) * 3,
			"sw": S(t - 0.8) * 16, "ph": t, "lift": -7.0, "soul": 0.45, "ha": 0.0})
	slam = seq({0: {**IDLE}, 3: dict(hx=96, hy=54, lean=-4, dy=3, head=-6, jaw=0.3, soul=0.6, bend=-1.0, gx=172, gy=94), 7: dict(hx=98, hy=32, lean=-9, dx=-6, dy=5, head=-10, jaw=0.7, soul=1.0, fist=1, gx=164, gy=96, sw=-14),
		8: dict(hx=168, hy=40, lean=12, dx=4, head=0, bend=-1.0, lift=-8), 9: dict(hx=204, hy=100, lean=30, dx=12, dy=5, bend=1.0, lift=-14), 10: dict(hx=199, hy=136, lean=38, dx=15, dy=10, jaw=0.9, head=-16, gx=204, gy=92, sw=26),
		12: dict(hx=198, hy=136, lean=36, dx=14, dy=9, soul=0.6, lift=-4), 14: dict(hx=182, hy=134, lean=24, dx=7, dy=5, head=-6, jaw=0.3, sw=6, fist=0, gx=174, gy=94), 15: dict(IDLE, dx=2, dy=2, lean=15, head=0, jaw=0.1, lift=0)})
	call = seq({0: {**IDLE}, 4: dict(hx=144, hy=150, lean=24, dy=9, head=10, gx=172, gy=98, soul=0.2, jaw=0.05), 7: dict(hx=150, hy=148, lean=27, dy=11, head=12, gx=174, gy=98, soul=0.1),
		8: dict(hx=170, hy=110, lean=10, dy=4, head=-4, gx=182, gy=74, soul=0.8, jaw=0.5), 10: dict(hx=186, hy=88, ha=-46, lean=-5, dy=4, head=-12, jaw=1.0, gx=186, gy=44, soul=1.0, sw=-12, lift=5),
		12: dict(hx=188, hy=86, ha=-46, lean=-7, gx=185, gy=42, sw=10), 14: dict(hx=172, hy=112, ha=-14, lean=4, dy=0, head=-4, jaw=0.3, gx=184, gy=70, soul=0.6, sw=-6, lift=0), 15: dict(IDLE, ha=0, lean=8, head=0, jaw=0.1)})
	throw = seq({0: {**IDLE}, 4: dict(hx=100, hy=146, lean=22, dx=-4, dy=8, head=-4, jaw=0.2, gx=182, gy=92), 7: dict(hx=78, hy=136, lean=27, dx=-7, dy=11, head=-8, jaw=0.35, fist=1, soul=0.8, sw=10, lift=4),
		8: dict(hx=130, hy=150, lean=20, dx=0, dy=8, fist=1), 9: dict(hx=186, hy=122, lean=10, dx=5, dy=2, fist=0, jaw=0.8, lift=-10), 10: dict(hx=188, hy=52, lean=-2, dx=7, dy=4, head=-14, jaw=1.0, soul=1.0, ha=-20, gx=170, gy=96, sw=-18, bend=1.0),
		12: dict(hx=182, hy=44, lean=-5, dx=6, head=-16, lift=-2), 14: dict(hx=176, hy=96, ha=-8, lean=5, dx=2, dy=0, head=-4, jaw=0.4, gx=176, gy=94, sw=8), 15: dict(IDLE, ha=0, dx=0, lean=9, head=0, jaw=0.1, lift=0)})
	roar = seq({0: {**IDLE}, 8: dict(IDLE, lean=22, dy=10, head=14, jaw=0.1, hx=140, hy=146, gx=170, gy=98, soul=0.2), 9: dict(lean=26, dy=12, head=16), 11: dict(lean=-6, dy=6, head=-14, jaw=1.0, hx=72, hy=70, ha=20, gx=196, gy=56, soul=1.0, bend=-1.0),
		13: dict(lean=-10, dy=7, head=-18, jaw=1.1, hx=64, hy=62, gx=202, gy=48, sw=16), 15: dict(lean=-8, dy=8, head=-15, jaw=1.0, hx=66, hy=66, gx=200, gy=52, sw=-14)})
	for f in range(8): roar[f] = idle[f * 2]
	return [idle, walk, slam, call, throw, roar]


if __name__ == "__main__":
	build()
	R = [[frame(p) for p in r] for r in rows()]
	save("gravekeeper", R)
	if len(sys.argv) > 1:
		pick = [(0, (0, 8)), (1, (0, 4, 8, 12)), (2, (3, 7, 8, 9, 10, 14)), (3, (4, 7, 8, 10, 14)), (4, (4, 7, 8, 9, 10, 14)), (5, (9, 11, 13))]
		cells = [(r, c) for r, cs in pick for c in cs]
		o = Image.new("RGB", (7 * 256, 4 * 172), (48, 58, 54))
		for i, (r, c) in enumerate(cells):
			im = Image.fromarray(R[r][c]).crop((0, 0, 256, 170)); o.paste(im, (i % 7 * 256, i // 7 * 172), im)
		o.save(sys.argv[1])
