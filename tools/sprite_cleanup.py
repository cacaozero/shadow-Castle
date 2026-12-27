#!/usr/bin/env python3
# 새 그림체 시트 다듬기 (2026-12-27): 자동 생성 때 섞여 든 흰 줄·불꽃 얼룩·잘린 몸, 구르기의 동그란 덩어리를 고친다.
#   python3 tools/sprite_cleanup.py [이름 ...]   (이름: boss_wyrm, enemy_specter, player_borg ...)
# 깨끗한 칸 하나를 골라 발을 붙인 채 숨쉬기·젖히기·내지르기 자세를 다시 만든다. 다듬은 시트에는 PNG 안에 "cleaned" 표시를 남겨 두 번 고치지 않는다.
# pixellab_hd.py 로 시트를 다시 만들면 이 도구도 다시 돌릴 것
import os
import sys
import numpy as np
from PIL import Image
from PIL.PngImagePlugin import PngInfo
from scipy import ndimage
from boss_rig import poly_mask

HD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets/sprites/hd")


def cell(a, c, r, s): return a[r * s:(r + 1) * s, c * s:(c + 1) * s].copy()


def put(a, c, r, s, im): a[r * s:(r + 1) * s, c * s:(c + 1) * s] = im


def foot(im):
	ys = np.nonzero(im[..., 3] > 200)[0]
	return int(ys.max()) + 1 if len(ys) else im.shape[0]


def warp(im, k=0.0, sy=1.0, sx=1.0, dx=0.0):
	"""발을 붙인 채 앞(+)뒤(-)로 기울이고(k) 납작하게·길게(sy, sx). 도트가 번지지 않게 줄 단위로 옮긴다"""
	h, w = im.shape[:2]; f = foot(im); out = np.zeros_like(im)
	xs = np.nonzero(im[..., 3] > 200)[1]; cx = (xs.min() + xs.max()) / 2 if len(xs) else w / 2
	for y in range(h):
		src = f - 1 - int(round((f - 1 - y) / sy))
		if not 0 <= src < h: continue
		off = int(round(k * (f - 1 - y) * (0.4 + 0.6 * (f - 1 - y) / max(f, 1)) + dx))
		for x in range(w):
			X = int(round((x - off - cx) / sx + cx))
			if 0 <= X < w: out[y, x] = im[src, X]
	return out


def breathe(im, n):
	"""숨쉬기: 허리 위가 n 도트 내려앉는다 (다리는 그대로)"""
	if n == 0: return im.copy()
	f = foot(im); top = int(np.nonzero(im[..., 3] > 200)[0].min()); mid = top + int((f - top) * 0.55)
	out = im.copy(); out[:mid] = 0
	out[top + n:mid] = im[top:mid - n]
	return out


def biggest(im, keep=12):
	"""몸에서 떨어진 조각을 지운다 (keep 도트보다 큰 것 중 가장 큰 것만 남김)"""
	lab, n = ndimage.label(im[..., 3] > 0, np.ones((3, 3)))
	if n < 2: return im
	sz = ndimage.sum(im[..., 3] > 0, lab, range(1, n + 1)); m = lab == 1 + int(np.argmax(sz))
	out = im.copy(); out[~m] = 0
	return out


def wipe(im, seed, also, grow=0):
	"""seed 색 덩어리와 거기 붙은 also 색을 지우고, 몸 안쪽이면 이웃 색으로 메운다"""
	rgb = im[..., :3].astype(int); op = im[..., 3] > 0
	s = seed(rgb) & op; al = (also(rgb) & op) | s
	lab, n = ndimage.label(al, np.ones((3, 3)))
	bad = np.isin(lab, np.unique(lab[s])) & al if n else s
	out = im.copy(); body = op & ~bad
	near = ndimage.uniform_filter(body.astype(float), 5) > 0.5      # 둘레가 거의 몸이면 구멍을 메운다
	idx = ndimage.distance_transform_edt(~body, return_indices=True)[1]
	fill = bad & near
	out[bad] = 0
	out[fill] = im[idx[0][fill], idx[1][fill]]
	return out


