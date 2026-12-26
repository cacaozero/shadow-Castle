#!/usr/bin/env python3
# 거대어(leviathan) 시트: 머리는 tools/hd_src/boss/leviathan/base.png 에서 자르고, 몸통·지느러미·꼬리는
# 등뼈 곡선을 따라 새로 그린다 (꼬리까지 이어지는 긴 물뱀).
#   python3 tools/leviathan_rig.py  ->  assets/sprites/hd/boss_leviathan.png
# 칸 240x200, 8열 5행, 몸 가운데 = 칸 가운데. 게임에서 2배로 보여 준다 (boss.gd _fish_rig)
#   0 헤엄 / 1 돌진 / 2 예고(몸을 움츠리고 입을 벌림) / 3 머리 들고 뱉기·포효 / 4 솟구치기(오름 -> 꼭대기 -> 내리꽂기)
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
CW, CH, COLS = 240, 200, 8
MID = 20      # 0~3행 자세는 칸 높이 160 기준으로 적었으므로 그만큼 내린다
OUT = (10, 9, 18)
BACK = [(150, 150, 166), (112, 113, 128), (78, 80, 94), (54, 56, 70)]     # 등 비늘 (밝음 -> 어두움)
SIDE = [(38, 42, 54), (28, 32, 44), (10, 16, 58), (6, 10, 44)]            # 옆구리 (남빛)
BELLY = [(128, 126, 142), (104, 96, 116), (80, 68, 90), (58, 46, 68)]     # 배 비늘판
FIN = [(214, 212, 230), (158, 158, 176), (104, 106, 124), (66, 68, 84)]
EYE = [(255, 190, 90), (232, 140, 30), (150, 40, 50)]


def head_cut():
	"""기준 그림에서 머리만: 목 앞에서 비스듬히 자르고 아래 지느러미는 뺀다. (그림, 목 이음점)"""
	b = np.array(Image.open(os.path.join(ROOT, "tools/hd_src/boss/leviathan/base.png")).convert("RGBA"))
	b[b[..., 3] < 128] = 0
	h = b[0:60, 60:124].copy()
	for y in range(h.shape[0]):
		for x in range(h.shape[1]):
			X, Y = x + 60, y
			keep = X >= 84 - max(0, 24 - Y) * 0.9 and Y < 58
			if Y < 26: keep = X >= 62 + max(0, Y - 2) * 0.55
			if Y >= 24 and X < 76: keep = False
			if Y > 55 and X < 118: keep = False
			if not keep: h[y, x] = 0
	return h


HEAD = head_cut()
NECK = (22.0, 38.0)      # 머리 그림에서 목 이음점


def jaw(head, a):
	"""아래턱을 a 도 더 벌린다 (턱 뿌리 둘레로 돌림)"""
	if abs(a) < 0.5: return head
	h, w = head.shape[:2]
	hinge = (29.0, 44.0)
	low = np.zeros_like(head); up = head.copy()
	for y in range(h):
		for x in range(w):
			if x >= 27 and y >= 43 + max(0, (x - 40)) * 0.06:
				low[y, x] = head[y, x]; up[y, x] = 0
	r = math.radians(a); c, s = math.cos(r), math.sin(r)
	out = np.zeros_like(head)
	# 벌어진 입속
	for y in range(h):
		for x in range(w):
			dx, dy = x - hinge[0], y - hinge[1]
			ang = math.degrees(math.atan2(dy, dx)); d = math.hypot(dx, dy)
			if -6 < ang < a + 4 and d < 25: out[y, x] = (52, 14, 30, 255) if d > 8 else (28, 8, 20, 255)
	for y in range(h):
		for x in range(w):
			dx, dy = x - hinge[0], y - hinge[1]
			sx, sy = int(round(hinge[0] + dx * c + dy * s)), int(round(hinge[1] - dx * s + dy * c))
			if 0 <= sx < w and 0 <= sy < h and low[sy, sx, 3]: out[y, x] = low[sy, sx]
	m = up[..., 3] > 0
	out[m] = up[m]
	return out


def put(img, x, y, c):
	if 0 <= x < CW and 0 <= y < CH: img[y, x] = (*c, 255)


def radius(u):
	"""u 0 목 -> 1 꼬리 끝"""
	if u < 0.22: return 15.5 + 5.0 * math.sin(u / 0.22 * math.pi / 2)
	return 3.0 + 17.5 * (1 - ((u - 0.22) / 0.78)) ** 0.85


