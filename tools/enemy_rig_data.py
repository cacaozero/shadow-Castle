RIG["skeleton"] = dict(hip=(42, 42), foot=66, split=43,
	parts=[("arm2", "body", (38, 27), [(31, 27), (36, 24), (40, 28), (39, 44), (39, 52), (31, 52)]),
		("head", "body", (46, 25), [(39, 12), (54, 12), (54, 28), (47, 28), (42, 24), (39, 22)]),
		("sword", "body", (51, 41), [(48, 36), (58, 27), (66, 27), (66, 34), (54, 45), (47, 45)])],
	order=["LEGS", "BODY", "head", "arm2", "ARM"],
	arm=dict(sh=(46, 28), l=(9, 9), ha=70, hr=14, r=(1.5, 1.2, 1.2), pal=BONE, weapon="sword", side=1),
	W=dict(lean=-9, dx=-2, dy=1, bf=-4, ff=1, ha=-115, hr=14, wa=-95, r_arm2=20, r_head=6),
	S=dict(lean=16, dx=6, dy=3, bf=-4, ff=8, ha=8, hr=17.5, wa=62, r_arm2=45, r_head=-10))
RIG["soldier"] = dict(hip=(46, 44), foot=66, drop=[rect(50, 62, 57, 65), rect(53, 29, 58, 34)],
	parts=[("pole", "body", (60, 32), rect(56, 8, 67, 66)), ("head", "body", (49, 26), [(43, 14), (55, 14), (55, 27), (47, 27), (43, 22)]),
		("cape", "body", (38, 42), [(36, 38), (39, 40), (39, 56), (34, 66), (28, 66), (30, 50)])],
	order=["cape", "LEGS", "BODY", "head", "ARM"],
	arm=dict(sh=(46, 29), l=(9, 9), ha=12, hr=13, r=(2.2, 1.9, 1.8), pal=GOLD, weapon="pole", axis=(0, 1)),
	W=dict(lean=-8, dx=-3, dy=1, ff=1, ha=-70, hr=12, wa=-48, slide=6, r_head=5, r_cape=-3),
	S=dict(lean=13, dx=6, dy=3, ff=7, ha=22, hr=17, wa=94, slide=8, r_head=-8, r_cape=-3))
RIG["bonethrower"] = dict(hip=(38, 46), foot=66, split=42, drop=[rect(41, 43, 48, 49), rect(44, 40, 52, 47)], fill=[([(37, 36), (43, 36), (44, 50), (36, 50)], "1c1a26"), ([(39, 37), (41, 37), (42, 49), (39, 49)], "8f8c9c")],
	parts=[("bone", "body", (47, 44), [(46, 41), (58, 29), (69, 29), (69, 43), (56, 44), (48, 48)]),
		("up", "body", (36, 28), [(30, 30), (35, 27), (37, 31), (35, 36), (36, 42), (39, 44), (39, 48), (29, 40)]),
		("head", "body", (46, 26), [(40, 15), (56, 15), (56, 31), (47, 31), (42, 25)])],
	order=["LEGS", "BODY", "ARM", "head"],
	arm=dict(sh=(38, 28), l=(11, 11), ha=62, hr=18, r=(1.7, 1.4, 1.4), pal=BONE, weapon="bone"),
	idle=dict(v_up=0), W=dict(lean=-16, dx=-3, dy=1, bf=-3, ha=-140, hr=17, wa=-70, r_head=10, v_up=0),
	S=dict(lean=20, dx=6, dy=2, bf=-2, ff=5, ha=22, hr=21, wa=30, wv=0, r_head=-14, v_up=0))