white = lambda c: c.min(-1) > 205
cyan = lambda c: (c[..., 2] > 170) & (c[..., 1] > 170) & (c[..., 0] < 150)
yellow = lambda c: (c[..., 0] > 215) & (c[..., 1] > 190) & (c[..., 2] < 130)
fire = lambda c: (c[..., 0] > 225) & (c[..., 1] > 140) & (c[..., 2] < 120)
pale = lambda c: (c[..., 0] > 200) & (c[..., 1] > 160)


def box(im, x0, y0, x1, y1, fn):
	out = im.copy(); out[y0:y1, x0:x1] = fn(im)[y0:y1, x0:x1]
	return out


def scale2x(a):
	h, w = a.shape[:2]; p = np.pad(a, ((1, 1), (1, 1), (0, 0)), "edge")
	B, D, F, H = p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[2:, 1:-1]
	eq = lambda q, r: (q == r).all(-1)
	c = ~eq(B, H) & ~eq(D, F); o = np.repeat(np.repeat(a, 2, 0), 2, 1)
	for (yy, xx, m, v) in ((0, 0, eq(D, B), D), (0, 1, eq(B, F), F), (1, 0, eq(D, H), D), (1, 1, eq(H, F), F)):
		m = m & c; t = o[yy::2, xx::2]; t[m] = v[m]
	return o


def turn(im, deg, floor):
	"""웅크린 몸을 도트가 덜 깨지게(4배로 키워) 돌리고 바닥에 붙인다"""
	ys, xs = np.nonzero(im[..., 3] > 200); cy, cx = (ys.min() + ys.max()) / 2, (xs.min() + xs.max()) / 2
	big = scale2x(scale2x(im)); r = np.radians(deg); c, s = np.cos(r), np.sin(r); h, w = im.shape[:2]
	yy, xx = np.mgrid[0:h, 0:w]; dx, dy = xx - w / 2, yy - h / 2
	X = np.round((cx + dx * c + dy * s) * 4 + 1.5).astype(int); Y = np.round((cy - dx * s + dy * c) * 4 + 1.5).astype(int)
	ok = (X >= 0) & (X < w * 4) & (Y >= 0) & (Y < h * 4); out = np.zeros_like(im); out[ok] = big[Y[ok], X[ok]]
	out = biggest(out); f = foot(out); return np.roll(out, floor - f, 0)


def tail(im, ln, sway, ghost):
	"""허리에서 뚝 잘린 몸 아래를 꼬리(유령은 흩어지는 자락)로 잇는다"""
	f = foot(im); row = f - 4; xs = np.nonzero(im[row, :, 3] > 200)[0]
	if not len(xs): return im
	# 가장 넓게 이어진 몸 (날개 끝은 빼고 가운데에 가까운 쪽)
	runs = np.split(xs, np.nonzero(np.diff(xs) > 1)[0] + 1); run = max(runs, key=len); x0, x1 = run[0], run[-1]
	cx, w0 = (x0 + x1) / 2, (x1 - x0 + 1) / 2; out = im.copy(); out[row + 1:, x0 - 1:x1 + 2] = 0
	for j in range(ln):
		u = j / ln; w = w0 * (1 - u) ** (0.75 if ghost else 1.1) + 0.6; c = cx + sway * np.sin(u * 3.0) * u * 1.4
		for x in range(int(np.floor(c - w)), int(np.ceil(c + w)) + 1):
			d = (x - c) / w
			if abs(d) > 1 or not (0 <= row + j < 96 and 0 <= x < 96): continue
			if ghost and (0.62 + 0.3 * np.sin(x * 0.95 + cx) + 0.12 * np.sin(x * 2.3) < u): continue      # 너덜너덜한 자락
			px = im[row - (j % 5), int(np.clip(cx + d * (w0 - 1.5), x0, x1))].copy()
			if px[3] < 200: px = im[row, int(cx)].copy()
			if abs(d) > 1 - 1.1 / max(w, 1.1): px[:3] = (12, 10, 22)
			if ghost: px[3] = int(255 * (1 - u * 0.75))
			out[row + j, x] = px
	return out


def idle4(a, s, r, base, amp=(0, 1, 2, 1)):
	for c, n in enumerate(amp): put(a, c, r, s, breathe(base, n))


