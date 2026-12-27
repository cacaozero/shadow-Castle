# 새 그림체 배경(PixelLab, tools/hd_src/bg/z<N>_far.png · z<N>_mid.png)을 게임 배경 파일로 바꾼다
# python3 tools/hd_bg.py [구역 ...]   (v2 [구역 ...] = 새 배경 v2, 아래 mid2)
#   far: 좌우 뒤집은 그림을 이어 붙여(640 폭) 끊김 없이 되풀이, 위쪽은 맨 윗줄을 늘려 400 높이로
#   mid: 가운데 창의 푸른 유리·하늘을 투명하게(먼 배경이 비침), 위쪽을 늘려 400 높이로
import os, sys
import numpy as np
from PIL import Image
SRC = "tools/hd_src/bg"
OUT = "assets/bg"
H = 400


def pad_top(im):
	if im.height >= H: return im.crop((0, im.height - H, im.width, im.height))
	# 위쪽: 맨 윗줄 평균색을 어둡게 칠하고, 그림에 가까워질수록 윗줄 색으로 (바이어 디더로 계단 없이)
	a = np.array(im)
	row = a[:4, :, :3].reshape(-1, 3).mean(0)
	dark = row * 0.55
	ph = H - im.height
	pad = np.zeros((ph, im.width, 4), np.uint8)
	bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
	for y in range(ph):
		k = y / max(1, ph - 1)
		for x in range(im.width):
			use = a[min(3, a.shape[0] - 1), x, :3] if k > bay[y % 4, x % 4] else dark
			pad[y, x, :3] = use
	pad[..., 3] = a[0, :, 3][None, :] if a.shape[2] == 4 else 255
	out = Image.new("RGBA", (im.width, H)); out.paste(Image.fromarray(pad), (0, 0)); out.paste(im, (0, ph))
	return out


def far(z):
	im = Image.open(os.path.join(SRC, "z%d_far.png" % z)).convert("RGBA")
	w = Image.new("RGBA", (im.width * 2, im.height)); w.paste(im, (0, 0)); w.paste(im.transpose(Image.FLIP_LEFT_RIGHT), (im.width, 0))
	a = np.array(w); a[..., 3] = 255
	pad_top(Image.fromarray(a)).save(os.path.join(OUT, "zone%d_far.png" % z))


def mid(z):
	im = Image.open(os.path.join(SRC, "z%d_mid.png" % z)).convert("RGBA")
	a = np.array(im).astype(int)
	h, w = a.shape[:2]
	r, g, b = a[..., 0], a[..., 1], a[..., 2]
	yy, xx = np.mgrid[0:h, 0:w]
	center = (xx > w * 0.28) & (xx < w * 0.72) & (yy < h * 0.8)
	glass = center & (b - r > 18) & (b > 50)
	if glass.sum() > 8000 and z != 7:
		glass[:] = False   # 벽 자체가 푸른 구역(감옥)은 창을 뚫지 않음
	a[..., 3] = np.where(glass, 0, 255)
	# 가장자리가 이어지도록 왼쪽·오른쪽 끝 4줄을 서로 맞춤
	out = Image.fromarray(a.astype(np.uint8))
	pad_top(out).save(os.path.join(OUT, "zone%d_mid.png" % z))
	return int(glass.sum())


# 새 배경 v2 (2026-12-19): PixelLab pixen 512x384 그림 한 장(tools/hd_src/bg2/z<N>_mid_px.png)을
# 끊김 없이 되풀이되는 mid 배경으로. 창이 막혀 있어 far는 거의 안 보인다(그림 안에 하늘이 있음)
SRC2 = "tools/hd_src/bg2"
DIM = {6: 0.42, 7: 0.5}   # 구역별 밝기 (게임 발판·캐릭터가 잘 보이게 어둡게)


def mid2(z):
	src = os.path.join(SRC2, "z%d_mid_px.png" % z)
	a = np.array(Image.open(src).convert("RGB")).astype(float)
	h, w = a.shape[:2]
	B = 16
	# 되풀이 길이 P와 시작 x0: x0 둘레와 x0+P 둘레 세로줄이 가장 비슷한 곳
	best = None
	for P in range(300, w - B - 2):
		for x0 in range(B, w - P - B + 1, 2):
			d = np.abs(a[:, x0 - B // 2:x0 + B // 2] - a[:, x0 + P - B // 2:x0 + P + B // 2]).mean()
			if best is None or d < best[0]: best = (d, P, x0)
	d, P, x0 = best
	tile = a[:, x0:x0 + P].copy()
	# 오른쪽 끝 B줄을 x0 앞 B줄로 서서히 바꿈 (바이어 디더)
	bay = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
	for j in range(B):
		k = (j + 1) / (B + 1)
		col_from = a[:, x0 + P - B + j]
		col_to = a[:, x0 - B + j]
		pick = (k > bay[np.arange(h) % 4, j % 4])[:, None]
		tile[:, P - B + j] = np.where(pick, col_to, col_from)
	# 어둡게 + 채도 조금 낮춤
	k = DIM.get(z, 0.52)
	g = tile.mean(2, keepdims=True)
	tile = (tile * 0.8 + g * 0.2) * k
	tile[..., 2] = np.minimum(255, tile[..., 2] * 1.06)
	out = np.zeros((h, P, 4), np.uint8); out[..., :3] = np.clip(tile, 0, 255); out[..., 3] = 255
	pad_top(Image.fromarray(out)).save(os.path.join(OUT, "zone%d_mid.png" % z))
	print(z, "mid2 되풀이", P, "시작", x0, "차이 %.1f" % d)


if __name__ == "__main__":
	if len(sys.argv) > 1 and sys.argv[1] == "v2":
		for z in [int(x) for x in sys.argv[2:]] or list(range(1, 9)):
			if os.path.exists(os.path.join(SRC2, "z%d_mid_px.png" % z)): mid2(z)
		sys.exit(0)
	zs = [int(x) for x in sys.argv[1:]] or list(range(1, 9))
	for z in zs:
		if os.path.exists(os.path.join(SRC, "z%d_far.png" % z)): far(z)
		if os.path.exists(os.path.join(SRC, "z%d_mid.png" % z)): print(z, "투명 창", mid(z))