RIG["knifer"] = dict(hip=(49, 40), foot=66, drop=[rect(55, 37, 59, 44)],
	parts=[("knife", "body", (58, 43), [(57, 40), (60, 40), (69, 45), (67, 53), (57, 48)]),
		("cape", "body", (43, 22), [(43, 24), (42, 64), (24, 64), (24, 52), (38, 34), (40, 22)]),
		("near", "body", (44, 24), [(41, 26), (47, 26), (48, 44), (44, 44), (41, 34)]),
		("head", "body", (50, 21), [(42, 9), (58, 9), (58, 23), (46, 24), (42, 20)])],
	order=["cape", "LEGS", "ARM", "BODY", "near", "head"],
	arm=dict(sh=(51, 26), l=(9, 9), ha=60, hr=17, r=(2.1, 1.8, 1.5), pal=DARK, fpal=STEEL, weapon="knife"),
	W=dict(lean=-12, dx=-3, dy=1, ha=-130, hr=14, wa=-150, r_near=-50, r_head=6, r_cape=6),
	S=dict(lean=16, dx=5, dy=3, ff=6, ha=-6, hr=18, wa=-40, wv=0, r_near=45, r_head=-10, r_cape=30))
RIG["thief"] = dict(hip=(52, 44), foot=66, drop=[rect(57, 40, 66, 50)],
	parts=[("near", "body", (53, 33), rect(49, 32, 58, 46)), ("cape", "body", (49, 30), [(46, 26), (47, 58), (44, 66), (26, 66), (28, 58), (40, 44), (43, 30)]),
		("head", "body", (54, 24), [(45, 11), (63, 11), (63, 24), (45, 24)])],
	fill=[(rect(49, 32, 57, 46), "1f1624")],
	order=["cape", "LEGS", "BODY", "head", "ARM"],
	arm=dict(sh=(53, 30), l=(9, 9), ha=70, hr=14, r=(2.1, 1.8, 1.4), pal=DARK, fpal=STEEL),
	W=dict(lean=20, dx=-4, dy=6, bf=-3, ha=165, hr=13, da=-10, r_head=-14, r_cape=-8),
	S=dict(lean=40, dx=8, dy=7, ff=8, ha=2, hr=17.8, da=0, r_head=-30, r_cape=4))
def _dagger(d, p, B, P):
	s = RIG["thief"]["arm"]; sh = B(s["sh"]); th = math.radians(p["ha"]); h = (sh[0] + math.cos(th) * p["hr"], sh[1] + math.sin(th) * p["hr"])
	a = math.radians(p.get("da", 0) + (30 if p["ha"] > 20 else 0)); q = (h[0] + math.cos(a) * 13, h[1] + math.sin(a) * 13); limb(d, (h[0] + math.cos(a) * 3, h[1] + math.sin(a) * 3), q, 1.2, 0.5, STEEL)
RIG["thief"]["extra"] = _dagger
RIG["prisoner"] = dict(hip=(48, 46), foot=66, drop=[[(26, 49), (43, 49), (43, 61), (26, 61)]],   # 발 옆 검은 조각은 그림자처럼 보여 뺀다
	parts=[("near", "body", (43, 26), [(38, 25), (43, 22), (47, 27), (46, 42), (49, 51), (37, 52), (35, 40)]), ("far", "body", (57, 32), [(58, 30), (66, 34), (66, 53), (58, 53)]),
		("head", "body", (54, 24), [(48, 11), (62, 11), (62, 28), (56, 28), (48, 20)])],
	fill=[([(44, 24), (48, 27), (48, 48), (45, 46)], "1d1a24")],
	order=["far", "LEGS", "BODY", "head", "near"],
	W=dict(lean=-10, dx=-3, dy=2, r_near=-190, r_far=-165, r_head=8),
	S=dict(lean=24, dx=6, dy=4, ff=5, r_near=-88, r_far=-78, r_head=-16))