def strike(a, s, base, wr, ar, back=0.10, fwd=0.20):
	"""예고 2장(웅크리며 젖힘) + 공격 2장(앞으로 내지름)"""
	put(a, 0, wr, s, warp(base, -back * 0.6, 0.97)); put(a, 1, wr, s, warp(base, -back, 0.93, 1.03))
	put(a, 0, ar, s, warp(base, fwd, 0.96, 1.05, 4)); put(a, 1, ar, s, warp(base, fwd * 0.6, 0.98, 1.0, 2))


SKIN = {(213, 211, 225): (240, 190, 154), (197, 195, 208): (222, 162, 126)}
NINA = {(157, 160, 174): (104, 170, 162), (136, 141, 153): (82, 148, 146), (123, 127, 141): (66, 132, 136), (109, 114, 129): (54, 116, 126), (97, 103, 117): (44, 102, 116),
	(85, 91, 107): (36, 88, 104), (77, 82, 97): (32, 78, 96), (73, 73, 105): (30, 66, 92), (52, 49, 82): (28, 48, 78), (31, 26, 41): (92, 50, 34), (24, 21, 30): (72, 38, 28), (18, 15, 23): (56, 30, 24)}


# 레오 등의 알아보기 힘든 붉은 막대(석궁)를 지울 자리: 칸마다 (왼쪽 끝 x, 아래 끝 y), 화살통 입구 (x, y)와 기울기(도)
LEO_BACK = [(47, 43, 43, 27, 24), (47, 43, 43, 28, 24), (46, 43, 42, 29, 26), (46, 43, 42, 29, 26),
	(47, 43, 43, 27, 24), (47, 43, 43, 27, 24), (47, 45, 42, 27, 24), (47, 45, 42, 27, 24), (50, 45, 48, 31, 8), (48, 52, 46, 37, 8)]


def leo_quiver(a):
	"""등에 멘 것을 화살통(가죽 통 + 흰 깃 화살 셋)으로 바꾼다. 몸 뒤에 그려 몸은 그대로"""
	for i, (lx, ly, qx, qy, deg) in enumerate(LEO_BACK):
		c, r = i % 4, i // 4
		im = cell(a, c, r, 96); im[:ly, :lx] = 0
		t = np.deg2rad(deg); ux, uy = np.sin(t), np.cos(t)   # 통의 길이 방향 (아래로 갈수록 등 쪽)
		q = np.zeros_like(im)
		for y in range(96):
			for x in range(96):
				l = (x - qx) * ux + (y - qy) * uy; w = (x - qx) * uy - (y - qy) * ux
				col = None
				if 0 <= l < 20 and abs(w) <= 3.2:
					col = (150, 98, 52) if w < -1.4 else (112, 66, 38) if w < 1.4 else (76, 44, 32)
					if l < 2.2 or 13 <= l < 15: col = (214, 160, 72) if w < 0.6 else (160, 104, 48)
				elif -9 <= l < 0:
					for k, top in ((-2.4, -7.2), (0.2, -9.0), (2.6, -6.4)):
						if l < top: continue
						if l < top + 5 and abs(w - k) <= 1.0: col = (236, 232, 220) if w - k < 0.2 else (168, 170, 182)
						elif abs(w - k) <= 0.5: col = (156, 112, 66)
				if col: q[y, x] = (*col, 255)
		m = q[..., 3] > 0
		q[ndimage.binary_dilation(m) & ~m] = (16, 14, 22, 255)
		body = im[..., 3] > 0
		q[body] = im[body]
		put(a, c, r, 96, q)
	return a


def flesh(a, cloth=None):
	"""하얗게 뜬 얼굴·손에 혈색을 넣는다. cloth = 옷 색 바꾸기 표"""
	o = a.copy(); key = a[..., :3].astype(int); on = a[..., 3] > 0; is_c = lambda c: on & (key == c).all(-1)
	skin = np.zeros(on.shape, bool)
	for c in SKIN: skin |= is_c(c)
	near = ndimage.convolve(skin.astype(int), np.ones((3, 3), int), mode="constant")
	white_ = is_c((248, 246, 243)); run = ndimage.binary_opening(white_, np.ones((1, 3)))      # 가로로 긴 흰 줄은 책장·두건
	if cloth:
		for c, n in cloth.items(): o[is_c(c), :3] = n
	for c, n in SKIN.items(): o[is_c(c), :3] = n
	o[white_ & ~run & (near >= 2), :3] = (255, 216, 184)
	for c in ((157, 160, 174), (136, 141, 153)): o[is_c(c) & (near >= 2), :3] = (200, 138, 108)
	return o


