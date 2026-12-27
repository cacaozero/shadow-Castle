#!/usr/bin/env python3
"""새 그림체(어두운 도트) 주인공 모션을 PixelLab으로 한꺼번에 뽑고 게임 시트로 이어 붙인다.

쓰는 법
  python3 tools/pixellab_hd.py gen   [캐릭터 ...]   # PixelLab에 동작 요청 → tools/hd_src/<캐릭터>/<동작>_NN.png
  python3 tools/pixellab_hd.py sheet [캐릭터 ...]   # 받은 프레임 → assets/sprites/hd/player_<캐릭터>.png + .json

키: 환경 변수 PIXELLAB_KEY (네트워크 비밀값으로 넣었다면 아무 값이나 넣어도 프록시가 바꿔 끼움)
기준 그림: tools/hd_src/<캐릭터>/base.png (오른쪽 보기, 투명 배경, 64x64 안팎)

시트 규칙 (player.gd "새 그림체 시트" 구역과 같아야 함)
  칸 FRAME x FRAME, 열 COLS, 행 = ANIMS 순서. 발바닥 줄을 칸 위에서 FOOT_Y 픽셀에 맞춘다.
  .json 에 {"frame": FRAME, "cols": COLS, "foot": FOOT_Y, "anims": {이름: [행, 프레임 수, 초당 프레임]}} 를 적는다.
"""
import base64, io, json, os, sys, time, urllib.request, urllib.error
from PIL import Image, ImageOps, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "hd_src")
OUT = os.path.join(ROOT, "assets", "sprites", "hd")
API = "https://api.pixellab.ai/v2"
SEED = [7]

FRAME = 96      # 칸 크기 (검·망토가 안 잘리게 그림보다 넉넉히)
COLS = 8
FOOT_Y = 78     # 칸 가운데(48)에서 30px 아래 = 예전 시트(48칸 2배)의 발 위치와 같음

# 행 순서 = 게임이 쓰는 동작. [이름, 프레임 수, 초당 프레임, 반복?]
ANIMS = [
	["idle", 4, 6, True],
	["run", 8, 12, True],
	["jump", 8, 12, False],    # 모두 공중: 0~2 오름, 3~4 꼭대기, 5~7 떨어짐 (땅 자세 없음)
	["attack", 8, 16, False],  # 게임이 공격 진행도에 맞춰 고름
	["hit", 4, 12, False],
	["dodge", 8, 16, True],
	["shoot", 6, 16, False],   # 기본 원거리(K): 아르덴 활, 보르크 투척 도끼, 리젤 마탄, 이안 단검
	["attack2", 8, 16, False],  # 콤보 2타 (캐릭터마다 attack 과 다른 방향: 세로/가로)
	["attack3", 8, 16, False],  # 콤보 마무리 = 한 바퀴 도는 회전 베기 (올려베기도 이 행)
	["dash", 8, 16, True],      # 대시 능력 회피·공중 대시: 몸을 앞으로 숙이고 내달림
	["throw", 6, 16, False],    # 서브웨폰 던지기 (단검·도끼·성수·십자가·방패), 빈손으로 머리 위에서 던짐
	["cast", 6, 12, False],     # 서브웨폰 주문 (번개 책·시간 시계), 빈손을 높이 들어 올림
	["uplift", 8, 16, False],   # 올려베기 (W+공격): 예전 3타로 뽑은 아래→위 베기 프레임
	["walk", 8, 10, True],      # 보통 걷기 (방향키를 두 번 누르면 run 으로 달림)
	["shootwalk", 8, 10, True], # 2026-12-20 아르덴만: 활을 끝까지 당긴 채 걷기 (shoot_04 에서 뽑음, 시드 11). 다른 캐릭터는 빈 행
]

