#!/usr/bin/env python3
"""사람형 보스 네 명의 동작 시트: 도적 대장 captain · 흑기사 단장 commander · 그림자 왕 king · 금서의 묘지기 undertaker

쓰는 법:  python3 tools/act_humans.py [번호 ...] [--prev 미리보기 폴더]

기준 그림 tools/hd_src/boss/<번호>/base.png 를 관절마다 잘라 쓴다. 손·발 자리를 정하면 팔꿈치와 무릎은 저절로 굽는다.
자세 값: x y 몸 이동 · lean 몸 기울기 · head · fn/ff 가까운/먼 발의 앞뒤 자리, …l 들기, …a 발목 · na nr / fa fr 가까운/먼 손의 방향(0 앞, 90 아래, -90 위)과 거리
  nw / fw 그 손에 든 물건의 각도 · two 가까운 손도 자루를 잡음 · front 먼 팔을 몸 앞에 그림 · cb cc ca ph 망토 회전·휨·물결·때
"""
from act_rig import *

STEEL = [hx("0b0a1c"), hx("1c1b38"), hx("343152"), hx("5d6076"), hx("9da0ae")]
CLOTH = [hx("08070f"), hx("14122a"), hx("26254a"), hx("3f4066"), hx("5d6076")]
DARK = [hx("06050c"), hx("0a0812"), hx("0d0b18"), hx("14122a"), hx("1c1b38")]
BASE = dict(x=0, y=0, lean=0, head=0, fn=0, ff=0, fnl=0, ffl=0, fna=0, ffa=0, na=86, nr=34, nw=0, fa=75, fr=33, fw=0, two=0, front=0,
	cb=0, cc=0, ca=3, ph=0, sq=1, hide=0)


class Man:
	"""사람형 몸. d = 조각과 관절 (아래 보스별 함수가 채운다)"""
	def __init__(self, **d): self.__dict__.update(d); self.ox, self.oy = 64, FOOT - d.get("foot", 121)

	def frame(self, c, k):
		root = T(self.ox + k["x"], self.oy + k["y"]); tor = root @ R(k["lean"], self.waist)
		SN, SF = at(tor, self.sh_n), at(tor, self.sh_f)
		up, fo, upf, fof = self.up, self.fo, self.upf, self.fof
		def item(which, hand, w):
			it = self.items.get(which)
			if it is None: return
			part, grip, deg, sc = it; part.draw(c, T(*hand) @ rot(w - deg) @ S(sc) @ T(-grip[0], -grip[1]))
		def reach(o, a, r, which, w):   # 무기 끝이 바닥을 뚫지 않게 손을 당긴다
			L = self.tip.get(which, 0)
			while L and r > 6 and polar(polar(o, a, r), w, L)[1] > FOOT - 1 and polar(o, a, r)[1] < FOOT: r -= 0.5; a -= 0.6 if a > 0 else 0
			return polar(o, a, r)
		hf = reach(SF, k["fa"], k["fr"], "f", k["fw"]); ef, hf = ik(SF, hf, upf.len, fof.len, 1)
		if k["two"] > 0.5: hn = polar(hf, k["fw"], self.haft)
		else: hn = reach(SN, k["na"], k["nr"], "n", k["nw"])
		en, hn = ik(SN, hn, up.len, fo.len, 1)
		def far_arm():
			upf.draw(c, SF, ef); item("f", hf, k["fw"]); fof.draw(c, ef, hf)
			if self.padf is not None: self.padf.draw(c, T(*SF) @ rot((min(110, max(-60, k["fa"])) - 80) * 0.3 + k["lean"]) @ S(0.88) @ T(-self.sh_n[0], -self.sh_n[1]))
		for cl, piv in self.capes: cl.draw(c, at(tor, piv), k["cb"] + k["lean"] * 0.3, k["cc"], k["ca"], k["ph"], floor=True)
		if k["front"] < 0.5: far_arm()
		def leg(hip, ank, dx, lift, fa, th, sh, ft):
			A = (self.ox + ank[0] + dx, self.oy + ank[1] - lift); K, A2 = ik(at(root, hip), A, th.len, sh.len, -1)
			th.draw(c, at(root, hip), K); sh.draw(c, K, A2); ft[0].draw(c, T(*A2) @ rot(fa) @ T(-ft[1][0], -ft[1][1]))
		leg(self.hip_f, self.ank_f, k["ff"], k["ffl"], k["ffa"], self.thf, self.shf, self.ftf)
		leg(self.hip_n, self.ank_n, k["fn"], k["fnl"], k["fna"], self.th, self.shin, self.ft)
		for cl, piv in self.skirts: cl.draw(c, at(root, piv), k["cb"] * 0.5 + k["lean"] * 0.35, k["cc"] * 0.5, k["ca"] * 0.7, k["ph"] + 1, floor=True)
		if self.pelvis is not None: self.pelvis.draw(c, root @ R(k["lean"] * 0.4, self.waist))
		self.torso.draw(c, tor); self.head.draw(c, tor @ R(k["head"], self.neck))
		if k["front"] > 0.5: far_arm()
		if self.near_behind: item("n", hn, k["nw"]); up.draw(c, SN, en); fo.draw(c, en, hn)
		else: up.draw(c, SN, en); item("n", hn, k["nw"]); fo.draw(c, en, hn)
		if self.pad is not None: self.pad.draw(c, tor @ R(max(-40, min(25, (k["na"] - 90) * 0.3)), self.sh_n))


def man(**d):
	e = dict(items={}, tip={}, haft=-9, pad=None, padf=None, capes=[], skirts=[], pelvis=None, near_behind=True, foot=121); e.update(d); return Man(**e)