def spike(img, bx, by, ang, ln, wd, curl=0.0):
	"""지느러미 가시 하나: 뿌리에서 ang 쪽으로, 끝으로 갈수록 가늘고 조금 휜다"""
	pts = []
	x, y, a = bx, by, ang
	n = max(2, int(ln * 2))
	for i in range(n + 1):
		pts.append((x, y, wd * (1 - i / n) ** 0.8, a))
		x += math.cos(a) * ln / n; y += math.sin(a) * ln / n
		a += curl / n
	for grow, pas in ((1.1, 0), (0.0, 1)):
		for (x, y, r, a) in pts:
			rr = r + grow
			for yy in range(int(y - rr) - 1, int(y + rr) + 2):
				for xx in range(int(x - rr) - 1, int(x + rr) + 2):
					dx, dy = xx - x, yy - y
					if dx * dx + dy * dy > rr * rr + 0.2: continue
					if pas == 0: put(img, xx, yy, OUT)
					else:
						v = (-math.sin(a) * dx + math.cos(a) * dy) / max(rr, 0.6)
						lit = -0.6 * dy - 0.4 * dx
						put(img, xx, yy, FIN[0] if lit > 0.35 * rr else FIN[1] if lit > -0.15 * rr else FIN[2] if lit > -0.6 * rr else FIN[3])


def fan(img, bx, by, ang, ln, spread, n, wave=0.0):
	"""부챗살 지느러미: 살 n 개 + 살 사이 얇은 막"""
	rays = []
	for i in range(n):
		k = i / (n - 1) if n > 1 else 0.5
		a = ang + (k - 0.5) * spread + wave * (0.3 + k)
		l = ln * (1.0 - 0.45 * k)
		rays.append((a, l))
	for i in range(n - 1):
		a0, l0 = rays[i]; a1, l1 = rays[i + 1]
		for t in np.linspace(0, 1, 26):
			a = a0 + (a1 - a0) * t
			l = (l0 + (l1 - l0) * t) * (1 - 0.32 * math.sin(math.pi * t))
			for d in np.arange(0, l, 0.5):
				put(img, int(round(bx + math.cos(a) * d)), int(round(by + math.sin(a) * d)), (30, 40, 74) if d < l - 1.4 else OUT)
	for a, l in reversed(rays):
		spike(img, bx, by, a, l, 1.9, 0.25)


