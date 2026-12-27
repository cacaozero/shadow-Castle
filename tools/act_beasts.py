#!/usr/bin/env python3
"""짐승·기계형 보스 네 명의 동작 시트: 시계탑 파수꾼 clockwarden · 폭풍의 여왕 tempest · 그림자 비룡 wyrm · 혼돈의 목소리 chaos

쓰는 법:  python3 tools/act_beasts.py [번호 ...] [--prev 미리보기 폴더]

기준 그림 tools/hd_src/boss/<번호>/base.png 를 관절마다 잘라 쓰고, 날개·꼬리·촉수는 끝으로 갈수록 더 휘는 천(Cloth)으로 움직인다.
"""
from act_rig import *

OY = lambda foot: FOOT - foot


# ---------------------------------------------------------------- 시계탑 파수꾼: 묵직한 태엽 기계. 팔이 피스톤처럼 늘어난다
class Clock:
	B = dict(x=0, y=0, lean=0, head=0, fn=0, ff=0, fnl=0, ffl=0, fna=0, ffa=0, na=97, nr=43, nx=0, nw=0, fa=82, fr=44, fx=0, fw=0, front=0, hand=0)

	def __init__(s):
		a = load("clockwarden"); s.foot = 121
		s.torso = Part(take(a, [(53, 16), (62, 12), (76, 16), (90, 24), (88, 40), (80, 48), (80, 54), (60, 56), (56, 50), (48, 42), (52, 30)], [[(20, 10), (54, 10), (56, 34), (20, 36)]]))
		s.pelvis = Part(take(a, [(51, 52), (64, 46), (80, 46), (84, 56), (84, 64), (74, 71), (64, 70), (52, 62)]))
		s.head = Part(take(a, [(58, 2), (72, 2), (77, 8), (76, 19), (64, 20), (56, 15)]))
		s.pad = Part(take(a, [(28, 26), (31, 15), (40, 10), (50, 10), (57, 20), (56, 35), (27, 35)]))
		s.padf = Part(take(a, [(76, 13), (88, 16), (95, 24), (96, 38), (87, 35), (80, 24)]))
		s.up = Bone(take(a, [(30, 34), (52, 34), (46, 46), (38, 52), (28, 46)]), (42, 30), (34, 49))
		s.fo = Bone(take(a, [(22, 44), (28, 42), (42, 51), (40, 64), (44, 70), (42, 86), (30, 84), (24, 66)]), (33, 50), (36, 74))
		s.upf = Bone(take(a, [(82, 32), (93, 34), (95, 48), (88, 56), (82, 46)]), (86, 30), (90, 50))
		s.fof = Bone(take(a, [(84, 54), (96, 46), (104, 64), (103, 82), (92, 87), (90, 66)]), (91, 50), (97, 74))
		s.th = Bone(take(a, [(50, 58), (66, 60), (64, 76), (60, 90), (47, 88), (48, 70)]), (58, 62), (54, 88))
		s.sh = Bone(take(a, [(46, 84), (55, 82), (61, 88), (57, 100), (54, 110), (40, 114), (40, 92)]), (54, 88), (48, 109))
		s.ft = (Part(take(a, [(38, 112), (44, 106), (54, 108), (56, 122), (38, 121)])), (48, 109))
		s.thf = Bone(take(a, [(68, 66), (80, 62), (85, 72), (87, 86), (78, 92), (70, 82)]), (77, 63), (83, 89))
		s.shf = Bone(take(a, [(67, 92), (76, 84), (86, 82), (87, 94), (82, 108), (69, 112), (70, 100)]), (83, 89), (80, 106))
		s.ftf = (Part(take(a, [(68, 110), (76, 103), (84, 104), (95, 115), (95, 119), (68, 119)])), (80, 106))
		def rod(x, y):
			if not (0 <= x < 100 and abs(y - 64) < 4.2): return None
			return hx("5a5468") if int(x) % 9 < 2 else hx("f4f0f0") if y < 62 else hx("e0951c") if y < 65 else hx("8a4a28")
		s.rod = Part(shape(rod, col=INK))
		s.tone = [hx("231c26"), hx("e0951c"), hx("f6ca78")]

	def frame(s, c, k):
		ox, oy = 60, OY(121); root = T(ox + k["x"], oy + k["y"]); tor = root @ R(k["lean"], (68, 58))
		def leg(hip, ank, dx, lift, fa, th, sh, ft):
			A = (ox + ank[0] + dx, oy + ank[1] - lift); H = at(root, hip); K, A2 = ik(H, A, th.len, sh.len, -1)
			th.draw(c, H, K); sh.draw(c, K, A2); ft[0].draw(c, T(*A2) @ rot(fa) @ T(-ft[1][0], -ft[1][1]))
		def arm(S0, a, r, ext, w, up, fo, side):
			o = at(tor, S0); H = polar(o, a, r); E, H = ik(o, H, up.len, fo.len, side)
			up.draw(c, o, E); d = ang(E, H); G = polar(E, d, ext)
			if ext > 2:   # 팔꿈치에서 튀어나온 피스톤 막대
				m = Part(s.rod.src[:, :max(4, int(ext + 6))]); m.draw(c, T(*E) @ rot(d) @ T(-2, -64))
			fo.draw(c, G, polar(G, d + w, fo.len))
		far = lambda: (arm((86, 28), k["fa"], k["fr"], k["fx"], k["fw"], s.upf, s.fof, -1 if k["fa"] > -20 else 1), s.padf.draw(c, tor @ R((k["fa"] - 82) * 0.2, (84, 24))))
		if k["front"] < 0.5: far()
		leg((76, 62), (80, 106), k["ff"], k["ffl"], k["ffa"], s.thf, s.shf, s.ftf); leg((58, 62), (48, 109), k["fn"], k["fnl"], k["fna"], s.th, s.sh, s.ft)
		s.pelvis.draw(c, root @ R(k["lean"] * 0.4, (68, 58))); s.torso.draw(c, tor); s.head.draw(c, tor @ R(k["head"], (66, 16)))
		for w, l, col in ((k["hand"] * 12, 5, s.tone[0]), (k["hand"], 8, s.tone[0])):   # 가슴 시계의 바늘
			o = at(tor, (75, 35)); im = Image.fromarray(c); ImageDraw.Draw(im).line(o + polar(o, w - 90 + k["lean"], l), fill=col + (255,), width=2); c[:] = np.array(im)
		if k["front"] > 0.5: far()
		arm((44, 28), k["na"], k["nr"], k["nx"], k["nw"], s.up, s.fo, 1); s.pad.draw(c, tor @ R(max(-40, min(30, (k["na"] - 97) * 0.25)), (44, 26)))

	def rows(s):
		B = dict(s.B); wide = dict(fn=-10, ff=12)
		idle = [dict(B, y=0.8 * wave(i), lean=0.8 * wave(i, 16, 0.5), head=2 * round(wave(i, 16, 1) * 1.5), na=97 + 2 * wave(i, 16, 0.4), fa=82 - 2 * wave(i, 16, 0.4), nw=5 * wave(i, 16, 1), fw=-5 * wave(i, 16, 1), hand=i * 22.5) for i in range(16)]
		walk = []
		for i in range(16):
			p = math.tau * i / 16
			def ft(q):
				q %= math.tau
				if q < math.pi: return 15 - 30 * q / math.pi, 0.0, 0.0
				u = (q - math.pi) / math.pi; return -15 + 30 * u * u * (3 - 2 * u), 9 * math.sin(math.pi * u), 14 * (1 - u) - 8 * u
			(n, nl, na), (f, fl, fa) = ft(p), ft(p + math.pi)
			walk.append(dict(B, y=3 - 1.6 * math.cos(2 * p + 2.6), lean=4 + 1.5 * math.cos(2 * p), fn=n, fnl=nl, fna=na, ff=f, ffl=fl, ffa=fa, na=97 + 18 * math.sin(p + 0.5), fa=82 - 18 * math.sin(p + 0.5), hand=i * 22.5))
		gear = Act(B, [(3, dict(wide, y=7, lean=6, fa=112, fr=38, na=120, nr=40), "io"), (7, dict(x=-6, y=12, lean=13, head=-8, fa=150, fr=34, fw=20, na=150, nr=43, front=1), "out")],
			[(0, dict(x=0, lean=10, fa=108, fr=44)), (1, dict(x=9, y=12, lean=16, fa=60, fr=45, fw=0, na=170, ff=20), ""), (2, dict(x=11, y=9, lean=8, fa=14, fw=-10), ""), (3, dict(fa=-14, fw=-18, lean=3), "out"), (7, dict(fa=-6, fw=-8))])
		piston = Act(B, [(3, dict(wide, y=5, lean=-3, fa=60, fr=26, na=80, nr=34), "io"), (7, dict(x=-9, y=9, lean=-9, head=4, fa=152, fr=18, fw=0, na=30, nr=40, front=1), "out")],
			[(0, dict(x=2, y=8, lean=4, fa=20, fr=34, ff=20)), (1, dict(x=7, y=10, lean=13, head=-6, fa=6, fr=45, fx=24, na=140, fn=-16, ff=26), ""), (2, dict(fx=34, lean=15), ""), (4, dict(fx=36), ""), (6, dict(fx=20), "in"), (7, dict(fx=8, x=8, lean=9))])
		pend = Act(B, [(4, dict(y=-1, lean=-4, head=-10, na=-90, nr=40, fa=-70, fr=42), "io"), (7, dict(y=-2, lean=-8, head=-16, na=-104, nr=45, fa=-66, fr=45, nw=-10, fw=10), "out")],
			[(0, dict(y=3, lean=2, na=-60, fa=-40)), (1, dict(wide, y=10, lean=12, head=0, na=30, nr=40, fa=20, fr=42), ""), (3, dict(y=12, lean=15, na=66, nr=44, fa=50, fr=45), "out")],
			loop=lambda i: dict(na=66 + 14 * wave(i, 4), fa=50 + 14 * wave(i, 4), lean=14 + 2 * wave(i, 4, 0.8), y=12, hand=i * 90))
		bomb = Act(B, [(3, dict(wide, y=6, lean=-4, fa=-30, fr=36, na=80), "io"), (7, dict(x=-7, y=9, lean=-13, head=8, fa=-112, fr=44, fw=-20, na=120, nr=42), "out")],
			[(0, dict(x=2, y=8, lean=0, fa=-70, fr=45, ff=16)), (1, dict(x=8, y=9, lean=12, fa=-22, fw=0, na=160, ff=22), ""), (2, dict(x=10, lean=17, fa=16, fw=10), ""), (7, dict(fa=34, lean=16))])
		spin = Act(B, [(4, dict(y=5, lean=4, na=60, nr=24, fa=120, fr=20, front=1), "io"), (7, dict(y=8, lean=7, head=10, na=42, nr=22, fa=140, fr=18, hand=-900), "in")],
			[(0, dict(y=4, lean=0, hand=-1100)), (1, dict(wide, y=1, lean=-7, head=-10, na=170, nr=44, fa=10, fr=45, front=0), ""), (3, dict(na=200, fa=-20, lean=-10, hand=-1440), "out")],
			loop=lambda i: dict(na=200 + 4 * wave(i, 4), fa=-20 - 4 * wave(i, 4), hand=-1440 - i * 90))
		hands = Act(B, [(4, dict(y=3, na=-60, nr=34, fa=-120, fr=30, front=1), "io"), (7, dict(y=-2, lean=-3, head=-14, na=-84, nr=45, fa=-96, fr=45, hand=0), "out")],
			[(0, dict(na=-96, fa=-84, front=0)), (3, dict(wide, y=4, na=-150, nr=45, fa=-30, fr=45, hand=60), "")],
			loop=lambda i: dict(na=-168 - 12 * i / 3, fa=-12 + 12 * i / 3, y=5 + i * 0.6, hand=90 + 30 * i))
		r = tween(B, [(-1, {}), (3, dict(wide, y=11, lean=16, head=10, na=60, nr=26, fa=110, fr=24), "io")], 4)
		r += [dict(B, **dict(wide, x=-2, y=3, lean=-10 + v, head=-14 + 2 * v, na=205 + 5 * v, nr=45, fa=-26 - 5 * v, fr=45, nw=8 * v, fw=-8 * v, hand=90 * i)) for i, v in enumerate((0, 1, 2, 1))]
		return idle, walk, r + r[::-1], [gear, piston, pend, bomb, spin, hands]


