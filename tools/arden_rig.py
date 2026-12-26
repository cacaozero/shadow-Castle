#!/usr/bin/env python3
"""아르덴의 공격·방어 동작을 관절 인형처럼 움직여 새로 찍는다.   python3 tools/arden_rig.py

머리·가슴·어깨 갑옷은 HD 시트의 서기 그림에서 잘라 쓰고, 팔·다리·검·망토는 같은 색으로 새로 그린다.
발은 땅에 붙고(두 마디 IK) 검 길이와 얼굴은 프레임마다 똑같다.

결과 assets/sprites/hd/player_arden_act.png: 144x112칸 16열, 몸 가운데 x72, 발 y86 (player.gd ACT_* 와 같아야 함)
  0 가로 베기 · 1 내려 베기 · 2 회전 베기 · 3 올려베기 (예비 0~4, 타격 5~9, 거두기 10~15)
  4 방어 마법 쓰기 16 · 5 방어 태세 되풀이 16 · 6 막기 16 · 7 받아치기 자세(들기 0~3, 되풀이 4~15) · 8 튕겨내기 16 · 9 내려찍기(낙하 되풀이) 16
  10 점프(0~1 박차기, 2~6 솟구침, 7~8 꼭대기, 9~11 몸 세움, 12~15 낙하 되풀이) · 11 착지 16 · 12 이단 점프 공중제비 16
자세 값: 원점은 두 발 사이 땅, 오른쪽·아래가 +. 검 각도는 0 = 앞, -90 = 위, 90 = 아래
"""
import math, os
import numpy as np
from scipy import ndimage
from PIL import Image
from boss_rig import Part, T, R, hx

HD = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites", "hd")
W, H, COLS, CX, FY = 144, 112, 16, 72, 86
NAVY = [hx(c) for c in ("0d1321", "1f274d", "29335d", "354070")]
STEEL = [hx(c) for c in ("4e5672", "61667f", "9697b1", "d5d4ec")]
GOLD = [hx(c) for c in ("7d3c09", "ac7938", "ebc76c", "f2e2a9")]
RED = [hx(c) for c in ("33141e", "3e141d", "671f2b", "a73b43")]
HAIR = [hx(c) for c in ("ba8b4d", "c69f63", "f2e2a9", "fcfbfa")]
GLOW = [hx(c) for c in ("7fb2ff", "bee6ff", "fcfbfa")]
THIGH, SHIN, UPPER, FORE, BLADE = 13.5, 13.0, 9.5, 9.5, 26.0

BASE = dict(hx=0, hy=-28, lean=0, head=0, turn=0, fx=5, fy=0, bx=-5, by=0, sx=9, sy=-24, a=48, l=1, two=0, behind=0,
	ox=-6, oy=-23, ca=118, cb=128, cl=31, cw=0, glow=0, over=0, toe=0, spin=0, mir=0)


def px(d, x, y, c):
	x, y = int(math.floor(x)), int(math.floor(y))
	if 0 <= x < W and 0 <= y < H: d[y, x] = tuple(c) + (255,)


def limb(d, p, q, r0, r1, pal, band=()):
	"""p→q 마디. 위·앞쪽이 밝다. band = [(자리 0~1, 색)]"""
	x0, y0, x1, y1 = min(p[0], q[0]) - 4, min(p[1], q[1]) - 4, max(p[0], q[0]) + 5, max(p[1], q[1]) + 5
	dx, dy = q[0] - p[0], q[1] - p[1]; L = math.hypot(dx, dy) or 1.0
	for y in range(int(y0), int(y1) + 1):
		for x in range(int(x0), int(x1) + 1):
			ex, ey = x + 0.5 - p[0], y + 0.5 - p[1]
			t = (ex * dx + ey * dy) / (L * L); tc = min(1.0, max(0.0, t)); r = r0 + (r1 - r0) * tc
			ox, oy = ex - dx * tc, ey - dy * tc
			if ox * ox + oy * oy > r * r: continue
			s = (ox * 0.75 - oy * 0.65) / r   # 앞쪽 위가 밝음
			c = pal[3] if s > 0.35 else pal[2] if s > -0.15 else pal[1] if s > -0.6 else pal[0]
			for at, bc in band:
				if abs(t - at) * L < 0.75: c = bc[2] if s > -0.2 else bc[1]
			px(d, x, y, c)


def bend2(p, q, a, b, side):
	"""두 마디 관절 위치. side = 무릎·팔꿈치가 굽는 쪽(+1/-1)"""
	dx, dy = q[0] - p[0], q[1] - p[1]; L = math.hypot(dx, dy); m = a + b - 0.05
	if L > m: q = (p[0] + dx * m / L, p[1] + dy * m / L); dx, dy = q[0] - p[0], q[1] - p[1]; L = m
	L = max(L, abs(a - b) + 0.1, 0.1); c = (a * a + L * L - b * b) / (2 * L); h = math.sqrt(max(0.0, a * a - c * c)) * side
	return (p[0] + dx / L * c + dy / L * h, p[1] + dy / L * c - dx / L * h), q