# ---------------------------------------------------------------- 몸 네 벌
def captain():
	a = load("captain")
	arm = [(56, 27), (62, 25), (67, 29), (68, 41), (66, 53), (72, 64), (72, 73), (62, 73), (58, 60), (56, 50)]
	up = Bone(take(a, [(57, 28), (62, 24), (67, 28), (68, 40), (66, 50), (57, 50), (56.5, 42)]), (63, 31), (62, 48))
	fo = Bone(take(a, [(56, 45), (66, 45), (67, 57), (72, 65), (72, 73.5), (63, 73.5), (58, 60)]), (62, 48), (67.5, 68))
	tail = take(a, [(62, 66), (62, 56), (76, 55), (77, 70), (72, 82), (62, 90), (61, 101), (52, 109), (46, 99), (32, 107), (30, 97), (16, 106), (14, 97), (20, 88), (32, 79), (50, 79), (58, 70)], [arm, [(66, 74), (72, 70), (80, 70), (80, 92), (62, 92)]], k=0.75)
	front = take(a, [(75, 55), (84.5, 55), (84.5, 88), (82, 108), (78, 109), (77, 80)], [[(76, 60), (79, 60), (78, 106), (76, 106)]], k=0.7)
	th = Bone(*limb(6.0, 5.0, 26, CLOTH)); sh = Bone(take(a, [(62, 87), (72, 85), (73, 99), (69, 112), (62, 112)]), (68, 88), (66, 111))
	ft = (Part(take(a, [(60.5, 109), (69, 109), (73, 116), (73, 121), (64, 121), (61, 117)])), (65.5, 111))
	blade = take(a, [(84, 66), (90, 60), (91, 70), (111, 93), (108, 97), (100, 93), (88, 76), (84, 73)])
	m = man(waist=(74, 54), neck=(74, 25), sh_n=(63, 31), sh_f=(77, 32), up=up, fo=fo, upf=up.far(), fof=fo.far(0.85), hip_n=(70, 58), hip_f=(77, 58), ank_n=(65.5, 111), ank_f=(77, 111),
		th=th, thf=th.far(), shin=sh, shf=sh.far(0.6), ft=ft, ftf=(Part(dim(ft[0].src, 0.6)), ft[1]), foot=120,
		capes=[(Cloth(tail, (69, 58)), (69, 57))], skirts=[(Cloth(front, (80, 56)), (80, 56))],
		pelvis=Part(take(a, [(67, 47), (82, 47), (83, 62), (76, 66), (67, 64)], [arm])),
		torso=Part(take(a, [(60, 27), (66, 20), (76, 22), (82, 28), (83, 54), (67, 55), (64, 44)], [arm], fill=False)),
		head=Part(take(a, [(63, 8), (88, 8), (88, 19), (82, 21), (82, 27), (78, 31), (73, 29), (71, 19), (64, 16)])),
		items={"f": (Part(blade), (87, 68), 44, 1.25)}, tip={"f": 46})
	return m


def commander():
	a = load("commander"); red = (a[..., 0] > 150) & (a[..., 2] < 90)
	arm = [(51, 40), (56, 37), (66, 38), (67, 52), (70, 66), (69, 73), (60, 73), (57, 58), (51, 52)]
	up = Bone(take(a, [(54, 36), (66, 36), (66, 48), (62, 51), (52, 50)]), (61, 35), (58, 49), 1.15)
	fo = Bone(take(a, [(51, 45), (56, 43), (64, 46), (66, 56), (70, 66), (69, 73), (60, 73), (57, 58), (52, 52)]), (58, 49), (65, 68), 1.05)
	b = a.copy()
	cape = take(b, [(56, 24), (70, 24), (68, 50), (62, 90), (60, 121), (6, 121), (14, 90), (26, 104), (44, 68), (50, 50), (53, 38)], [arm, [(48, 18), (70, 18), (70, 40), (48, 40)]], k=0.6)
	pad = take(a, [(47, 23), (53, 12), (60, 16), (64, 15), (70, 28), (70, 36), (66, 40), (54, 38), (48, 36)])
	th = Bone(take(a, [(62, 60), (76, 60), (77, 82), (72, 86), (65, 86), (63, 76)], [arm]), (70, 62), (70, 86))
	sh = Bone(take(a, [(64, 84), (69, 81), (76, 84), (76, 93), (71, 114), (61, 114), (61, 95)]), (70, 86), (66, 113))
	ft = (Part(take(a, [(60, 113), (66, 111), (71, 112), (77, 118), (77, 122), (61, 122)])), (66, 113))
	blade = take(a, [(94, 65), (94, 60), (118, 32), (123, 32), (123, 42), (102, 66)])
	pd = Part(pad); pf = Part(dim(pad, 0.65))
	return man(waist=(76, 54), neck=(73, 22), sh_n=(61, 35), sh_f=(82, 35), up=up, fo=fo, upf=up.far(0.8), fof=fo.far(0.85), hip_n=(70, 60), hip_f=(78, 60), ank_n=(66, 113), ank_f=(79, 113),
		th=th, thf=th.far(0.65), shin=sh, shf=sh.far(0.65), ft=ft, ftf=(Part(dim(ft[0].src, 0.65)), ft[1]), pad=pd, padf=pf,
		capes=[(Cloth(cape, (62, 27)), (62, 27))], skirts=[(Cloth(take(a, [(76, 58), (86, 58), (86, 88), (82, 93), (77, 90)]), (81, 58)), (81, 57))],
		pelvis=Part(take(a, [(63, 51), (87, 51), (87, 63), (63, 64)], [arm])),
		torso=Part(take(a, [(62, 26), (68, 22), (80, 24), (87, 34), (86, 56), (64, 57), (62, 44)], [arm, [(56, 20), (68, 20), (68, 38), (56, 38)]])),
		head=Part(take(a, [(67, 8), (80, 7), (85, 14), (84, 24), (78, 24), (70, 21), (66, 18)])),
		items={"f": (Part(blade), (92, 67), -50, 1.2)}, tip={"f": 54}, haft=-8)


