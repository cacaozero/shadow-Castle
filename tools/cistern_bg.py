#!/usr/bin/env python3
# 거대어의 수조(aqboss) 전용 배경: assets/bg/cistern_far.png (유리 너머 물속), cistern_mid.png (물때 낀 석조 저수조)
#   python3 tools/cistern_bg.py
# 기둥·벽돌은 tools/hd_src/bg2/z1_mid_px.png, 쇠사슬은 z6_mid_px.png 를 청록 돌빛으로 바꿔 쓴다.
# 배수관 물줄기는 pixelfx 시트(drain_fall)를 room.gd BG_ART_FX 가 얹는다. 그림 1칸 = 화면 2칸, 수면은 그림 y 208
import math
import os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "tools/hd_src/bg2/z%d_mid_px.png")
OUT = os.path.join(ROOT, "assets/bg/cistern_%s.png")
H = 400
WATER_Y = 208
PIPE = (82, 104)         # 배수관 입구 가운데
RNG = np.random.default_rng(11)
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
STONE = np.array([(4, 7, 11), (9, 15, 20), (15, 25, 31), (23, 37, 43), (34, 51, 56), (49, 68, 71), (69, 90, 90), (96, 118, 112)], float)
RUST = [(22, 12, 12), (48, 24, 18), (82, 42, 26), (118, 66, 38), (156, 98, 60)]
MOSS = [(12, 30, 22), (22, 48, 30), (38, 70, 38), (62, 96, 50)]