def lay(d, fn, ink=(13, 19, 33, 255)):
	"""조각 하나를 따로 그려 어두운 테두리를 두르고 얹는다 (겹친 두 다리가 서로 구분되게)"""
	o = np.zeros_like(d); fn(o); m = o[..., 3] > 0
	if ink is not None: d[ndimage.binary_dilation(m) & ~m] = ink
	d[m] = o[m]


def plate(d, p, q, prof, pal, dirn=1, bands=()):
	"""갑옷 한 마디. prof = [(자리 0~1, 앞 두께, 뒤 두께)]: 허벅지·종아리처럼 앞뒤가 다르게 부푼다. 앞쪽 가장자리가 빛을 받는다"""
	dx, dy = q[0] - p[0], q[1] - p[1]; L = math.hypot(dx, dy) or 1.0; ux, uy = dx / L, dy / L; ts = [a[0] for a in prof]
	for y in range(int(min(p[1], q[1]) - 6), int(max(p[1], q[1]) + 7)):
		for x in range(int(min(p[0], q[0]) - 6), int(max(p[0], q[0]) + 7)):
			ex, ey = x + 0.5 - p[0], y + 0.5 - p[1]; t = (ex * ux + ey * uy) / L; w = (ex * uy - ey * ux) * dirn   # w + = 앞쪽
			if not -0.06 <= t <= 1.06: continue
			f, b = (float(np.interp(t, ts, [a[i] for a in prof])) for i in (1, 2))
			if not -b <= w <= f: continue
			k = (w + b) / (f + b)
			c = pal[3] if 0.62 < k < 0.86 else pal[2] if k > 0.42 else pal[1] if k > 0.16 else pal[0]
			for t0, t1, bc in bands:
				if t0 <= t <= t1: c = bc[2] if k > 0.4 else bc[1]
			px(d, x, y, c)


def boot(d, an, deg, pal, dirn=1):
	"""발목이 원점인 쇠 장화. deg = 뒤꿈치를 든 각도"""
	r = math.radians(deg); c, s = math.cos(r), math.sin(r)
	for y in range(int(an[1]) - 8, int(an[1]) + 10):
		for x in range(int(an[0]) - 9, int(an[0]) + 10):
			ex, ey = (x + 0.5 - an[0]) * dirn, y + 0.5 - an[1]; u, v = ex * c + ey * s, -ex * s + ey * c
			if not -1.6 <= v <= 4.1: continue
			top = 2.4 if v < 0.6 else 2.4 + (v - 0.6) * 2.4 if v < 2.4 else 6.8
			if not (-2.5 if v < 2.6 else -2.9) <= u <= top: continue
			px(d, x, y, pal[0] if v > 3.2 else pal[3] if u > top - 2.2 and v > 0.4 else pal[2] if u > -0.6 else pal[1])


KNIGHT = dict(thigh=NAVY, shin=STEEL, knee=STEEL, boot=STEEL, trim=GOLD, w=1.0, lt=THIGH, ls=SHIN)


def heel_up(hip, foot, dirn, toe):
	"""뒤로 뻗은 발은 뒤꿈치를 든다. 공중(toe)에서는 발끝을 늘어뜨린다"""
	return 48 if toe > 0.5 else min(52.0, max(0.0, ((hip[0] - foot[0]) * dirn - 6.5) * 6.5))


def leg(d, hip, foot, far, toe=0, dirn=1, S=KNIGHT, ink=(13, 19, 33, 255)):
	sh = lambda c: [c[0], c[0], c[1], c[2]] if far else c
	deg = heel_up(hip, foot, dirn, toe); r = math.radians(deg); w = S["w"]
	ball = (foot[0] + 3.5 * dirn, foot[1])      # 발 앞꿈치를 축으로 뒤꿈치가 들린다
	an = (ball[0] + (-4.0 * math.cos(r) + 4.0 * math.sin(r)) * dirn, ball[1] - 4.0 * math.cos(r) - 4.0 * math.sin(r))
	knee, an = bend2(hip, an, S["lt"], S["ls"], dirn)
	lay(d, lambda o: boot(o, an, deg, sh(S["boot"]), dirn), ink)
	lay(d, lambda o: plate(o, knee, an, [(0, 2.1 * w, 2.0 * w), (0.3, 2.2 * w, 3.1 * w), (0.7, 1.9 * w, 2.2 * w), (1, 1.8 * w, 1.7 * w)], sh(S["shin"]), dirn, [(0.84, 0.97, sh(S["trim"]))] if S["trim"] else []), ink)
	lay(d, lambda o: plate(o, hip, knee, [(0, 3.4 * w, 3.7 * w), (0.35, 3.5 * w, 3.3 * w), (1, 2.5 * w, 2.4 * w)], sh(S["thigh"]), dirn, [(0.66, 0.77, sh(S["trim"]))] if S["trim"] else []), ink)
	if S["knee"]:
		k = (knee[0] + 0.7 * dirn, knee[1] + 0.2)
		lay(d, lambda o: limb(o, k, (k[0] + 0.1, k[1] + 0.6), 2.5 * w, 2.4 * w, sh([S["knee"][1], S["knee"][2], S["knee"][3], HAIR[3] if not far else S["knee"][3]])), ink)