def king():
	a = load("king")
	arm = [(56, 36), (66, 36), (68, 50), (70, 62), (71, 73), (62, 74), (57, 56)]
	up = Bone(take(a, [(57, 35), (67, 35), (67, 48), (64, 52), (56, 51)]), (62, 34), (60, 50))
	fo = Bone(take(a, [(55, 47), (61, 47), (66, 50), (69, 63), (71, 73), (62, 74), (60, 62), (56, 55)]), (60, 50), (66, 69), 1.05)
	cape = take(a, [(58, 24), (68, 24), (66, 50), (62, 80), (58, 121), (38, 122), (6, 121), (4, 98), (12, 95), (22, 105), (34, 104), (46, 78), (52, 52), (54, 36)], [arm, [(54, 22), (72, 22), (72, 40), (54, 40)]], k=0.8)
	pad = take(a, [(55, 38), (58, 27), (61, 24), (68, 25), (72, 32), (68, 37), (60, 38)])
	th = Bone(take(a, [(65, 58), (78, 58), (78, 80), (73, 86), (66, 86), (65, 76)], [arm]), (71, 60), (70, 86))
	sh = Bone(take(a, [(64, 84), (71, 81), (75, 86), (73, 95), (72, 114), (63, 114), (62, 96)]), (70, 86), (67, 113))
	ft = (Part(take(a, [(63, 113), (68, 111), (72, 112), (79, 120), (79, 123), (63, 122)])), (67, 113))
	blade = take(a, [(90, 63), (94, 65), (96, 60), (119, 35), (124, 35), (124, 41), (99, 67), (98, 75), (94, 73)])
	return man(waist=(76, 54), neck=(73, 24), sh_n=(62, 34), sh_f=(82, 34), up=up, fo=fo, upf=up.far(0.8), fof=fo.far(0.85), hip_n=(71, 59), hip_f=(79, 59), ank_n=(67, 113), ank_f=(82, 113),
		th=th, thf=th.far(0.65), shin=sh, shf=sh.far(0.65), ft=ft, ftf=(Part(dim(ft[0].src, 0.65)), ft[1]), pad=Part(pad), padf=Part(dim(pad, 0.7)), foot=122,
		capes=[(Cloth(cape, (62, 27)), (62, 27))], skirts=[(Cloth(take(a, [(74, 56), (87, 54), (86, 78), (80, 86), (76, 80)], [[(83, 50), (90, 50), (90, 80), (84, 80)]]), (80, 58)), (80, 57))],
		pelvis=Part(take(a, [(66, 49), (86, 49), (87, 62), (66, 62)], [arm])),
		torso=Part(take(a, [(62, 26), (68, 20), (80, 23), (87, 33), (86, 54), (66, 56), (63, 44)], [arm, [(54, 22), (71, 22), (71, 38), (54, 38)]])),
		head=Part(take(a, [(63, 3), (83, 3), (82, 18), (79, 25), (72, 27), (66, 22), (66, 12)])),
		items={"f": (Part(blade), (92, 67), -45, 1.17)}, tip={"f": 54}, haft=-8)


def undertaker():
	a = load("undertaker")
	arm = [(50, 28), (60, 24), (69, 28), (68, 48), (71, 74), (72, 82), (62, 82), (57, 66), (50, 50)]
	up = Bone(take(a, [(56, 27), (63, 25), (69, 30), (66, 44), (64, 56), (52, 54), (50, 46)]), (62, 32), (58, 52))
	fo = Bone(take(a, [(52, 49), (63, 49), (68, 64), (71, 74), (72, 82), (62, 82), (57, 68)]), (58, 52), (68, 77), 0.95)
	shaft = [(35, 98), (62, 80), (63, 76), (73, 71), (92, 60), (94, 64), (74, 77), (64, 85), (38, 102)]
	sp = take(a, [(13, 100), (30, 87), (34, 88), (47, 109), (31, 121), (20, 118)], line=False)
	im = Image.fromarray(sp); d = ImageDraw.Draw(im); d.line((36, 99, 100, 56), fill=hx("1c1020") + (255,), width=4); d.line((36, 98, 99, 56), fill=hx("7a6a78") + (255,), width=1); d.line((38, 98, 100, 57), fill=hx("4a3a46") + (255,), width=1)
	shovel = outline(np.array(im), INK)
	lamp = take(a, [(89, 66), (95, 58), (101, 58), (106, 70), (106, 86), (98, 92), (88, 86)], [[(89, 52), (96, 52), (96, 63), (89, 63)]])
	robe = take(a, [(50, 52), (84, 52), (85, 80), (84, 104), (76, 101), (75, 110), (52, 112), (44, 103), (46, 80)], [arm, shaft, [(60, 70), (74, 70), (74, 84), (60, 84)]])
	th = Bone(*limb(6.0, 5.5, 26, DARK)); sh = Bone(*limb(5.5, 4.4, 24, DARK))
	ft = (Part(drop(take(a, [(58, 110), (64, 109), (72, 116), (72, 121), (60, 121)], line=False), ["f4cb78"])), (62, 111))
	ft2 = (Part(drop(take(a, [(70, 107), (76, 107), (84, 113), (84, 118), (72, 118)], line=False), ["f4cb78"])), (74, 109))
	return man(waist=(68, 60), neck=(74, 26), sh_n=(62, 32), sh_f=(77, 35), up=up, fo=fo, upf=up.far(0.8), fof=fo.far(0.9), hip_n=(62, 62), hip_f=(73, 62), ank_n=(62, 111), ank_f=(75, 111),
		th=th, thf=th.far(), shin=sh, shf=sh.far(), ft=ft, ftf=ft2, foot=121, skirts=[(Cloth(robe, (67, 54)), (67, 54))],
		torso=Part(take(a, [(50, 30), (56, 22), (76, 24), (84, 30), (84, 60), (49, 62), (48, 46)], [arm, [(82, 36), (100, 36), (100, 62), (83, 62)]])),
		head=Part(take(a, [(53, 13), (56, 6), (64, 2), (80, 6), (97, 14), (95, 18), (83, 23), (83, 28), (78, 29), (71, 26), (68, 20), (54, 18)])),
		items={"n": (Part(shovel), (68, 77), 147, 1.0), "f": (Part(lamp), (97, 59), 90, 1.0)}, tip={"n": 62, "f": 34})


