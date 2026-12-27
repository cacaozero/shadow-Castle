#!/usr/bin/env python3
"""몬스터 공격 동작을 관절 인형처럼 움직여 새로 찍는다.   python3 tools/enemy_rig.py [종류 ...]

걷기 시트(assets/sprites/hd/enemy_<종류>.png)의 첫 칸을 몸·머리·팔·무기 조각으로 자르고, 가려진 팔은 같은 색으로 새로 그린다.
얼굴·옷·무기가 프레임마다 똑같고 발은 땅에 붙어 있다. 발밑 그림자는 넣지 않는다.

결과 assets/sprites/hd/enemy_<종류>_act.png: 160x128칸 8열, 기준 그림 (48,48)이 칸 (80,64)에 온다 (enemy.gd ACT_* 와 같아야 함)
  줄 0 예고 8장(예고 시간에 맞춰 차례로, 마지막 장에서 버팀) · 줄 1 타격 8장(0~1 타격 순간, 2~3 버팀, 4~7 거두기)
  줄 2 서서 숨쉬기 8장 되풀이(mage 는 떠 있기, bat 은 거꾸로 매달리기) · 줄 3 걷기 8장(spellblade 만)
  줄 4·5 두 번째 공격(harpy 깃털 던지기, dread_knight 돌진)

RIG: 종류마다 hip(허리 축), foot(발 높이), parts(자르는 조각: 이름, 부모, 축, 다각형), arm(새로 그리는 팔), 자세 W(예고 끝)·S(타격 끝)
자세 값: rot 온몸 회전, lean 허리에서 숙임, dx·dy 허리 이동, ff·bf 앞발·뒷발 이동, ha·hr 손 각도(0 앞, 90 아래, -90 위)·거리, wa 무기 회전,
        r_<조각> 회전, x_<조각>·y_<조각> 이동. 각도 +는 시계 방향
"""
import math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage
from boss_rig import Part, T, R, poly_mask, cut, hx

HD = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sprites", "hd")
CW, CH, OX, OY, INK = 160, 128, 32, 16, (4, 2, 5)

BONE = [hx(c) for c in ("4b4458", "8f8c9c", "c9c6d8", "f3f0f8")]
DBONE = [hx(c) for c in ("1c1a26", "3a3848", "6b697c", "a5a3b4")]
STEEL = [hx(c) for c in ("23222e", "4a4a58", "8a8c98", "d6d8e0")]
DARK = [hx(c) for c in ("0d0b14", "1f1c2c", "35334a", "55546e")]
PURP = [hx(c) for c in ("140a1c", "2a1534", "3b3358", "57507c")]
GOLD = [hx(c) for c in ("3a2412", "8a4a24", "d58a1e", "f6ce7c")]
NAVY = [hx(c) for c in ("04060f", "0b1a3c", "3e3a55", "8f90a2")]
GHOST = [hx(c) for c in ("22222e", "343c4a", "5a6270", "8b92a0")]
RED = [hx(c) for c in ("1c0c14", "3c0a14", "35334a", "6d6e80")]


def px(d, x, y, c):
	x, y = int(math.floor(x)), int(math.floor(y))
	if 0 <= x < CW and 0 <= y < CH: d[y, x] = tuple(c) + (255,)


def limb(d, p, q, r0, r1, pal, ink=True):
	"""p→q 마디. 테두리를 먼저 깔고 위·앞이 밝게"""
	for grow in ((1.0, 0.0) if ink else (0.0,)):
		x0, y0, x1, y1 = min(p[0], q[0]) - 7, min(p[1], q[1]) - 7, max(p[0], q[0]) + 7, max(p[1], q[1]) + 7
		dx, dy = q[0] - p[0], q[1] - p[1]; L2 = dx * dx + dy * dy or 1.0
		for y in range(int(y0), int(y1) + 1):
			for x in range(int(x0), int(x1) + 1):
				ex, ey = x + 0.5 - p[0], y + 0.5 - p[1]
				t = min(1.0, max(0.0, (ex * dx + ey * dy) / L2)); r = r0 + (r1 - r0) * t
				ox, oy = ex - dx * t, ey - dy * t
				if math.hypot(ox, oy) > r + grow: continue
				if grow: px(d, x, y, INK); continue
				s = (ox * 0.5 - oy * 0.85) / max(r, 0.1)
				px(d, x, y, pal[3] if s > 0.45 else pal[2] if s > -0.1 else pal[1] if s > -0.65 else pal[0])