# 캐릭터별 동작 설명 (모양이 아니라 움직임만 적는다)
ACTIONS = {
	"arden": {
		"walk": "continuous calm walking cycle in profile, relaxed steady steps, legs alternating, sword held low at his side, cape swaying, looping",
		"throw": "side view facing right: long clear overhand throw. The sword is lowered and held far back behind the hip, away from the body, the whole time. The other arm, the near arm, swings far back behind the head, pauses, then whips forward over the shoulder and releases with the arm fully extended forward, body leaning into the throw, then follows through",
		"cast": "the right hand keeps the sword pointing down at the side the whole time, the empty left hand rises high above the head with a glowing palm, then pushes forward releasing light",
		"idle": "calm breathing idle in a ready stance, sword held low, cape swaying slightly",
		"run": "fast sprinting run cycle in profile, free arm pumping hard, sword held low behind, cape flying straight back horizontally, body leaning far forward, both feet off the ground in the middle of each stride, very long leaping strides, back knee raised high, clearly a sprint not a walk, looping",
		"jump": "airborne jump in mid-air, feet never touching the ground: rising upward with knees tucked up and cape trailing below, reaching the top of the jump, then falling down with legs stretched below and cape and hair blowing upward, sword in hand",
		"attack": "quick forward horizontal sword slash: wind up behind, swing the sword forward, follow through, recover",
		"hit": "struck hard in the chest: torso bends backward, head snaps back, staggers one step backward with the sword lowered, then recovers",
		"dodge": "tucks into a ball and does a full forward somersault roll along the ground, then springs back up",
		"shoot": "archery: raise a short bow level in front with the left hand, pull the string back to the cheek with the right hand, hold aim, release the arrow forward with a small recoil, then lower the bow",
		"attack2": "overhead vertical sword slash: raise the sword high above the head, then slash straight down in front, follow through low",
		"attack3": "powerful spinning finisher: spin the whole body around once with the sword held out level at chest height, then finish with a big wide horizontal slash forward, cape flaring out",
		"dash": "very fast dash forward: body leaning far forward and low, legs in a long stretched sprinting stride, sword held low behind, cape streaming straight back, his short blond hair stays short and neat, no ponytail",
	},
	"borg": {
		"walk": "continuous calm walking cycle in profile, relaxed steady steps, legs alternating, double axe held across the body in both hands, cloak swaying, looping",
		"throw": "side view facing right: long clear overhand throw. The double axe is lowered and held far back behind the hip, away from the body, the whole time. The other arm, the near arm, swings far back behind the head, pauses, then whips forward over the shoulder and releases with the arm fully extended forward, body leaning into the throw, then follows through",
		"cast": "spell casting: holding the double axe low in one hand, raise the free hand high above the head with an open glowing palm, hold it, then bring it down forward releasing the magic",
		"idle": "heavy breathing idle holding the double-bladed axe with both hands",
		"run": "powerful charging sprint cycle, axe carried across the body with both hands, fur cloak flying back, body leaning far forward, both feet off the ground in the middle of each stride, very long leaping strides, back knee raised high, clearly a sprint not a walk, looping",
		"jump": "airborne jump in mid-air, feet never touching the ground: rising upward with knees tucked up and cape trailing below, reaching the top of the jump, then falling down with legs stretched below and cape and hair blowing upward, double axe in both hands",
		"attack": "powerful overhead two-handed axe chop: raise the axe high, slam it down in front, recover",
		"hit": "getting hit: stagger backward, then recover",
		"dodge": "forward shoulder roll along the ground",
		"shoot": "throw a hand axe forward with one arm",
		"attack2": "wide horizontal two-handed axe swing at waist height from behind to the front, follow through",
		"attack3": "powerful spinning finisher: whirl the whole body around once with the double axe held out level at chest height in both hands, then a heavy wide horizontal cleave forward",
		"dash": "very fast heavy charge forward: body leaning far forward and low like a shoulder tackle, long stretched strides, axe held across the body, cloak streaming straight back",
	},
	"lisel": {
		"walk": "continuous calm walking cycle in profile, relaxed steady steps, legs alternating, staff held upright in one hand, robe and long hair swaying, looping",
		"throw": "side view facing right: long clear overhand throw. The staff is lowered and held far back behind the hip, away from the body, the whole time. The other arm, the near arm, swings far back behind the head, pauses, then whips forward over the shoulder and releases with the arm fully extended forward, body leaning into the throw, then follows through",
		"cast": "spell casting: holding the staff low in one hand, raise the free hand high above the head with an open glowing palm, hold it, then bring it down forward releasing the magic",
		"idle": "idle breathing, staff crystal glowing softly, hair and cape swaying",
		"run": "fast sprinting run cycle holding the staff angled forward, long silver hair and cape flying straight back, body leaning far forward, both feet off the ground in the middle of each stride, very long leaping strides, back knee raised high, clearly a sprint not a walk, looping",
		"jump": "airborne jump in mid-air, feet never touching the ground: rising upward with knees tucked up and cape trailing below, reaching the top of the jump, then falling down with legs stretched below and cape and hair blowing upward, staff in hand",
		"attack": "swing the staff forward in a wide arc, crystal flashing",
		"hit": "getting hit: flinch backward, then recover",
		"dodge": "quick forward roll dodge",
		"shoot": "thrust the staff forward and cast a magic bolt",
		"attack2": "overhead staff smash: raise the staff high, bring it straight down in front, crystal flashing",
		"attack3": "spinning staff finisher: twirl the staff in a full circle around the body with the robe flaring, then thrust the glowing crystal forward releasing a burst of light",
		"dash": "very fast magical dash forward: body leaning far forward, gliding low with feet together, staff held back, hat brim, long hair and cape streaming straight back",
	},
	"ian": {
		"walk": "continuous calm walking cycle in profile, relaxed steady steps, legs alternating, daggers held low, the hood stays still on the head, cloak hangs still, looping",
		"throw": "side view facing right: long clear overhand throw. The daggers is lowered and held far back behind the hip, away from the body, the whole time. The other arm, the near arm, swings far back behind the head, pauses, then whips forward over the shoulder and releases with the arm fully extended forward, body leaning into the throw, then follows through",
		"cast": "spell casting: holding the daggers low in one hand, raise the free hand high above the head with an open glowing palm, hold it, then bring it down forward releasing the magic",
		"idle": "low crouched guard stance breathing, daggers ready",
		"run": "very fast low ninja sprint cycle, daggers held back, the hood stays snug and still on the head and the short cloak hangs close to the back without fluttering or flapping, body leaning far forward, both feet off the ground in the middle of each stride, very long leaping strides, back knee raised high, clearly a sprint not a walk, looping",
		"jump": "airborne jump in mid-air, feet never touching the ground: rising upward with knees tucked up and cape trailing below, reaching the top of the jump, then falling down with legs stretched below and cape and hair blowing upward, daggers in hands",
		"attack": "two quick dagger slashes forward, left then right",
		"hit": "getting hit: flinch backward, then recover",
		"dodge": "fast low forward roll",
		"shoot": "throw a dagger forward with a flick of the wrist",
		"attack2": "downward diagonal dagger slash from above the shoulder to the hip, quick and sharp",
		"attack3": "spinning finisher: quick full-body spin with both daggers extended slashing in a full circle, then land in a low wide stance",
		"dash": "very fast low dash forward: body crouched and leaning far forward, long sprinting stride, both daggers held back, the hood stays snug and still on the head and the short cloak stays close to the body with no fluttering or flapping",
	},
}