# ---------------------------------------------------------------- 서기·걷기·포효
def idle(B, br=0.8):
	return [dict(B, y=B["y"] + br * wave(i), lean=B["lean"] + 0.9 * wave(i, 16, 0.5), head=B["head"] + 1.3 * wave(i, 16, 1), nr=B["nr"] - 0.8 * wave(i), na=B["na"] + 1.6 * wave(i, 16, 0.8),
		fa=B["fa"] + 1.4 * wave(i, 16, 0.4), fw=B["fw"] + 2.4 * wave(i, 16, 1.1), nw=B["nw"] + 2 * wave(i, 16, 1.1), ph=math.tau * i / 16, ca=B["ca"] * 1.2) for i in range(16)]


def walk(B, step=18, lift=8, lean=5, dn=4, swing=12, cb=6):
	out = []
	for i in range(16):
		p = math.tau * i / 16
		def foot(q):
			q %= math.tau
			if q < math.pi: return step - 2 * step * q / math.pi, 0.0, (-14 if q < 0.35 else 0) + 12 * max(0, q - 2.5) / 0.64
			u = (q - math.pi) / math.pi; return -step + 2 * step * (u * u * (3 - 2 * u)), lift * math.sin(math.pi * u), 26 * (1 - u) - 14 * u
		(n, nl, na), (f, fl, fa) = foot(p), foot(p + math.pi)
		out.append(dict(B, y=dn - 1.3 * math.cos(2 * p + 2.6), x=1, lean=lean + 1.2 * math.cos(2 * p), head=-3, fn=n + 4, fnl=nl, fna=na, ff=f - 5, ffl=fl, ffa=fa,
			na=B["na"] + swing * math.sin(p + 0.6), fa=B["fa"] - swing * 0.6 * math.sin(p + 0.6), fw=B["fw"] + 5 * math.sin(p), nw=B["nw"] + 4 * math.sin(p), cb=cb + 2 * math.cos(2 * p), cc=B["cc"], ca=5, ph=p))
	return out


def roar(B, low, high):
	r = tween(B, [(-1, {}), (3, low, "io")], 4); E = dict(r[-1], **high)
	return r + [dict(E, lean=E["lean"] + v, head=E["head"] + 2 * v, fw=E["fw"] + 3 * v, nw=E["nw"] + 3 * v, ca=9, ph=v * 2.0) for v in (0, 1, 2, 1)]


def shake(**d):
	"""버티는 고리: 값마다 (가운데, 흔들림)"""
	return lambda i: {**{k: v[0] + v[1] * wave(i, 4) for k, v in d.items()}, "ph": math.tau * i / 4}