def fix(name, a):
	if name.startswith("boss_"):
		s = 192; b0 = cell(a, 0, 0, s)
		if name == "boss_chaos":
			b0 = box(b0, 110, 85, 128, 125, lambda i: wipe(i, white, pale)); idle4(a, s, 0, b0)
			for c, k in enumerate((0.0, 0.03, 0.05, 0.02)): put(a, c, 1, s, warp(b0, k, (1, .985, .97, .985)[c]))
			put(a, 0, 2, s, warp(b0, -0.06, 0.96)); put(a, 1, 2, s, warp(b0, -0.11, 0.92, 1.03))
			put(a, 0, 3, s, warp(b0, 0.17, 0.96, 1.04, 4)); put(a, 1, 3, s, warp(b0, 0.10, 0.98))
		elif name == "boss_knight": idle4(a, s, 0, box(b0, 108, 80, 128, 96, lambda i: wipe(i, white, white))); i = cell(a, 0, 3, s); i[i[..., 3] < 200] = 0; put(a, 0, 3, s, biggest(i))
		elif name == "boss_wyrm": idle4(a, s, 0, b0); strike(a, s, b0, 2, 3, 0.08, 0.16)
		elif name == "boss_tempest":
			strike(a, s, b0, 2, 3, 0.08, 0.16)
			for c in range(4): put(a, c, 1, s, biggest(cell(a, c, 1, s)))
		elif name == "boss_undertaker": strike(a, s, b0, 2, 3)
		elif name == "boss_king":
			w = cell(a, 3, 1, s); put(a, 0, 3, s, warp(w, 0.16, 0.95, 1.04, 6)); put(a, 1, 3, s, warp(w, 0.10, 0.97, 1.0, 3))
		elif name == "boss_commander":
			c3 = cell(a, 3, 0, s); idle4(a, s, 0, c3)
			for c in (0, 1): put(a, c, 2, s, biggest(cell(a, c, 2, s)))
			w = cell(a, 1, 2, s); put(a, 0, 3, s, warp(biggest(w), 0.2, 0.95, 1.04, 6)); put(a, 1, 3, s, warp(biggest(w), 0.12, 0.97, 1.0, 3))
			red = lambda c: (c[..., 0] > 140) & (c[..., 1] < 90)
			for c in range(4):
				i = cell(a, c, 1, s); j = wipe(i, lambda q: red(q) | white(q), lambda q: red(q) | (q.min(-1) > 150)); i[112:] = j[112:]; put(a, c, 1, s, biggest(i))
		elif name == "boss_captain": put(a, 1, 3, s, warp(cell(a, 1, 2, s), 0.12, 0.97, 1.0, 3))
	elif name.startswith("enemy_"):
		s = 96; b0 = cell(a, 0, 0, s)
		if name == "enemy_archer": put(a, 0, 2, s, biggest(cell(a, 0, 2, s)))
		elif name == "enemy_spellblade":
			put(a, 1, 1, s, warp(cell(a, 0, 1, s), -0.10, 0.95)); put(a, 0, 2, s, warp(b0, 0.24, 0.95, 1.04, 4)); put(a, 1, 2, s, warp(b0, 0.14, 0.97, 1.0, 2))
		elif name == "enemy_firedrake" or name == "enemy_mage": strike(a, s, b0, 1, 2, 0.14, 0.24)
		elif name == "enemy_shieldbearer": put(a, 1, 2, s, warp(cell(a, 0, 1, s), 0.12, 0.98, 1.0, 2))
		elif name == "enemy_bonethrower":
			put(a, 1, 1, s, warp(b0, -0.16, 0.95)); put(a, 0, 2, s, warp(cell(a, 1, 2, s), 0.16, 0.96, 1.0, 2))
		elif name in ("enemy_harpy", "enemy_ghoul", "enemy_knifer"):
			for r in range(4):
				for c in range(4):
					i = cell(a, c, r, s)
					if i[..., 3].any(): i[i[..., 3] < 200] = 0; put(a, c, r, s, biggest(i))
		elif name in ("enemy_specter", "enemy_bat"):
			g = name == "enemy_specter"
			for r in range(4):
				for c in range(4):
					i = cell(a, c, r, s)
					if not i[..., 3].any(): continue
					i[i[..., 3] < 200] = 0; f = foot(i)
					if g: i = np.roll(i, -10, 0)
					put(a, c, r, s, tail(i, 22 if g else 15, (3 if g else -5) + np.sin(c * 1.6) * 2, g))
	elif name == "npc_nina":
		b = flesh(a, NINA)
		for r in range(3):      # 신발 앞코의 밝은 점은 살색이 아니라 가죽색
			q = b[r * 96 + 68:r * 96 + 96]; q[(q[..., :3].astype(int) == (240, 190, 154)).all(-1) | (q[..., :3].astype(int) == (222, 162, 126)).all(-1), :3] = (150, 122, 70)
		a = b
	elif name == "npc_godwin":      # 흰 수염은 두고 얼굴과 팔에만 혈색
		b = flesh(a)
		for r in range(3):
			for c in range(4):
				i = cell(a, c, r, 96)
				if not i[..., 3].any(): continue
				top = int(np.nonzero(i[..., 3] > 200)[0].min()); j = cell(b, c, r, 96); j[top + 8:top + 17, 36:56] = i[top + 8:top + 17, 36:56]; put(b, c, r, 96, j)
		a = b
	elif name == "npc_marta": a = flesh(a)
	elif name == "npc_leo": a = leo_quiver(flesh(a))
	elif name == "npc_finn": idle4(a, 96, 0, cell(a, 0, 0, 96), (0, 0, 1, 1))
	elif name.startswith("player_"):
		s = 96; who = name[7:]
		cr = cell(a, 6, 5, s)                      # 구르기: 웅크린 자세를 눌러 몸을 말고 한 바퀴 (둥근 덩어리·속도선 없이)
		ball = warp(biggest(cr), 0.18, 0.66, 0.92); fl = foot(cr)
		for c, d in enumerate((55, 125, 195, 265, 325)): put(a, 1 + c, 5, s, turn(ball, d, fl))
		if who == "borg":
			for c in (5, 6, 7): put(a, c, 3, s, wipe(cell(a, c, 3, s), cyan, lambda q: cyan(q) | (q.min(-1) > 225)))
			up = cell(a, 1, 11, s); lo = cell(a, 0, 11, s)      # 손에 터지던 노란 불꽃 대신 손을 들었다 내린다
			for c, i in ((2, breathe(up, 1)), (3, up), (4, breathe(up, 1)), (5, lo)): put(a, c, 11, s, i)
		if who == "arden":      # 아르덴은 관절 시트의 공중제비 자세로 구른다
			t = np.array(Image.open(os.path.join(HD, "player_arden_act.png")).convert("RGBA"))[12 * 112:13 * 112]
			for c, k in enumerate((3, 5, 7, 9, 11)):
				i = biggest(t[8:104, k * 144 + 24:k * 144 + 120].copy()); put(a, 1 + c, 5, s, np.roll(i, fl - foot(i) + 1, 0))
			put(a, 4, 11, s, cell(a, 3, 11, s))
			for r, cs in ((6, (2, 3, 4)), (14, range(8))):
				for c in cs:
					i = cell(a, c, r, s); lab, n = ndimage.label(i[..., 3] > 200, np.ones((3, 3)))
					for k in range(1, n + 1):      # 활에서 떨어져 떠 있는 화살촉까지 화살대를 잇는다
						ys, xs = np.nonzero(lab == k)
						if xs.min() < 78 or len(xs) > 20 or not 18 < ys.mean() < 44: continue
						y = int(round(ys.mean())); row = np.nonzero(i[y, :xs.min(), 3] > 200)[0]
						if len(row): i[y, row.max() + 1:xs.min()] = (150, 128, 104, 255)
					put(a, c, r, s, i)
			i = cell(a, 0, 6, s); i[58:, 74:] = 0; i[i[..., 3] < 200] = 0; put(a, 0, 6, s, i)
		if who == "lisel": put(a, 4, 11, s, breathe(cell(a, 5, 11, s), 1))
		if who == "ian":
			for c in (2, 3, 4, 5): put(a, c, 11, s, wipe(cell(a, c, 11, s), lambda q: (q[..., 0] > 235) & (q[..., 1] > 170) & (q[..., 2] < 90), lambda q: (q[..., 0] > 225) & (q[..., 1] > 135))); put(a, c, 11, s, biggest(cell(a, c, 11, s)))
	return a