RIG["acolyte"] = dict(hip=(48, 48), foot=66,
	parts=[("wand", "body", (56, 40), [(53, 37), (57, 36), (57, 28), (80, 24), (80, 46), (54, 46)]), ("near", "body", (47, 32), [(45, 30), (49, 31), (50, 38), (54, 40), (53, 45), (49, 44), (45, 37)]),
		("head", "body", (50, 24), [(43, 9), (60, 9), (60, 26), (53, 26), (45, 20)]), ("cape", "body", (43, 28), [(42, 32), (40, 60), (30, 66), (17, 60), (17, 53), (30, 46)])],
	fill=[([(45, 30), (54, 30), (55, 45), (46, 45)], "2a1534")],
	order=["cape", "LEGS", "BODY", "head", "ARM"],
	arm=dict(sh=(47, 32), l=(8, 8), ha=42, hr=12, r=(2.6, 2.2, 1.7), pal=PURP, fpal=STEEL, weapon="wand"),
	W=dict(lean=-8, dx=-2, dy=0, ha=-75, hr=14, wa=-62, r_head=4, r_cape=6),
	S=dict(lean=12, dx=4, dy=2, ff=3, ha=-4, hr=15.8, wa=24, r_head=-6, r_cape=14))
RIG["mage"] = dict(hip=(46, 46), foot=66,
	parts=[("staff", "body", (64, 36), [(60, 8), (75, 8), (75, 22), (67, 24), (68, 40), (66, 66), (60, 66), (60, 42), (61, 33), (62, 22)]), ("head", "body", (52, 26), [(44, 10), (60, 10), (60, 28), (53, 27), (47, 24), (44, 16)]),
		("cape", "body", (45, 30), [(42, 34), (38, 58), (30, 66), (16, 62), (16, 55), (30, 48)])],
	order=["cape", "LEGS", "BODY", "head", "ARM"],
	arm=dict(sh=(51, 32), l=(8, 8), ha=22, hr=13, r=(4.0, 3.6, 2.4), pal=PURP, fpal=GHOST, weapon="staff", axis=(0, 1)),
	W=dict(lean=-8, dx=-2, ha=-48, hr=13, wa=-22, r_head=6, r_cape=8),
	S=dict(lean=13, dx=4, dy=2, ff=3, ha=4, hr=15.8, wa=36, r_head=-6, r_cape=14))
RIG["spellblade"] = dict(hip=(52, 46), foot=65, split=51, drop=[rect(60, 40, 63, 48)],
	parts=[("sword", "body", (63, 44), [(60, 36), (68, 36), (76, 18), (82, 18), (80, 30), (70, 48), (62, 52), (59, 48)]), ("head", "body", (55, 27), [(49, 15), (62, 15), (62, 28), (52, 26), (49, 22)]),
		("near", "body", (48, 34), rect(44, 34, 50, 51)), ("cape", "body", (45, 30), [(44, 32), (48, 50), (46, 54), (39, 60), (38, 65), (24, 65), (13, 58), (13, 53), (30, 48), (38, 36)])],
	order=["cape", "LEGS", "BODY", "near", "head", "ARM"],
	arm=dict(sh=(53, 31), l=(9, 9), ha=55, hr=16, r=(2.3, 2.0, 1.8), pal=NAVY, fpal=STEEL, weapon="sword"),
	W=dict(lean=-10, dx=-3, dy=1, bf=-3, ha=-112, hr=15, wa=-78, r_near=6, r_head=6, r_cape=6),
	S=dict(lean=16, dx=6, dy=3, bf=-3, ff=6, ha=14, hr=17.6, wa=78, r_near=8, r_head=-8, r_cape=12),
	stride=dict(l=(8.9, 8.9), step=6.2, pal=NAVY, pal2=NAVY, far=[NAVY[0], NAVY[0], NAVY[1], NAVY[1]], far2=[NAVY[0], NAVY[0], NAVY[1], NAVY[2]], sway=dict(r_cape=4, r_near=9, ha=5)))