# ---------------------------------------------------------------- 도적 대장: 낮게 웅크렸다 튀어 나가는 빠른 몸놀림
def do_captain():
	B = dict(BASE, fa=72, fr=34, fw=42, na=88, nr=35, fn=-3, ff=6, lean=2, y=1)
	low = dict(fn=-18, ff=14, y=14)
	runE = dict(x=12, y=15, lean=38, head=-26, fn=-34, fna=34, fnl=2, ff=32, ffa=-6, fa=6, fr=36, fw=4, na=165, nr=33, cb=36, cc=16, ca=7)
	dash = Act(B, [(4, dict(low, x=-7, y=17, lean=20, head=-14, fa=140, fr=30, fw=168, front=0, na=34, nr=27, cb=-4), "out"), (7, dict(x=-12, y=21, lean=26, head=-18, fa=152, fr=33, fw=186, na=28, nr=29), "out")],
		[(0, dict(runE, x=0, fa=60, fr=20, fw=60, cb=20)), (1, runE, ""), (5, dict(runE, x=13)), (7, dict(x=8, y=14, lean=18, head=-12, fn=-24, fna=0, fnl=0, ff=34, ffa=-14, fa=2, fr=36, fw=-6, cb=8, cc=0))],
		run=lambda i: dict(runE, y=15 + wave(i, 4), ph=i * 1.57, cb=36 + 3 * wave(i, 4, 1)))
	slashE = dict(x=13, y=11, lean=20, head=-12, fn=-20, fna=14, fnl=3, ff=28, fa=104, fr=30, fw=138, front=1, na=200, nr=30, cb=14, cc=8)
	slash = Act(B, [(3, dict(low, x=-3, y=9, lean=-3, fa=-30, fr=26, fw=-120, na=30, nr=28), "io"), (7, dict(x=-8, y=12, lean=-12, head=8, fa=-118, fr=28, fw=-176, na=14, nr=31, cb=-6), "out")],
		[(0, dict(x=4, y=9, lean=4, head=0, ff=24, ffl=5, fa=-54, fr=34, fw=-80, na=70)), (1, dict(x=11, lean=14, ff=28, ffl=0, fa=0, fr=37, fw=-4, front=1, na=140), ""), (2, dict(fa=50, fw=74), ""), (3, slashE, ""), (7, dict(slashE, fa=108, fw=146, cb=6))])
	throw = Act(B, [(3, dict(low, x=-3, y=8, lean=-6, fa=60, fw=30, na=200, nr=26), "io"), (7, dict(x=-7, y=10, lean=-15, head=10, na=232, nr=34, fa=30, fr=33, fw=6, cb=-5), "out")],
		[(0, dict(x=4, y=9, lean=6, head=0, na=-56, nr=36, ff=24, fa=70)), (1, dict(x=9, lean=18, head=-10, na=-4, nr=38, ff=26, fa=110, fr=30, fw=60, cb=8), ""), (3, dict(x=10, y=11, lean=22, na=34, nr=36), "out"), (7, dict(na=40, cb=3))])
	flask = Act(B, [(3, dict(low, y=9, lean=8, na=60, nr=20, fa=62), "io"), (7, dict(x=-4, y=15, lean=16, head=-12, na=168, nr=33, fa=40, fr=33, fw=12), "out")],
		[(0, dict(x=2, y=13, lean=10, na=110, nr=36)), (1, dict(x=7, y=6, lean=-2, na=36, nr=38, ff=22, cb=6), ""), (2, dict(x=8, y=2, lean=-10, head=-10, na=-28, nr=38), ""), (4, dict(na=-54, nr=37, lean=-13), "out"), (7, dict(na=-48, lean=-11))])
	clone = Act(B, [(3, dict(y=3, fn=-10, ff=10, fa=-20, fr=22, fw=-86, na=20, nr=20), "io"), (7, dict(y=0, lean=-7, head=-6, fa=-62, fr=24, fw=-90, front=1, na=-8, nr=20, ca=6), "out")],
		[(0, dict(y=6, lean=8, fa=-20, fr=34, fw=-30)), (1, dict(low, x=6, y=13, lean=20, head=-14, ff=22, fa=6, fr=37, fw=2, na=186, nr=35, cb=16), ""), (3, dict(x=8, y=14, lean=23, cb=20, cc=6), "out")],
		loop=shake(y=(14, 0.9), lean=(22, 1), cb=(20, 3), cc=(6, 3), fw=(2, 3)))
	leap = dict(x=0, y=-6, lean=-18, head=10, fn=6, fnl=24, fna=36, ff=26, ffl=30, ffa=20, cb=-24, cc=-20, ca=6)
	evade = Act(B, [(4, dict(low, x=3, y=17, lean=20, head=-10, na=120, nr=30, fa=110, fr=30, fw=96), "out"), (7, dict(x=5, y=21, lean=25, na=150, fa=130), "out")],
		[(0, dict(leap, y=6, fnl=8, ffl=14, na=230, nr=30, fa=60, fw=20)), (2, dict(leap, na=250, nr=36, fa=40, fw=0), ""), (3, dict(na=-40, nr=38, lean=-8), ""), (4, dict(na=20, nr=38, lean=4, fnl=20, ffl=22, fna=14), ""), (7, dict(na=40, nr=36, lean=8, fnl=12, ffl=12, cb=-34))])
	R_ = roar(B, dict(low, y=15, lean=20, head=8, fa=112, fw=70, na=100, nr=28), dict(x=-2, y=5, lean=-13, head=-14, fn=-18, ff=16, fa=-34, fr=35, fw=-56, na=205, nr=34, cb=18, cc=8))
	vanish = tween(B, [(-1, {}), (3, dict(low, y=16, lean=20, na=20, nr=20, fa=100, fw=100, cb=-14)), (7, dict(x=-4, y=26, lean=34, head=10, cb=-34, cc=-24))], 8)
	return idle(B), walk(B, 21, 9, 9, 6, 14, 10), R_ + vanish, [dash, slash, throw, flask, clone, evade]


