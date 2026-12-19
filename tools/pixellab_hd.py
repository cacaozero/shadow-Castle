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
		"run": "running forward fast, legs striding, cape flowing behind",
		"jump": "jumping: crouch, leap upward, tuck at the top, then fall down",
		"attack": "quick forward horizontal sword slash: wind up behind, swing the sword forward, follow through, recover",
		"hit": "getting hit: flinch backward, recoil, then recover",
		"dodge": "fast forward roll dodge along the ground",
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


def gen(cid):
	base = padded_base(cid)
	d = os.path.join(SRC, cid)
	for name, n, _fps, _loop in ANIMS:
		if os.path.exists(os.path.join(d, "%s_%02d.png" % (name, n - 1))):
			print(cid, name, "이미 있음"); continue
		body = {"first_frame": _b64(base), "action": ACTIONS[cid][name], "frame_count": n, "no_background": True, "seed": 7}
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


if __name__ == "__main__":
	mode = sys.argv[1] if len(sys.argv) > 1 else "sheet"
	ids = sys.argv[2:] or list(ACTIONS)
	for cid in ids:
		(gen if mode == "gen" else sheet)(cid)