RIG["shieldbearer"] = dict(hip=(52, 46), foot=65,
	parts=[("shield", "body", (62, 42), [(57, 30), (62, 26), (74, 26), (74, 60), (64, 60), (60, 54), (57, 50)]), ("sword", "body", (48, 41), [(41, 36), (51, 42), (65, 57), (63, 62), (54, 58), (44, 46)]),
		("head", "body", (55, 26), [(49, 13), (61, 13), (61, 27), (53, 27), (49, 22)]), ("cape", "body", (45, 30), [(43, 34), (47, 50), (50, 62), (36, 63), (17, 60), (17, 52), (34, 44)])],
	fill=[([(46, 42), (56, 46), (56, 58), (50, 56)], "0b0a12")],
	order=["cape", "LEGS", "BODY", "head", "ARM2", "sword", "ARM"],
	arm=dict(sh=(54, 32), l=(8, 8), ha=50, hr=12.8, r=(2.2, 2.0, 1.6), pal=STEEL, weapon="shield", over=1),
	arm2=dict(sh=(48, 31), l=(6, 6), ha=90, hr=11, r=(2.2, 1.8, 1.6), pal=STEEL),
	W=dict(lean=-10, dx=-5, dy=2, ha=65, hr=8, wa=-10, r_sword=40, x_sword=-2, ha2=130, r_head=8, r_cape=4),
	S=dict(lean=20, dx=8, dy=4, ff=9, ha=-4, hr=15.8, wa=6, r_sword=70, x_sword=-6, y_sword=-2, ha2=150, r_head=-12, r_cape=16))
RIG["grunt"] = dict(hip=(47, 42), foot=66, drop=[rect(54, 28, 74, 46)],
	parts=[("head", "body", (51, 19), [(44, 8), (59, 8), (59, 20), (50, 21), (45, 16)]),
		("near", "body", (43, 27), [(39, 28), (46, 28), (47, 38), (49, 46), (44, 46), (39, 34)]), ("cape", "body", (40, 30), [(38, 36), (42, 44), (42, 60), (24, 62), (32, 46)])],
	order=["cape", "LEGS", "BODY", "near", "head", "ARM"],
	arm=dict(sh=(48, 24), l=(9, 9), ha=60, hr=17, r=(2.4, 2.0, 1.8), pal=STEEL, blade=(18, 1.6, STEEL, GOLD)), idle=dict(wa=-28),
	W=dict(lean=-9, dx=-3, dy=1, ha=-115, hr=15, wa=-135, r_near=-25, r_head=6, r_cape=6),
	S=dict(lean=17, dx=6, dy=3, ff=6, ha=12, hr=17.8, wa=24, r_near=35, r_head=-9, r_cape=22))
RIG["automaton"] = dict(hip=(44, 36), foot=66, drop=[rect(52, 35, 58, 43)],
	parts=[("sword", "body", (57, 38), [(55, 35), (58, 35), (70, 40), (69, 45), (62, 44), (54, 42)]), ("near", "body", (37, 24), [(30, 26), (39, 26), (40, 44), (32, 45)]),
		("head", "body", (46, 20), [(38, 9), (58, 9), (58, 26), (51, 24), (50, 18), (39, 14)])],
	order=["LEGS", "BODY", "head", "near", "ARM"],
	arm=dict(sh=(50, 26), l=(8, 8), ha=65, hr=14, r=(2.8, 2.4, 2.2), pal=GOLD, weapon="sword"),
	W=dict(lean=-9, dx=-3, dy=1, ha=-115, hr=14, wa=-150, r_near=-30, r_head=6),
	S=dict(lean=15, dx=6, dy=3, ff=6, ha=10, hr=15.8, wa=10, r_near=40, r_head=-8))