# ---------------------------------------------------------------- 흑기사 단장: 두 손으로 큰 검을 다루는 무거운 몸
def do_commander():
	B = dict(BASE, fa=66, fr=32, fw=-48, na=88, nr=34, fn=-4, ff=5, y=1)
	wide = dict(fn=-18, ff=14)
	down = dict(x=16, y=15, lean=26, head=-16, fn=-18, fna=14, fnl=3, ff=33, fa=50, fr=32, fw=28, front=1, two=1, cb=16, cc=6)
	cleave = Act(B, [(2, dict(wide, y=5, fa=20, fr=26, fw=-70, two=1, front=1), "out"), (5, dict(x=-7, y=5, lean=-10, head=6, fa=-72, fr=30, fw=-130), "io"), (7, dict(x=-10, y=4, lean=-16, head=8, fa=-96, fr=31, fw=-156, ffl=6, ffa=-12, cb=-8), "out")],
		[(0, dict(x=3, lean=2, head=0, ff=26, ffl=6, fa=-50, fr=33, fw=-86)), (1, dict(x=12, y=9, lean=16, ff=33, ffl=0, ffa=0, fa=4, fw=-18), ""), (2, down, ""), (3, dict(y=18, lean=30, fw=32), ""), (5, dict(y=15, lean=26), "io"), (7, dict(cb=6, cc=0))])
	swE = dict(x=12, y=11, lean=18, head=-10, fn=-20, fna=12, ff=28, fa=112, fr=30, fw=150, front=1, two=1, cb=18, cc=10)
	sweep = Act(B, [(3, dict(wide, x=-3, y=6, lean=-4, fa=10, fr=24, fw=-150, two=1, front=1), "io"), (7, dict(x=-9, y=11, lean=-8, head=8, fa=172, fr=22, fw=-184, cb=-8), "io")],
		[(0, dict(x=1, y=11, lean=4, fa=120, fr=24, fw=-100, cb=0)), (1, dict(x=9, y=11, lean=12, head=-6, ff=26, fa=12, fr=33, fw=-10), ""), (2, dict(x=11, lean=15, fa=54, fw=62), ""), (3, swE, ""), (4, dict(fa=118, fw=160, lean=20), "out"), (7, dict(cb=6, cc=2))])
	hold = dict(x=0, y=-4, lean=-10, head=2, fn=-2, fnl=26, fna=34, ff=18, ffl=30, ffa=16, fa=-92, fr=32, fw=-158, front=1, two=1, cb=12, cc=-20, ca=7)
	fall = dict(x=6, y=2, lean=14, head=-12, fn=-14, fnl=16, fna=40, ff=14, ffl=12, ffa=14, fa=58, fr=26, fw=86, cb=60, cc=44)
	execute = Act(B, [(4, dict(wide, x=-3, y=15, lean=16, head=-8, fa=112, fr=30, fw=100, two=1, front=1), "out"), (7, dict(x=-4, y=22, lean=24, head=-14, fa=126, fw=120, cb=-6), "out")],
		[(0, dict(hold, y=2, fa=-40, fw=-90, cb=40, cc=20)), (1, hold, ""), (2, dict(hold, y=-5, cb=8)), (3, fall, ""), (4, dict(fall, cb=64), ""), (5, dict(x=10, y=20, lean=30, head=-12, fn=-20, fnl=0, fna=20, ff=26, ffl=0, ffa=0, fa=60, fr=24, fw=84, cb=30, cc=20), ""), (7, dict(y=18, lean=26, cb=4, cc=0))])
	volley = Act(B, [(4, dict(y=3, lean=-4, fa=-50, fr=30, fw=-88, na=100, fn=-10, ff=8), "io"), (7, dict(y=-1, lean=-8, head=-10, fa=-84, fr=33, fw=-90, na=150, nr=32, cb=6), "out")],
		[(0, dict(lean=0, fa=-60, fw=-60)), (1, dict(x=8, y=7, lean=12, head=-8, ff=24, fa=-12, fr=33, fw=-14, na=170), ""), (3, dict(x=10, y=8, lean=15, fa=-6, fw=-8, cb=16), "out")],
		loop=shake(fa=(-6, 1), fw=(-8, 2), cb=(16, 3), cc=(6, 3), y=(8, 0.6)))
	ghost = Act(B, [(3, dict(y=8, lean=12, fa=50, fr=26, fw=88, na=70, nr=26, front=1), "io"), (7, dict(wide, y=10, lean=14, head=10, fa=40, fr=22, fw=90, na=52, nr=24, cb=4), "out")],
		[(0, dict(y=6, lean=4, na=130, nr=32)), (1, dict(x=2, y=4, lean=-4, head=-8, na=200, nr=34, fa=32, fr=26), ""), (3, dict(y=3, lean=-8, head=-12, na=234, nr=36, cb=14, cc=10), "out")],
		loop=shake(na=(234, 3), head=(-12, 2), cb=(14, 4), cc=(10, 4), fw=(90, 0)))
	R_ = roar(B, dict(wide, y=13, lean=20, head=8, fa=100, fr=26, fw=70, na=110, nr=26), dict(x=-3, y=4, lean=-13, head=-18, fn=-20, ff=16, fa=-50, fr=33, fw=-64, na=160, nr=34, cb=14, cc=10))
	guard = tween(B, [(-1, {}), (4, dict(wide, y=9, lean=8, fa=0, fr=22, fw=-86, two=1, front=1), "out")], 8)
	return idle(B), walk(B, 18, 7, 4, 4, 10, 6), R_ + guard, [cleave, sweep, execute, volley, ghost]