def cape(d, root, p):
	a0, a1, L = math.radians(p["ca"]), math.radians(p["cb"]), p["cl"]; ph = p["cw"]
	n = 90; x, y = root; line = []
	for i in range(n + 1):
		u = i / n; th = a0 + (a1 - a0) * u + 0.30 * u * math.sin(u * 5.2 - ph)
		line.append((x, y, th)); x += math.cos(th) * L / n; y += math.sin(th) * L / n
	for i, (x, y, th) in enumerate(line):
		u = i / n; w = 7 + 11 * min(1.0, u * 1.3); nx, ny = math.sin(th), -math.cos(th)   # v 0 = 바깥(위·뒤), 1 = 안쪽
		for j in range(60):
			v = j / 59
			if u > 0.90 + 0.10 * math.sin(v * 9 + ph * 0.6) - 0.10 * v: continue
			s = math.sin(v * 13 + u * 2.4 - ph * 0.8)
			if v < 0.20 - 0.05 * u: c = NAVY[3] if v < 0.13 else NAVY[2]
			else: c = RED[3] if s > 0.62 and u > 0.42 else RED[2] if s > 0.25 and u > 0.25 else RED[1]
			px(d, x - nx * (v - 0.35) * w * -1, y - ny * (v - 0.35) * w * -1, c)


def sword(d, h, ang, l, glow):
	a = math.radians(ang); cx, cy = math.cos(a), math.sin(a); nx, ny = -cy, cx
	if ny > 0: nx, ny = -nx, -ny   # 밝은 날은 늘 위쪽
	L = BLADE * l
	pal = STEEL if glow < 0.3 else [GLOW[0], GLOW[0], GLOW[1], GLOW[2]]
	for i in range(-8, 1): px(d, h[0] + cx * i * 0.45, h[1] + cy * i * 0.45, GOLD[1])
	px(d, h[0] - cx * 4.4, h[1] - cy * 4.4, GOLD[2])
	for i in range(int(L * 3) + 1):
		t = 3.0 + i / 3.0; x, y = h[0] + cx * t, h[1] + cy * t; k = i / (L * 3)
		px(d, x - nx * 0.6, y - ny * 0.6, pal[2] if k < 0.93 else pal[3])
		if k < 0.93: px(d, x + nx * 0.6, y + ny * 0.6, pal[3])
		if glow > 0.6 and k > 0.1 and k < 0.96: px(d, x + nx * 1.5, y + ny * 1.5, GLOW[0])
	for i in range(-9, 10):
		px(d, h[0] + cx * 2.4 + nx * i * 0.42, h[1] + cy * 2.4 + ny * i * 0.42, GOLD[2] if abs(i) < 7 else GOLD[3])


def arm(d, sh, hand, far):
	pal = NAVY if not far else [NAVY[0], NAVY[0], NAVY[1], NAVY[2]]; st = STEEL if not far else [STEEL[0], STEEL[0], STEEL[1], STEEL[2]]
	el, hand = min((bend2(sh, hand, UPPER, FORE, k) for k in (1, -1)), key=lambda e: e[0][0] - e[0][1])   # 팔꿈치는 늘 뒤·아래로
	limb(d, sh, el, 2.8, 2.4, pal); limb(d, el, hand, 2.3, 2.0, st, [(0.08, GOLD)])
	return hand


def fist(d, h, far):
	g = [NAVY[0], NAVY[1], STEEL[0], STEEL[1]] if far else [NAVY[0], STEEL[0], STEEL[2], STEEL[3]]
	limb(d, h, (h[0] + 0.1, h[1]), 2.1, 2.1, g)