def bend2(p, q, a, b, side):
	dx, dy = q[0] - p[0], q[1] - p[1]; L = math.hypot(dx, dy) or 0.1; m = a + b - 0.05
	if L > m: q = (p[0] + dx * m / L, p[1] + dy * m / L); dx, dy = q[0] - p[0], q[1] - p[1]; L = m
	c = (a * a + L * L - b * b) / (2 * L); h = math.sqrt(max(0.0, a * a - c * c)) * side
	return (p[0] + dx / L * c + dy / L * h, p[1] + dy / L * c - dx / L * h), q


def ap(M, p): v = M @ np.array([p[0], p[1], 1.0]); return (float(v[0]), float(v[1]))


class Rig:
	def __init__(self, kind, spec):
		self.k, self.s = kind, spec
		im = np.array(Image.open(os.path.join(HD, "enemy_%s.png" % kind)).convert("RGBA"))[:96, :96].copy()
		im[im[..., 3] < 128] = 0; im[im[..., 3] > 0, 3] = 255
		self.base = im.copy()
		for q in spec.get("drop", []): im[poly_mask(q, 96)] = 0
		self.parts = {}; left = im.copy(); holes = np.zeros((96, 96), bool)
		for name, parent, pivot, poly in spec.get("parts", []):
			m = poly_mask(poly, 96) & (left[..., 3] > 0)
			self.parts[name] = (Part(cut(left, m)), parent, pivot); left[m] = 0; holes |= m
		# 조각이 가리던 몸은 어두운 옷 색으로 메운다
		for poly, col in spec.get("fill", []):
			m = poly_mask(poly, 96) & (left[..., 3] == 0) & (holes | (im[..., 3] == 0))
			left[m] = hx(col) + (255,)
		hy = spec["hip"][1]; ys = np.arange(96)[:, None]
		up = left.copy(); up[(ys >= hy + 1).repeat(96, 1)] = 0
		lo = left.copy(); lo[(ys < hy - 1).repeat(96, 1)] = 0
		self.up = Part(up); self.legs = []
		sx = spec.get("split")      # 두 다리를 가르는 x (없으면 치마·망토 한 덩어리)
		if sx is None: self.legs = [(Part(lo), "ff")]
		else:
			a, b = lo.copy(), lo.copy(); xs = np.arange(96)[None, :].repeat(96, 0)
			a[xs >= sx] = 0; b[xs < sx] = 0
			self.legs = [(Part(a), "bf"), (Part(b), "ff")]

	def draw(self, p):
		s = self.s; d = np.zeros((CH, CW, 4), np.uint8); g = lambda k, v=0.0: p.get(k, v)
		O = T(OX, OY) @ R(g("rot"), s.get("mid", s["hip"])); hx_, hy = s["hip"]
		if g("flip") > 0.5: O = O @ T(0, 2 * s["mid"][1]) @ np.diag([1.0, -1.0, 1.0])
		ft = s["foot"]; H = ft - hy
		air = g("air")
		body = T(g("dx"), g("dy") - air) @ R(g("lean"), s["hip"])
		sq = g("sq", 1.0)
		if sq != 1.0: body = body @ T(hx_, hy) @ np.diag([2 - sq, sq, 1.0]) @ T(-hx_, -hy)
		def legs():
			for part, f in self.legs:
				# 발은 땅에(+걸음), 허리는 몸을 따라 간다
				fx = g(f) + (g("ff") if len(self.legs) == 1 else 0) * 0
				a = np.array([[1, -(g("dx") - fx) / H, (g("dx") - fx) * ft / H + fx], [0, 1 - g("dy") / H, g("dy") * ft / H], [0, 0, 1]], float)
				part.draw(d, O @ T(0, -air) @ a)
		order = s.get("order", ["LEGS", "BODY"] + [q[0] for q in s.get("parts", [])] + (["ARM"] if "arm" in s else []))
		mats = {}
		def mat(n):
			if n == "body": return body
			if n not in mats:
				_, parent, pv = self.parts[n]
				mats[n] = mat(parent) @ T(g("x_" + n), g("y_" + n)) @ R(g("r_" + n), pv)
			return mats[n]
		for n in order:
			if n == "LEGS":
				if "walk" in p and "stride" in s: self.stride(d, s["stride"], p["walk"], ap(O @ body, s["hip"]))
				else: legs()
			elif n == "BODY": self.up.draw(d, O @ body)
			elif n == "MOUTH":   # 벌린 입 안의 불빛
				q = s["mouth"]
				lit = p.get("r_jaw", 0) > 9
				limb(d, ap(O @ mat("head"), q[0]), ap(O @ mat("jaw"), q[1]), 2.4, 1.8, s["mouthpal"] if lit else [hx("3a1a10")] * 4, False)
			elif n in ("ARM", "ARM2"):
				a = s["arm" if n == "ARM" else "arm2"]; q = "" if n == "ARM" else "2"
				sh = ap(O @ body, a["sh"]); th = math.radians(g("ha" + q, a["ha"])); r = g("hr" + q, a["hr"])
				hand = (sh[0] + math.cos(th) * r, sh[1] + math.sin(th) * r)
				l0, l1 = (max(1.5, r * 0.56),) * 2 if a.get("grow") else a["l"]
				el, hand = bend2(sh, hand, l0, l1, a.get("side", 1))
				wn = a.get("weapon")
				def weapon():
					if "blade" in a:   # 새로 그리는 칼: (길이, 굵기, 색, 날밑 색)
						L, w, bp, gp = a["blade"]; an = math.radians(g("wa")); c, z = math.cos(an), math.sin(an)
						at = lambda t, n=0.0: (hand[0] + c * t - z * n, hand[1] + z * t + c * n)
						limb(d, at(-3), at(3), 0.9, 0.9, gp); limb(d, at(4), at(L), w, 0.5, bp); limb(d, at(3.4, -2.6), at(3.4, 2.6), 0.8, 0.8, gp); return
					if wn and g("wv", 1.0) > 0.5:
						part, _, grip = self.parts[wn]; k = g("wl", 1.0)
						slide = g("slide"); ax = a.get("axis", (0, 1))
						part.draw(d, T(*hand) @ R(g("wa"), (0, 0)) @ T(-grip[0] - ax[0] * slide, -grip[1] - ax[1] * slide))
				if not a.get("over"): weapon()
				r0, r1, r2 = a["r"]; pal = a["pal"]
				limb(d, sh, el, r0, r1, pal); limb(d, el, hand, r1, r2, a.get("pal2", pal)); limb(d, sh, el, r0 - 0.3, r1 - 0.3, pal, False)
				if a.get("over"): weapon()
				if a.get("claw"):
					base = th + math.radians(g("cl" + q))
					for i in (-1, 0, 1):
						an = base + i * 0.42; e = (hand[0] + math.cos(an) * a["claw"], hand[1] + math.sin(an) * a["claw"])
						limb(d, hand, e, 1.1, 0.4, pal)
					limb(d, hand, (hand[0] + 0.1, hand[1]), r2 + 0.5, r2 + 0.5, a.get("pal2", pal), False)
				elif a.get("fist", 1): limb(d, hand, (hand[0] + 0.1, hand[1]), r2 + 0.4, r2 + 0.4, a.get("fpal", a.get("pal2", pal)))
			elif not (("arm" in s and s["arm"].get("weapon") == n) or ("arm2" in s and s["arm2"].get("weapon") == n)):
				if g("v_" + n, 1.0) > 0.5: self.parts[n][0].draw(d, O @ mat(n))
		if "extra" in s: s["extra"](d, p, lambda pt: ap(O @ body, pt), lambda n, pt: ap(O @ mat(n), pt))
		return d