# ---------------------------------------------------------------- 그림자 왕: 곧은 자세, 한 손 검과 빈손의 마법
def do_king():
	B = dict(BASE, fa=66, fr=32, fw=-44, na=88, nr=34, fn=-3, ff=5, lean=-1)
	wide = dict(fn=-16, ff=14)
	up = dict(x=9, y=2, lean=-9, head=-6, fn=-18, fna=18, fnl=4, ff=24, fa=-72, fr=34, fw=-112, na=150, nr=33, front=0, cb=24, cc=12)
	rend = Act(B, [(3, dict(wide, y=6, lean=6, fa=80, fr=30, fw=60, na=60), "io"), (7, dict(x=-6, y=14, lean=20, head=-14, fa=140, fr=31, fw=164, front=1, na=30, nr=30, cb=-6), "out")],
		[(0, dict(x=0, y=13, lean=16, fa=100, fr=33, fw=100)), (1, dict(x=7, y=9, lean=8, ff=24, fa=34, fr=35, fw=30, na=70), ""), (2, dict(x=9, y=5, lean=0, fa=-16, fw=-34, front=0, na=120), ""), (3, up, ""), (4, dict(fa=-80, fw=-122, lean=-12), "out"), (7, dict(fa=-74, fw=-112, cb=8, cc=2))])
	run = dict(x=5, y=11, lean=30, head=-22, fn=-30, fna=36, fnl=4, ff=28, ffa=-6, fa=14, fr=34, fw=0, na=178, nr=33, cb=44, cc=22, ca=7)
	dash = Act(B, [(4, dict(wide, x=-5, y=9, lean=8, fa=160, fr=24, fw=6, na=24, nr=28), "out"), (7, dict(x=-10, y=14, lean=15, head=-10, fa=172, fr=28, fw=0, na=16, nr=31, cb=-8), "out")],
		[(0, dict(run, x=0, fa=50, fr=22, cb=20)), (1, run, ""), (5, run), (7, dict(x=6, y=11, lean=6, head=-6, fn=-20, fna=0, fnl=0, ff=32, ffa=-14, fa=0, fw=-6, cb=6, cc=0))],
		run=lambda i: dict(run, fn=[-30, -8, 26, 6][i], fnl=[4, 14, 3, 0][i], fna=[36, 30, -8, 0][i], ff=[28, 4, -28, -4][i], ffl=[0, 0, 4, 14][i], ffa=[-6, 0, 36, 30][i], y=11 - (i % 2) * 2, ph=i * 1.57, cb=44 + 4 * wave(i, 4)))
	strike = Act(B, [(4, dict(wide, y=5, fa=-40, fr=26, fw=-110, na=60), "io"), (7, dict(x=-8, y=6, lean=-13, head=8, fa=-100, fr=31, fw=-165, na=26, nr=31, cb=-8), "out")],
		[(0, dict(x=4, lean=2, head=0, ff=24, ffl=4, fa=-50, fr=34, fw=-80, na=80)), (1, dict(x=11, y=8, lean=14, ff=30, ffl=0, fa=0, fr=35, fw=-10, front=1, na=140), ""), (2, dict(x=13, y=11, lean=20, head=-12, fa=46, fw=36, cb=20, cc=8), ""), (3, dict(fa=66, fw=62), ""), (7, dict(fa=64, fw=58, cb=6, cc=0))])
	conduct = Act(B, [(4, dict(y=2, fa=-46, fr=30, fw=-88, na=130, nr=30), "io"), (7, dict(y=-1, lean=-8, head=-10, fa=-86, fr=34, fw=-92, na=160, nr=33, cb=8), "out")],
		[(0, dict(fa=-50, fw=-50)), (1, dict(x=7, y=8, lean=12, head=-6, fn=-14, ff=20, fa=24, fr=33, fw=66, na=200, front=1), ""), (2, dict(y=11, lean=16, fa=48, fr=30, fw=88), ""), (3, dict(y=10, cb=14, cc=8), "out")],
		loop=shake(y=(10, 0.6), cb=(14, 4), cc=(8, 4), fw=(88, 0)))
	beam = Act(B, [(4, dict(wide, y=6, fa=100, fr=24, fw=10, na=60, nr=24), "io"), (7, dict(x=-6, y=9, lean=6, head=-6, fa=165, fr=20, fw=-2, na=8, nr=30, cb=-4), "out")],
		[(0, dict(x=0, fa=60, fr=20, fw=0)), (1, dict(x=7, y=9, lean=12, head=-10, fn=-20, ff=26, fa=6, fr=35, fw=0, na=30, nr=28, front=1), ""), (3, dict(x=5, cb=22, cc=10), "out")],
		loop=shake(x=(5, 1.2), fa=(6, 1), fw=(0, 1), cb=(24, 4), cc=(12, 4)))
	cast = Act(B, [(4, dict(y=5, lean=6, head=8, na=30, nr=18, fa=100, fr=30, fw=60), "io"), (7, dict(y=8, lean=10, head=10, na=20, nr=15, fa=112, fw=84, cb=-6), "out")],
		[(0, dict(y=3, lean=0, na=120, nr=30)), (1, dict(y=-1, lean=-6, head=-10, fn=-12, ff=12, na=205, nr=35, fa=20, fr=32, fw=60), ""), (3, dict(lean=-9, na=240, nr=36, fa=4, fw=48, cb=18, cc=14), "out")],
		loop=shake(na=(240, 3), lean=(-9, 0.8), cb=(18, 5), cc=(14, 5)))
	R_ = roar(B, dict(wide, y=12, lean=18, head=10, fa=110, fr=28, fw=80, na=40, nr=18), dict(x=-2, y=2, lean=-12, head=-16, fn=-18, ff=16, fa=-40, fr=34, fw=-60, na=200, nr=35, cb=24, cc=14))
	guard = tween(B, [(-1, {}), (4, dict(wide, y=7, lean=5, head=-4, fa=6, fr=22, fw=-84, front=1, na=40, nr=22, cb=4), "out")], 4)
	guard += [dict(guard[3], y=7 + v, fw=-84 + 2 * v, ph=v * 2) for v in (0, 0.7, 1.2, 0.7)]
	return idle(B), walk(B, 17, 6, 1, 3, 9, 8), R_ + guard, [rend, dash, strike, conduct, beam, cast]