def load():
	im = np.array(Image.open(os.path.join(HD, "player_arden.png")).convert("RGBA"))[:96, :96]
	def grab(fn):
		o = np.zeros_like(im)
		for y in range(96):
			for x in range(96):
				if im[y, x, 3] > 127 and fn(x, y): o[y, x] = im[y, x]
		return o
	head = grab(lambda x, y: y <= 30 and 41 <= x <= 60 or y in (31, 32) and 46 <= x <= 54 or y in (33, 34) and 48 <= x <= 55)
	pad = grab(lambda x, y: 41 <= x <= 48 and 31 <= y <= 39 and not (x > 47 and y < 33) and not (x < 42 and y > 38))
	tor = grab(lambda x, y: 32 <= y <= 51 and 43 <= x <= 56 and not (y >= 40 and x < 45) and not (y > 47 and x > 54))
	for y in range(32, 41):   # 어깨 갑옷과 팔이 가리던 자리는 옷 색으로
		for x in range(43, 49): tor[y, x] = NAVY[1 if x < 45 else 2] + (255,)
	for y in range(40, 49):
		for x in range(43, 46): tor[y, x] = (RED[2] if 43 <= y <= 46 else NAVY[1]) + (255,)
	back = head.copy()   # 뒤돌아본 머리: 얼굴 자리를 머리카락으로
	for y in range(18, 35):
		for x in range(41, 61):
			if back[y, x, 3] and y >= 25 and x >= 44:
				back[y, x] = (HAIR[2] if (x * 3 + y) % 5 < 2 and y < 29 else HAIR[1] if y < 31 else HAIR[0]) + (255,)
			if y > 32: back[y, x] = 0
	tb = tor.copy(); c = tb[..., :3].astype(int); m = (tb[..., 3] > 0) & (np.arange(96)[:, None] < 45) & ((c[..., 0] > c[..., 2] + 15) | (c.min(-1) > 110))
	tb[m] = NAVY[2] + (255,)      # 등판: 가슴의 금색 문장을 지운다
	return dict(head=Part(head), pad=Part(pad), torso=Part(tor), torso_back=Part(tb), back=Part(back))


def frame(P, k):
	p = dict(BASE); p.update(k); d = np.zeros((H, W, 4), np.uint8); at = lambda x, y: (CX + x, FY + y)
	hip = at(p["hx"], p["hy"]); turn = p["turn"]; back = turn > 0.5
	# 조각 좌표에서 허리 = (49.5, 50)
	M = T(hip[0] - 49.5, hip[1] - 50) @ R(p["lean"], (49.5, 50))
	if back: M = T(hip[0] - 49.5, hip[1] - 50) @ R(p["lean"], (49.5, 50)) @ np.array([[-1, 0, 99], [0, 1, 0], [0, 0, 1]], float)
	pt = lambda x, y: tuple((M @ np.array([x, y, 1.0]))[:2])
	near, far, neck = pt(44.5, 37), pt(53, 37), pt(50, 33)
	hand, off = at(p["sx"], p["sy"]), at(p["ox"], p["oy"])
	Hm = T(round(neck[0] - 50), round(neck[1] - 33)) @ R(p["head"], (50, 31))
	if back: Hm = Hm @ np.array([[-1, 0, 100], [0, 1, 0], [0, 0, 1]], float)
	a = math.radians(p["a"])
	hand = bend2(near, hand, UPPER, FORE, 1)[1]
	if p["two"] > 0.5: off = (hand[0] - math.cos(a) * 3.2, hand[1] - math.sin(a) * 3.2)
	high = hand[1] < near[1] - 7   # 팔을 머리 위로 들면 얼굴을 가리지 않게 머리 뒤에 그린다
	root = pt(44, 34)
	if not back: cape(d, root, p)
	if p["behind"] > 0.5: sword(d, hand, p["a"], p["l"], p["glow"])
	if p["two"] <= 0.5: fist(d, arm(d, far, off, True), True)
	sd = -1 if back else 1      # 등을 보이면 무릎과 발끝도 반대쪽을 본다
	if p["over"] <= 0.5: leg(d, (hip[0] + 2 * sd, hip[1]), at(p["fx"], p["fy"]), True, p["toe"], sd)
	leg(d, (hip[0] - 1.5 * sd, hip[1]), at(p["bx"], p["by"]), False, p["toe"], sd)
	if p["over"] > 0.5: leg(d, (hip[0] + 2 * sd, hip[1]), at(p["fx"], p["fy"]), False, p["toe"], sd)
	P["torso_back" if back else "torso"].draw(d, M)
	if back: cape(d, pt(50, 34), p)
	if high:
		if p["two"] > 0.5: arm(d, far, off, True)
		arm(d, near, hand, False)
	P["back" if back else "head"].draw(d, Hm)
	if p["two"] > 0.5 and not high: arm(d, far, off, True)
	if p["behind"] <= 0.5: sword(d, hand, p["a"], p["l"], p["glow"])
	if p["two"] > 0.5: fist(d, off, True)
	if not high: arm(d, near, hand, False)
	P["pad"].draw(d, M if not back else T(near[0] - 44.5, near[1] - 36)); fist(d, hand, False)
	if 0.5 < p["spin"] < 359.5:   # 공중제비: 다 그린 몸을 허리 가운데로 돌린다
		o = np.zeros_like(d); Part(d).draw(o, R(p["spin"], at(1, -32))); d = o
	if p["mir"] > 0.5:      # 왼쪽을 보는 장면: 몸 가운데(hx)를 축으로 뒤집는다
		o = np.zeros_like(d); c = int(round(2 * (CX + p["hx"]))); xs = np.arange(W); ok = (c - xs >= 0) & (c - xs < W); o[:, xs[ok]] = d[:, c - xs[ok]]; d = o
	return d