def _stride(self, d, L, u, hip):
	"""새로 그린 두 다리로 걷는다. 디딘 발은 땅에 붙어 뒤로, 뜬 발은 앞으로"""
	gy = self.s["foot"] + OY; cx = self.s["hip"][0] + OX
	for ph, pal, st in ((0.5, L["far"], L["far2"]), (0.0, L["pal"], L["pal2"])):
		v = (u + ph) % 1.0
		if v < 0.55: x = L["step"] * (1 - 2 * v / 0.55); lift = 0.0
		else: t = (v - 0.55) / 0.45; x = -L["step"] * math.cos(t * math.pi); lift = 4.5 * math.sin(t * math.pi)
		an = (cx + x, gy - 3 - lift); kn, an = bend2(hip, an, L["l"][0], L["l"][1], 1)
		limb(d, hip, kn, 3.2, 2.5, pal); limb(d, kn, an, 2.3, 1.8, st)
		limb(d, (an[0] - 0.5, an[1] + 1.4), (an[0] + 3.6, an[1] + 1.8), 1.5, 1.1, st)
		limb(d, kn, (kn[0] + 0.3, kn[1] + 0.3), 1.7, 1.7, st, False)


Rig.stride = _stride


def mix(a, b, t):
	ks = set(a) | set(b)
	return {k: a[k] * (1 - t) + b[k] * t for k in ks}


WT = (0.12, 0.34, 0.6, 0.82, 0.95, 1.03, 1.0, 1.0)     # 예고: 서기 → 끝까지 당김(살짝 넘쳤다가 버팀)
BACK = (0.22, 0.5, 0.78, 0.95)                          # 거두기