def draw(ctrl, head_ang, jaw_a=0.0, fin=0.0, tail=0.0, erect=0.0, glow=0, oy=MID):
	"""ctrl: 목 -> 꼬리 조절점(칸 좌표), head_ang: 머리 기울기(도, + 는 아래로)"""
	img = np.zeros((CH, CW, 4), np.uint8)
	# 캣멀롬 곡선을 같은 길이로 나눔
	P = [np.array((p[0], p[1] + oy), float) for p in ctrl]
	P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
	raw = []
	for i in range(1, len(P) - 2):
		for t in np.linspace(0, 1, 40, endpoint=False):
			a, b, c, d = P[i - 1], P[i], P[i + 1], P[i + 2]
			raw.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
	raw.append(P[-2])
	raw = np.array(raw)
	seg = np.r_[0, np.cumsum(np.hypot(*np.diff(raw, axis=0).T))]
	L = seg[-1]
	n = int(L * 1.5)
	s = np.linspace(0, L, n)
	px, py = np.interp(s, seg, raw[:, 0]), np.interp(s, seg, raw[:, 1])
	tx, ty = np.gradient(px), np.gradient(py)
	ln = np.hypot(tx, ty); tx /= ln; ty /= ln
	# 목 -> 꼬리로 가므로 앞은 -t. 등 쪽 법선: 오른쪽을 볼 때 위
	nx, ny = -ty, tx            # t=(-1,0) 이면 n=(0,-1) 위
	rad = np.array([radius(k) for k in np.linspace(0, 1, n)])
	at = lambda u: min(n - 1, max(0, int(u * (n - 1))))
	# 꼬리 지느러미 (맨 뒤)
	j = n - 1
	ta = math.atan2(ty[j], tx[j]) + tail
	fan(img, px[j] - tx[j] * 3, py[j] - ty[j] * 3, ta + 0.62, 34, 0.75, 4, 0.0)
	fan(img, px[j] - tx[j] * 3, py[j] - ty[j] * 3, ta - 0.62, 30, -0.75, 4, 0.0)
	# 등지느러미 (몸 뒤)
	for k, u in enumerate(np.linspace(0.05, 0.86, 12)):
		i = at(u)
		a = math.atan2(ny[i], nx[i])
		# 뒤로 눕는다: 등 법선에서 꼬리 쪽으로
		lean = 0.85 - 0.5 * erect
		dirx = nx[i] * math.cos(lean) + tx[i] * math.sin(lean); diry = ny[i] * math.cos(lean) + ty[i] * math.sin(lean)
		l = (26 - 15 * u) * (1.0 + 0.2 * erect) + (3 if k % 2 == 0 else -3)
		spike(img, px[i] + nx[i] * (rad[i] - 3), py[i] + ny[i] * (rad[i] - 3), math.atan2(diry, dirx), l, 3.0 - 1.4 * u, 0.35 + fin * 0.15)
	# 뒤쪽 가슴지느러미
	i = at(0.2)
	fan(img, px[i] - nx[i] * rad[i] * 0.55 - tx[i] * 5, py[i] - ny[i] * rad[i] * 0.55 - ty[i] * 5, math.atan2(-ny[i] + ty[i] * 0.4, -nx[i] + tx[i] * 0.4) + fin * 0.5, 24, 0.7, 3)
	# 몸통: 픽셀마다 가장 가까운 등뼈 점
	ys, xs = np.mgrid[0:CH, 0:CW]
	best = np.full((CH, CW), 9.0); idx = np.zeros((CH, CW), int); vv = np.zeros((CH, CW))
	for i in range(n):
		r = rad[i] + 1.2
		x0, x1 = max(0, int(px[i] - r) - 1), min(CW, int(px[i] + r) + 2)
		y0, y1 = max(0, int(py[i] - r) - 1), min(CH, int(py[i] + r) + 2)
		if x0 >= x1 or y0 >= y1: continue
		dx, dy = xs[y0:y1, x0:x1] - px[i], ys[y0:y1, x0:x1] - py[i]
		q = np.hypot(dx, dy) / rad[i]
		m = q < best[y0:y1, x0:x1]
		best[y0:y1, x0:x1][m] = q[m]; idx[y0:y1, x0:x1][m] = i
		vv[y0:y1, x0:x1][m] = ((dx * nx[i] + dy * ny[i]) / rad[i])[m]
	for y in range(CH):
		for x in range(CW):
			q = best[y, x]
			if q > 9 - 1e-6: continue
			i = idx[y, x]; r = rad[i]; v = vv[y, x]
			if q > 1.0 + 0.9 / r: continue
			if q > 1.0 - 0.35 / r: put(img, x, y, OUT); continue
			sl = s[i]
			if v > 0.52:                       # 등: 겹비늘
				scale = (sl + (v - 0.52) * r * 0.9) % 7.0
				c = BACK[0] if v > 0.8 and scale > 3.0 else BACK[1] if v > 0.68 and scale > 1.2 else BACK[2] if scale > 1.0 else BACK[3]
			elif v > -0.34:                    # 옆구리
				wob = 0.1 * math.sin(sl * 0.42) + 0.05 * math.sin(sl * 1.3)
				c = SIDE[0] if v > 0.36 + wob else SIDE[1] if v > 0.12 + wob else SIDE[2] if v > -0.14 + wob else SIDE[3]
				# 비늘 반짝임: 엇갈린 점
				if r > 7 and int(sl) % 6 == 0 and abs(((v * r) % 5.0) - 2.5) < 0.55 and v > -0.1: c = BACK[3]
			else:                              # 배 비늘판
				plate = sl % 8.0
				c = BELLY[0] if plate < 2.2 and v > -0.8 else BELLY[1] if plate < 5.0 and v > -0.88 else BELLY[2]
				if plate > 7.0: c = BELLY[3]
				if v < -0.86: c = BELLY[3]
				if v > -0.42: c = SIDE[3]
			put(img, x, y, c)
	# 옆줄 발광 구슬
	for u in np.linspace(0.1, 0.9, 9):
		i = at(u); r = 3.0 - 1.6 * u
		cx, cy = px[i] + nx[i] * rad[i] * 0.3, py[i] + ny[i] * rad[i] * 0.3
		for yy in range(int(cy) - 4, int(cy) + 5):
			for xx in range(int(cx) - 4, int(cx) + 5):
				d = math.hypot(xx - cx, yy - cy)
				if d < r * 0.62 + 0.3: put(img, xx, yy, (255, 236, 170) if glow and d < r * 0.4 else EYE[0] if d < r * 0.4 or glow else EYE[1])
				elif d < r + 0.3: put(img, xx, yy, BACK[2] if not glow else EYE[1])
				elif d < r + 1.0: put(img, xx, yy, OUT)
	# 앞쪽 가슴지느러미
	i = at(0.16)
	fan(img, px[i] - nx[i] * rad[i] * 0.45, py[i] - ny[i] * rad[i] * 0.45, math.atan2(-ny[i] + ty[i] * 0.9, -nx[i] + tx[i] * 0.9) - fin * 0.6, 32, 0.8, 4)
	# 머리
	h = jaw(HEAD, jaw_a)
	hh, hw = h.shape[:2]
	r = math.radians(head_ang); c, sn = math.cos(r), math.sin(r)
	nxp, nyp = px[0], py[0]
	for y in range(CH):
		for x in range(CW):
			dx, dy = x - nxp, y - nyp
			sx, sy = int(round(NECK[0] + dx * c + dy * sn)), int(round(NECK[1] - dx * sn + dy * c))
			if 0 <= sx < hw and 0 <= sy < hh and h[sy, sx, 3]: img[y, x] = h[sy, sx]
	return img