def ian_idle(a):
	"""이안 서기 8장(0행): 0번 칸 자세 그대로 천천히 숨쉰다. 가슴 → 머리·앞손 차례로 1도트 내려갔다 올라오고 망토 자락만 살짝 흔들린다.
	(예전 4장은 웅크리며 단검을 치켜들었다 툭 끊겨 경박해 보였다. 빠르기는 player.gd HD_IDLE)"""
	s = 96; base = cell(a, 0, 0, s)
	chest = (0, 0, 1, 1, 1, 1, 0, 0); head = (0, 0, 0, 1, 1, 1, 1, 0); cape = (0, 0, 1, 1, 2, 2, 1, 1)
	for k in range(8):
		im = base.copy()
		if cape[k]:      # 망토 자락: 아래로 갈수록 뒤로 더 밀린다
			for y in range(56, 72):
				n = min(cape[k], 1 + (y >= 63)); e = 37 if y < 65 else 35
				row = base[y, :e].copy(); im[y, :e - n] = row[n:]; im[y, e - n:e] = row[-1]
		if chest[k]:     # 가슴과 뒷팔, 화살통 (허리 어두운 줄 하나가 접힌다)
			im[39:53, :53] = im[38:52, :53].copy(); im[24:39, :41] = im[23:38, :41].copy()
			im[39:48, 53:] = im[38:47, 53:].copy()
		if head[k]: im[24:39, 41:] = base[23:38, 41:]; im[23, 41:] = 0
		if head[k]:      # 앞팔과 단검
			arm = base[47:69, 53:].copy(); im[48:70, 53:][arm[..., 3] > 0] = arm[arm[..., 3] > 0]
			new = np.zeros_like(im[48:70, 53:]); new[:] = arm; keep = base[48:70, 53:].copy(); keep[:, 3:] = 0
			keep[:19] = 0; new[keep[..., 3] > 0] = keep[keep[..., 3] > 0]; im[48:70, 53:] = new
		put(a, k, 0, s, im)
	return a


