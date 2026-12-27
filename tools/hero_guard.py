#!/usr/bin/env python3
"""플레이어 HD 시트에 막기(guard)·튕겨내기(parry) 줄을 만들어 붙인다.   python3 tools/hero_guard.py

시트에 있는 무기 세운 그림을 바탕으로, 발은 땅에 둔 채 몸을 젖히고 무릎을 굽히고 무기에 빛을 넣어 새 프레임을 찍는다.
  15행 guard 8장: 0~1 무기를 세움 · 2~3 버팀(되풀이) · 4 맞는 순간 · 5~6 밀리며 버팀 · 7 풀기
  16행 parry 6장: 0 맞물림 · 1~2 쳐냄 · 3~4 뻗은 채 버팀 · 5 풀기
아르덴은 이제 tools/arden_rig.py 의 동작 시트를 먼저 쓴다(이 줄은 그 시트가 없을 때만).
player.gd HD_ANIMS 의 줄 번호와 같아야 한다. pixellab_hd.py 로 시트를 다시 만들면 이것도 다시 돌릴 것
"""
import os
import numpy as np
from PIL import Image

HD = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites", "hd")
C, FOOT, ROW = 96, 78, 15
# (행, 칸): 들어 올림, 버팀, 쳐냄 두 장, 빛 색
SRC = {
	"arden": ((7, 2), (7, 3), (12, 5), (12, 6), (190, 230, 255)),
	"borg": ((8, 1), (8, 2), (12, 3), (12, 7), (255, 220, 170)),
	"lisel": ((11, 1), (11, 2), (12, 7), (12, 7), (210, 235, 255)),
	"ian": ((7, 2), (7, 3), (12, 2), (12, 3), (200, 255, 225)),
}


def bend(a, lean, squat):
	"""발은 그대로, 위로 갈수록 lean 만큼 기울이고(뒤 = 음수) 다리에서 squat 줄을 접는다"""
	o = np.zeros_like(a); cut = set(np.linspace(60, 72, squat + 2).astype(int)[1:-1].tolist()) if squat else set()
	rows = [y for y in range(C) if y not in cut]; rows = [None] * len(cut) + rows
	for y, sy in enumerate(rows):
		if sy is None: continue
		d = int(round(lean * max(0.0, (FOOT - y) / 60) ** 1.2))
		src = a[sy]
		if d >= 0: o[y, d:] = src[:C - d]
		else: o[y, :d] = src[-d:]
	return o


def flash(a, col, k):
	"""무기 날처럼 밝고 색이 옅은 점을 빛 색으로"""
	o = a.copy(); r = a[..., :3].astype(int); m = (a[..., 3] > 0) & (r.max(-1) > 135) & (r.max(-1) - r.min(-1) < 60)
	o[m, :3] = (r[m] * (1 - k) + np.array(col) * k).astype(np.uint8)
	return o


def main():
	for n, (ra, rh, s1, s2, col) in SRC.items():
		p = os.path.join(HD, "player_%s.png" % n); im = Image.open(p).convert("RGBA"); a = np.array(im)
		get = lambda rc: a[rc[0] * C:rc[0] * C + C, rc[1] * C:rc[1] * C + C]
		A, H, P, Q = get(ra), get(rh), get(s1), get(s2)
		guard = [bend(A, -1, 1), bend(H, -1, 1), bend(H, -2, 2), bend(H, -3, 3), flash(bend(H, -9, 5), col, 1.0),
			flash(bend(H, -7, 4), col, 0.5), bend(H, -4, 3), bend(A, -1, 1)]
		parry = [flash(bend(H, -5, 4), col, 1.0), flash(bend(P, 4, 3), col, 0.8), flash(bend(Q, 8, 3), col, 0.5), bend(Q, 7, 2), bend(Q, 4, 1), bend(A, 1, 0)]
		o = np.zeros(((ROW + 2) * C, C * 8, 4), np.uint8); h = min(a.shape[0], ROW * C); o[:h] = a[:h]
		for r, fr in enumerate((guard, parry)):
			for k, f in enumerate(fr): o[(ROW + r) * C:(ROW + r + 1) * C, k * C:(k + 1) * C] = f
		Image.fromarray(o).save(p); print(n, o.shape)


if __name__ == "__main__":
	main()