def ramp(lum, pal, k=1.0):
	"""밝기(0~1) -> 색 단계 (바이어 디더 조금)"""
	h, w = lum.shape
	b = np.tile(BAY, (h // 4 + 1, w // 4 + 1))[:h, :w]
	i = np.clip(np.floor(lum * (len(pal) - 1) * k + 0.35 * b + 0.3), 0, len(pal) - 1).astype(int)
	return np.asarray(pal, float)[i]


def far():
	W = 640
	yy, xx = np.mgrid[0:H, 0:W].astype(float)
	T = math.tau
	base = 0.86 - 0.62 * (yy / 300.0)                         # 위가 밝고 아래로 어두워지는 물
	u = xx + yy * 0.42                                          # 비스듬한 빛줄기 (640 칸마다 되풀이)
	sh = 0.5 * np.sin(u * T * 5 / W) + 0.3 * np.sin(u * T * 11 / W + 1.3) + 0.2 * np.sin(u * T * 17 / W + 4)
	base += np.clip(sh, 0, 1) * 0.34 * np.clip(1 - yy / 330, 0, 1)
	WATER = [(4, 12, 22), (6, 22, 34), (9, 34, 48), (13, 50, 64), (20, 70, 82), (32, 95, 102), (54, 126, 126), (92, 164, 154)]
	im = ramp(np.clip(base, 0, 1), WATER)
	# 멀리 가라앉은 아치와 기둥 그림자 (두 겹)
	for col, step, off, top, wd in (((14, 52, 66), 128, 20, 96, 13), ((8, 31, 44), 160, 86, 136, 18)):
		for k in range(W // step):
			cx = off + k * step
			for x in range(W):
				d = abs((x - cx + W / 2) % W - W / 2)
				if d <= wd / 2: im[top + 26:, x] = col
				if d <= wd / 2 + 4: im[top + 26:top + 34, x] = col      # 기둥머리
				dd = abs((x - cx - step / 2 + W / 2) % W - W / 2); r = step / 2 + wd / 2
				if dd <= r:
					y1 = top + 30 - math.sqrt(r * r - dd * dd) * 0.8      # 둥근 아치 띠
					ri = r - wd * 0.8
					y2 = top + 30 - (math.sqrt(ri * ri - dd * dd) * 0.8 if dd < ri else 0)
					im[max(0, int(y1)):max(0, int(y2)), x] = col
	# 물고기 떼 그림자
	for _ in range(34):
		x0, y0, s = RNG.integers(0, W), RNG.integers(70, 230), RNG.choice([3, 4, 5, 7])
		f = RNG.choice([-1, 1])
		for dx in range(-s - 3, s + 1):
			h = (1 - abs(dx / s) ** 1.6) * s * 0.42 if dx >= -s else 0
			if dx < -s + 1: h = (-s + 1 - dx) * 0.7
			for dy in range(-int(h), int(h) + 1): im[y0 + dy, (x0 + dx * f) % W] = (5, 20, 31) if s > 4 else (8, 34, 47)
	# 큰 그림자 하나 (이 수조의 주인)
	for i in range(150):
		k = i / 149; r = 9 * math.sin(math.pi * min(1, k * 1.25 + 0.02)) if k < 0.8 else 9 * (1 - k) * 2.0
		x = 330 + i; y = 176 + 9 * math.sin(k * 6)
		for dy in range(-int(max(1, r)), int(max(1, r)) + 1): im[int(y + dy), int(x) % W] = (5, 19, 30)
	# 물풀
	for _ in range(60):
		x0 = RNG.integers(0, W); h = RNG.integers(26, 90); ph = RNG.random() * 6; c = [(5, 24, 28), (7, 32, 33)][RNG.integers(0, 2)]
		for j in range(h):
			x = int(x0 + math.sin(j * 0.09 + ph) * 3 * j / h * 2)
			for w in range(2 if j < h * 0.7 else 1): im[299 - j, (x + w) % W] = c
	im[300:] = ramp(np.full((100, W), 0.06), WATER)
	Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).convert("RGBA").save(OUT % "far")


def mid():
	a = np.array(Image.open(SRC % 1).convert("RGB")).astype(float)
	# 기둥의 횃불 자리는 같은 기둥 아래쪽 돌로 덮는다
	for x0, x1 in ((150, 196), (318, 362), (0, 24)):
		for y in range(136, 204): a[y, x0:x1] = a[206 + (y - 136) % 34, x0:x1]
	X0, P = 6, 334                       # 기둥 가운데 -> 두 칸 뒤 기둥 가운데
	t = a[:, X0:X0 + P]
	lum = (t @ np.array([0.3, 0.55, 0.15])) / 255.0
	lum = np.clip(lum * 1.9, 0, 1) ** 0.85
	# 횃불 빛이 남은 곳은 눌러 준다
	warm = np.clip((t[..., 0] - t[..., 2]) / 120.0, 0, 1)
	lum *= 1 - 0.55 * warm
	im = np.zeros((H, P, 4), np.uint8); im[..., 3] = 255
	L = np.zeros((H, P)); L[16:] = lum[:384]; L[:16] = lum[0:1] * np.linspace(0.2, 1, 16)[:, None]
	rgb = ramp(L, STONE)
	# 유리 창: 큰 아치 구멍 (투명 -> 뒤의 물속이 보임) + 돌 테두리 + 녹슨 쇠창살과 못
	cx = 256 - X0; hw = 56; top = 96; bot = 290
	yy, xx = np.mgrid[0:H, 0:P].astype(float)
	def inside(g):
		w = hw + g
		arch = ((xx - cx) / w) ** 2 + ((yy - top) / (w * 1.12)) ** 2 <= 1
		return (np.abs(xx - cx) <= w) & (yy >= top) & (yy <= bot + g) | (arch & (yy < top))
	hole = inside(0); ring = inside(9) & ~hole; edge = inside(11) & ~inside(9)
	ang = np.where(yy < top, np.arctan2(yy - top, xx - cx) * 11.0 / math.pi * 1.0, yy / 15.0)
	joint = (ang % 1.0) < 0.09
	inner = inside(2) & ~hole
	rl = np.where(joint, 0.12, 0.52 - 0.22 * (xx > cx) + 0.08 * np.sin(np.floor(ang) * 7.3))
	rl = np.where(inside(9) & ~inside(7.6), 0.72 - 0.3 * (xx > cx), rl)
	rgb[ring] = ramp(np.clip(rl, 0, 1), STONE)[ring]
	rgb[edge | inner] = STONE[0]
	im[..., :3] = np.clip(rgb, 0, 255)
	im[hole] = 0
	# 유리: 옅은 번들거림 (반투명 사선)
	gl = hole & (((xx + yy * 0.6) % 70 < 9) | ((xx + yy * 0.6) % 70 > 64)) & (yy < 230)
	im[gl] = (130, 200, 196, 26)
	def bar(m, shade):
		for (mm, c) in ((m, RUST[1]), (shade, RUST[3])): im[mm & hole] = (*c, 255)
	for bx in (cx - 28, cx, cx + 28):
		bar(np.abs(xx - bx) <= 2, np.abs(xx - bx + 1) < 0.6)
		im[(np.abs(xx - bx - 2) < 0.6) & hole] = (*RUST[0], 255)
	for by in (112, 160, 208, 256):
		bar(np.abs(yy - by) <= 2, np.abs(yy - by + 1) < 0.6)
		im[(np.abs(yy - by - 2) < 0.6) & hole] = (*RUST[0], 255)
		for bx in (cx - 28, cx, cx + 28):
			im[(np.hypot(xx - bx, yy - by) <= 4.3) & hole] = (*RUST[0], 255)
			im[(np.hypot(xx - bx, yy - by) <= 3.2) & hole] = (*RUST[2], 255)
			im[(np.hypot(xx - bx + 1, yy - by + 1) <= 1.3) & hole] = (*RUST[4], 255)
	# 배수관
	px, py = PIPE
	d = np.hypot(xx - px, yy - py)
	for r, c in ((27, RUST[0]), (26, RUST[2]), (20, RUST[0]), (19, (6, 9, 13))): im[d <= r] = (*c, 255)
	rim = (d <= 26) & (d > 20)
	li = (-(xx - px) * 0.6 - (yy - py) * 0.8) / np.maximum(d, 1)
	im[rim & (li > 0.55)] = (*RUST[3], 255); im[rim & (li > 0.55) & (d > 24)] = (*RUST[4], 255); im[rim & (li < -0.45)] = (*RUST[1], 255)
	for k in range(10):
		q = k * math.tau / 10; bx, by = px + 23 * math.cos(q), py + 23 * math.sin(q)
		im[np.hypot(xx - bx, yy - by) <= 1.7] = (*RUST[0], 255); im[np.hypot(xx - bx + .5, yy - by + .5) <= 0.9] = (*RUST[4], 255)
	for bx in (-12, -4, 4, 12):
		im[(np.abs(xx - px - bx) <= 1) & (d <= 19)] = (*RUST[1], 255); im[(np.abs(xx - px - bx + 1) < .5) & (d <= 19)] = (*RUST[2], 255)
	# 쇠사슬 (z6 그림에서 녹빛만)
	c6 = np.array(Image.open(SRC % 6).convert("RGB")).astype(int)
	def chain(sx0, sx1, sy1, dx, dy=0):
		s = c6[8:sy1, sx0:sx1]
		m = (s[..., 0] > s[..., 1] * 1.5) & (s[..., 0] > 30) & (s[..., 1] < 95)
		for y in range(m.shape[0]):
			for x in range(m.shape[1]):
				if m[y, x]: im[y + dy, (x + dx) % P] = (*[int(v * 0.72) for v in s[y, x]], 255)
	chain(208, 232, 144, 128); chain(238, 262, 120, 24, 0)
	# 이끼: 기둥머리·돌 이음매에서 흘러내림, 수위선 둘레에 더 많이
	op = (im[..., 3] == 255) & ~hole & (d > 28)
	for _ in range(150):
		x = int(RNG.integers(0, P)); y = int(RNG.choice([112, 142, 158, 190, 202, 205, 206])) + int(RNG.integers(-3, 4)); w = int(RNG.integers(3, 12))
		for i in range(w):
			ln = int(3 + 9 * RNG.random() * math.sin(math.pi * (i + 1) / (w + 1)))
			for j in range(ln):
				X = (x + i) % P
				if op[y + j, X] and im[y + j, X, 0] < 90: im[y + j, X, :3] = MOSS[3 if j == 0 and i % 3 else 2 if j < ln * 0.4 else 1 if j < ln - 1 else 0]
	# 수위선: 물때 띠, 그 아래는 물에 잠겨 어둡고 푸르게
	m3 = im[..., :3].astype(float)
	for y in range(H):
		if WATER_Y - 14 <= y < WATER_Y: m3[y] = m3[y] * 0.8 + np.array([10, 22, 18]) * 0.35 * ((y - WATER_Y + 14) / 14)
		if y >= WATER_Y: m3[y] = m3[y] * (0.62 - 0.22 * min(1, (y - WATER_Y) / 120)) + np.array([2, 9, 14])
		elif y < 60: m3[y] *= 0.55 + 0.45 * y / 60
	m3 *= 1.12
	im[..., :3] = np.clip(m3, 0, 255)
	Image.fromarray(im).save(OUT % "mid")
	return P


if __name__ == "__main__":
	far(); print("폭", mid())