STEP = ("turn", "two", "behind", "over", "toe", "mir")


def play(keys, n=COLS, loop=False):
	"""keys = [(프레임, {값})]. 안 적은 값은 앞 자세를 이어받는다"""
	full, cur = [], dict(BASE)
	for t, k in keys: cur = dict(cur); cur.update(k); full.append((t, cur))
	out = []
	for i in range(n):
		a = b = full[-1]
		for q, r in zip(full, full[1:]):
			if i <= r[0]: a, b = q, r; break
		if i < full[0][0]: b = a = full[0]
		u = 0.0 if a[0] == b[0] else (i - a[0]) / (b[0] - a[0]); s = u * u * (3 - 2 * u)
		f = {k: a[1][k] * (1 - s) + b[1][k] * s for k in BASE}
		for k in STEP: f[k] = a[1][k] if u < 0.5 else b[1][k]
		if loop: f["cw"] = 2 * math.pi * i / n * loop
		out.append(f)
	return out


def sheet():
	rest = dict(BASE)
	wide = dict(hx=1, hy=-25, fx=10, bx=-9)
	return [
		# 0 가로 베기: 등 뒤로 비틀었다가 몸 앞을 크게 가로질러 반대쪽까지
		play([(0, dict(hy=-27, hx=-1, lean=-3, sx=0, sy=-29, a=120, ca=112, cb=120, bx=-7)),
			(2, dict(hx=-4, hy=-25, lean=-10, sx=-13, sy=-34, a=188, behind=1, ox=6, oy=-30, fx=6, bx=-10)),
			(4, dict(hx=-3, hy=-24, lean=-9, sx=-15, sy=-35, a=196, ox=8, oy=-32, fx=8, ca=108, cb=112)),
			(5, dict(hx=1, hy=-24, lean=2, sx=-2, sy=-27, a=112, l=0.72, behind=0, fx=12, ca=120, cb=140, cw=1)),
			(6, dict(hx=4, hy=-24, lean=9, sx=13, sy=-30, a=34, l=0.9, ox=0, oy=-28, ca=135, cb=165)),
			(7, dict(hx=6, hy=-24, lean=12, sx=22, sy=-36, a=2, l=1, ox=-9, oy=-31, fx=14, ca=148, cb=182, cw=2)),
			(9, dict(hx=7, hy=-23.5, lean=13, sx=21, sy=-39, a=-28, l=0.92, ox=-12, oy=-33, ca=155, cb=190, cw=3)),
			(11, dict(hx=6, sx=18, sy=-39, a=-52, l=0.85, lean=9, ca=145, cb=165, cw=4)),
			(15, dict(hx=2, hy=-26, lean=3, sx=12, sy=-29, a=10, l=1, ox=-7, oy=-25, fx=10, bx=-7, ca=122, cb=132, cw=5.5))]),
		# 1 내려 베기: 두 손으로 머리 위까지 들었다가 앞발을 내디디며 땅 가까이까지
		play([(0, dict(sx=12, sy=-34, a=-30, two=1, hy=-27, lean=1)),
			(2, dict(sx=6, sy=-50, a=-105, hx=-2, hy=-28, lean=-6, head=-4, fx=6, bx=-7, ca=112, cb=112)),
			(4, dict(sx=-1, sy=-53, a=-160, hx=-3, hy=-28, lean=-10, head=-6, fx=8, ca=106, cb=100, cw=1)),
			(5, dict(sx=10, sy=-53, a=-82, hx=2, hy=-26, lean=2, head=0, fx=13, bx=-9, ca=125, cb=150)),
			(6, dict(sx=20, sy=-41, a=-18, hx=6, hy=-24, lean=14, head=4, ca=145, cb=180, cw=2)),
			(7, dict(sx=21, sy=-26, a=30, hx=7, hy=-22, lean=20, head=6, fx=15, bx=-11, ca=158, cb=200)),
			(9, dict(sx=18, sy=-19, a=44, hy=-20.5, lean=23, head=8, ca=162, cb=196, cw=3)),
			(11, dict(sx=18, sy=-20, a=40, hy=-21, lean=20, ca=148, cb=160, cw=4)),
			(15, dict(sx=11, sy=-24, a=44, hx=2, hy=-26, lean=5, head=0, fx=9, bx=-7, ca=122, cb=130, cw=5.5))]),
		# 2 회전 베기: 낮게 몸을 감았다가(0~1) 앞발을 디디며 베고(2) 등을 보이고(3) 왼쪽을 보며 돌아(4~5) 정면을 지나(6) 크게 내딛어 벤다(7~)
		play([(0, dict(hx=-1, hy=-24, lean=5, sx=-9, sy=-27, a=165, behind=1, ox=8, oy=-29, fx=8, bx=-8, ca=116, cb=122)),
			(1, dict(hx=-3, hy=-21, lean=9, sx=-14, sy=-28, a=184, ox=10, oy=-31, fx=9, bx=-11, ca=110, cb=114, cw=1)),
			(2, dict(hx=3, hy=-25, lean=6, sx=18, sy=-34, a=2, behind=0, ox=-9, oy=-31, fx=9, bx=-7, ca=142, cb=172, cw=2)),
			(3, dict(hx=5, hy=-27, lean=2, turn=1, sx=8, sy=-35, a=8, l=0.55, behind=1, ox=-7, oy=-30, fx=5, bx=9, by=-5, ca=150, cb=172, cl=26, cw=3)),
			(4, dict(hx=6, hy=-27, lean=4, turn=0, mir=1, sx=23, sy=-37, a=-4, l=0.95, behind=0, ox=-8, oy=-32, fx=10, fy=-4, bx=3, by=0, ca=152, cb=188, cl=31, cw=4)),
			(5, dict(hx=7, hy=-26, lean=7, sx=21, sy=-31, a=18, l=0.9, fx=13, fy=0, bx=2, ca=160, cb=200, cw=5)),
			(6, dict(hx=8, hy=-26, lean=3, mir=0, sx=-4, sy=-27, a=128, l=0.7, ox=9, oy=-30, fx=15, fy=-4, bx=6, by=0, ca=60, cb=22, cl=27, cw=6)),
			(7, dict(hx=10, hy=-22, lean=14, sx=17, sy=-29, a=44, l=0.9, ox=-6, oy=-31, fx=22, fy=0, bx=-1, ca=150, cb=186, cl=31, cw=7)),
			(8, dict(hx=12, hy=-20.5, lean=18, sx=30, sy=-34, a=4, l=1, ox=-9, oy=-35, fx=24, bx=-4, head=3, ca=166, cb=204)),
			(9, dict(hx=12, hy=-20, lean=18, sx=30, sy=-38, a=-14, ox=-10, oy=-35, ca=168, cb=200, cw=8)),
			(12, dict(sx=28, sy=-39, a=-22, lean=15, ca=156, cb=168, cw=9)),
			(15, dict(hx=5, hy=-25, lean=5, head=0, sx=15, sy=-28, a=26, ox=-5, oy=-25, fx=12, bx=-5, ca=126, cb=134, cw=10))]),
		# 3 올려베기: 낮게 깔린 검을 몸을 펴며 하늘까지
		play([(0, dict(hy=-25, lean=5, sx=4, sy=-22, a=90)),
			(2, dict(hx=-1, hy=-19, lean=14, head=2, sx=-8, sy=-19, a=150, behind=1, ox=9, oy=-24, fx=8, bx=-9, ca=130, cb=132)),
			(4, dict(hx=0, hy=-18, lean=16, sx=-9, sy=-18, a=158, ca=128, cb=124, cw=1)),
			(5, dict(hx=2, hy=-20, lean=10, sx=10, sy=-18, a=58, behind=0, ca=125, cb=110, cw=2)),
			(6, dict(hx=4, hy=-24, lean=2, head=-4, sx=20, sy=-30, a=-10, ox=-6, oy=-26, ca=118, cb=100)),
			(7, dict(hx=4, hy=-28, lean=-6, head=-8, sx=18, sy=-47, a=-55, ox=-9, oy=-26, fx=8, bx=-6, ca=104, cb=86, cw=3)),
			(9, dict(hx=3, hy=-29.5, lean=-10, head=-10, sx=12, sy=-55, a=-84, ox=-11, oy=-27, ca=98, cb=78, cw=4)),
			(11, dict(sx=10, sy=-55, a=-98, ca=104, cb=100, cw=5)),
			(15, dict(hx=0, hy=-27, lean=0, head=0, sx=12, sy=-34, a=-20, ox=-7, oy=-24, fx=6, bx=-6, ca=118, cb=126, cw=6))]),
		# 4 방어 마법: 검을 얼굴 앞에 세워 맹세하고, 하늘로 들어 빛을 받은 뒤, 땅에 꽂으며 펼친다
		play([(0, dict(sx=10, sy=-28, a=10, hy=-27)),
			(2, dict(sx=9, sy=-33, a=-88, two=1, hy=-27.5, lean=-1, fx=4, bx=-4, ca=116, cb=122, cw=1)),
			(4, dict(sx=9, sy=-34, a=-90, glow=0.4, head=4)),
			(6, dict(sx=6, sy=-54, a=-90, hy=-29, lean=-4, head=-8, glow=0.8, ca=106, cb=92, cw=2)),
			(8, dict(sx=6, sy=-55, a=-90, glow=1, ca=110, cb=84, cw=3)),
			(9, dict(sx=11, sy=-42, a=20, two=1, hy=-25, lean=6, head=2, fx=8, bx=-7, ca=130, cb=150)),
			(10, dict(sx=11, sy=-26, a=90, l=0.86, hy=-21, lean=10, head=6, fx=6, bx=-10, ca=150, cb=196, cw=4)),
			(11, dict(sx=11, sy=-25, a=90, l=0.82, hy=-20, ca=160, cb=206, cw=5)),
			(13, dict(hy=-21, ca=150, cb=180, glow=0.7, cw=6.5)),
			(15, dict(sx=12, sy=-30, a=30, l=1, hy=-24, lean=4, head=0, glow=0, fx=9, bx=-8, ca=126, cb=140, cw=8))]),
		# 5 방어 태세: 무릎을 굽히고 검을 앞에 비껴 세운 채 숨 쉬며 망토가 나부낀다
		play([(0, dict(wide, two=1, sx=13, sy=-29, a=-62, lean=2, hy=-23, ca=128, cb=146, glow=0.2)),
			(8, dict(sx=13.5, sy=-31, a=-68, lean=0, hy=-24.6, glow=0.5, ca=132, cb=156)),
			(16, dict(sx=13, sy=-29, a=-62, lean=2, hy=-23, glow=0.2, ca=128, cb=146))], loop=1),
		# 6 막기: 검을 비껴 받아 내고 뒤로 밀렸다가 버텨 선다
		play([(0, dict(wide, two=1, sx=14, sy=-35, a=-78, hy=-23, lean=4, glow=1, ca=120, cb=130)),
			(1, dict(sx=8, sy=-37, a=-98, hx=-4, hy=-21, lean=-10, head=6, fx=9, bx=-13, ca=92, cb=70, cw=1)),
			(3, dict(sx=6, sy=-37, a=-104, hx=-6, hy=-19.5, lean=-13, head=10, fx=8, bx=-15, ca=84, cb=50, glow=0.6, cw=2)),
			(6, dict(sx=8, sy=-36, a=-96, hx=-5, hy=-20, lean=-8, head=6, ca=100, cb=96, glow=0.4, cw=3)),
			(9, dict(sx=15, sy=-33, a=-66, hx=1, hy=-22, lean=7, head=2, fx=10, bx=-10, ca=134, cb=160, glow=0.3, cw=4.5)),
			(15, dict(sx=13, sy=-29, a=-62, hx=1, hy=-23, lean=2, head=0, bx=-9, ca=128, cb=146, glow=0.2, cw=6.28))]),
		# 7 받아치기 자세: 재빨리 검을 가로 세워 기다린다
		play([(0, dict(wide, two=1, sx=11, sy=-30, a=-20, hy=-25)),
			(3, dict(sx=13, sy=-37, a=-112, hx=-1, hy=-22, lean=-4, head=3, bx=-11, glow=1, ca=118, cb=128, cw=1)),
			(9, dict(sx=13.5, sy=-38, a=-108, hy=-21.4, lean=-5, glow=0.5, cb=138, cw=3)),
			(15, dict(sx=13, sy=-37, a=-112, hy=-22, lean=-4, glow=1, cb=128, cw=5))]),
		# 8 튕겨내기: 맞물린 채 버티다 바깥으로 크게 쳐 올리고 앞으로 겨눈다
		play([(0, dict(wide, two=1, sx=10, sy=-36, a=-104, hx=-2, hy=-21, lean=-7, head=4, bx=-12, glow=1, ca=106, cb=100)),
			(2, dict(sx=9, sy=-35, a=-112, hx=-3, hy=-20, cw=1)),
			(3, dict(sx=20, sy=-41, a=-40, hx=4, hy=-23, lean=8, fx=13, bx=-10, two=0, ox=-3, oy=-30, ca=135, cb=165, cw=2)),
			(5, dict(sx=20, sy=-51, a=-68, hx=6, hy=-25, lean=4, head=-4, ox=-10, oy=-32, ca=146, cb=186, glow=0.8, cw=3)),
			(8, dict(sx=10, sy=-55, a=-122, lean=-3, head=-5, ox=-11, oy=-32, ca=132, cb=150, glow=0.3, cw=4)),
			(11, dict(sx=17, sy=-36, a=-14, hx=4, hy=-23, lean=6, head=2, ox=-8, oy=-29, ca=128, cb=142, glow=0, cw=5)),
			(15, dict(sx=12, sy=-27, a=30, hx=1, hy=-26, lean=2, head=0, ox=-6, oy=-24, fx=7, bx=-6, ca=120, cb=130, cw=6))]),
		# 9 내려찍기: 두 손으로 검끝을 아래로, 망토는 위로 치솟음
		play([(0, dict(two=1, sx=5, sy=-29, a=90, hx=0, hy=-28, lean=6, head=8, fx=6, fy=-7, bx=-9, by=-9, ca=222, cb=258, cl=30, glow=0.7)),
			(16, dict(glow=0.7))], loop=2),
		# 10 점프: 0~1 박차기, 2~6 솟구침, 7~8 꼭대기, 9~11 몸을 세움, 12~15 떨어짐 되풀이
		play([(0, dict(toe=1, hx=1, hy=-29, lean=9, head=-4, sx=-6, sy=-25, a=128, behind=1, ox=9, oy=-37, fx=5, fy=-9, bx=-10, by=1, ca=122, cb=112, cl=33)),
			(2, dict(hx=1, hy=-31, lean=11, head=-7, sx=-9, sy=-28, a=146, ox=11, oy=-43, fx=9, fy=-16, bx=-11, by=-1, ca=122, cb=108, cw=1)),
			(5, dict(hx=1, hy=-31.5, lean=8, head=-5, sx=-9, sy=-30, a=156, ox=11, oy=-40, fx=10, fy=-18, bx=-10, by=-4, ca=130, cb=126, cw=2.4)),
			(7, dict(hx=0, hy=-32, lean=2, head=0, sx=-9, sy=-34, a=172, ox=9, oy=-34, fx=8, fy=-15, bx=-8, by=-10, ca=150, cb=172, cw=3.6)),
			(9, dict(hx=0, hy=-32, lean=2, head=3, sx=-9, sy=-37, a=184, ox=10, oy=-35, fx=8, fy=-10, bx=-7, by=-9, ca=184, cb=214, cw=4.8)),
			(12, dict(hx=0, hy=-31, lean=6, head=6, sx=-9, sy=-38, a=190, ox=11, oy=-36, fx=6, fy=-6, bx=-7, by=-4, ca=214, cb=246, cw=6.28)),
			(16, dict(hy=-31, cw=12.57))]),
		# 11 착지: 깊게 웅크려 받아 내고 망토가 내려앉으며 일어선다
		play([(0, dict(hx=1, hy=-20, lean=15, head=6, sx=-9, sy=-25, a=172, behind=1, ox=11, oy=-22, fx=9, bx=-9, ca=205, cb=235)),
			(2, dict(hx=2, hy=-16, lean=21, head=8, sx=-10, sy=-21, a=164, ox=10, oy=-10, fx=10, bx=-10, ca=178, cb=196, cw=1.5)),
			(6, dict(hx=2, hy=-18, lean=17, head=5, sx=-8, sy=-20, a=150, ox=9, oy=-14, ca=142, cb=150, cw=3)),
			(11, dict(hx=1, hy=-24, lean=7, head=2, sx=2, sy=-22, a=88, behind=0, ox=-4, oy=-23, fx=7, bx=-7, ca=122, cb=130, cw=4.6)),
			(15, dict(BASE, cw=6))]),
		# 12 이단 점프: 몸을 말아 앞으로 한 바퀴 돌고 검을 펼치며 풀린다
		play([(0, dict(toe=1, hx=0, hy=-29, lean=8, sx=-6, sy=-32, a=170, behind=1, ox=8, oy=-26, fx=7, fy=-15, bx=0, by=-12, ca=125, cb=130, spin=0)),
			(3, dict(hy=-28, lean=18, head=10, sx=-3, sy=-27, a=182, ox=9, oy=-22, fx=8, fy=-20, bx=2, by=-16, ca=140, cb=172, cl=26, spin=75, cw=1.5)),
			(10, dict(hy=-28, lean=18, head=10, sx=-3, sy=-27, a=188, ca=150, cb=190, spin=305, cw=4)),
			(13, dict(hy=-31, lean=4, head=0, sx=-9, sy=-34, a=176, ox=10, oy=-36, fx=8, fy=-15, bx=-7, by=-9, ca=150, cb=170, cl=31, spin=360, cw=5)),
			(15, dict(spin=360, cw=6))]),
	]


def main():
	P = load(); S = sheet(); o = np.zeros((H * len(S), W * COLS, 4), np.uint8)
	for r, row in enumerate(S):
		for c, k in enumerate(row):
			f = frame(P, k); o[r * H:(r + 1) * H, c * W:(c + 1) * W] = f
			if f[0, :, 3].any() or f[:, 0, 3].any() or f[:, -1, 3].any(): print("잘림", r, c)
	Image.fromarray(o).save(os.path.join(HD, "player_arden_act.png")); print(o.shape)


if __name__ == "__main__":
	main()