def frames(rig, W, S, pre=0.72):
	"""예고 8장 + 타격 8장. 타격 첫 장은 이미 휘두르는 중(pre), 둘째 장에서 끝까지 뻗는다"""
	s = rig.s; idle = dict(s.get("idle", {})); a = s.get("arm")
	for q, ar in (("", s.get("arm")), ("2", s.get("arm2"))):
		if ar: idle.setdefault("ha" + q, ar["ha"]); idle.setdefault("hr" + q, ar["hr"])
	idle.setdefault("wv", 1.0); idle.setdefault("sq", 1.0)
	ks = set(idle) | set(W) | set(S); full = lambda q: {k: q.get(k, idle.get(k, 1.0 if k.startswith("v_") else 0.0)) for k in ks}
	I, W, S = full({}), full(W), full(S)
	ws = [mix(I, W, t) for t in WT]
	hs = [mix(W, S, pre), mix(W, S, 1.06), dict(S), mix(S, I, 0.05)] + [mix(S, I, t) for t in BACK]
	for q in ws: q["wv"] = 1.0
	for i, q in enumerate(hs): q["wv"] = S["wv"] if i < 6 else 1.0
	if "tick" in s:
		for i, q in enumerate(ws): s["tick"](q, i, False)
		for i, q in enumerate(hs): s["tick"](q, i, True)
	return [ws, hs], I


def idle_row(I, s):
	"""숨쉬기: 어깨가 오르내리고 망토·날개·팔이 조금 흔들린다"""
	out = []
	for i in range(8):
		w, w2 = math.sin(i * math.pi / 4), math.sin(i * math.pi / 4 - 0.9); p = dict(I); b = s.get("breath", 1.0)
		p["sq"] = 1.0 - 0.018 * b * (1 - w) / 2; p["lean"] = p.get("lean", 0) + 0.9 * b * w
		for k, v in s.get("sway", {}).items(): p[k] = p.get(k, 0) + v * w2
		p.update({k: f(i) for k, f in s.get("float", {}).items()}); out.append(p)
	return out


def walk_row(I, s):
	out = []
	for i in range(8):
		u = i / 8; p = dict(I); p["walk"] = u; b = math.cos(u * 4 * math.pi)
		p["dy"] = 0.9 + 0.9 * b; p["lean"] = 4; w = math.sin(u * 2 * math.pi)
		for k, v in s["stride"]["sway"].items(): p[k] = p.get(k, 0) + v * (math.sin(u * 4 * math.pi - 1) if k == "r_cape" else w)
		out.append(p)
	return out


def compose(kind, spec):
	"""활·석궁: 이미 있는 당기기·놓기 그림을 발을 붙인 채 기울여 이어 붙인다"""
	from sprite_cleanup import warp
	im = np.array(Image.open(os.path.join(HD, "enemy_%s.png" % kind)).convert("RGBA")); rows = []
	for r in spec["compose"]:
		row = []
		for (cy, cx), k in r:
			c = im[cy * 96:cy * 96 + 96, cx * 96:cx * 96 + 96].copy(); c[c[..., 3] < 128] = 0
			if cy == 2: c[:, spec["tip"]:] = 0   # 활을 떠난 화살·섬광 조각은 지운다 (이펙트가 맡는다)
			o = np.zeros((CH, CW, 4), np.uint8); o[OY:OY + 96, OX:OX + 96] = warp(c, k=k) if k else c; row.append(o)
		rows.append(row)
	return rows


def specks(c):
	"""조각을 돌리다 떨어져 나온 점(4픽셀보다 작은 덩어리)을 지운다"""
	lab, n = ndimage.label(c[..., 3] > 0, np.ones((3, 3)))
	if n: c[np.isin(lab, 1 + np.flatnonzero(np.bincount(lab.ravel())[1:] < 5))] = 0


def rect(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


RIG = {}
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "enemy_rig_data.py"), encoding="utf-8").read())


def build(kind):
	spec = RIG[kind]; rig = Rig(kind, spec)
	rows, I = frames(rig, spec.get("W", {}), spec.get("S", {}), spec.get("pre", 0.72))
	rows.append(idle_row(dict(I, **spec.get("rest", {})), spec))
	if "stride" in spec: rows.append(walk_row(I, spec))
	if "W2" in spec: rows += ([[]] if "stride" not in spec else []) + frames(rig, spec["W2"], spec["S2"], spec.get("pre", 0.72))[0]
	rows = [[rig.draw(p) for p in r] for r in rows]
	if "compose" in spec: rows[:2] = compose(kind, spec)
	for r in rows:
		for p in r: specks(p)
	sheet = np.zeros((CH * len(rows), CW * 8, 4), np.uint8)
	for y, r in enumerate(rows):
		for x, p in enumerate(r): sheet[y * CH:(y + 1) * CH, x * CW:(x + 1) * CW] = p
	Image.fromarray(sheet).save(os.path.join(HD, "enemy_%s_act.png" % kind))
	print(kind, len(rows))


if __name__ == "__main__":
	for k in (sys.argv[1:] or list(RIG)): build(k)