# ---------------------------------------------------------------- 폭풍의 여왕: 날갯짓으로 떠 있는 하피
class Tempest:
	B = dict(x=0, y=0, lean=0, head=0, wa=0, wy=1.0, wc=0, fwa=0, na=84, nr=34, nw=0, fa=74, fr=33, fw=0, leg=0, lc=0, tb=0, tc=0, ca=4, ph=0, front=0)

	def __init__(s):
		a = load("tempest")
		arm = [(59, 38), (70, 41), (69, 54), (72, 66), (70, 78), (62, 77), (59, 54)]
		s.wing = Cloth(take(a, [(3, 40), (8, 20), (32, 6), (62, 5), (64, 14), (52, 20), (50, 33), (62, 35), (62, 46), (58, 60), (52, 66), (44, 76), (32, 84), (14, 88), (8, 74), (9, 50)]), (62, 38))
		s.wingf = Cloth(dim(s.wing.arr, 0.6), (62, 38))
		s.tail = Cloth(take(a, [(60, 62), (70, 62), (68, 90), (66, 121), (18, 121), (10, 108), (12, 88), (24, 86), (28, 96), (18, 104), (36, 104), (46, 88), (46, 80), (56, 74)], [[(62, 62), (74, 62), (72, 79), (62, 79)]]), (66, 64))
		s.trail = Cloth(take(a, [(80, 62), (92, 66), (94, 100), (110, 116), (108, 119), (82, 118), (66, 118), (66, 80)], [[(68, 60), (91, 60), (91, 122), (66, 122)]], k=0.5, fill=True), (80, 62))
		s.legs = Cloth(take(a, [(65, 58), (90, 56), (91, 80), (88, 104), (94, 119), (78, 116), (78, 122), (66, 121), (68, 100), (64, 74)], [arm]), (78, 60))
		s.torso = Part(take(a, [(60, 30), (70, 28), (88, 28), (91, 42), (89, 64), (66, 66), (62, 48)], [arm, [(64, 12), (74, 14), (78, 32), (62, 34)]]))
		s.pad = Part(take(a, [(60, 31), (71, 31), (72, 40), (62, 42)]))
		s.head = Part(take(a, [(60, 34), (62, 18), (70, 8), (80, 8), (81, 2), (88, 2), (89, 10), (87, 20), (88, 29), (78, 33), (72, 30), (66, 37)]))
		s.up = Bone(take(a, [(60, 38), (70, 38), (69, 50), (66, 54), (59, 52)]), (65, 36), (63, 51))
		s.fo = Bone(take(a, [(58, 48), (66, 48), (69, 64), (72, 70), (70, 79), (62, 78), (61, 62)]), (63, 51), (67, 72))
		s.upf, s.fof = s.up.far(0.8), s.fo.far(0.8)

	def frame(s, c, k):
		root = T(52 + k["x"], OY(121) + k["y"]); tor = root @ R(k["lean"], (78, 58)); W = at(tor, (68, 35))
		wa = min(k["wa"], 46.0); k = dict(k, wa=wa, wc=k["wc"] + (k["wa"] - wa) * 0.9)   # 치켜든 날개는 얼굴을 덮지 않게 끝만 더 올라간다
		s.wingf.draw(c, at(tor, (80, 37)), 8 + k["fwa"] + k["wa"] * 0.95 - k["lean"] * 1.4, k["wc"], 0, 0, 0.82, k["wy"] * 0.86, flip=True)   # 반대쪽 날개
		s.wing.draw(c, W, k["wa"] + k["lean"], k["wc"], 0, 0, 1.0, k["wy"])
		SN, SF = at(tor, (65, 36)), at(tor, (85, 38))
		def arm(S0, a, r, w, up, fo):
			E, H = ik(S0, polar(S0, a, r), up.len, fo.len, 1); up.draw(c, S0, E); fo.draw(c, E, polar(E, ang(E, H) + w, fo.len))
		if k["front"] < 0.5: arm(SF, k["fa"], k["fr"], k["fw"], s.upf, s.fof)
		H = at(root, (80, 60)); s.trail.draw(c, H, k["leg"] + k["lean"] * 0.4, k["lc"] + k["tc"] * 0.5, k["ca"], k["ph"] + 1)
		s.tail.draw(c, at(root, (67, 63)), k["tb"] + k["lean"] * 0.4, k["tc"], k["ca"] * 1.6, k["ph"])
		s.legs.draw(c, at(root, (78, 60)), k["leg"] + k["lean"] * 0.5, k["lc"], 0, 0)
		s.torso.draw(c, tor)
		s.head.draw(c, tor @ R(k["head"], (76, 30)))
		if k["front"] > 0.5: arm(SF, k["fa"], k["fr"], k["fw"], s.upf, s.fof)
		arm(SN, k["na"], k["nr"], k["nw"], s.up, s.fo); s.pad.draw(c, tor)

	def rows(s):
		B = dict(s.B)
		def flap(p, amp=26, mid=4): return dict(wa=mid + amp * math.sin(p), wc=-amp * 0.7 * math.cos(p), wy=0.95 + 0.08 * math.cos(p), y=-3 + 3.0 * math.sin(p - 0.6))
		idle = [dict(B, **flap(math.tau * i / 16), lean=1.2 * wave(i), leg=2 + 3 * wave(i, 16, 1), lc=4 * wave(i, 16, 1.6), tc=6 * wave(i, 16, 0.8), na=84 + 4 * wave(i, 16, 0.5), fa=74 - 4 * wave(i, 16, 0.5), head=1.5 * wave(i, 16, 1), ph=math.tau * i / 16) for i in range(16)]
		walk = [dict(idle[i], **flap(math.tau * i / 16, 34, 0), lean=12 + 1.5 * wave(i), leg=16 + 3 * wave(i, 16, 1), lc=14, tb=10, tc=16 + 5 * wave(i, 16, 0.8), na=110, fa=96, head=-8) for i in range(16)]
		dive = dict(x=4, y=2, lean=50, head=-38, wa=34, wy=0.55, wc=-30, fwa=-6, na=48, nr=37, fa=30, fr=37, leg=44, lc=18, tb=40, tc=30, ca=7)
		swoop = Act(B, [(4, dict(x=-4, y=-8, lean=-14, head=8, wa=48, wc=12, na=130, nr=30, fa=110, leg=-14, tb=-6), "io"), (7, dict(x=-8, y=-12, lean=-20, head=12, wa=66, wc=18, na=164, nr=34, fa=140, leg=-22), "out")],
			[(0, dict(dive, x=0, y=0, lean=26, wa=20, wy=0.8, na=90, tb=20)), (1, dive, ""), (5, dive), (7, dict(x=2, y=-1, lean=8, head=-6, wa=56, wy=1, wc=14, leg=4, lc=0, tb=4, tc=6, na=60, fa=50))],
			run=lambda i: dict(dive, wc=-30 + 5 * wave(i, 4), tc=30 + 6 * wave(i, 4, 1), ph=i * 1.57))
		thunder = Act(B, [(4, dict(y=-4, lean=-4, head=-8, na=-60, nr=30, fa=-20, fr=26, wa=30), "io"), (7, dict(y=-7, lean=-9, head=-14, na=-106, nr=35, fa=-70, fr=34, wa=52, wc=16, leg=-5), "out")],
			[(0, dict(y=-3, lean=2, na=-50, fa=-30, wa=20)), (1, dict(x=5, y=5, lean=18, head=-10, na=34, nr=36, fa=30, fr=35, wa=-16, wc=-18, leg=12, tb=10), ""), (3, dict(y=7, lean=22, na=62, fa=56, wa=-22), "out"), (7, dict(y=4, lean=14, wa=-4, wc=0, na=66))])
		gust = Act(B, [(4, dict(x=-3, y=-2, lean=-10, wa=50, wc=20, na=150, fa=130), "io"), (7, dict(x=-7, y=-6, lean=-18, head=10, wa=80, wc=30, wy=1.08, na=176, nr=34, fa=160, leg=-10, tb=-8), "out")],
			[(0, dict(x=0, lean=0, wa=30, wc=-20)), (1, dict(x=6, y=2, lean=16, head=-8, wa=-24, wc=-44, na=110, fa=96, leg=18, lc=12, tb=20), ""), (2, dict(x=9, y=4, lean=22, wa=-42, wc=-30), ""), (4, dict(wa=-38, wc=-8, tc=16), "out"), (7, dict(x=4, lean=8, wa=-10, wc=0, tb=6, leg=6))])
		cyc = Act(B, [(4, dict(y=-1, lean=8, na=130, nr=32, fa=150, fr=24, wa=20, wy=0.8), "io"), (7, dict(x=-5, y=3, lean=14, head=-6, na=168, nr=34, fa=172, fr=28, wa=30, wy=0.7, tb=-10), "out")],
			[(0, dict(lean=8, na=120, fa=110, wy=0.9)), (1, dict(x=5, y=-2, lean=2, na=50, nr=36, fa=34, fr=35, wa=10, wy=1), ""), (2, dict(x=7, y=-5, lean=-7, na=-6, fa=-22, wa=-10, leg=12), ""), (3, dict(na=-34, fa=-48, lean=-10, wa=-20, tb=12, tc=16), "out"), (7, dict(na=-24, fa=-38, lean=-6, wa=0, tb=4, tc=6))])
		feather = Act(B, [(4, dict(y=-3, lean=-4, wa=54, wc=10, na=-30, nr=22, fa=-10, fr=22), "io"), (7, dict(y=-8, lean=-8, head=-18, wa=84, wc=26, wy=1.1, na=-120, nr=35, fa=-60, fr=35, leg=-4), "out")],
			[(0, dict(y=-3, wa=50)), (1, dict(x=4, y=2, lean=10, head=0, wa=0, wc=-34, na=10, nr=36, fa=14, fr=36), ""), (3, dict(y=4, lean=14, wa=-26, na=36, fa=36), "out")],
			loop=lambda i: dict(wa=-20 + 10 * wave(i, 4), wc=-20 + 8 * wave(i, 4, 1), y=4 + wave(i, 4), lean=13, ph=i * 1.57))
		bolt = Act(B, [(4, dict(x=-2, lean=-4, na=170, nr=26, fa=120, fr=20, front=1, wa=24), "io"), (7, dict(x=-6, y=-2, lean=-12, head=6, na=190, nr=31, fa=160, fr=16, wa=46, wc=12), "out")],
			[(0, dict(x=0, lean=2, na=100, fa=40)), (1, dict(x=7, y=1, lean=13, head=-8, na=12, nr=36, fa=0, fr=36, wa=10, wc=-14, leg=14, tb=10), ""), (3, dict(x=8, lean=15, na=4, fa=-6, tc=12), "out")],
			loop=lambda i: dict(na=4 + 3 * wave(i, 4), fa=-6 - 3 * wave(i, 4), x=8 + 1.5 * wave(i, 4), wa=10 + 14 * wave(i, 4), ph=i * 1.57))
		r = tween(B, [(-1, {}), (3, dict(y=6, lean=20, head=10, wa=-30, wy=0.7, na=40, nr=20, fa=60, fr=20, leg=10), "io")], 4)
		r += [dict(B, y=-6 + v, lean=-12 + v, head=-18 + 2 * v, wa=70 + 6 * v, wc=20, wy=1.08, na=200 + 4 * v, nr=35, fa=-40, fr=35, leg=-8, tc=10 * v, ph=v * 2.0) for v in (0, 1, 2, 1)]
		return idle, walk, r + r[::-1], [swoop, thunder, gust, cyc, feather, bolt]