RIG["dread_knight"] = dict(hip=(50, 44), foot=66,
	parts=[("sword", "body", (64, 43), [(59, 34), (63, 34), (64, 8), (72, 8), (72, 34), (74, 41), (68, 42), (67, 56), (60, 56), (61, 42), (58, 39)]), ("head", "body", (52, 26), [(45, 14), (58, 14), (58, 27), (48, 27)]),
		("cape", "body", (45, 28), [(43, 30), (46, 46), (46, 64), (22, 66), (22, 56), (36, 46), (40, 30)]), ("fore", "body", (56, 40), [(55, 38), (60, 39), (62, 44), (56, 44)])],
	order=["cape", "LEGS", "BODY", "head", "ARM"],
	arm=dict(sh=(52, 32), l=(9, 9), ha=40, hr=15, r=(2.4, 2.0, 1.8), pal=DARK, weapon="sword", axis=(0, 1)),
	W=dict(lean=-12, dx=-4, dy=1, ha=-100, hr=15, wa=-62, r_head=8, r_cape=8),
	S=dict(lean=22, dx=8, dy=5, ff=8, ha=24, hr=17.6, wa=112, r_head=-12, r_cape=18),
	W2=dict(lean=14, dx=-5, dy=4, ha=150, hr=12, wa=70, r_head=-8, r_cape=0),
	S2=dict(lean=32, dx=8, dy=6, ff=9, ha=0, hr=17.6, wa=90, r_head=-20, r_cape=34))
RIG["guard"] = dict(hip=(52, 44), foot=66,
	parts=[("near", "body", (44, 24), [(35, 26), (48, 26), (48, 50), (40, 52), (39, 66), (24, 66), (24, 50), (35, 48)]), ("pad", "body", (44, 20), [(36, 13), (50, 14), (50, 27), (36, 27)]),
		("head", "body", (53, 20), [(47, 8), (62, 8), (62, 22), (51, 22)]), ("far", "body", (62, 24), [(60, 18), (68, 20), (68, 50), (62, 50), (60, 30)])],
	fill=[([(44, 26), (49, 26), (49, 46), (45, 46)], "15131e")],
	order=["far", "LEGS", "BODY", "near", "pad", "head"],
	W=dict(lean=-9, dx=-3, dy=1, r_near=-215, r_pad=-25, r_far=-30, r_head=5),
	S=dict(lean=18, dx=6, dy=5, ff=5, r_near=-88, r_pad=-8, r_far=30, r_head=-10))
RIG["ghoul"] = dict(hip=(44, 44), foot=68,
	parts=[("near", "body", (39, 29), [(26, 30), (34, 29), (38, 33), (38, 50), (36, 63), (24, 63), (24, 50), (27, 40)]), ("far", "body", (55, 42), [(52, 39), (58, 40), (68, 50), (69, 64), (58, 64), (59, 52), (52, 46)]),
		("head", "body", (59, 26), [(59, 20), (70, 24), (70, 40), (62, 40), (57, 30)])],
	order=["far", "LEGS", "BODY", "head", "near"],
	W=dict(lean=-14, dx=-4, dy=2, r_near=55, r_far=-45, r_head=-8),
	S=dict(lean=18, dx=7, dy=4, ff=5, r_near=-98, r_far=-75, r_head=-20, x_near=4))
RIG["gargoyle"] = dict(hip=(48, 46), foot=69,
	parts=[("near", "body", (47, 40), [(41, 38), (48, 36), (57, 47), (58, 59), (49, 59), (47, 49), (41, 46)]), ("far", "body", (57, 44), [(56, 42), (66, 46), (66, 56), (59, 55), (56, 48)]),
		("head", "body", (58, 27), [(54, 14), (72, 12), (72, 34), (62, 32), (58, 24), (54, 20)]), ("wing", "body", (44, 32), [(22, 58), (22, 34), (34, 16), (50, 9), (51, 16), (43, 20), (46, 32), (40, 38), (36, 45), (28, 48), (26, 58)])],
	order=["far", "wing", "LEGS", "BODY", "head", "near"],
	W=dict(lean=-8, dx=-4, dy=6, r_near=55, r_far=30, r_head=8, r_wing=38),
	S=dict(rot=12, lean=16, dx=7, dy=1, ff=4, r_near=-85, r_far=-55, r_head=-20, r_wing=-24))