# ---------------------------------------------------------------- 금서의 묘지기: 굽은 등, 큰 삽과 등불
def do_undertaker():
	B = dict(BASE, na=82, nr=46, nw=147, fa=34, fr=36, fw=90, fn=-2, ff=2, lean=1)
	wide = dict(fn=-16, ff=14)
	reapE = dict(x=12, y=10, lean=18, head=-10, fn=-18, ff=24, fna=10, na=30, nr=44, nw=40, fa=170, fr=34, fw=70, cb=8)
	reap = Act(B, [(3, dict(wide, x=-3, y=5, lean=-3, na=120, nr=42, nw=190, fa=20), "io"), (7, dict(x=-9, y=8, lean=-12, head=8, na=200, nr=36, nw=232, fa=6, fr=42, fw=78, cb=-5), "out")],
		[(0, dict(x=2, y=8, lean=0, head=0, ff=20, ffl=4, na=250, nr=40, nw=290)), (1, dict(x=9, lean=12, ff=24, ffl=0, na=330, nr=46, nw=350, fa=70, fw=100), ""), (2, dict(reapE, na=375, nw=388), ""), (3, dict(na=400, nw=428, lean=22), ""), (7, dict(na=402, nw=432, cb=2))], back=dict(na=250, nw=300, nr=36))
	reap.r = [mix(reap.h[-1], dict(B, na=442, nw=507, y=5, fnl=3), (i + 1) / 8) for i in range(8)]
	throw = Act(B, [(4, dict(wide, y=10, lean=10, na=140, nr=40, nw=180, fa=20), "io"), (7, dict(x=-7, y=15, lean=17, head=-10, na=160, nr=44, nw=196, fa=4, fr=40, fw=80), "out")],
		[(0, dict(y=12, lean=12, na=110, nr=46, nw=140)), (1, dict(x=7, y=7, lean=6, ff=22, na=50, nr=48, nw=70, fa=60), ""), (2, dict(x=9, y=5, lean=-2, na=8, nr=48, nw=14, fa=120, fw=100), ""), (3, dict(lean=-5, na=-10, nw=-12, cb=8), "out"), (7, dict(na=-4, nw=-2, cb=2))])
	toll = Act(B, [(4, dict(y=4, lean=-4, na=88, fa=0, fr=36, fw=80), "io"), (7, dict(y=1, lean=-8, head=-8, fa=-58, fr=44, fw=60, na=92), "out")],
		[(0, dict(fa=-46, fw=100)), (1, dict(y=3, lean=0, fa=-34, fr=45, fw=122), ""), (3, dict(fa=-34, fw=90), "out")],
		loop=lambda i: dict(fw=92 + 30 * wave(i, 4, 0), fa=-34 + 5 * wave(i, 4, 0.6), lean=3 * wave(i, 4), head=-4 + 4 * wave(i, 4), y=3, ph=i * 1.57))
	plant = dict(x=6, y=13, lean=18, head=-8, fn=-14, ff=20, na=26, nr=34, nw=94, fa=140, fr=36, fw=80, cb=6)
	coffin = Act(B, [(3, dict(wide, y=5, na=60, nr=34, nw=100, fa=50), "io"), (7, dict(x=-2, y=0, lean=-9, head=-10, na=-40, nr=42, nw=88, fa=60, fr=40, cb=-4), "out")],
		[(0, dict(y=4, lean=2, na=-16, nr=40)), (1, dict(plant, y=11, lean=14), ""), (2, dict(plant, y=17, lean=23, na=36), ""), (3, plant, "out")],
		loop=shake(y=(13, 0.7), lean=(18, 0.8), cb=(6, 2)))
	wisp = Act(B, [(4, dict(y=7, lean=12, head=8, fa=60, fr=24, na=86), "io"), (7, dict(y=10, lean=16, head=12, fa=70, fr=20, fw=90), "out")],
		[(0, dict(y=5, lean=4, fa=10, fr=36)), (1, dict(x=4, y=1, lean=-5, head=-10, ff=14, fn=-10, fa=-34, fr=46, fw=70), ""), (3, dict(x=6, lean=-8, fa=-44, fr=47, fw=96, cb=6), "out")],
		loop=shake(fw=(90, 12), fa=(-44, 2), lean=(-8, 1), cb=(6, 3)))
	dig = Act(B, [(3, dict(wide, y=10, lean=14, na=50, nr=40, nw=66, fa=150), "io"), (7, dict(x=5, y=17, lean=26, head=-14, na=42, nr=42, nw=58, fa=165, fr=34, fw=80), "out")],
		[(0, dict(y=14, lean=18, na=36, nw=36)), (1, dict(x=2, y=6, lean=2, na=0, nr=45, nw=-10, fa=130), ""), (2, dict(y=2, lean=-10, head=-10, na=-44, nr=45, nw=-64), ""), (3, dict(lean=-14, na=-66, nw=-96, cb=8), "out"), (7, dict(na=-60, nw=-88, lean=-11, cb=3))])
	R_ = roar(B, dict(wide, y=12, lean=20, head=10, na=100, fa=60, fr=26), dict(x=-2, y=3, lean=-10, head=-14, fn=-16, ff=14, na=190, nr=40, nw=230, fa=-50, fr=45, fw=80, cb=6))
	vanish = tween(B, [(-1, {}), (7, dict(y=22, lean=26, head=14, fa=70, fr=22, na=95, cb=-6))], 8)
	return idle(B, 1.0), walk(B, 12, 5, 7, 4, 6, 3), R_ + vanish, [reap, throw, toll, coffin, wisp, dig]


ALL = {"captain": (captain, do_captain), "commander": (commander, do_commander), "king": (king, do_king), "undertaker": (undertaker, do_undertaker)}


def main():
	a = sys.argv[1:]; prev = None
	if "--prev" in a: i = a.index("--prev"); prev = a[i + 1]; del a[i:i + 2]
	for n in a or ALL:
		body, acts = ALL[n]; m = body(); pack(n, m.frame, *acts(), prev=prev)


if __name__ == "__main__":
	main()