def swim(ph, amp=11.0, x0=172, y0=76, length=126, pitch=0.0):
	"""물결치는 몸: 머리 쪽은 조금, 꼬리 쪽은 크게"""
	pts = []
	for k in range(7):
		u = k / 6
		pts.append((x0 - length * u, y0 + 8 * math.sin(u * math.pi) - amp * (0.18 + u) * math.sin(ph - u * 4.6) + pitch * u))
	return pts


def sheet():
	rows = [[] for _ in range(5)]
	T = math.tau
	for f in range(8):
		ph = f / 8 * T
		rows[0].append(draw(swim(ph), 3 * math.sin(ph + 0.5), 2 + 2 * math.sin(ph), math.sin(ph), 0.35 * math.sin(ph - 5.2)))
		rows[1].append(draw(swim(ph * 1.0, 5.0, 176, 80, 138), 6 + 2 * math.sin(ph), 14, -0.9 + 0.2 * math.sin(ph), 0.3 * math.sin(ph - 5.2), -0.4, 1))
		# 예고: 목을 S 자로 뒤로 당기며 입이 점점 벌어짐
		k = min(1.0, f / 5); e = 1 - (1 - k) ** 2; j = 1.2 * math.sin(f * 2.4) if f > 4 else 0
		p = [(172 - 22 * e, 76 - 14 * e + j), (150 - 22 * e, 74 - 8 * e), (124 - 12 * e, 90 + 6 * e), (98, 98 + 6 * e), (74 + 6 * e, 88 + 4 * e), (54 + 10 * e, 74 - 6 * e), (44 + 12 * e, 62 - 14 * e)]
		rows[2].append(draw(p, -10 * e, 4 + 16 * e, 0.6 * e, -0.3 * e, e, int(f % 2 == 1 or f > 4)))
		# 뱉기: 머리를 높이 들었다가(0~2) 앞으로 내지르며 크게 벌림(3~5), 다물며 돌아옴
		K = [(0.3, 8), (0.8, 6), (1.0, 14), (1.15, 26), (1.1, 28), (1.0, 24), (0.85, 14), (0.7, 6)][f]
		e = K[0]; fw = [0, -5, -8, 8, 7, 4, 1, 0][f]
		p = [(158 + fw, 76 - 26 * e), (144 + fw * 0.5, 84 - 8 * e), (128, 100), (106, 108 + 2 * e), (82, 100 + 4 * e), (62, 90), (48, 84 + 5 * math.sin(ph))]
		rows[3].append(draw(p, -14 * e + fw * 1.2, K[1], 0.7, 0.3 * math.sin(ph), e, int(2 <= f <= 5)))
		# 솟구치기: 머리 각도 -62 -> +62 도의 활 모양
		a = math.radians([-60, -46, -28, -8, 14, 34, 50, 62][f])
		bend = 0.95 * math.cos(a) + 0.1
		pts = []
		x, y, th = 0.0, 0.0, a
		for k in range(7):
			pts.append((x, y))
			x -= math.cos(th) * 20; y -= math.sin(th) * 20
			th -= bend / 5.0 if f >= 2 else bend / 9.0
		pts = np.array(pts)
		hx, hy = math.cos(a) * 34, math.sin(a) * 34      # 머리까지 넣어 가운데 맞춤
		mnx, mxx = min(pts[:, 0].min(), hx), max(pts[:, 0].max(), hx)
		mny, mxy = min(pts[:, 1].min(), hy), max(pts[:, 1].max(), hy)
		pts += np.array([CW / 2 - (mnx + mxx) / 2, CH / 2 - (mny + mxy) / 2 + 2])
		rows[4].append(draw([tuple(q) for q in pts], math.degrees(a), 22 if f < 3 else 16, 0.8 - 0.2 * f, 0.25 * math.sin(f * 1.3), 0.6, 1, 0))
	out = np.zeros((CH * 5, CW * COLS, 4), np.uint8)
	for r, row in enumerate(rows):
		for c, im in enumerate(row): out[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW] = im
	return Image.fromarray(out)


if __name__ == "__main__":
	im = sheet()
	im.save(os.path.join(ROOT, "assets/sprites/hd/boss_leviathan.png"))
	print(im.size)