RIG["harpy"] = dict(hip=(50, 48), foot=67,
	parts=[("near", "body", (52, 37), [(48, 35), (54, 35), (60, 50), (60, 58), (53, 58), (49, 44)]), ("far", "body", (58, 48), [(57, 46), (69, 50), (69, 58), (62, 58), (57, 51)]),
		("head", "body", (61, 28), [(60, 14), (75, 14), (75, 40), (68, 38), (60, 26)]), ("wing", "body", (49, 27), [(21, 34), (30, 18), (48, 13), (59, 14), (58, 19), (48, 21), (45, 32), (44, 40), (38, 46), (32, 55), (24, 55)])],
	fill=[([(44, 20), (48, 18), (50, 34), (46, 38)], "12101c")],
	order=["far", "LEGS", "BODY", "head", "wing", "near"],
	W=dict(lean=-16, dx=-2, dy=-3, r_near=30, r_far=20, r_head=12, r_wing=42),
	S=dict(rot=26, lean=8, dx=5, dy=2, ff=16, bf=10, r_near=-75, r_far=-50, r_head=-14, r_wing=-30),
	W2=dict(lean=-10, dy=-2, r_wing=48, r_near=25, r_head=8), S2=dict(lean=12, dx=3, dy=2, r_wing=-46, r_near=-55, r_far=-30, r_head=-6))
RIG["imp"] = dict(hip=(54, 52), foot=66,
	parts=[("head", "body", (56, 44), [(44, 12), (76, 12), (76, 48), (60, 47), (57, 45), (56, 38), (48, 38), (48, 24)]), ("arm2", "body", (62, 48), [(62, 46), (76, 47), (76, 60), (68, 58), (62, 52)]),
		("wing", "body", (47, 38), [(18, 36), (28, 20), (48, 18), (48, 40), (42, 44), (30, 42)]), ("tail", "body", (46, 56), [(22, 46), (34, 46), (34, 56), (47, 54), (47, 62), (28, 66), (22, 58)])],
	order=["tail", "wing", "LEGS", "BODY", "arm2", "head"],
	W=dict(lean=-14, dx=-4, r_head=-6, r_arm2=-50, r_wing=30, r_tail=-14),
	S=dict(rot=16, lean=6, dx=7, dy=1, ff=-4, r_head=-4, x_head=2, r_arm2=28, x_arm2=3, r_wing=-26, r_tail=16))
RIG["shade"] = dict(hip=(50, 46), foot=66, drop=[[(56, 63), (76, 62), (76, 68), (56, 68)]],
	parts=[("near", "body", (51, 27), [(47, 24), (56, 24), (55, 46), (58, 67), (46, 67), (49, 58), (49, 44)]), ("head", "body", (58, 24), [(46, 7), (72, 7), (72, 35), (63, 33), (58, 27), (57, 17)]),
		("cape", "body", (47, 40), [(16, 52), (30, 58), (40, 44), (46, 44), (46, 68), (16, 68)])],
	fill=[([(46, 24), (56, 24), (56, 66), (46, 66)], "0b0812")],
	order=["cape", "LEGS", "BODY", "head", "near"],
	W=dict(lean=-10, dx=-3, dy=1, r_near=62, r_head=4, r_cape=1),
	S=dict(lean=16, dx=6, dy=5, ff=4, r_near=-84, r_head=-12, r_cape=-2))
RIG["bat"] = dict(hip=(52, 48), foot=74,
	parts=[("wing", "body", (43, 32), [(18, 80), (18, 46), (30, 24), (46, 13), (49, 16), (45, 24), (44, 34), (41, 48), (30, 58), (28, 80)]), ("foot", "body", (46, 56), rect(38, 57, 53, 66))],
	order=["wing", "foot", "BODY", "LEGS"],
	mid=(48, 44), W=dict(rot=-14, r_wing=30), S=dict(rot=34, dx=2, dy=2, r_wing=-22, r_foot=40), rest=dict(flip=1, r_wing=-30, x_wing=6), sway=dict(r_wing=4))
