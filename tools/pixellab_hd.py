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
from PIL import Image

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
	["jump", 8, 12, False],    # 앞 4장 오름, 뒤 4장 내림
	["attack", 8, 16, False],  # 게임이 공격 진행도에 맞춰 고름
	["hit", 4, 12, False],
	["dodge", 8, 16, True],
	["shoot", 4, 12, False],
]

# 캐릭터별 동작 설명 (모양이 아니라 움직임만 적는다)
ACTIONS = {
	"arden": {
		"idle": "calm breathing idle in a ready stance, sword held low, cape swaying slightly",
		"run": "sprinting fast in profile with long strides, knees lifting high, both feet off the ground mid-stride, arms pumping, cape streaming behind",
		"jump": "jumping: crouch, leap upward, tuck at the top, then fall down",
		"attack": "quick forward horizontal sword slash: wind up behind, swing the sword forward, follow through, recover",
		"hit": "struck hard in the chest: torso bends backward, head snaps back, staggers one step backward with the sword lowered, then recovers",
		"dodge": "tucks into a ball and does a full forward somersault roll along the ground, then springs back up",
		"shoot": "draw a short bow and shoot an arrow forward",
	},
	"borg": {
		"idle": "heavy breathing idle holding the double-bladed axe with both hands",
		"run": "heavy running forward, stomping strides, fur cloak bouncing",
		"jump": "heavy jump: crouch, leap up, then drop down",
		"attack": "powerful overhead two-handed axe chop: raise the axe high, slam it down in front, recover",
		"hit": "getting hit: stagger backward, then recover",
		"dodge": "forward shoulder roll along the ground",
		"shoot": "throw a hand axe forward with one arm",
	},
	"lisel": {
		"idle": "idle breathing, staff crystal glowing softly, hair and cape swaying",
		"run": "running forward lightly holding the staff, cape flowing",
		"jump": "light jump: crouch, float upward, then fall down",
		"attack": "swing the staff forward in a wide arc, crystal flashing",
		"hit": "getting hit: flinch backward, then recover",
		"dodge": "quick forward roll dodge",
		"shoot": "thrust the staff forward and cast a magic bolt",
	},
	"ian": {
		"idle": "low crouched guard stance breathing, daggers ready",
		"run": "fast low sprint forward, cloak fluttering",
		"jump": "agile jump: crouch, leap up with a flip, then fall down",
		"attack": "two quick dagger slashes forward, left then right",
		"hit": "getting hit: flinch backward, then recover",
		"dodge": "fast low forward roll",
		"shoot": "throw a dagger forward with a flick of the wrist",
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
		p = os.path.join(d, "jump_02.png")   # 점프 준비(웅크림) 그림
		src = Image.open(p).convert("RGBA") if os.path.exists(p) else base
		bb = src.getbbox(); body = src.crop(bb)
		s = 40.0 / max(body.width, body.height)   # 공처럼 작게 말기
		body = body.resize((max(1, int(body.width * s)), max(1, int(body.height * s))), Image.NEAREST)
		ball = Image.new("RGBA", (FRAME, FRAME))
		ball.alpha_composite(body, ((FRAME - body.width) // 2, FOOT_Y - body.height))
		pivot = (FRAME // 2, FOOT_Y - body.height // 2)
		for k in range(n):
			frames.append(_rot(ball, -360.0 * k / n, pivot))   # 시계 방향 = 앞으로 구름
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


def _pick(d, base, foot, cut, lo, hi):
	"""attack_lo..hi 중 기준 그림과 가장 덜 어긋난 두 장 (차례는 그대로)."""
	sc = []
	for k in range(lo, hi + 1):
		p = os.path.join(d, "attack_%02d.png" % k)
		if not os.path.exists(p): continue
		f = Image.open(p).convert("RGBA"); f.paste((0, 0, 0, 0), (0, foot + cut, f.width, f.height))
		sc.append((_dev(f, base), k))
	best = sorted(k for _, k in sorted(sc)[:2])
	return tuple(best) if len(best) == 2 else None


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
		hit_ = _pick(d, base, E_FOOT_Y, 3, 4, 7) or hit_
	for k in range(2): sh.alpha_composite(fr("attack", pre[k]), (k * FRAME, FRAME))      # 1행 예고
	for k in range(2): sh.alpha_composite(fr("attack", hit_[k]), (k * FRAME, FRAME * 2))  # 2행 공격
	bb = base.getbbox()
	hit = base.rotate(10, resample=Image.NEAREST, center=((bb[0] + bb[2]) // 2, E_FOOT_Y))   # 3행 맞음: 뒤로 젖힘
	sh.alpha_composite(hit, (0, FRAME * 3))
	os.makedirs(OUT, exist_ok=True)
	sh.save(os.path.join(OUT, "enemy_%s.png" % kind))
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
	hit_ = _pick(d, base, B_FOOT_Y, 4, 4, 7) or (5, 6)
	for i, k in enumerate(pre): sh.alpha_composite(fr("attack", k), (i * C, C * 2))
	for i, k in enumerate(hit_): sh.alpha_composite(fr("attack", k), (i * C, C * 3))
	os.makedirs(OUT, exist_ok=True)
	sh.save(os.path.join(OUT, "boss_%s.png" % bid))
	print("시트", bid)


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
	if mode == "redo":   # redo <캐릭터> <동작> [시드]: 그 동작 프레임을 지우고 다시 뽑는다
		cid, name = sys.argv[2], sys.argv[3]
		for f in os.listdir(os.path.join(SRC, cid)):
			if f.startswith(name + "_"): os.remove(os.path.join(SRC, cid, f))
		SEED[0] = int(sys.argv[4]) if len(sys.argv) > 4 else 11
		gen(cid); sheet(cid); sys.exit()
	ids = sys.argv[2:] or list(ACTIONS)
	for cid in ids:
		(gen if mode == "gen" else sheet)(cid)