# ---------------------------------------------------------------- 그림자 비룡
class Wyrm:
	B = dict(x=0, y=0, rot=0, nk=0, hd=0, jaw=0, heat=0, wa=0, wy=1.0, wc=0, tb=0, tc=0, ta=3, ts=1, fn=0, fnl=0, fna=0, ff=0, ffl=0, ffa=0, hn=0, hl=0, ph=0, flip=0, tuck=0)

	def __init__(s):
		a = load("wyrm")
		leg = [(79, 78), (92, 76), (92, 98), (100, 118), (100, 126), (88, 124), (86, 104), (80, 92)]
		s.wing = Cloth(take(a, [(3, 80), (4, 64), (14, 38), (36, 18), (52, 12), (48, 5), (60, 8), (68, 13), (78, 14), (76, 8), (84, 12), (85, 21), (76, 28), (70, 44), (70, 53), (80, 52), (82, 60), (62, 66), (58, 69), (48, 70), (42, 85), (38, 74), (30, 63), (14, 63)]), (72, 57))
		s.wingf = Cloth(dim(s.wing.arr, 0.55), (72, 57))
		s.tail = Cloth(take(a, [(56, 82), (50, 90), (38, 97), (28, 90), (12, 90), (2, 100), (3, 112), (14, 121), (54, 121), (58, 108)]), (56, 104))
		s.body = Part(take(a, [(56, 70), (62, 62), (74, 60), (82, 50), (90, 48), (92, 38), (100, 40), (104, 62), (100, 80), (92, 88), (92, 108), (80, 112), (76, 120), (52, 121), (48, 100), (50, 84)], [leg, [(3, 40), (76, 40), (78, 62), (62, 66), (40, 72)]]))
		s.neck = Part(take(a, [(72, 46), (72, 34), (80, 24), (94, 18), (102, 22), (103, 44), (100, 58), (94, 66), (82, 62), (76, 54)]))
		s.head = Part(take(a, [(86, 0), (92, 0), (97, 4), (102, 4), (118, 28), (122, 40), (121, 42), (106, 41.5), (98, 42), (92, 38), (88, 24)]))
		s.jaw = Part(take(a, [(98, 40), (121, 42), (120, 48), (108, 46), (98, 45)]))
		s.up = Bone(take(a, [(78, 58), (88, 56), (92, 68), (91, 90), (86, 98), (80, 94), (78, 76)]), (85, 66), (86, 92))
		s.fo = Bone(take(a, [(82, 86), (90, 84), (93, 104), (101, 122), (99, 126), (86, 124), (87, 106)]), (87, 92), (91, 116))
		s.upf, s.fof = s.up.far(0.55), s.fo.far(0.55)
		s.foot = Part(take(a, [(56, 112), (76, 111), (84, 118), (82, 125), (60, 120)])); s.footf = Part(dim(s.foot.src, 0.6))

	def frame(s, c, k):
		if k["flip"] > 0.5:   # 몸을 돌려 꼬리를 앞으로 휘두른다
			d = np.zeros_like(c); s.draw(d, dict(k, flip=0)); c[:] = d[:, ::-1]; return
		s.draw(c, k)

	def draw(s, c, k):
		ox, oy = 62, OY(124); root = T(ox + k["x"], oy + k["y"]); b = root @ R(k["rot"], (64, 112)); q = k["rot"]
		sh = at(b, (74, 58)); tk = k["tuck"]
		s.wingf.draw(c, at(b, (80, 56)), 14 + k["wa"] * 0.95 + q, k["wc"], 0, 0, 0.92, k["wy"] * 0.95)
		s.tail.draw(c, at(b, (57, 104)), k["tb"] + q * 0.5, k["tc"], k["ta"], k["ph"], k["ts"], floor=True)
		def leg(S0, dx, lift, fa, up, fo, px):
			o = at(b, S0); G = (ox + px + dx + (k["x"] if tk else 0), oy + 116 - lift)
			if tk > 0.5: G = at(b, (px - 4 + dx * 0.5, 104 - lift * 0.3)); fa = 24   # 나는 동안은 다리를 몸에 붙인다
			E, H = ik(o, G, up.len, fo.len, 1); up.draw(c, o, E); fo.draw(c, E, polar(E, ang(E, H) + fa, fo.len))
		leg((94, 66), k["ff"], k["ffl"], k["ffa"], s.upf, s.fof, 102)
		if tk > 0.5: F, N = b @ T(8, 0) @ R(38, (62, 114)), b @ R(38, (62, 114))
		else: F, N = T(ox + k["hn"] + 8, oy - k["hl"]), T(ox - k["hn"], oy - k["hl"] * 0.8)
		s.footf.draw(c, F); s.body.draw(c, b); s.foot.draw(c, N)
		s.wing.draw(c, sh, k["wa"] + q, k["wc"], 0, 0, 1.0, k["wy"])
		n = b @ R(k["nk"], (87, 60)); h = n @ R(k["hd"], (96, 34)); J = at(h, (103, 41))
		if k["jaw"] > 0.12:   # 벌린 입 속
			im = Image.fromarray(c); dr = ImageDraw.Draw(im); t0 = at(h, (117, 42)); t1 = at(h @ R(k["jaw"] * 30, (102, 41)), (117, 43))
			dr.polygon([J, t0, t1], fill=(hx("f0a030") if k["heat"] > 0.5 else hx("6a1024")) + (255,)); c[:] = np.array(im)
			if k["heat"] > 0.2: glow(c, *at(h @ R(k["jaw"] * 15, (102, 41)), (113, 42)), 3 + 5 * k["heat"], ["d8481c", "f0a030", "fdf0c0"], only=False)
		s.jaw.draw(c, h @ R(k["jaw"] * 30, (102, 41))); s.neck.draw(c, n); s.head.draw(c, h)
		leg((85, 66), k["fn"], k["fnl"], k["fna"], s.up, s.fo, 91)

	def rows(s):
		B = dict(s.B); W = lambda i, d=0.0: wave(i, 16, d)
		idle = [dict(B, y=0.7 * W(i), nk=2 * W(i, 0.4), hd=-2 * W(i, 0.9), wa=3 * W(i, 0.6), wc=4 * W(i, 1.2), tc=4 * W(i, 0.5), ta=5, ph=math.tau * i / 16, jaw=0.08 + 0.06 * W(i)) for i in range(16)]
		walk = []
		for i in range(16):
			p = math.tau * i / 16
			def ft(q):
				q %= math.tau
				if q < math.pi: return 13 - 26 * q / math.pi, 0.0, 0.0
				u = (q - math.pi) / math.pi; return -13 + 26 * u * u * (3 - 2 * u), 10 * math.sin(math.pi * u), 24 * math.sin(math.pi * u)
			(n, nl, na), (f, fl, fa) = ft(p), ft(p + math.pi)
			walk.append(dict(B, y=-2 + 1.5 * math.cos(2 * p), rot=5 + 1.5 * math.cos(2 * p + 1), nk=6 + 3 * math.sin(p), hd=-8 - 3 * math.sin(p), fn=n, fnl=nl, fna=na, ff=f, ffl=fl, ffa=fa, hn=7 * math.sin(p), hl=1.5 + 1.5 * math.cos(2 * p), wa=6 * math.sin(p), wc=6 * math.cos(p), tc=9 * math.sin(p), ph=p))
		blow = dict(x=8, y=7, rot=11, nk=34, hd=-34, jaw=1, heat=1, wa=30, wc=10, tb=-4, fn=12, ff=18)
		breath = Act(B, [(4, dict(x=-3, rot=-4, nk=-16, hd=10, wa=20, wc=6, heat=0.3, jaw=0.2), "io"), (7, dict(x=-7, y=1, rot=-9, nk=-30, hd=20, wa=36, wc=12, jaw=0.35, heat=0.8), "out")],
			[(0, dict(x=0, rot=0, nk=0, hd=0, jaw=0.9, heat=1)), (1, blow, ""), (3, dict(nk=30, hd=-38), "")],
			loop=lambda i: dict(nk=[31, 35, 39, 35][i], hd=[-38, -33, -27, -33][i], x=8 + (i % 2) * 1.5, wa=30 + 4 * wave(i, 4), jaw=1, heat=1))
		tail = Act(B, [(4, dict(x=4, y=3, rot=4, nk=8, hd=-10, tb=30, tc=40, wa=16, fn=4, ff=6), "io"), (7, dict(x=9, y=6, rot=8, nk=14, hd=-14, tb=44, tc=70, wa=30, wy=0.85), "out")],
			[(0, dict(x=0, y=4, tb=0, tc=-10, ts=1.35, rot=0, nk=20, hd=10, wa=30, wy=0.7, flip=1)), (1, dict(x=0, y=5, tb=-6, tc=-24, ta=8, ts=1.6, rot=2, wa=44, wy=0.85, flip=1), ""), (3, dict(tb=-4, tc=16, nk=26), ""), (4, dict(flip=1, tb=0, tc=20, nk=20, ts=1.4)), (5, dict(flip=0, x=2, tb=10, tc=0, ts=1.45, nk=0, hd=0, wa=30)), (7, dict(x=2, y=3, tb=-4, tc=-10, ts=1.1, wa=12, wy=0.95))])
		rear = dict(x=-9, y=0, rot=-26, nk=-10, hd=24, jaw=0.6, wa=54, wc=14, fn=26, fnl=48, fna=-40, ff=30, ffl=34, ffa=-20, tb=12)
		claw = Act(B, [(3, dict(x=-3, y=4, rot=3, nk=4, wa=16, jaw=0.2), "io"), (7, rear, "out")],
			[(0, dict(x=2, rot=-14, wa=34, fn=44, fnl=40, fna=-20)), (1, dict(x=14, y=2, rot=8, nk=18, hd=-10, jaw=1, wa=4, wc=-14, fn=48, fnl=14, fna=20, ff=26, ffl=4, ffa=0, tb=-10), ""), (2, dict(x=17, y=4, rot=13, fn=38, fnl=0, fna=30), ""), (4, dict(rot=11, jaw=0.7), "out"), (7, dict(x=10, rot=6, nk=6, fn=20, ff=14, fna=6, jaw=0.3, wa=8, wc=0))])
		spit = Act(B, [(4, dict(y=2, rot=3, nk=16, hd=10, heat=0.2, jaw=0.1), "io"), (7, dict(x=-4, y=5, rot=6, nk=24, hd=22, heat=0.8, jaw=0.25, wa=20), "out")],
			[(0, dict(rot=-4, nk=0, hd=0)), (1, dict(x=3, y=-1, rot=-13, nk=-14, hd=-22, jaw=1.1, heat=1, wa=40, wc=12, ff=6, ffl=6), ""), (3, dict(rot=-15, nk=-18, hd=-24), "out")],
			loop=lambda i: dict(jaw=[1.1, 0.7, 1.1, 0.7][i], heat=[1, 0.6, 1, 0.6][i], nk=-18 + 4 * wave(i, 4), wa=40 + 5 * wave(i, 4)))
		air = dict(tuck=1, x=0, y=-22, rot=20, nk=8, hd=-24, fn=-8, fnl=26, fna=46, ff=-4, ffl=30, ffa=40, tb=22, tc=-10, jaw=0.5)
		fly = Act(B, [(4, dict(y=5, rot=3, nk=8, wa=44, wc=14, tb=-4), "io"), (7, dict(y=9, rot=6, nk=14, hd=-14, wa=70, wc=26, wy=1.08), "out")],
			[(0, dict(air, y=-8, rot=2, wa=20, wc=-30)), (1, dict(air, rot=-6, wa=-30, wc=-44), ""), (3, dict(air, wa=10, wc=20), "")],
			loop=lambda i: dict(air, wa=[52, 14, -34, 6][i], wc=[22, -34, -30, 30][i], wy=[1.05, 0.95, 0.9, 1][i], y=[-20, -22, -27, -24][i], tc=-10 + 8 * wave(i, 4), ph=i * 1.57))
		land = dict(tuck=0, y=8, rot=6, nk=16, hd=-10, wa=40, wc=10, fn=8, ff=12, jaw=0.8)
		fly.r = tween(B, [(0, dict(land, y=11)), (2, land), (4, dict(land, y=5, wa=24, jaw=0.4)), (8, {k: B[k] for k in land})], 8)
		beam = Act(B, [(4, dict(x=-3, rot=-6, nk=-20, hd=14, wa=40, wc=12, heat=0.4, jaw=0.2), "io"), (7, dict(x=-6, y=2, rot=-10, nk=-34, hd=26, wa=66, wc=22, heat=1, jaw=0.5), "out")],
			[(0, dict(x=0, rot=0, nk=0, hd=0)), (1, dict(x=8, y=9, rot=17, nk=44, hd=-58, jaw=1.1, heat=1, wa=56, wc=16, fn=12, ff=18), ""), (3, dict(x=6), "")],
			loop=lambda i: dict(x=5 + (i % 2) * 2, nk=44 + (i % 2), jaw=1.1, heat=1, wa=56 + 5 * wave(i, 4)))
		r = tween(B, [(-1, {}), (3, dict(y=4, rot=5, nk=22, hd=16, wa=-6, wy=0.9), "io")], 4)
		r += [dict(B, y=0, rot=-14 + v, nk=-10 + v, hd=-16 + 2 * v, jaw=1.1, wa=60 + 7 * v, wc=18, wy=1.06, ff=8, ffl=8, ffa=-10, tc=10 * v, ph=v * 2.0) for v in (0, 1, 2, 1)]
		return idle, walk, r + r[::-1], [breath, tail, claw, spit, fly, beam]