RIG["firedrake"] = dict(hip=(54, 50), foot=66, drop=[],
	parts=[("jaw", "head", (57, 41), [(56, 41), (66, 44), (73, 43), (73, 50), (62, 49), (54, 44)]), ("head", "body", (56, 44), [(43, 14), (74, 14), (74, 48), (62, 47), (54, 45), (50, 36), (52, 30)]),
		("wing", "body", (47, 36), [(23, 52), (23, 40), (36, 29), (49, 29), (49, 44), (38, 50)])],
	order=["wing", "LEGS", "BODY", "MOUTH", "jaw", "head"], mouth=((60, 42), (67, 45)), mouthpal=[hx("dc641c"), hx("f7a03e"), hx("ffdb8e"), hx("fff6dc")],
	W=dict(lean=-10, dx=-3, dy=1, r_head=-14, r_wing=30, r_jaw=4), S=dict(lean=10, dx=5, dy=2, r_head=10, x_head=2, r_wing=-14, r_jaw=30))
RIG["specter"] = dict(hip=(48, 50), foot=74, parts=[],
	order=["ARM2", "LEGS", "BODY", "ARM"],
	idle=dict(ha=30, hr=3, ha2=30, hr2=3), arm=dict(grow=1, side=-1, sh=(46, 40), l=(11, 11), ha=30, hr=3, r=(2.6, 2.0, 1.6), pal=GHOST, claw=6),
	arm2=dict(grow=1, side=-1, sh=(56, 39), l=(11, 11), ha=30, hr=3, r=(2.4, 1.8, 1.5), pal=GHOST, claw=6),
	W=dict(lean=-10, dx=-2, dy=-2, ha=-70, hr=17, cl=40, ha2=-55, hr2=17, cl2=40),
	S=dict(lean=20, dx=6, dy=2, ff=-6, ha=6, hr=21.5, cl=10, ha2=-8, hr2=21.5, cl2=10))
RIG["archer"] = dict(hip=(46, 44), foot=66, tip=69,
	compose=[[((0, 0), 0), ((1, 0), 0), ((1, 0), -.02), ((1, 1), -.02), ((1, 1), -.05), ((1, 1), -.07), ((1, 1), -.07), ((1, 1), -.07)],
		[((2, 1), .03), ((2, 1), -.08), ((2, 1), -.12), ((2, 1), -.08), ((2, 1), -.03), ((1, 0), 0), ((1, 0), 0), ((0, 0), 0)]])
RIG["crossbow"] = dict(hip=(46, 44), foot=66, tip=70,
	compose=[[((0, 0), 0), ((1, 0), 0), ((1, 0), 0), ((1, 1), 0), ((1, 1), .02), ((1, 1), .04), ((1, 1), .04), ((1, 1), .04)],
		[((2, 1), -.06), ((2, 1), -.16), ((2, 1), -.13), ((2, 1), -.08), ((2, 1), -.03), ((1, 0), 0), ((1, 0), 0), ((0, 0), 0)]])
for _k in ("thief", "knifer", "acolyte", "mage", "spellblade", "shieldbearer", "grunt", "dread_knight"): RIG[_k].setdefault("sway", dict(r_cape=2.5))
for _k in ("gargoyle", "harpy", "imp"): RIG[_k]["sway"] = dict(r_wing=6)
RIG["mage"]["sway"] = dict(r_cape=6, wa=2)
RIG["mage"]["rest"] = dict(lean=3, ff=-9, bf=-9, r_cape=5)   # 떠 있을 때는 옷자락이 뒤로 흐른다
# 파수병: 이미 있는 내려치기 그림 4+4장을 8장씩으로 이어 붙인다
RIG["sentinel"] = dict(hip=(48, 46), foot=66, tip=96,
	compose=[[((1, 0), 0), ((1, 0), 0), ((1, 1), 0), ((1, 1), 0), ((1, 2), 0), ((1, 3), 0), ((1, 3), -.02), ((1, 3), -.02)],
		[((2, 0), 0), ((2, 1), 0), ((2, 1), 0), ((2, 2), 0), ((2, 2), 0), ((2, 3), 0), ((2, 3), 0), ((0, 0), 0)]])