def _req(method, path, body=None):
	key = os.environ.get("PIXELLAB_KEY", "dummy")
	data = json.dumps(body).encode() if body is not None else None
	r = urllib.request.Request(API + path, data=data, method=method,
		headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
	return json.load(urllib.request.urlopen(r, timeout=300))


def _b64(im):
	buf = io.BytesIO(); im.save(buf, "PNG")
	return {"type": "base64", "base64": base64.b64encode(buf.getvalue()).decode(), "format": "png"}


def padded_base(cid):
	"""기준 그림을 FRAME 칸 가운데, 발을 FOOT_Y에 맞춰 놓는다."""
	im = Image.open(os.path.join(SRC, cid, "base.png")).convert("RGBA")
	bb = im.getbbox()
	im = im.crop(bb)
	cell = Image.new("RGBA", (FRAME, FRAME))
	cell.alpha_composite(im, ((FRAME - im.width) // 2, FOOT_Y - im.height))
	return cell


# 글로 뽑으면 잘 안 나오는 동작은 기준 그림을 돌려서 만든다 (맞음: 뒤로 젖힘, 구르기: 웅크린 그림을 한 바퀴)
SYNTH = ("hit", "dodge")


def _rot(im, deg, pivot):
	return im.rotate(deg, resample=Image.NEAREST, center=pivot)


def synth(cid, name, n):
	base = padded_base(cid)
	d = os.path.join(SRC, cid)
	frames = []
	if name == "hit":
		bb = base.getbbox()
		foot = ((bb[0] + bb[2]) // 2, FOOT_Y)
		for deg, dx in ((14, -4), (10, -3), (5, -2), (0, 0))[:n]:
			f = _rot(base, deg, foot)   # 반시계 = 오른쪽 보기에서 뒤로 젖힘
			c = Image.new("RGBA", (FRAME, FRAME)); c.alpha_composite(f, (dx, 0)); frames.append(c)
	elif name == "dodge":
		# 웅크려 앞으로 뛰어들기 → 몸을 공처럼 말아 한 바퀴 → 풀면서 웅크려 착지 (8장, 회피 시간에 맞춰 차례로)
		p = os.path.join(d, "jump_02.png")   # 점프 준비(웅크림) 그림
		src = Image.open(p).convert("RGBA") if os.path.exists(p) else base
		bb = src.getbbox(); crouch = src.crop(bb)
		import numpy as np
		arr = np.array(crouch); op = arr[..., 3] > 128
		rgb = arr[op][:, :3].astype(int)
		lum = rgb.sum(1)
		dark = rgb[(lum > np.percentile(lum, 15)) & (lum < np.percentile(lum, 45))]
		cape = tuple(int(v) for v in (dark.mean(0) if len(dark) else rgb.mean(0))) + (255,)
		edge = tuple(max(0, int(v * 0.45)) for v in cape[:3]) + (255,)
		def place(im, dx=0, dy=0):
			c = Image.new("RGBA", (FRAME, FRAME)); c.alpha_composite(im, ((FRAME - im.width) // 2 + dx, FOOT_Y - im.height + dy)); return c
		def squash(im, sx, sy):
			return im.resize((max(1, int(im.width * sx)), max(1, int(im.height * sy))), Image.NEAREST)
		def lean(im, deg, dx):
			r = _rot(place(im), deg, (FRAME // 2, FOOT_Y))
			c = Image.new("RGBA", (FRAME, FRAME)); c.alpha_composite(r, (dx, 0)); return c
		# 공: 망토 색 원 + 그 위에 작게 만 몸
		R = 15
		body = crouch.resize((38, 34), Image.NEAREST)   # 동그랗게 눌러 만 몸 (망토 원보다 조금 커서 팔다리가 밖으로 보임)
		def ball(deg, trail):
			b = Image.new("RGBA", (44, 44))
			dr = ImageDraw.Draw(b)
			o = 22 - R
			dr.ellipse((o - 1, o - 1, o + R * 2 + 1, o + R * 2 + 1), fill=edge)
			dr.ellipse((o, o, o + R * 2, o + R * 2), fill=cape)
			b.alpha_composite(body, ((b.width - body.width) // 2, (b.height - body.height) // 2))
			b = b.rotate(deg, resample=Image.NEAREST)
			c = Image.new("RGBA", (FRAME, FRAME))
			bb2 = b.getbbox(); b = b.crop(bb2)
			cx, cy = FRAME // 2 - b.width // 2, FOOT_Y - b.height + 1
			if trail:   # 뒤로 흐르는 잔상과 속도선
				for k, a in ((14, 70), (7, 120)):
					g = b.copy(); al = np.array(g); al[..., 3] = (al[..., 3] > 0) * a; g = Image.fromarray(al)
					c.alpha_composite(g, (cx - k, cy))
				dr2 = ImageDraw.Draw(c)
				for yy, ln in ((cy + 8, 14), (cy + R, 20), (cy + 2 * R - 6, 12)):
					dr2.line((cx - 18 - ln, yy, cx - 18, yy), fill=(220, 220, 235, 150))
			c.alpha_composite(b, (cx, cy))
			return c
		seq = [
			lean(squash(crouch, 1.05, 0.9), -28, 4),   # 0 앞으로 뛰어듦
			ball(-60, False),
			ball(-150, True),
			ball(-240, True),
			ball(-330, True),
			ball(-420, False),
			place(squash(crouch, 1.08, 0.85)),   # 6 몸을 풀며 웅크려 착지
			place(crouch),                       # 7 일어서기 직전
		]
		frames = seq[:n]
	for k, f in enumerate(frames):
		f.save(os.path.join(d, "%s_%02d.png" % (name, k)))


def gen(cid):
	base = padded_base(cid)
	d = os.path.join(SRC, cid)
	for name, n, _fps, _loop in ANIMS:
		if name in SYNTH:
			continue
		if os.path.exists(os.path.join(d, "%s_%02d.png" % (name, n - 1))):
			print(cid, name, "이미 있음"); continue
		body = {"first_frame": _b64(base), "action": ACTIONS[cid][name], "frame_count": n, "no_background": True, "seed": SEED[0]}
		for tries in range(6):
			try:
				job = _req("POST", "/animate-with-text-v3", body); break
			except urllib.error.HTTPError as e:
				if e.code == 429: time.sleep(15); continue
				raise
		jid = job["background_job_id"]
		while True:
			r = _req("GET", "/background-jobs/" + jid)
			if r.get("status") != "processing": break
			time.sleep(6)
		imgs = (r.get("last_response") or {}).get("images") or []
		if r.get("status") != "completed" or not imgs:
			print(cid, name, "실패", r.get("status")); continue
		frames = [Image.open(io.BytesIO(base64.b64decode(i["base64"] if isinstance(i, dict) else i))).convert("RGBA") for i in imgs]
		if len(frames) == n + 1:
			frames = frames[1:]   # 0번은 넣은 그림 그대로
		for k, f in enumerate(frames[:n]):
			f.save(os.path.join(d, "%s_%02d.png" % (name, k)))
		print(cid, name, len(frames), "장")


def sheet(cid):
	d = os.path.join(SRC, cid)
	for name, n, _fps, _loop in ANIMS:
		if name in SYNTH:
			synth(cid, name, n)
	sh = Image.new("RGBA", (FRAME * COLS, FRAME * len(ANIMS)))
	meta = {"frame": FRAME, "cols": COLS, "foot": FOOT_Y, "anims": {}}
	base = padded_base(cid)
	for row, (name, n, fps, loop) in enumerate(ANIMS):
		got = 0
		for k in range(n):
			p = os.path.join(d, "%s_%02d.png" % (name, k))
			f = Image.open(p).convert("RGBA") if os.path.exists(p) else (base if k == 0 else None)
			if f is None: break
			if f.size != (FRAME, FRAME):
				f = f.resize((FRAME, FRAME), Image.NEAREST)
			sh.alpha_composite(f, (k * FRAME, row * FRAME)); got += 1
		meta["anims"][name] = [row, max(got, 1), fps, loop]
	os.makedirs(OUT, exist_ok=True)
	sh.save(os.path.join(OUT, "player_%s.png" % cid))
	json.dump(meta, open(os.path.join(OUT, "player_%s.json" % cid), "w"), ensure_ascii=False, indent=1)
	print("시트", cid, sh.size)


# ================================================================ 몬스터 (enemy.gd KINDS)
# python3 tools/pixellab_hd.py enemy [종류 ...]   # 기준 그림 + 걷기 + 공격 생성 후 시트까지
# 시트: assets/sprites/hd/enemy_<종류>.png, 96칸 4열 4행 (걷기 4, 예고 2, 공격 2, 맞음 1) = 예전 시트와 같은 행 순서
# 발은 칸 위에서 E_FOOT_Y (가운데에서 20px 아래 = 예전 48칸 2배의 발 위치)
E_FOOT_Y = 68
E_STYLE = ("dark gothic castle metroidvania pixel art monster, side view facing right, full body, muted desaturated dark palette "
	"with cold rim light, crisp black outline, menacing, ")
# [생김새, 걷기 동작, 공격 동작]
ENEMIES = {
	"grunt": ["undead castle footsoldier in dented dark iron armor and torn red tabard, holding a rusty longsword in his front hand", "walking forward", "raises the sword and slashes down"],
	"archer": ["gaunt skeletal archer in a ragged green hood holding a longbow", "walking forward", "draws the bow and looses an arrow"],
	"soldier": ["cursed castle soldier in rusty orange-brown armor with a spear", "marching forward", "thrusts the spear forward"],
	"thief": ["hunched masked bandit in a dark crimson cloak with a curved dagger", "sneaking forward quickly", "lunges forward with the dagger"],
	"knifer": ["lean bandit in a red scarf holding throwing knives", "walking forward", "throws a knife forward"],
	"skeleton": ["bony skeleton warrior with a chipped sword and a small round shield", "walking forward rattling", "swings the sword forward"],
	"ghoul": ["hunched green-grey ghoul with long claws and rotting flesh", "loping forward on all fours", "leaps forward clawing"],
	"bonethrower": ["skeleton holding a femur bone ready to throw", "walking forward", "throws a bone in an arc"],
	"automaton": ["brass clockwork automaton soldier with gears and a blade arm", "clanking forward", "swings its blade arm"],
	"sentinel": ["huge bronze clockwork sentinel golem with heavy fists", "stomping forward slowly", "slams both fists down"],
	"turret": ["brass clockwork wall turret with a cannon barrel on a stone base", "barrel slowly turning and ticking", "fires the cannon with recoil"],
	"spellblade": ["spectral knight in blue armor with a glowing magic sword", "walking forward", "slashes with the glowing sword"],
	"acolyte": ["hooded dark cult acolyte in purple robes holding a ritual dagger", "walking forward", "casts a dark bolt forward"],
	"mage": ["floating dark sorcerer in violet robes with a skull staff", "floating and bobbing", "raises the staff and casts a spell"],
	"guard": ["heavy prison guard in blue-grey plate armor with a big mace", "walking forward heavily", "swings the mace down"],
	"prisoner": ["crazed ragged prisoner in torn grey clothes with broken chains on the wrists", "running forward wildly", "pounces forward swinging chains"],
	"crossbow": ["prison guard crossbowman in grey-blue armor holding a heavy crossbow", "walking forward", "fires the crossbow"],
	"gargoyle": ["stone gargoyle with bat wings, horns and claws", "hopping forward with wings half open", "lunges forward clawing"],
	"imp": ["small red fire imp with bat wings and a pitchfork tail", "flying and flapping wings", "dives forward breathing a fireball"],
	"firedrake": ["small orange-red fire drake lizard with tiny wings", "walking forward on four legs", "spits a fireball forward"],
	"shade": ["dark purple shadow wraith with glowing eyes and wispy lower body", "floating forward", "slashes with shadowy claws"],
	"shieldbearer": ["armored knight holding a huge tower shield in front and a short sword", "walking forward behind the shield", "bashes forward with the shield"],
	"bat": ["giant dark purple cave bat with red eyes and wide wings", "flying and flapping wings", "swoops down biting"],
	"specter": ["pale blue translucent ghost of a drowned woman with long hair", "floating forward", "reaches forward screaming"],
	"dread_knight": ["towering black knight in spiked dark plate armor with a huge greatsword and a purple aura", "walking forward heavily", "raises the greatsword and slams it down"],
	"harpy": ["harpy with grey-blue feathered wings, talons and a woman's face", "flying and flapping wings", "flaps forward throwing feathers"],
}


def _post_job(path, body):
	for _ in range(8):
		try:
			job = _req("POST", path, body); break
		except urllib.error.HTTPError as e:
			if e.code == 429: time.sleep(15); continue
			raise
	jid = job.get("background_job_id")
	if not jid:
		return job
	while True:
		r = _req("GET", "/background-jobs/" + jid)
		if r.get("status") != "processing": break
		time.sleep(6)
	return r.get("last_response") or {}


def _imgs(resp):
	out = []
	for i in (resp.get("images") or ([resp["image"]] if "image" in resp else [])):
		out.append(Image.open(io.BytesIO(base64.b64decode(i["base64"] if isinstance(i, dict) else i))).convert("RGBA"))
	return out


def _cell(im, foot):
	bb = im.getbbox(); im = im.crop(bb)
	if im.width > FRAME or im.height > foot:
		s = min(FRAME / im.width, foot / im.height)
		im = im.resize((int(im.width * s), int(im.height * s)), Image.NEAREST)
	c = Image.new("RGBA", (FRAME, FRAME)); c.alpha_composite(im, ((FRAME - im.width) // 2, foot - im.height))
	return c


def gen_enemy(kind):
	d = os.path.join(SRC, "enemy", kind); os.makedirs(d, exist_ok=True)
	look, walk, atk = ENEMIES[kind]
	bp = os.path.join(d, "base.png")
	if not os.path.exists(bp):
		pal = Image.open(os.path.join(SRC, "darkref.png")).convert("RGBA")
		body = {"description": E_STYLE + look, "image_size": {"width": 64, "height": 64}, "view": "side", "direction": "east",
			"outline": "single color black outline", "shading": "detailed shading", "detail": "highly detailed",
			"no_background": True, "seed": 21, "color_image": _b64(pal)}
		ims = _imgs(_req("POST", "/create-image-pixflux", body))
		if not ims: print(kind, "기준 그림 실패"); return
		ims[0].save(bp)
	base = _cell(Image.open(bp).convert("RGBA"), E_FOOT_Y)
	for name, act, n in (("walk", walk, 4), ("attack", atk, 8)):
		if os.path.exists(os.path.join(d, "%s_%02d.png" % (name, n - 1))): continue
		fr = _imgs(_post_job("/animate-with-text-v3", {"first_frame": _b64(base), "action": act, "frame_count": n, "no_background": True, "seed": SEED[0]}))
		if len(fr) == n + 1: fr = fr[1:]
		for k, f in enumerate(fr[:n]): f.save(os.path.join(d, "%s_%02d.png" % (name, k)))
		print(kind, name, len(fr), "장")


def _pose(f, deg, dx, foot, trail=0):
	"""힘찬 공격: deg>0 뒤로 젖힘(예고), deg<0 앞으로 숙임(타격). dx 앞으로 내딛기, trail>0 이면 뒤로 흐르는 잔상."""
	import numpy as np
	bb = f.getbbox()
	if bb is None: return f
	r = f.rotate(deg, resample=Image.NEAREST, center=((bb[0] + bb[2]) // 2, foot))
	c = Image.new("RGBA", f.size)
	if trail:
		for k, a in ((trail * 2, 60), (trail, 110)):
			a_ = np.array(r); a_[..., :3] = np.minimum(255, a_[..., :3].astype(int) + 60); a_[..., 3] = (a_[..., 3] > 0) * a
			c.alpha_composite(Image.fromarray(a_.astype(np.uint8)), (dx - k, 0))
	c.alpha_composite(r, (dx, 0))
	return c


def _dev(f, base):
	"""기준 그림 색에서 얼마나 벗어났는지 (번쩍이는 프레임·궤적이 큰 프레임을 피하려고)."""
	import numpy as np
	b = np.array(base); a = np.array(f)
	pal = np.unique(b[b[..., 3] > 128][:, :3], axis=0).astype(np.int32)
	px = a[a[..., 3] > 128][:, :3].astype(np.int32)
	if len(pal) == 0 or len(px) == 0: return 1e9
	d = ((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1).min(1)
	n_extra = abs(len(px) - int((b[..., 3] > 128).sum())) / max(1, int((b[..., 3] > 128).sum()))
	return float(np.sqrt(d).mean()) + 40.0 * n_extra


def _cdev(f, base):
	"""색이 기준 그림에서 얼마나 벗어났나 (번쩍임·이상한 색)."""
	import numpy as np
	b = np.array(base); a = np.array(f)
	pal = np.unique(b[b[..., 3] > 128][:, :3], axis=0).astype(np.int32)
	px = a[a[..., 3] > 128][:, :3].astype(np.int32)
	if len(pal) == 0 or len(px) == 0: return 1e9
	return float(np.sqrt(((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1).min(1)).mean())


def _shape(f, base):
	"""모양이 기준 그림에서 얼마나 바뀌었나 (크게 휘두를수록 큼)."""
	import numpy as np
	ma = np.array(f)[..., 3] > 128; mb = np.array(base)[..., 3] > 128
	return float((ma ^ mb).sum()) / max(1, int(mb.sum()))


def _pick(d, base, foot, cut, lo, hi, follow=False):
	"""attack_lo..hi 에서 색은 멀쩡하면서 모양이 가장 크게 바뀐 프레임(크게 젖힘/크게 휘두름)과 그 다음 프레임."""
	sc = []
	for k in range(lo, hi + 1):
		p = os.path.join(d, "attack_%02d.png" % k)
		if not os.path.exists(p): continue
		f = Image.open(p).convert("RGBA"); f.paste((0, 0, 0, 0), (0, foot + cut, f.width, f.height))
		sc.append((k, _cdev(f, base), _shape(f, base)))
	if len(sc) < 2: return None
	cmin = min(c for _, c, _ in sc)
	ok = [x for x in sc if x[1] <= cmin + 10.0 and x[2] < 1.2] or sc
	best = max(ok, key=lambda x: x[2])[0]
	ks = [x[0] for x in sc]
	if follow:   # 휘두른 뒤 멈춘 자세 = 다음 프레임 (없으면 앞 프레임)
		nxt = best + 1 if best + 1 in ks else best - 1
		return (best, nxt)
	other = max([x for x in ok if x[0] != best] or [x for x in sc if x[0] != best], key=lambda x: x[2])[0]
	return tuple(sorted((best, other)))


def _lock(f, base):
	"""동작 프레임 색을 기준 그림 색으로 맞춘다 (애니메이션이 하얗게 번쩍이거나 색이 바뀌는 것 막기)."""
	import numpy as np
	b = np.array(base); a = np.array(f)
	pal = np.unique(b[b[..., 3] > 128][:, :3], axis=0).astype(np.int32)
	if len(pal) == 0: return f
	m = a[..., 3] > 128
	px = a[m][:, :3].astype(np.int32)
	idx = np.argmin(((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1), axis=1)
	a[..., :3][m] = pal[idx]
	a[..., 3] = np.where(m, 255, 0)
	return Image.fromarray(a.astype(np.uint8), "RGBA")


BOW_ENEMIES = {"archer", "crossbow"}   # 2026-12-20: 쏠 때 몸을 뒤로 꺾지 않게
# 2026-12-20: 칼 든 적은 다리를 땅에 붙인 채 상체만 움직이는 새 공격 동작(swing_00~07, "feet planted" 프롬프트)으로.
# 그림 전체를 돌리던 _pose 를 쓰지 않는다. 1행 예고 4장(들어 올림), 2행 공격 4장(내려침·끝·멈춤·돌아옴). enemy.gd SWING4
SWING = {"grunt": ([2, 3, 4, 5], [6, 7, 7, 1]), "soldier": ([1, 1, 2, 2], [3, 4, 4, 1]), "skeleton": ([0, 1, 2, 2], [4, 5, 6, 7]),
	"automaton": ([1, 2, 3, 4], [5, 6, 6, 7]), "guard": ([2, 3, 4, 5], [6, 7, 7, 1]), "sentinel": ([2, 3, 3, 4], [5, 6, 6, 7]),
	"dread_knight": ([1, 2, 3, 4], [5, 6, 6, 7])}
FACE_LEFT = {"automaton", "bonethrower", "skeleton", "soldier"}   # 2026-12-20: 뒤로 걷던 몬스터


def sheet_enemy(kind):
	d = os.path.join(SRC, "enemy", kind)
	base = _cell(Image.open(os.path.join(d, "base.png")).convert("RGBA"), E_FOOT_Y)
	def fr(name, k):
		p = os.path.join(d, "%s_%02d.png" % (name, k))
		if not os.path.exists(p): return base
		f = Image.open(p).convert("RGBA")
		f.paste((0, 0, 0, 0), (0, E_FOOT_Y + 3, FRAME, FRAME))   # 발밑에 생기는 먼지·글씨 지우기
		return _lock(f, base)
	sh = Image.new("RGBA", (FRAME * 4, FRAME * 4))
	for k in range(4): sh.alpha_composite(fr("walk", k), (k * FRAME, 0))            # 0행 걷기
	na = 8 if os.path.exists(os.path.join(d, "attack_07.png")) else 4
	pre, hit_ = ((2, 3), (5, 6)) if na == 8 else ((0, 1), (2, 3))
	if na == 8:
		pre = _pick(d, base, E_FOOT_Y, 3, 1, 3) or pre
		hit_ = _pick(d, base, E_FOOT_Y, 3, 4, 7, True) or hit_
	if kind in BOW_ENEMIES:   # 활·석궁: 몸을 젖히지 않고 시위를 당긴 그림 그대로 (2026-12-20)
		for k, i in enumerate((2, 4)): sh.alpha_composite(fr("attack", i), (k * FRAME, FRAME))
		for k, i in enumerate((5, 7)): sh.alpha_composite(fr("attack", i), (k * FRAME, FRAME * 2))
		na = 0
	if kind in SWING and os.path.exists(os.path.join(d, "swing_07.png")):
		wi, at = SWING[kind]
		for k, i in enumerate(wi): sh.alpha_composite(fr("swing", i), (k * FRAME, FRAME))
		for k, i in enumerate(at): sh.alpha_composite(fr("swing", i), (k * FRAME, FRAME * 2))
		na = 0
	for k in range(2 if na else 0): sh.alpha_composite(_pose(fr("attack", pre[k]), 6 + 4 * k, -2 - 2 * k, E_FOOT_Y), (k * FRAME, FRAME))      # 1행 예고: 뒤로 젖혀 힘을 모음
	if na:
		sh.alpha_composite(_pose(fr("attack", hit_[0]), -9, 6, E_FOOT_Y, trail=5), (0, FRAME * 2))   # 2행 공격: 앞으로 내딛으며 내려침
		sh.alpha_composite(_pose(fr("attack", hit_[1]), -5, 5, E_FOOT_Y), (FRAME, FRAME * 2))        # 끝까지 휘두른 자세에서 멈춤
	bb = base.getbbox()
	hit = base.rotate(10, resample=Image.NEAREST, center=((bb[0] + bb[2]) // 2, E_FOOT_Y))   # 3행 맞음: 뒤로 젖힘
	sh.alpha_composite(hit, (0, FRAME * 3))
	if kind in FACE_LEFT:   # 기준 그림이 왼쪽을 보고 나온 몬스터: 칸마다 좌우로 뒤집어 오른쪽 보기로 맞춘다 (enemy.gd는 오른쪽 보기 기준)
		fl = Image.new("RGBA", sh.size)
		for r in range(4):
			for q in range(4):
				fl.paste(ImageOps.mirror(sh.crop((q * FRAME, r * FRAME, (q + 1) * FRAME, (r + 1) * FRAME))), (q * FRAME, r * FRAME))
		sh = fl
	os.makedirs(OUT, exist_ok=True)
	sh.save(os.path.join(OUT, "enemy_%s.png" % kind))
	unshadow(os.path.join(OUT, "enemy_%s.png" % kind), FRAME, E_FOOT_Y)
	print("시트", kind)


# ================================================================ 보스 (boss.gd BOSSES)
# python3 tools/pixellab_hd.py boss [보스 ...]
# 시트: assets/sprites/hd/boss_<보스>.png, 192칸 4열 4행 (서기 4, 걷기 4, 예고 2, 공격 2), 발은 칸 위에서 134
# (예전 96칸 2배와 같은 크기·발 위치라 boss.gd 는 배율만 1/2 로). 기준 그림은 128칸으로 뽑아 192칸 가운데에 놓음
B_CELL = 192
B_FOOT_Y = 134
B_STYLE = ("dark gothic castle metroidvania pixel art boss, side view facing right, full body, imposing, muted desaturated dark palette "
	"with cold rim light and a few vivid accents, crisp black outline, highly detailed, ")
BOSSES = {
	"knight": ["gatekeeper knight in tall dark steel plate armor with a horned great helm, tattered dark red cape, huge greatsword and kite shield", "walking forward heavily", "raises the greatsword overhead and slashes down hard"],
	"captain": ["crimson shadow captain, lean rogue swordsman in a long crimson coat and tricorn hat with twin curved sabers", "striding forward", "dashes forward with a flurry of saber slashes"],
	"clockwarden": ["clock warden, tall brass clockwork giant with a clock face chest, gear shoulders and a huge pendulum blade arm", "clanking forward slowly", "swings the pendulum blade in a wide arc"],
	"librarian": ["tome librarian, gaunt floating sorcerer in long dark green robes surrounded by flying open books, holding a glowing grimoire", "floating and bobbing with pages fluttering", "raises the grimoire and blasts magic forward"],
	"warden": ["prison warden, huge brutish jailer in rusty iron armor with chains wrapped around his body and a giant spiked flail", "stomping forward", "swings the spiked flail overhead and slams it down"],
	"wyrm": ["shadow wyrm, black dragon with purple glowing cracks, wings folded, long tail", "prowling forward", "rears back and breathes dark purple fire forward"],
	"king": ["the shadow king, tall regal undead king in black and gold armor with a spiked crown, flowing dark purple cape and a black longsword", "walking forward slowly and regally", "raises the black longsword and slashes with dark energy"],
	"leviathan": ["abyssal leviathan, huge dark blue-green sea serpent fish with glowing eyes, fins and jagged teeth, long body seen from the side", "swimming forward undulating", "lunges forward with jaws wide open"],
	"commander": ["dread commander, towering black knight in spiked dark plate with a purple flame aura and a massive black greatsword", "walking forward heavily", "raises the greatsword and smashes it into the ground"],
	"tempest": ["tempest queen, harpy queen with huge storm-grey wings, crackling lightning, crown of feathers and long talons", "hovering and flapping wings", "flaps wings forward hurling a gust of wind and lightning"],
	"undertaker": ["forbidden undertaker, tall gaunt gravedigger necromancer in a ragged black coat and wide hat with a large shovel and a lantern", "shambling forward", "swings the shovel down raising ghostly hands"],
	"chaos": ["voice of chaos, eldritch abomination of writhing magenta and black tentacles around a single giant eye and a gaping maw", "pulsing and writhing in place", "lashes tentacles forward and screams"],
}


def gen_boss(bid):
	d = os.path.join(SRC, "boss", bid); os.makedirs(d, exist_ok=True)
	look, walk, atk = BOSSES[bid]
	bp = os.path.join(d, "base.png")
	if not os.path.exists(bp):
		pal = Image.open(os.path.join(SRC, "darkref.png")).convert("RGBA")
		body = {"description": B_STYLE + look, "image_size": {"width": 128, "height": 128}, "view": "side", "direction": "east",
			"outline": "single color black outline", "shading": "detailed shading", "detail": "highly detailed",
			"no_background": True, "seed": 31, "color_image": _b64(pal)}
		ims = _imgs(_req("POST", "/create-image-pixflux", body))
		if not ims: print(bid, "기준 그림 실패"); return
		ims[0].save(bp)
	base = _bcell(Image.open(bp).convert("RGBA"))
	for name, act, n in (("idle", "breathing idle, menacing, slight movement", 4), ("walk", walk, 4), ("attack", atk, 8)):
		if os.path.exists(os.path.join(d, "%s_%02d.png" % (name, n - 1))): continue
		fr = _imgs(_post_job("/animate-with-text-v3", {"first_frame": _b64(base), "action": act, "frame_count": n, "no_background": True, "seed": SEED[0]}))
		if len(fr) == n + 1: fr = fr[1:]
		for k, f in enumerate(fr[:n]): f.save(os.path.join(d, "%s_%02d.png" % (name, k)))
		print(bid, name, len(fr), "장")


def _bcell(im):
	bb = im.getbbox(); im = im.crop(bb)
	c = Image.new("RGBA", (B_CELL, B_CELL)); c.alpha_composite(im, ((B_CELL - im.width) // 2, B_FOOT_Y - im.height))
	return c


def sheet_boss(bid):
	d = os.path.join(SRC, "boss", bid)
	base = _bcell(Image.open(os.path.join(d, "base.png")).convert("RGBA"))
	def fr(name, k):
		p = os.path.join(d, "%s_%02d.png" % (name, k))
		if not os.path.exists(p): return base
		f = Image.open(p).convert("RGBA")
		f.paste((0, 0, 0, 0), (0, B_FOOT_Y + 4, B_CELL, B_CELL))
		return _lock(f, base)
	C = B_CELL
	sh = Image.new("RGBA", (C * 4, C * 4))
	for k in range(4): sh.alpha_composite(fr("idle", k), (k * C, 0))
	for k in range(4): sh.alpha_composite(fr("walk", k), (k * C, C))
	pre = _pick(d, base, B_FOOT_Y, 4, 1, 3) or (2, 3)
	hit_ = _pick(d, base, B_FOOT_Y, 4, 4, 7, True) or (5, 6)
	for i, k in enumerate(pre): sh.alpha_composite(_pose(fr("attack", k), 4 + 3 * i, -3 - 3 * i, B_FOOT_Y), (i * C, C * 2))
	sh.alpha_composite(_pose(fr("attack", hit_[0]), -7, 10, B_FOOT_Y, trail=8), (0, C * 3))
	sh.alpha_composite(_pose(fr("attack", hit_[1]), -4, 8, B_FOOT_Y), (C, C * 3))
	os.makedirs(OUT, exist_ok=True)
	sh.save(os.path.join(OUT, "boss_%s.png" % bid))
	unshadow(os.path.join(OUT, "boss_%s.png" % bid), 192, 134)
	print("시트", bid)


# ================================================================ 발밑 그림자 지우기
# PixelLab 이 몬스터·보스 발밑에 그려 넣은 바닥 그림자(납작한 회색·검은 타원)를 지운다.
# 발 줄 근처에서 위 칸이 비어 있는 채도 낮은 점 = 그림자. python3 tools/pixellab_hd.py unshadow [파일 ...]
import numpy as np
def unshadow(path, cell, foot, out=None):
    a=np.array(Image.open(path).convert('RGBA')).astype(int)
    H,W=a.shape[:2]; removed=0
    for cy in range(0,H,cell):
        for cx in range(0,W,cell):
            c=a[cy:cy+cell,cx:cx+cell]
            rgb=c[...,:3]; al=c[...,3]
            sat=rgb.max(-1)-rgb.min(-1); lum=rgb.mean(-1)
            cand=(al>0)&(sat<45)&(lum>72)
            dark=(al>0)&(sat<34)&(lum<=72)
            rows=np.arange(cell)[:,None]
            cand|=dark&(rows>=foot-3)
            # gold/yellow puddle glow: very saturated warm low pixels also count when wide
            kill=np.zeros(al.shape,bool)
            y0=foot-9; y1=min(cell,foot+7)
            for y in range(y0,y1):
                for x in range(cell):
                    if not cand[y,x]: continue
                    up=y-2
                    if al[up,x]==0 or kill[up,x] or kill[y-1,x]:
                        kill[y,x]=True
            # spread sideways along rows to neighbours that are candidates
            for _ in range(3):
                k2=kill.copy()
                k2[:,1:]|=kill[:,:-1]&cand[:,1:]; k2[:,:-1]|=kill[:,1:]&cand[:,:-1]
                k2[:y0]=False; kill=k2
            # also semi-transparent junk in band
            kill[y0:y1]|=(al[y0:y1]>0)&(al[y0:y1]<160)
            removed+=int(kill.sum()); c[kill]=0
    Image.fromarray(a.astype(np.uint8)).save(out or path)
    return removed


def walk_loop(kind, seed=23, boss=False):
	"""걷기를 여러 장 뽑아 이미 걷는 중인 뒤쪽에서 이어지는 한 바퀴를 찾고, 그중 고르게 4장을 walk_00..03 으로."""
	import numpy as np
	d = os.path.join(SRC, "boss" if boss else "enemy", kind)
	n = 12 if boss else 16   # 192칸은 한 번에 14장까지
	raw = [os.path.join(d, "walkraw_%02d.png" % k) for k in range(n)]
	if not os.path.exists(raw[-1]):
		base = _bcell(Image.open(os.path.join(d, "base.png")).convert("RGBA")) if boss else _cell(Image.open(os.path.join(d, "base.png")).convert("RGBA"), E_FOOT_Y)
		walk = (BOSSES if boss else ENEMIES)[kind][1]
		act = walk + ", continuous walking cycle, legs clearly alternating steps, looping"
		fr = _imgs(_post_job("/animate-with-text-v3", {"first_frame": _b64(base), "action": act, "frame_count": n, "no_background": True, "seed": seed}))
		if len(fr) == n + 1: fr = fr[1:]
		for k, f in enumerate(fr[:n]): f.save(raw[k])
	ims = [Image.open(p).convert("RGBA") for p in raw]
	m = [np.array(i)[..., 3] > 128 for i in ims]
	best = None
	for i in range(2, n - 4):
		for L in range(4, 9):
			j = i + L
			if j > n - 1: continue
			dd = (m[i] ^ m[j]).sum() / max(1, m[i].sum())
			# 같은 자세로 돌아오면서 중간에는 다리가 많이 움직인 것
			mid = max((m[i] ^ m[i + t]).sum() / max(1, m[i].sum()) for t in range(1, L))
			sc = dd - 0.3 * mid
			if best is None or sc < best[0]: best = (sc, i, L)
	_, i, L = best
	pick = [i + int(round(t * L / 4.0)) for t in range(4)]
	for t, k in enumerate(pick): ims[k].save(os.path.join(d, "walk_%02d.png" % t))
	print(kind, "걷기 한 바퀴", i, "~", i + L - 1, "->", pick)


def run_loop(cid, seed=13, name="run"):
	"""달리기를 16장 뽑아 뒤쪽(이미 달리는 중)에서 처음과 끝이 이어지는 한 바퀴를 골라 run_00.. 으로 저장."""
	import numpy as np
	d = os.path.join(SRC, cid)
	raw = [os.path.join(d, "%sraw_%02d.png" % (name, k)) for k in range(16)]
	if not os.path.exists(raw[-1]):
		fr = _imgs(_post_job("/animate-with-text-v3", {"first_frame": _b64(padded_base(cid)), "action": ACTIONS[cid][name], "frame_count": 16, "no_background": True, "seed": seed}))
		if len(fr) == 17: fr = fr[1:]
		for k, f in enumerate(fr[:16]): f.save(raw[k])
	ims = [Image.open(p).convert("RGBA") for p in raw]
	m = [np.array(i)[..., 3] > 128 for i in ims]
	best = None
	for i in range(4, 12):
		for L in (8,):   # player.gd HD_ANIMS 가 8장 고정
			j = i + L
			if j > 15: continue
			dd = (m[i] ^ m[j]).sum() / max(1, m[i].sum())   # j 는 i 와 같은 자세여야 i..j-1 이 이어짐
			if best is None or dd < best[0]: best = (dd, i, L)
	_, i, L = best
	for f in os.listdir(d):
		if f.startswith(name + "_"): os.remove(os.path.join(d, f))
	for k in range(L): ims[i + k].save(os.path.join(d, "%s_%02d.png" % (name, k)))
	print(cid, "달리기 한 바퀴", i, "~", i + L - 1, "어긋남 %.2f" % best[0])


# ================================================================ NPC (main.gd NPCS)
# python3 tools/pixellab_hd.py npc [번호 ...]
# 시트: assets/sprites/hd/npc_<번호>.png, 96칸 4열 3행 (서기 4, 말하기 4, 웅크림 2), 발 y76 = 예전 48칸 2배와 같은 자리
N_FOOT_Y = 76
N_STYLE = ("dark gothic castle metroidvania pixel art human npc, side view facing right, full body, muted desaturated dark palette "
	"with warm rim light, crisp black outline, highly detailed, ")
NPCS = {
	"marta": ["gentle elderly nun in a black and white habit holding a wooden rosary", "talking kindly with small hand gestures"],
	"godwin": ["burly bald blacksmith with a thick grey beard, leather apron and a smithing hammer", "talking and gesturing with the hammer"],
	"finn": ["young boy in ragged brown peasant clothes with messy short hair", "talking excitedly, waving his arms"],
	"nina": ["apprentice mage girl in a blue robe and small pointed hat holding a spellbook", "talking while opening the spellbook"],
	"leo": ["hunter in a green hooded leather cloak with a bow on his back", "talking, pointing forward"],
	"haro": ["tired castle soldier in dented armor and a faded red tabard holding a spear", "talking, leaning on the spear"],
}


def gen_npc(nid):
	d = os.path.join(SRC, "npc", nid); os.makedirs(d, exist_ok=True)
	look, talk = NPCS[nid]
	bp = os.path.join(d, "base.png")
	if not os.path.exists(bp):
		pal = Image.open(os.path.join(SRC, "darkref.png")).convert("RGBA")
		body = {"description": N_STYLE + look, "image_size": {"width": 64, "height": 64}, "view": "side", "direction": "east",
			"outline": "single color black outline", "shading": "detailed shading", "detail": "highly detailed",
			"no_background": True, "seed": 51, "color_image": _b64(pal)}
		ims = _imgs(_req("POST", "/create-image-pixflux", body))
		ims[0].save(bp)
	base = _cell(Image.open(bp).convert("RGBA"), N_FOOT_Y)
	for name, act, n in (("idle", "calm breathing idle, slight sway", 4), ("talk", talk, 4), ("cower", "crouching down low and cowering in fear, hugging knees, trembling", 4)):
		if os.path.exists(os.path.join(d, "%s_%02d.png" % (name, n - 1))): continue
		fr = _imgs(_post_job("/animate-with-text-v3", {"first_frame": _b64(base), "action": act, "frame_count": n, "no_background": True, "seed": SEED[0]}))
		if len(fr) == n + 1: fr = fr[1:]
		for k, f in enumerate(fr[:n]): f.save(os.path.join(d, "%s_%02d.png" % (name, k)))
		print(nid, name, len(fr), "장")


def sheet_npc(nid):
	d = os.path.join(SRC, "npc", nid)
	base = _cell(Image.open(os.path.join(d, "base.png")).convert("RGBA"), N_FOOT_Y)
	def fr(name, k):
		p = os.path.join(d, "%s_%02d.png" % (name, k))
		if not os.path.exists(p): return base
		f = Image.open(p).convert("RGBA")
		f.paste((0, 0, 0, 0), (0, N_FOOT_Y + 3, FRAME, FRAME))
		return _lock(f, base)
	sh = Image.new("RGBA", (FRAME * 4, FRAME * 3))
	for k in range(4): sh.alpha_composite(fr("idle", k), (k * FRAME, 0))
	for k in range(4): sh.alpha_composite(fr("talk", k), (k * FRAME, FRAME))
	for i, k in enumerate((2, 3)): sh.alpha_composite(fr("cower", k), (i * FRAME, FRAME * 2))   # 다 웅크린 뒤 두 장
	os.makedirs(OUT, exist_ok=True)
	sh.save(os.path.join(OUT, "npc_%s.png" % nid))
	print("시트", nid)


RUN_FULL_ROW = 17   # player.gd HD_ANIMS "run_full" 과 같은 행


# 한 걸음이 4장이 아닌 캐릭터(리젤은 5장)의 달리기: 8장 줄에는 두 걸음이 다 안 들어가 중간에 끊긴다.
# 온전한 두 걸음을 17행부터 이어 붙이고, 1행에는 걸음마다 가운데 한 장씩 뺀 8장을 넣는다. sheet() 로 시트를 다시 만들면 다시 돌릴 것
def run_full(cid, first, n):
	from PIL.PngImagePlugin import PngInfo
	p = os.path.join(OUT, "player_%s.png" % cid)
	im = Image.open(p); tag = PngInfo()
	for k, v in im.info.items():
		if isinstance(v, str): tag.add_text(k, v)
	im = im.convert("RGBA")
	raw = [Image.open(os.path.join(SRC, cid, "runraw_%02d.png" % (first + i))).convert("RGBA") for i in range(n)]
	h = (RUN_FULL_ROW + (n + 7) // 8) * 96
	o = Image.new("RGBA", (768, h)); o.paste(im.crop((0, 0, 768, min(im.height, RUN_FULL_ROW * 96))), (0, 0))
	for i, f in enumerate(raw): o.paste(f, (i % 8 * 96, (RUN_FULL_ROW + i // 8) * 96))
	short = [f for i, f in enumerate(raw) if i % (n // 2) != 3] if n == 10 else raw[:8]
	for i, f in enumerate(short): o.paste(f, (i * 96, 96))
	o.save(p, pnginfo=tag)


if __name__ == "__main__":
	mode = sys.argv[1] if len(sys.argv) > 1 else "sheet"
	if mode in ("boss", "boss_sheet"):
		for b in (sys.argv[2:] or list(BOSSES)):
			if mode == "boss": gen_boss(b)
			sheet_boss(b)
		sys.exit()
	if mode in ("enemy", "enemy_sheet"):
		for k in (sys.argv[2:] or list(ENEMIES)):
			if mode == "enemy": gen_enemy(k)
			sheet_enemy(k)
		sys.exit()
	if mode in ("npc", "npc_sheet"):
		for k in (sys.argv[2:] or list(NPCS)):
			if mode == "npc": gen_npc(k)
			sheet_npc(k)
		sys.exit()
	if mode in ("walkloop", "bosswalk"):
		for k in sys.argv[2:]:
			walk_loop(k, boss=(mode == "bosswalk"))
			(sheet_boss if mode == "bosswalk" else sheet_enemy)(k)
		sys.exit()
	if mode == "unshadow":
		import glob
		for p in (sys.argv[2:] or sorted(glob.glob(os.path.join(OUT, "enemy_*.png")) + glob.glob(os.path.join(OUT, "boss_*.png")))):
			e = "enemy_" in os.path.basename(p)
			print(os.path.basename(p), unshadow(p, 96 if e else 192, E_FOOT_Y if e else 134))
		sys.exit()
	if mode == "herowalk":   # 보통 걷기 한 바퀴
		for cid in (sys.argv[2:] or list(ACTIONS)):
			run_loop(cid, 17, "walk"); sheet(cid)
		sys.exit()
	if mode == "runloop":   # runloop [시드] [캐릭터 ...]
		args = sys.argv[2:]
		seed = int(args.pop(0)) if args and args[0].isdigit() else 13
		for cid in (args or list(ACTIONS)):
			run_loop(cid, seed); sheet(cid)
		sys.exit()
	if mode == "runfull":   # runfull <캐릭터> <첫 장> <장 수>: 뽑아 둔 runraw 에서 온전한 두 걸음을 골라 시트 맨 아래에 붙인다
		run_full(sys.argv[2], int(sys.argv[3]), int(sys.argv[4])); sys.exit()
	if mode == "redo":   # redo <캐릭터> <동작> [시드]: 그 동작 프레임을 지우고 다시 뽑는다
		cid, name = sys.argv[2], sys.argv[3]
		for f in os.listdir(os.path.join(SRC, cid)):
			if f.startswith(name + "_"): os.remove(os.path.join(SRC, cid, f))
		SEED[0] = int(sys.argv[4]) if len(sys.argv) > 4 else 11
		gen(cid); sheet(cid); sys.exit()
	ids = sys.argv[2:] or list(ACTIONS)
	for cid in ids:
		(gen if mode == "gen" else sheet)(cid)