def ian_run(a):
	"""이안 달리기 8장(1행) = 두 걸음. 대시(9행) 4~7번 칸의 딛기·버티기·차기·뛰기 그림을 그대로 첫 걸음으로 쓰고,
	둘째 걸음은 같은 다리에 반대 팔 자세의 윗몸을 얹고 두 다리의 명암(가까운 다리 밝게, 먼 다리 어둡게)을 맞바꾼다"""
	s = 96; D = {k: cell(a, k, 9, s) for k in (4, 5, 6, 7)}; yy, xx = np.mgrid[:s, :s]; ink = np.array((8, 8, 18, 255), np.uint8)
	white = {k: (d[..., 3] > 0) & (d[..., :3].min(-1) > 95) for k, d in D.items()}      # 단검 날
	for k, d in D.items():      # 망토에 박힌 흰 점(단검 조각)은 지운다
		lab, n = ndimage.label(white[k], np.ones((3, 3)))
		for i in range(1, n + 1):
			if (lab == i).sum() < 9: d[ndimage.binary_dilation(lab == i) & (d[..., 3] > 0) & (np.ptp(d[..., :3].astype(int), -1) < 25) & (d[..., 0] > 60)] = ink; white[k][lab == i] = False
	leg = {4: (yy >= 62) & (xx < 62), 5: (yy >= 65), 6: (yy >= 65) | ((xx >= 50) & (yy >= 59)), 7: (yy >= 65) | ((xx < 39) & (yy >= 62)) | ((xx >= 53) & (yy >= 60))}
	thigh = {4: [(38, 56), (52, 56), (52, 64), (50, 69), (46, 69), (42, 64), (38, 66)], 5: [(38, 58), (51, 58), (51, 66), (45, 66), (38, 66)],
		6: [(38, 56), (52, 56), (55, 62), (47, 66), (40, 66), (36, 66)], 7: [(38, 56), (52, 56), (57, 63), (53, 65), (45, 62), (38, 66), (34, 64)]}
	split = {4: 43, 5: 43, 6: 43, 7: 45}      # 이보다 왼쪽 = 뒤에 있는 다리
	def lower(k):
		d = D[k]; o = np.zeros_like(d); o[poly_mask(thigh[k], s)] = ink
		m = leg[k] & (d[..., 3] > 0) & ~ndimage.binary_dilation(white[k]); o[m] = d[m]; return o
	def upper(k):
		d = D[k].copy(); m = ~leg[k] | (ndimage.binary_dilation(white[k]) & (yy < 70)); d[~m] = 0; return d
	def shade(im, m, near):
		"""장화 갈색만 밝거나 어둡게"""
		r = im[..., :3].astype(int); b = m & (im[..., 3] > 0) & (yy >= 60) & (r[..., 0] > r[..., 2] + 18) & (r[..., 0] < 150)
		lum = r.sum(-1); out = im.copy()
		tone = np.array([(62, 32, 24), (112, 70, 46)] if near else [(38, 19, 17), (62, 31, 24)], np.uint8); out[b, :3] = tone[(lum[b] > (np.median(lum[b]) if b.any() else 0) - 1).astype(int)]
		return out
	def legs(im, k, front_near):
		front = xx >= split[k]; im = shade(im, front, front_near); return shade(im, ~front, not front_near)
	def over(lo, up, dx, dy):
		o = lo.copy(); u = np.roll(up, (dy, dx), (0, 1)); m = u[..., 3] > 0; o[m] = u[m]; return o
	first = [D[4], D[5], D[6], legs(D[7], 7, False)]
	second = [over(legs(lower(4), 4, False), upper(7), -1, 0), over(legs(lower(5), 5, False), upper(6), 0, 3), over(legs(lower(6), 6, True), upper(5), 0, -3), over(legs(lower(7), 7, True), upper(4), 2, 0)]
	for k, im in enumerate(first + second): put(a, k, 1, s, biggest(im))
	return a