# ---------------------------------------------------------------- 혼돈의 목소리: 굽은 목과 촉수
class Chaos:
	B = dict(x=0, sx=0, sq=1.0, amp=1.2, ph=0, hx=0, hy=0, hd=0, jaw=0, eye=0, t1=0, t2=0, t3=0, t4=0, tl=0, fade=0)

	def __init__(s):
		a = load("chaos")
		hp = [(70, 6), (78, 6), (88, 22), (91, 14), (96, 16), (98, 28), (106, 46), (109, 62), (104, 76), (98, 74), (94, 82), (84, 76), (78, 66), (79, 56), (74, 50), (77, 36), (84, 34), (80, 22)]
		b = take(a, [(0, 0), (127, 0), (127, 127), (0, 127)], line=False); m = poly_mask(hp); m2 = poly_mask([(76, 34), (127, 0), (127, 84), (70, 84), (70, 52)]); b[m & m2] = 0; b[(m | m2) & (np.arange(128)[None, :] > 88) & (np.arange(128)[:, None] < 90)] = 0
		s.body = Part(outline(biggest(b), INK))
		jw = [(84, 58), (92, 62), (96, 62), (100, 72), (94, 83), (84, 77), (77, 68), (79, 55)]
		s.jaw = Part(take(a, jw)); h = take(a, hp, line=False); h[poly_mask([(88, 63), (97, 62), (100, 74), (94, 84), (84, 78), (86, 68)])] = 0; s.head = Part(outline(biggest(h), INK))
		s.tone = [hx("1a1024"), hx("33203c"), hx("574a5e"), hx("8a8c9a"), hx("d5d3e1")]

	def warp(s, k, u, v):
		"""몸의 점 (기준 그림 좌표) → 칸 좌표. 뿌리는 바닥에 붙고 위로 갈수록 크게 휜다"""
		h = np.clip((121 - v) / 110.0, 0, 1.2)
		return 62 + k["x"] + u + k["sx"] * h ** 1.5 + k["amp"] * h * np.sin(k["ph"] + h * 3.0), FOOT - (121 - v) * k["sq"]

	def tentacle(s, c, x0, up, dirn, size, ph):
		"""바닥에서 솟는 촉수 (up 0~1)"""
		if up < 0.05: return
		pts = []; x, y, a = x0, FOOT + 4.0, -90.0; n = 26; L = 78 * size * up
		for i in range(n):
			q = i / (n - 1); pts.append((x, y, (7.5 * size * (0.5 + 0.5 * up)) * (1 - q) ** 0.8 + 1.0)); a += dirn * (2 + 15 * q * q) * (0.6 + up * 0.5) + 5 * math.sin(ph + q * 5); x += math.cos(math.radians(a)) * L / n; y += math.sin(math.radians(a)) * L / n
		im = Image.new("RGBA", (CELL, TALL)); d = ImageDraw.Draw(im)
		for off, sc, col in ((0, 1.0, 1), (-0.18, 0.72, 2), (-0.42, 0.3, 3)):
			for x, y, r in pts: r2 = r * sc; X = x + off * r * 1.4; d.ellipse((X - r2, y - r2, X + r2, y + r2), fill=s.tone[col] + (255,))
		for x, y, r in pts[4::5]: d.point((int(x + r * 0.4), int(y)), fill=hx("c01a38") + (255,))
		o = outline(np.array(im), INK); m = o[..., 3] > 0; c[m] = o[m]

	def frame(s, c, k):
		s.tentacle(c, 62 + 26 + k["x"], k["t1"], -1, 1.0, k["ph"]); s.tentacle(c, 62 + 92 + k["x"], k["t3"], 1, 0.95, k["ph"] + 2)
		gx, gy = np.meshgrid(np.arange(CELL) + 0.5, np.arange(TALL) + 0.5); v = 121 - (FOOT - gy) / k["sq"]; h = np.clip((121 - v) / 110.0, 0, 1.2)
		u = gx - 62 - k["x"] - k["sx"] * h ** 1.5 - k["amp"] * h * np.sin(k["ph"] + h * 3.0); U, V = (u * 8).astype(int), (v * 8).astype(int)
		ok = (U >= 0) & (V >= 0) & (U < 1024) & (V < 1024); o = np.zeros_like(c); o[ok] = s.body.big[V[ok], U[ok]]; m = o[..., 3] > 127; c[m] = o[m]
		ax, ay = s.warp(k, 80.0, np.float64(34.0)); H = T(ax + k["hx"], ay + k["hy"]) @ rot(k["hd"] + k["sx"] * 0.35) @ T(-80, -34)
		J = H @ R(-10 + k["jaw"] * 34, (86, 58))
		if k["jaw"] > 0.35:
			im = Image.fromarray(c); ImageDraw.Draw(im).polygon([at(H, (88, 58)), at(H, (104, 66)), at(J, (96, 76)), at(J, (86, 66))], fill=hx("4a0510") + (255,)); c[:] = np.array(im)
		s.jaw.draw(c, J); s.head.draw(c, H)
		if k["eye"] > 0.1: glow(c, *at(H, (96, 52)), 3 + 7 * k["eye"], ["c01a38", "f0a030", "fdf0c0", "ffffff"])
		s.tentacle(c, 62 + 44 + k["x"], k["t2"], -1, 0.8, k["ph"] + 1); s.tentacle(c, 62 + 72 + k["x"], k["t4"], 1, 0.8, k["ph"] + 3)

	def rows(s):
		B = dict(s.B); W = lambda i, d=0.0, n=16: wave(i, n, d); up = dict(t1=1, t2=1, t3=1, t4=1)
		idle = [dict(B, ph=math.tau * i / 16, amp=2.6, sq=1 + 0.012 * W(i), sx=2 * W(i, 0.5), hd=2.5 * W(i, 1), jaw=0.25 + 0.2 * W(i, 0.5), hy=W(i, 1.2)) for i in range(16)]
		walk = [dict(idle[i], sx=9 + 4 * W(i), amp=4, hd=-4 + 3 * W(i, 1), sq=0.97 + 0.03 * W(i, 0.6)) for i in range(16)]
		maw = Act(B, [(4, dict(sx=-10, sq=1.06, hd=-14, jaw=0.6), "io"), (7, dict(sx=-20, sq=1.1, hd=-26, hy=-4, jaw=1.2, eye=0.3), "out")],
			[(0, dict(sx=0, sq=1.0, hd=0)), (1, dict(sx=24, sq=0.84, hx=4, hy=8, hd=14, jaw=1.4, t1=0.6, t3=0.7), ""), (2, dict(sx=28, sq=0.8, hy=12, hd=18, jaw=0.2, t1=1, t3=1), ""), (4, dict(jaw=0, t1=0.95), "out"), (7, dict(sx=16, sq=0.9, hy=4, hd=8, t1=0.3, t3=0.3))])
		echo = Act(B, [(4, dict(sx=-6, sq=0.95, hd=18, jaw=0.1), "io"), (7, dict(sx=-12, sq=0.9, hd=30, hy=6, jaw=0, eye=0.4), "out")],
			[(0, dict(sx=0, sq=1, hd=0, jaw=0.8)), (1, dict(sx=14, sq=1.06, hd=-22, hx=4, jaw=1.5, eye=0.6), ""), (3, dict(sx=16, hd=-26, jaw=1.6), "out")],
			loop=lambda i: dict(jaw=[1.6, 1.2, 1.6, 1.2][i], hd=-26 + 4 * wave(i, 4), sx=16 + 2 * wave(i, 4), amp=5, ph=i * 1.57))
		gaze = Act(B, [(4, dict(sx=6, sq=1.03, hd=-6, eye=0.5), "io"), (7, dict(sx=10, sq=1.07, hd=-10, eye=1, amp=2), "out")],
			[(0, dict(eye=1.2)), (1, dict(sx=20, sq=1.0, hx=5, hd=-2, eye=1.6), ""), (3, dict(eye=1.3, sx=18), "out")],
			loop=lambda i: dict(eye=[1.3, 1.0, 1.4, 1.0][i], hd=-2 + 3 * wave(i, 4), ph=i * 1.57, amp=3))
		pull = Act(B, [(4, dict(sx=-4, sq=1.05, hd=-10, jaw=0.6), "io"), (7, dict(sx=-10, sq=1.1, hd=-22, jaw=1.3, eye=0.4), "out")],
			[(0, dict(sx=0, jaw=1.4)), (1, dict(sx=10, sq=1.02, hx=4, hd=-14, jaw=1.6, t1=0.5, t4=0.5), ""), (3, dict(sx=8, t1=0.8, t4=0.8, t2=0.6, t3=0.6), "out")],
			loop=lambda i: dict(jaw=1.5 + 0.15 * wave(i, 4), sq=[1.0, 1.03, 1.06, 1.03][i], amp=7, ph=i * 1.57, eye=0.8, hd=-14 + 3 * wave(i, 4)))
		tend = Act(B, [(4, dict(sq=0.92, sx=4, hd=10, t1=0.2, t3=0.2), "io"), (7, dict(sq=0.84, sx=8, hd=20, hy=6, t1=0.3, t2=0.2, t3=0.3, t4=0.2), "out")],
			[(0, dict(up, sq=0.95, t1=0.6, t2=0.5, t3=0.6, t4=0.5)), (1, dict(up, sq=1.08, sx=-4, hd=-16, jaw=1.2, hy=0), ""), (3, dict(up, t1=1.25, t3=1.25, hd=-20), "out")],
			loop=lambda i: dict(ph=i * 1.57, amp=5, t1=1.2, t3=1.2, hd=-18 + 3 * wave(i, 4), jaw=1.1, sq=1.06))
		r = tween(B, [(-1, {}), (3, dict(sq=0.84, sx=10, hd=22, hy=6), "io")], 4)
		r += [dict(B, sq=1.1, sx=-8 + 2 * v, hd=-24 + 3 * v, jaw=1.6 - 0.2 * v, eye=0.7, t1=0.8 + 0.1 * v, t3=0.8, amp=6, ph=v * 2.0) for v in (0, 1, 2, 1)]
		sink = [dict(B, sq=1 - 0.115 * (i + 1), sx=3 * i, hd=5 * i, hy=1.2 * i, amp=2 + i * 0.8, ph=i * 0.9, t1=0.5 * math.sin(math.pi * i / 7), t3=0.5 * math.sin(math.pi * i / 7)) for i in range(8)]
		return idle, walk, r + sink, [maw, echo, gaze, pull, tend]


ALL = {"clockwarden": Clock, "tempest": Tempest, "wyrm": Wyrm, "chaos": Chaos}


def main():
	a = sys.argv[1:]; prev = None
	if "--prev" in a: i = a.index("--prev"); prev = a[i + 1]; del a[i:i + 2]
	for n in a or ALL:
		m = ALL[n](); pack(n, m.frame, *m.rows(), prev=prev, floor=n != "tempest")


if __name__ == "__main__":
	main()