ALL = ["boss_chaos", "boss_knight", "boss_wyrm", "boss_tempest", "boss_undertaker", "boss_king", "boss_commander", "boss_captain", "enemy_firedrake", "enemy_archer", "enemy_spellblade", "enemy_mage", "enemy_shieldbearer",
	"enemy_bonethrower", "enemy_harpy", "enemy_ghoul", "enemy_knifer", "enemy_specter", "enemy_bat", "npc_finn", "npc_nina", "npc_marta", "npc_leo", "npc_godwin", "player_arden", "player_borg", "player_lisel", "player_ian"]

if __name__ == "__main__":
	for n in sys.argv[1:] or ALL + ["ian_idle", "ian_run"]:
		if n in ("ian_idle", "ian_run"):      # 다른 칸에서 다시 만들어 몇 번을 돌려도 같다
			p = os.path.join(HD, "player_ian.png"); tag = PngInfo(); tag.add_text("cleaned", "1")
			Image.fromarray((ian_idle if n == "ian_idle" else ian_run)(np.array(Image.open(p).convert("RGBA")))).save(p, pnginfo=tag); print(n); continue
		p = os.path.join(HD, n + ".png"); src = Image.open(p)
		if src.info.get("cleaned"): print(n, "이미 다듬음"); continue
		if n.startswith("boss_") and src.width == 4096: print(n, "관절 시트라 건너뜀"); continue
		tag = PngInfo(); tag.add_text("cleaned", "1")
		Image.fromarray(fix(n, np.array(src.convert("RGBA")))).save(p, pnginfo=tag); print(n)
