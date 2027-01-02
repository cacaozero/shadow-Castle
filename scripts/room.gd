extends Node2D
## 한 개의 방 (9단계): 문자열 지도에서 벽(충돌)과 그림을 만들고,
## 적/세이브/입구/보스/상자/조각/문/부술 수 있는 벽의 위치를 읽는다.

signal wall_broken(key: String)
signal prop_broken(pos: Vector2, kind: String, sub: String)   # 횃불/촛대/통/나무 상자가 부서짐 (main 이 하트·골드를 떨어뜨린다)

const TILE := 32
const VEIL_LAYER := 16        # 그림자 장막(Z)의 충돌 층. 대시 중인 플레이어만 통과한다 (player.gd 와 같은 값)
const PLATFORM_LAYER := 8      # 얇은 발판(= -)의 충돌 층. 플레이어/적의 collision_mask 에 들어 있고, 플레이어는 S+점프로 잠깐 빼서 내려간다
const PLATFORM_THICK := 12.0   # 얇은 발판 충돌 두께(px)

# 구역별 색 (1~8구역)
const PALETTES := [
	{"bg": Color(0.07, 0.05, 0.11), "pillar": Color(0.10, 0.08, 0.15), "tile": Color(0.20, 0.17, 0.26), "edge": Color(0.38, 0.32, 0.48), "line": Color(0.12, 0.10, 0.17)},
	{"bg": Color(0.10, 0.05, 0.07), "pillar": Color(0.15, 0.08, 0.10), "tile": Color(0.28, 0.17, 0.20), "edge": Color(0.50, 0.30, 0.34), "line": Color(0.16, 0.09, 0.11)},
	{"bg": Color(0.05, 0.08, 0.07), "pillar": Color(0.08, 0.12, 0.10), "tile": Color(0.18, 0.25, 0.22), "edge": Color(0.32, 0.45, 0.40), "line": Color(0.09, 0.14, 0.12)},
	{"bg": Color(0.09, 0.08, 0.04), "pillar": Color(0.13, 0.12, 0.06), "tile": Color(0.28, 0.25, 0.14), "edge": Color(0.50, 0.45, 0.25), "line": Color(0.15, 0.13, 0.07)},
	{"bg": Color(0.08, 0.05, 0.12), "pillar": Color(0.12, 0.08, 0.18), "tile": Color(0.24, 0.17, 0.32), "edge": Color(0.45, 0.32, 0.60), "line": Color(0.13, 0.09, 0.19)},
	{"bg": Color(0.06, 0.07, 0.09), "pillar": Color(0.09, 0.10, 0.13), "tile": Color(0.20, 0.22, 0.27), "edge": Color(0.35, 0.40, 0.48), "line": Color(0.10, 0.11, 0.14)},
	{"bg": Color(0.05, 0.07, 0.10), "pillar": Color(0.08, 0.10, 0.15), "tile": Color(0.17, 0.22, 0.30), "edge": Color(0.30, 0.42, 0.58), "line": Color(0.09, 0.12, 0.17)},
	{"bg": Color(0.04, 0.03, 0.07), "pillar": Color(0.07, 0.05, 0.11), "tile": Color(0.16, 0.12, 0.22), "edge": Color(0.34, 0.24, 0.48), "line": Color(0.08, 0.06, 0.12)},
]

# ---------------------------------------------------------------- 구역별 도트 그림 (tools/make_tiles.py 로 만든다)
# 벽 타일: assets/tiles/zone<N>.png (32px 칸, 0행 벽 무늬 8가지, 1행 윗면/아랫면/왼쪽/오른쪽 테두리)
# 배경: assets/bg/zone<N>_far.png (하늘·달·먼 성) 과 zone<N>_mid.png (성 안쪽 벽, 창은 투명). 2배로 키워 그린다
# 파일이 없으면 예전처럼 PALETTES 색 도형으로 그린다. 9구역 이상(새 구역)은 1~8구역 그림을 돌려 쓴다
const TILE_ART_DIR := "res://assets/tiles/"
const BG_ART_DIR := "res://assets/bg/"
const STATUE_DIR := "res://assets/sprites/"   # 휴식처 석상 도트 (tools/make_statues.py). 없으면 옛 도형
const STATUE_PIXEL := 2.0   # 석상 그림 1픽셀 = 화면 2픽셀
const ART_ZONES := 8
# 문 도트 아틀라스 (tools/make_tiles.py doors). 1배 그림 좌표 x STATUE_PIXEL(2배)로 그린다
# 방 사이 문 28x40, 보스·결투장 문 닫힘/열림, 마법 봉인 M, 잠긴 문 L, 능력 문이 열린 뒤 틀 (모두 16x64 = 칸 4개 높이)
const DOOR_ART := {"door": Rect2(0, 0, 28, 40), "gate": 28, "gate_open": 44, "seal_break": 60, "key": 76, "frame_open": 92}
const GATE_ART_H := 64
const WALL_PICK := [0, 1, 2, 3, 4, 0, 1, 2, 3, 4, 0, 1, 5, 6, 7, 2]   # 벽 무늬 고르기 (5~7 특별 무늬는 가끔)
const WALL_DEEP_MOD := Color(0.78, 0.78, 0.84)   # 사방이 벽인 깊은 칸은 조금 어둡게 (테두리 벽이 도드라지게)
const BG_FAR_SCROLL := 0.1    # 먼 배경이 카메라를 따라 움직이는 정도 (0 = 화면에 붙음, 1 = 벽과 같이 움직임)
const BG_MID_SCROLL := 0.5
# mid 배경 그림 위 촛대 자리 (그림 좌표, tools/make_tiles.py 가 출력하는 값과 같아야 한다)
const BG_ART_FX := {"cistern": [["drain_fall", Vector2(82, 208), Color(0.72, 0.85, 0.88, 0.85)]]}   # 방 전용 배경 -> [시트, mid 그림 좌표, 색]
const BG_FLAMES := {}   # 새 배경 v2(tools/hd_bg.py v2)는 그림 안에 횃불이 있어 불꽃 시트를 얹지 않는다. 얹으려면 {구역: [mid 그림 좌표(불꽃 밑동)]}
# 배경 불꽃 pixelfx 시트 (없는 구역은 candle). 부술 수 있는 촛대보다 작고 어둡게 그려서 배경인 걸 알 수 있게
const BG_FLAME_ID := {3: "bg_wisp", 5: "bg_arcane", 7: "bg_brazier"}
const BG_FLAME_SIZE := {"candle": 0.35, "bg_arcane": 0.35, "bg_wisp": 0.3, "bg_brazier": 0.4}
const BG_FLAME_GLOW := {"candle": Color(1.0, 0.7, 0.35), "bg_arcane": Color(0.7, 0.45, 1.0), "bg_wisp": Color(0.45, 1.0, 0.55), "bg_brazier": Color(1.0, 0.55, 0.2)}
static var _art_cache: Dictionary = {}
var _wall_tex: Texture2D = null
var _door_tex: Texture2D = null    # 구역별 문 도트 (assets/tiles/door_zone<N>.png). 없으면 옛 도형
var _gates_ready: bool = false     # 방을 처음 만들 때 문을 닫는 건 이펙트 없이
var _wall_art: Dictionary = {}     # 칸 -> [무늬, 윗면, 아랫면, 왼쪽, 오른쪽, 깊은 칸] (벽이 부서지거나 드러나면 비운다)
var _bg_ready: bool = false

var room_id: String = ""
var display_name: String = ""
var map: Array = []
var exits: Dictionary = {}
# 구역별 몬스터: pool = 일반 적 (E 순서대로 돌아가며 나온다, 정예 e 는 마지막 종류), ranged = 궁수 자리(a)에 나오는 적
const ZONE_ENEMIES := {
	1: {"pool": ["grunt"], "ranged": "archer"},                                   # 성문: 저주받은 병사
	2: {"pool": ["soldier", "thief", "thief"], "ranged": "knifer"},               # 도적(암행대)
	3: {"pool": ["skeleton", "ghoul", "skeleton"], "ranged": "bonethrower"},      # 언데드 묘지
	4: {"pool": ["automaton", "automaton", "sentinel"], "ranged": "turret"},      # 기계 시계탑
	5: {"pool": ["spellblade", "acolyte", "spellblade"], "ranged": "mage"},       # 마법 도서관
	6: {"pool": ["guard", "prisoner", "guard"], "ranged": "crossbow"},            # 감옥
	7: {"pool": ["gargoyle", "imp", "imp"], "ranged": "firedrake"},               # 용의 둥지
	8: {"pool": ["shade", "spellblade", "shade"], "ranged": "mage"},              # 왕좌
}

var zone: int = 1
var boss_id: String = ""
var intro: Array = []            # 처음 들어왔을 때 나오는 대화
var unlock_char: String = ""     # 대화가 끝나면 동료로 합류하는 캐릭터
var enemy_variant: String = "grunt"
var _pool: Array = []            # E 자리 적 목록 (방 데이터 "pool" 이 있으면 그것, 없으면 구역 기본)
var _ranged_kind: String = ""    # a 자리 적 (방 데이터 "ranged")
var _elite_kind: String = ""     # e 자리 정예 (방 데이터 "elite", 없으면 pool 의 마지막)
var width_px: float = 0.0
var height_px: float = 0.0
var enemy_spawns: Array = []     # {pos, variant, elite}
var save_stands: Array = []
var warp_stands: Array = []      # 워프 석상 위치
var door_stands: Dictionary = {} # 문 번호 -> 서는 위치
var door_dest: Dictionary = {}   # 문 번호 -> {to, at, dir}
var well_open: bool = false      # 숨겨진 진보스: 옛 우물 봉인이 풀렸는지 (main.gd 가 정한다. 문 정보에 "well": true 인 문을 우물로 그린다)
var hints: Array = []            # 튜토리얼 안내문 [칸x, 칸y, "글"] 또는 [칸x, 칸y, "능력이 없을 때 글", 능력id, "능력이 있을 때 글"]
var hook_points: Array = []      # 갈고리 고리(o) 칸 가운데 (방 좌표). 갈고리 사슬 능력으로 매달린다 (player.gd "갈고리 사슬")
var veil_tiles: Array = []       # 그림자 장막(Z) 칸: 대시(회피 중 대시 능력)로만 지나갈 수 있다
var kind: String = ""            # "hub" (세이브 석상 + 워프 석상 방) / "" (일반)
var _t: float = 0.0
var _enemy_counter: int = 0
var boss_spawn: Vector2 = Vector2.INF
var pickup_spawns: Array = []    # 오브/상자/조각 {kind, id, pos, key}
var gate_tiles: Dictionary = {"left": [], "right": []}
var gate_closed: Dictionary = {"left": false, "right": false}
var ability_tiles: Dictionary = {"seal_break": [], "key": []}
var ability_open: Dictionary = {"seal_break": false, "key": false}
var breakable_tiles: Array = []
var broken_keys: Dictionary = {}   # 이미 부순 벽 (main이 add_child 전에 넣어 준다)
var abilities: Dictionary = {}     # 파티가 얻은 능력 (main이 add_child 전에 넣어 준다)

var _entries: Dictionary = {}
var _gate_shapes: Dictionary = {"left": [], "right": []}
var _ability_shapes: Dictionary = {"seal_break": [], "key": []}
var _boss_cleared: bool = false
var _chest_items: Array = []
var _chest_count: int = 0
var _secret_items: Array = []     # 숨겨진 상자(T)에서 나오는 아이템 ("secrets" 목록 순서대로)
var _secret_count: int = 0
var _kneel_items: Array = []      # 기도 자리 상자(h) 아이템 (방 키 "kneel")
var _kneel_count: int = 0
var _purge_items: Array = []      # 전멸 상자(t) 아이템 (방 키 "purge")
var _purge_count: int = 0
var platform_runs: Array = []     # 얇은 발판 줄 {r, c0, c1, rail}
var stair_chains: Array = []      # 계단 {dir(1=오른쪽으로 올라감, -1=왼쪽), lo(아래 끝), hi(위 끝), steps:[Vector2i]}
var fake_tiles: Dictionary = {}   # 가짜 벽 칸 Vector2i -> 드러났는지(bool)
var _cover_tiles: Dictionary = {}  # 숨은 상자(T)가 든 막힌 구멍 칸: 드러나기 전에는 벽으로 덮어 그린다 (fake_tiles 에도 들어 있다)
var _broken_tiles: Dictionary = {} # 이미 부서진 숨은 벽 칸
var _secret_walls: Dictionary = {} # 아직 안 열린 숨은 벽 칸 Vector2i -> Breakable
var _cover_node: FakeCover = null     # 아직 안 드러난 가짜 벽/구멍을 맨 위에 덮어 그리는 노드 (상자·사람이 비쳐 보이지 않게)
const SECRET_POCKET_MAX := 24      # 이보다 큰 빈 공간은 숨은 구멍으로 보지 않는다
# 숨은 벽 종류 (지도 문자 -> 누가 여는지). 모두 보통 벽과 똑같이 보이고, 여는 캐릭터가 가까이 오면 작은 표시가 드러난다
#   b 보르크: 무거운 근접 공격(breaker)으로 두 번 쳐서 부순다      x 누구나: 아무 공격(근접·원거리)으로 두 번 쳐서 부순다
#   O 아르덴: 아르덴이 쏜 화살(원거리)로 숨은 과녁을 맞히면 열린다   R 리젤: 리젤의 마법탄이 닿으면 봉인 룬이 풀린다
#   Y 이안: 이안이 붙어 서서 E(상호작용)를 누르면 숨은 손잡이를 당겨 열린다
const SECRET_WALLS := {"b": "borg", "x": "any", "O": "arden", "R": "lisel", "Y": "ian", "n": "hook", "j": "plunge"}   # n = 사슬 셔터 (옆 고리에 갈고리를 걸면 열림)
#   j 금 간 바닥 (2026-12-18): 누구나, 공중에서 S+공격(내려찍기)으로 위에서 내리찍으면 한 번에 무너진다. 아래 숨은 구멍으로 떨어진다
# ---- 조건으로 나타나는 숨은 상자 (2026-12-18, 지도 문자 + 방 키 목록. 세이브 키 "방:h0", "방:t0" 은 T 번호와 따로 센다)
#   h 기도 자리: 상자가 보이지 않는다. 바닥의 희미한 기도 문양 위에서 S(아래)를 누른 채 KNEEL_TIME 초 웅크리면 나타난다. 아이템은 방 키 "kneel" 목록
#   t 전멸 상자: 이 방의 적을 모두 쓰러뜨리면 그 자리에 나타난다. 아이템은 방 키 "purge" 목록
const KNEEL_TIME := 1.6
const KNEEL_REACH := 30.0      # 문양 가운데에서 이만큼(px) 안에 서 있어야 한다
const KNEEL_GLOW := 150.0      # 이만큼 가까우면 문양이 희미하게 빛난다
signal secret_appear(kind: String, id: String, pos: Vector2, key: String)   # 조건 상자가 나타남 (main 이 상자를 놓는다)
var collected_keys: Dictionary = {}   # 이미 연 상자 키 (main 이 add_child 전에 넣어 준다. main 의 사전이라 읽기만 한다)
var _kneel_spots: Array = []    # {tile, pos(상자 자리), id, key, t(웅크린 시간), mark(SecretMark)}
var _purge_spots: Array = []    # {pos, id, key}
var _purge_seen: bool = false   # 이 방에 적이 한 번이라도 있었는지 (적은 방이 만들어진 뒤에 놓인다)
var _purge_wait: float = 0.0
const HOOK_PULL_REACH := 132.0   # 갈고리를 건 고리에서 이만큼(px) 안의 사슬 셔터(n)가 열린다
const SECRET_SENSE := 136.0    # 여는 캐릭터가 이만큼(px) 가까이 오면 표시가 보인다
var _shard_count: int = 0

# ---------------------------------------------------------------- 결투장 (방 데이터 "arena": true, 8구역 근위대의 결투장)
# 파티가 방 안쪽(가장자리에서 ARENA_MARGIN 칸)으로 들어오면 양쪽 문(g, G)이 쇠창살로 닫히고,
# 이 방의 적을 모두 쓰러뜨리면 다시 열린다. 한 번 이기면 게임을 끌 때까지 열린 채로 둔다 (적은 방에 다시 오면 되살아난다)
const ARENA_MARGIN := 6
static var _arena_won: Dictionary = {}
var arena: bool = false
var dark: bool = false        # 어두운 방 (방 키 "dark": true): 불빛 반경 안만 보인다
var bg_art: String = ""       # 방 키 "bg": 이 방만 쓰는 배경 그림 이름 (assets/bg/<이름>_far.png / _mid.png, 없으면 구역 배경)
var _arena_state: int = 0     # 0 기다림, 1 싸우는 중, 2 끝남
var _arena_bgm: String = ""   # 싸움이 끝나면 돌아갈 방 곡

# ---------------------------------------------------------------- 부술 수 있는 장식 (횃불·촛대·통·나무 상자)
# 지도를 고치지 않고 방마다 자동으로 놓는다 (방 이름으로 정한 난수라서 매번 같은 자리).
# 부수면 하트/골드가 떨어지고, 방에 다시 들어오면 되살아난다.
# 이 방들의 첫 번째 횃불은 서브웨폰을 한 번 떨어뜨린다 (main 이 "방:sub" 키로 기억)
const SUB_ROOMS := {"tut2": "dagger", "hall1": "axe", "cata1": "holy_water", "clock1": "cross", "aq2": "shield", "lib2": "tome", "bar2": "stopwatch"}
const PROP_KINDS := ["torch", "torch", "candle", "candle", "barrel", "crate"]
var prop_spots: Array = []   # {pos(바닥 가운데), kind, sub}
var decor_avoid: Array = []   # main 이 넣는 꾸밈을 두지 않을 칸 [x, y] (일기장·시련 제단·룬·NPC)
var decor_spots: Array = []   # 놓인 꾸밈 {name, cell, solid} (시험·디버그용)
var sub_taken: bool = false  # 이 방의 서브웨폰을 이미 주웠는지 (main 이 add_child 전에 넣어 준다)


func setup(id: String, data: Dictionary, cleared: bool = false) -> void:
	_boss_cleared = cleared
	room_id = id
	display_name = data["name"]
	map = data["map"]
	exits = data["exits"]
	zone = data.get("zone", 1)
	kind = data.get("kind", "")
	door_dest = data.get("doors", {})
	hints = data.get("hints", [])
	boss_id = data.get("boss", "")
	intro = data.get("intro", [])
	unlock_char = data.get("unlock", "")
	enemy_variant = data.get("enemy", "grunt")
	_chest_items = data.get("chests", [])
	_secret_items = data.get("secrets", [])
	_kneel_items = data.get("kneel", [])
	_purge_items = data.get("purge", [])
	arena = bool(data.get("arena", false))
	dark = bool(data.get("dark", false))
	bg_art = String(data.get("bg", ""))
	_arena_state = 2 if _arena_won.has(id) else 0
	_arena_bgm = bgm_for_room(data)
	var zinfo: Dictionary = ZONE_ENEMIES.get(zone, ZONE_ENEMIES[1])
	var zpool: Array = zinfo["pool"]
	enemy_variant = String(zpool[1]) if zpool.size() > 1 else String(zpool[0])   # 보스가 부르는 졸개
	_pool = data.get("pool", zpool)
	_ranged_kind = String(data.get("ranged", zinfo["ranged"]))
	_elite_kind = String(data.get("elite", String(_pool[_pool.size() - 1])))
	if data.has("minion"):
		enemy_variant = String(data["minion"])   # 보스가 부르는 졸개를 방에서 정한다 (흑기사 단장: 방패병)


func _ready() -> void:
	var rows := map.size()
	var cols: int = (map[0] as String).length()
	width_px = float(cols * TILE)
	height_px = float(rows * TILE)
	_parse()
	_setup_art()
	_build_collision()
	_build_platforms()
	_build_stairs()
	_build_gates()
	_build_veils()
	_build_breakables()
	_cover_secret_pockets()
	_place_props()
	_build_traps()   # 함정: 가시 ^, 떨어지는 천장 K, 움직이는 발판 m/k, 독 늪 ~
	_build_cond_secrets()   # 조건 상자: 기도 자리 h, 전멸 상자 t
	_build_hooks()   # 갈고리 고리 o
	_build_decor()   # 방 꾸밈: 부서진 기둥·석상·잔해, 올라설 수 있는 장애물, 샹들리에·깃발·철창 ("방 꾸밈" 구역)
	_place_hub_fx()   # 휴식처 석상의 빛 (세이브 구슬, 워프 포털, pixelfx)
	if dark:
		_build_darkness()   # 어두운 방: 불빛 반경 밖을 덮는 어둠 + 등불
	set_ability_gates(abilities)
	queue_redraw()


func get_entry(key: String) -> Vector2:
	return _entries.get(key, _entries.get("P", Vector2(64, 64)))


func _parse() -> void:
	for r in range(map.size()):
		var line: String = map[r]
		for c in range(line.length()):
			var ch: String = line[c]
			var stand := Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 28.0)
			var foot := Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 20.0)
			var center := Vector2(c * TILE + TILE / 2.0, r * TILE + TILE / 2.0)
			match ch:
				"P":
					_entries["P"] = stand
				"l":
					_entries["l"] = stand
				"r":
					_entries["r"] = stand
				"E":
					enemy_spawns.append({"pos": foot, "variant": String(_pool[_enemy_counter % _pool.size()]), "elite": false})
					_enemy_counter += 1
				"e":
					enemy_spawns.append({"pos": foot, "variant": _elite_kind, "elite": true})
				"a":
					enemy_spawns.append({"pos": foot, "variant": _ranged_kind, "elite": false})
				"S":
					save_stands.append(stand)
				"W":
					warp_stands.append(stand)
				"1", "2", "3", "4", "5", "6", "7", "8", "9":
					door_stands[ch] = stand
					_entries["d" + ch] = stand
				"B":
					boss_spawn = Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 36.0)
				"g":
					gate_tiles["left"].append(Vector2i(c, r))
				"G":
					gate_tiles["right"].append(Vector2i(c, r))
				"M":
					ability_tiles["seal_break"].append(Vector2i(c, r))
				"L":
					ability_tiles["key"].append(Vector2i(c, r))
				"Z":
					veil_tiles.append(Vector2i(c, r))
				"b", "x", "O", "R", "Y", "n", "j":
					# 숨은 벽: 세이브 기록 키는 종류와 상관없이 b 를 쓴다 (main.gd 지도 정보와 같은 형식)
					var key := "%s:b%d_%d" % [room_id, c, r]
					if not broken_keys.has(key):
						breakable_tiles.append({"tile": Vector2i(c, r), "key": key, "need": String(SECRET_WALLS[ch])})
					else:
						_broken_tiles[Vector2i(c, r)] = true
				"D":
					pickup_spawns.append({"kind": "ability", "id": "dash", "pos": center, "key": "%s:D" % room_id})
				"J":
					pickup_spawns.append({"kind": "ability", "id": "double_jump", "pos": center, "key": "%s:J" % room_id})
				"U":
					pickup_spawns.append({"kind": "ability", "id": "wall_climb", "pos": center, "key": "%s:U" % room_id})
				"V":
					pickup_spawns.append({"kind": "ability", "id": "slide", "pos": center, "key": "%s:V" % room_id})
				"N":
					pickup_spawns.append({"kind": "ability", "id": "dive", "pos": center, "key": "%s:N" % room_id})
				"Q":
					pickup_spawns.append({"kind": "ability", "id": "grapple", "pos": center, "key": "%s:Q" % room_id})
				"o":
					hook_points.append(center)
				"H":
					pickup_spawns.append({"kind": "shard", "id": "shard", "pos": Vector2(center.x, center.y + 4.0),
						"key": "%s:H%d" % [room_id, _shard_count]})
					_shard_count += 1
				"f":
					fake_tiles[Vector2i(c, r)] = false
				"T":
					# 숨겨진 상자: 일반 상자와 따로 세어서 기존 상자 번호(세이브 기록)가 바뀌지 않게 한다
					if _secret_count < _secret_items.size():
						pickup_spawns.append({"kind": _chest_kind(String(_secret_items[_secret_count])), "id": _secret_items[_secret_count],
							"pos": Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 14.0),
							"key": "%s:T%d" % [room_id, _secret_count]})
					_secret_count += 1
				"h":
					var kitems: Array = _kneel_items
					if _kneel_count < kitems.size():
						_kneel_spots.append({"tile": Vector2i(c, r), "id": String(kitems[_kneel_count]),
							"pos": Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 14.0), "key": "%s:h%d" % [room_id, _kneel_count], "t": 0.0})
					_kneel_count += 1
				"t":
					var pitems: Array = _purge_items
					if _purge_count < pitems.size():
						_purge_spots.append({"id": String(pitems[_purge_count]),
							"pos": Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 14.0), "key": "%s:t%d" % [room_id, _purge_count]})
					_purge_count += 1
				"C":
					if _chest_count < _chest_items.size():
						pickup_spawns.append({"kind": _chest_kind(String(_chest_items[_chest_count])), "id": _chest_items[_chest_count],
							"pos": Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE - 14.0),
							"key": "%s:C%d" % [room_id, _chest_count]})
					_chest_count += 1


# 상자 목록의 번호가 hp_up / mp_up 이면 상자 대신 떠 있는 결정(최대 체력/마나 증가)으로 놓는다
func _chest_kind(id: String) -> String:
	return "maxup" if id == "hp_up" or id == "mp_up" else "chest"


# 같은 모양으로 이어진 벽 칸을 큰 직사각형 하나로 합쳐서 충돌체를 만든다
func _build_collision() -> void:
	var rows := map.size()
	var cols: int = (map[0] as String).length()
	var open: Dictionary = {}
	for r in range(rows + 1):
		var current_keys: Array = []
		if r < rows:
			var line: String = map[r]
			var c := 0
			while c < cols:
				if line[c] == "#":
					var start := c
					while c < cols and line[c] == "#":
						c += 1
					var key := "%d:%d" % [start, c - start]
					current_keys.append(key)
					if not open.has(key):
						open[key] = r
				else:
					c += 1
		for key in open.keys():
			if not current_keys.has(key):
				var parts: PackedStringArray = (key as String).split(":")
				var sx := int(parts[0])
				var sl := int(parts[1])
				var sr: int = open[key]
				_add_block(Rect2(sx * TILE, sr * TILE, sl * TILE, (r - sr) * TILE))
				open.erase(key)


# 얇은 발판(= 난간 발판 -): 가로로 이어진 칸을 하나로 합쳐 한쪽 방향 충돌체를 만든다.
# 아래에서는 점프로 통과하고 위에서는 밟을 수 있다. 플레이어는 S+점프로 잠깐 충돌을 꺼서 아래로 내려간다.
func _build_platforms() -> void:
	for r in range(map.size()):
		var line: String = map[r]
		var c := 0
		while c < line.length():
			var ch: String = line[c]
			if ch == "=" or ch == "-":
				var start := c
				var rail := false
				while c < line.length() and (line[c] == "=" or line[c] == "-"):
					if line[c] == "-":
						rail = true
					c += 1
				platform_runs.append({"r": r, "c0": start, "c1": c - 1, "rail": rail})
				var body := StaticBody2D.new()
				body.collision_layer = PLATFORM_LAYER
				body.collision_mask = 0
				body.position = Vector2((start + c) * TILE / 2.0, r * TILE + PLATFORM_THICK / 2.0)
				var shape := CollisionShape2D.new()
				var box := RectangleShape2D.new()
				box.size = Vector2((c - start) * TILE, PLATFORM_THICK)
				shape.shape = box
				shape.one_way_collision = true
				shape.one_way_collision_margin = 6.0
				body.add_child(shape)
				add_child(body)
			else:
				c += 1


func _map_ch(r: int, c: int) -> String:
	if r < 0 or r >= map.size():
		return "#"
	var line: String = map[r]
	if c < 0 or c >= line.length():
		return "#"
	return line[c]


# 계단(/ 와 \): 비스듬히 이어진 칸을 한 줄로 묶어 45도 경사면 하나를 만든다.
# 맨 아래 칸의 바닥 높이에서 시작해 맨 위 칸의 윗변까지 올라간다 (위쪽 끝 오른쪽/왼쪽 칸에 벽이나 발판을 두면 층계참).
# 2026-12-18: 예전의 쐐기(단단한 벽)는 길을 막아서, 한쪽 방향 경사면(계단 층 STAIR_LAYER)으로 바꿨다.
#   플레이어만 밟는다 (player.gd _update_stair_mask 가 이 층을 켜고 끈다. 적은 계단 밑으로 지나다닌다):
#   - 계단 아래 끝에서 W(위)를 누르면 올라탄다. 누르지 않으면 계단 밑으로 그냥 걸어 지나간다
#   - 위 끝 층계참에서 걸어 나가면 저절로 타고 내려온다. 위에서 떨어지면 계단에 내려선다. 아래에서 점프하면 뚫고 올라온다
#   - S+점프로 발판처럼 아래로 내려간다
#   충돌 방향은 경사면에 수직(모양을 경사만큼 돌려서)이라 45도에서도 정확히 걸린다.
const STAIR_LAYER := 32       # 계단 충돌 층 (player.gd 와 같은 값)
const STAIR_THICK := 10.0     # 계단 경사면 충돌 두께(px)
const STAIR_FOOT := 6.0       # 아래쪽 끝을 바닥 속으로 조금 더 늘려 턱이 생기지 않게
func _build_stairs() -> void:
	for r in range(map.size()):
		var line: String = map[r]
		for c in range(line.length()):
			var ch: String = line[c]
			if ch != "/" and ch != "\\":
				continue
			var d: int = 1 if ch == "/" else -1
			if _map_ch(r + 1, c - d) == ch:
				continue   # 맨 아래 칸에서만 시작한다
			var steps: Array = []
			var rr := r
			var cc := c
			while _map_ch(rr, cc) == ch:
				steps.append(Vector2i(cc, rr))
				rr -= 1
				cc += d
			var n: int = steps.size()
			var base_y: float = float((r + 1) * TILE)
			var top_y: float = float((r - n + 1) * TILE)
			var x0: float = float(c * TILE) if d == 1 else float((c + 1) * TILE)
			var x1: float = x0 + float(d * n * TILE)
			var lo := Vector2(x0, base_y)
			var hi := Vector2(x1, top_y)
			stair_chains.append({"dir": d, "lo": lo, "hi": hi, "steps": steps})
			# 경사면을 따라 놓은 얇은 직사각형 (윗면 = 경사선)
			var along: Vector2 = (hi - lo).normalized()
			var up_n := Vector2(along.y, -along.x) if d == 1 else Vector2(-along.y, along.x)   # 경사면 위쪽 법선
			if up_n.y > 0.0:
				up_n = -up_n
			var lo_ext: Vector2 = lo - along * STAIR_FOOT
			var length: float = lo_ext.distance_to(hi)
			var mid: Vector2 = (lo_ext + hi) * 0.5 - up_n * (STAIR_THICK * 0.5)
			var body := StaticBody2D.new()
			body.collision_layer = STAIR_LAYER
			body.collision_mask = 0
			body.position = mid
			body.rotation = along.angle() if d == 1 else (-along).angle()   # 직사각형 아래(+y)가 경사면 안쪽을 보게
			var shape := CollisionShape2D.new()
			var box := RectangleShape2D.new()
			box.size = Vector2(length, STAIR_THICK)
			shape.shape = box
			shape.one_way_collision = true
			shape.one_way_collision_margin = 10.0
			body.add_child(shape)
			add_child(body)


# 문(g, G)과 능력 문(M, L)에 충돌체를 만들어 두고, 켜고 끄는 방식으로 열고 닫는다
func _build_gates() -> void:
	for side in ["left", "right"]:
		for t in gate_tiles[side]:
			_gate_shapes[side].append(_make_gate_shape(t))
	# 오른쪽 문은 보스를 쓰러뜨리기 전까지 닫혀 있다
	var right_closed: bool = gate_tiles["right"].size() > 0 and not _boss_cleared and not arena   # 결투장 문은 싸움이 시작될 때 닫힌다
	set_gate("right", right_closed)
	set_gate("left", false)
	for ab in ["seal_break", "key"]:
		for t in ability_tiles[ab]:
			_ability_shapes[ab].append(_make_gate_shape(t))
	_gates_ready = true


func _make_gate_shape(t: Vector2i) -> CollisionShape2D:
	var body := StaticBody2D.new()
	body.position = Vector2(t.x * TILE + TILE / 2.0, t.y * TILE + TILE / 2.0)
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(TILE, TILE)
	shape.shape = box
	shape.disabled = true
	body.add_child(shape)
	add_child(body)
	return shape


func set_gate(side: String, closed: bool) -> void:
	var was: bool = bool(gate_closed.get(side, false))
	gate_closed[side] = closed
	if _gates_ready and was != closed:
		_gate_fx(side, closed)
	for s in _gate_shapes[side]:
		s.set_deferred("disabled", not closed)
	queue_redraw()


# 보스·결투장 문이 닫히거나 열릴 때: 쇠창살이 쾅 내려오는 먼지와 불똥 / 걷히며 떨어지는 돌가루 (pixelfx impacts/gate-slam)
func _gate_fx(side: String, closed: bool) -> void:
	var tiles: Array = gate_tiles.get(side, [])
	if tiles.is_empty() or not is_inside_tree():
		return
	var bottom: Vector2i = tiles[0]
	for t in tiles:
		if t.y > bottom.y:
			bottom = t
	var foot := Vector2(bottom.x * TILE + TILE / 2.0, (bottom.y + 1) * TILE)
	fx_spawn_at(self, "gate_slam" if closed else "gate_rise", to_global(foot), false, 1.0)
	sfx("door", 0.6 if closed else 0.8, -2.0)


# 문 칸들을 세로 줄로 묶는다: [[위 칸, ..., 아래 칸], ...]
func _gate_columns(tiles: Array) -> Array:
	var set_: Dictionary = {}
	for t in tiles:
		set_[t] = true
	var cols: Array = []
	for t in tiles:
		if set_.has(Vector2i(t.x, t.y - 1)):
			continue   # 맨 위 칸에서만 줄을 시작한다
		var col: Array = []
		var cur: Vector2i = t
		while set_.has(cur):
			col.append(cur)
			cur = Vector2i(cur.x, cur.y + 1)
		cols.append(col)
	return cols


# 문 도트 한 줄(세로로 이어진 칸들)을 그린다. 4칸이면 그림 그대로, 아니면 위·가운데(되풀이)·아래로 잘라 붙인다
func _draw_gate_art(col: Array, src_x: int, mod: Color) -> void:
	var n: int = col.size()
	for i in range(n):
		var t: Vector2i = col[i]
		var sy: int = 16 + ((i - 1) % 2) * 16
		if i == 0:
			sy = 0
		elif i == n - 1:
			sy = GATE_ART_H - 16
		var src := Rect2(float(src_x) * STATUE_PIXEL, float(sy) * STATUE_PIXEL, TILE, TILE)
		draw_texture_rect_region(_door_tex, Rect2(t.x * TILE, t.y * TILE, TILE, TILE), src, mod)


# 그림자 장막: 따로 된 충돌 층(VEIL_LAYER)에 둔다. 플레이어는 대시하는 동안 이 층을 빼서 지나가고, 적은 늘 막힌다
func _build_veils() -> void:
	for t in veil_tiles:
		var body := StaticBody2D.new()
		body.collision_layer = VEIL_LAYER
		body.collision_mask = 0
		body.position = Vector2(t.x * TILE + TILE / 2.0, t.y * TILE + TILE / 2.0)
		body.add_to_group("shadow_veil")
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(TILE, TILE)
		shape.shape = box
		body.add_child(shape)
		add_child(body)


# 결투장: 파티가 안쪽으로 들어오면 문을 닫고, 적이 모두 쓰러지면 연다
func _update_arena() -> void:
	if _arena_state == 0:
		if _arena_foes() == 0:
			return   # 적이 아직 생기기 전이면 기다린다
		var lo: float = float(ARENA_MARGIN * TILE)
		var hi: float = width_px - float(ARENA_MARGIN * TILE)
		for p in get_tree().get_nodes_in_group("players"):
			var lp: Vector2 = to_local((p as Node2D).global_position)
			if lp.x > lo and lp.x < hi:
				_arena_seal(true)
				return
	elif _arena_state == 1:
		if _arena_foes() == 0:
			_arena_seal(false)


# 이 방에 남은 적 수 (쓰러져 사라지는 중인 적은 뺀다)
func _arena_foes() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.get_parent() == self and not e.is_queued_for_deletion():
			n += 1
	return n


func _arena_seal(closed: bool) -> void:
	_arena_state = 1 if closed else 2
	if not closed:
		_arena_won[room_id] = true
	for side in ["left", "right"]:
		set_gate(side, closed)
		var tiles: Array = gate_tiles[side]
		if tiles.is_empty():
			continue
		var bottom: Vector2i = tiles[0]
		for t in tiles:
			if t.y > bottom.y:
				bottom = t
		var foot := Vector2(bottom.x * TILE + TILE / 2.0, (bottom.y + 1) * TILE)
		if closed:
			fx_spawn_at(self, "arena_seal", to_global(foot), false, 0.6)   # 문 앞에 그림자 마법진과 빛기둥 (pixelfx)
		# 열릴 때는 set_gate 가 창살이 걷히는 이펙트(gate_rise)를 띄운다
	var game = get_parent()
	if closed:
		sfx("boss_roar", 0.8)
		bgm("boss", 0.6)
		if game != null and game.has_method("_show_message"):
			game._show_message("왕실 근위대가 길을 막는다! 모두 쓰러뜨려라!")
	else:
		sfx("wall_break")
		bgm(_arena_bgm, 2.0)
		if game != null and game.has_method("_show_message"):
			game._show_message("결투장의 문이 열렸다")


# ---------------------------------------------------------------- 어두운 방 (방 키 "dark": true, 2026-12-16)
# 방 전체를 어둠(셰이더)으로 덮고, 불빛 반경 안만 뚫어 보여 준다. 불빛: 캐릭터마다 하나(등불 장비면 넓어짐),
# 벽 횃불·촛대(부수면 꺼짐). 등불 = 장신구(귀걸이 칸) ITEMS 키 "light" 1~3 (player.gd lantern_level).
# 어둠은 2px 도트 단위로, 밝기 5단계 + 바이어 디더라서 도트 그림과 어울린다.
const DARK_Z := 40              # 어둠 층 (캐릭터·적·이펙트 위, HUD 아래)
const DARK_ALPHA := 0.96        # 불빛 밖 어둠의 진하기 (1 = 완전히 깜깜)
const DARK_BASE := 120.0        # 등불 없는 캐릭터의 불빛 반경(px)
const DARK_STEP := 60.0         # 등불 단계마다 늘어나는 반경 (1단계 180, 2단계 240, 3단계 300)
const DARK_TORCH := 110.0       # 벽 횃불 불빛 반경
const DARK_CANDLE := 70.0       # 촛대 불빛 반경
const DARK_MAX_LIGHTS := 16
const DARK_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 lights[16];
uniform int light_count = 0;
uniform float dark_alpha = 0.9;
uniform vec3 dark_col : source_color = vec3(0.02, 0.015, 0.035);
varying vec2 lp;
void vertex() {
	lp = VERTEX;
}
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}
float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}
void fragment() {
	vec2 cell = floor(lp / 2.0);
	vec2 pc = cell * 2.0 + 1.0;
	float lit = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= light_count) {
			break;
		}
		vec4 L = lights[i];
		float d = length(pc - L.xy) / max(L.z, 1.0);
		float k = clamp(1.0 - d, 0.0, 1.0);
		k = k * k * (3.0 - 2.0 * k);
		lit = max(lit, min(1.0, k * 1.35) * L.w);
	}
	float q = lit * 5.0;
	float lo = floor(q);
	float stepped = (lo + ((q - lo) > bayer4(cell) ? 1.0 : 0.0)) / 5.0;
	COLOR = vec4(dark_col, dark_alpha * (1.0 - clamp(stepped, 0.0, 1.0)));
}
"""
var _dark_node: Node2D = null       # 어둠을 그리는 노드 (방 크기 사각형 하나 + 셰이더)
var _dark_mat: ShaderMaterial = null
var _lantern_root: Node2D = null    # 손에 든 등불 그림 (어둠 위에 그린다)
var _lanterns: Dictionary = {}      # 플레이어 인스턴스 id -> AnimatedSprite2D
var _dark_told: bool = false
var _dark_t: float = 0.0


class DarkVeil extends Node2D:
	var size: Vector2 = Vector2.ZERO

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _build_darkness() -> void:
	var sh := Shader.new()
	sh.code = DARK_SHADER
	_dark_mat = ShaderMaterial.new()
	_dark_mat.shader = sh
	_dark_mat.set_shader_parameter("dark_alpha", DARK_ALPHA)
	var veil := DarkVeil.new()
	veil.size = Vector2(width_px, height_px)
	veil.material = _dark_mat
	veil.z_index = DARK_Z
	add_child(veil)
	_dark_node = veil
	_lantern_root = Node2D.new()
	_lantern_root.z_index = DARK_Z + 1
	add_child(_lantern_root)


func _update_darkness() -> void:
	if _dark_mat == null:
		return
	_dark_t += get_process_delta_time()
	var arr := PackedVector4Array()
	arr.resize(DARK_MAX_LIGHTS)
	var n := 0
	var seen := {}
	var best_lvl := 0
	for p in get_tree().get_nodes_in_group("players"):
		if n >= DARK_MAX_LIGHTS:
			break
		var pl: Node2D = p as Node2D
		if pl == null or not pl.visible:
			continue
		var lvl: int = int(p.lantern_level()) if p.has_method("lantern_level") else 0
		best_lvl = maxi(best_lvl, lvl)
		var down: bool = bool(p.get("is_down"))
		var r: float = DARK_BASE + DARK_STEP * float(lvl)
		if lvl > 0:
			r *= 1.0 + 0.03 * sin(_dark_t * 9.0 + float(n) * 1.7)   # 등불이 살짝 일렁인다
		var lp: Vector2 = to_local(pl.global_position) + Vector2(0.0, -6.0)
		arr[n] = Vector4(lp.x, lp.y, r * (0.5 if down else 1.0), 1.0)
		n += 1
		var pid: int = pl.get_instance_id()
		seen[pid] = true
		_place_lantern(pid, pl, lvl > 0 and not down)
	for pr in get_tree().get_nodes_in_group("props"):
		if n >= DARK_MAX_LIGHTS:
			break
		if pr.get_parent() != self or pr.is_queued_for_deletion() or bool(pr.get("_done")):
			continue
		var k: String = String(pr.get("kind"))
		if k != "torch" and k != "candle":
			continue
		var fr: float = DARK_TORCH if k == "torch" else DARK_CANDLE
		fr *= 1.0 + 0.05 * sin(_dark_t * 7.0 + (pr as Node2D).position.x * 0.13)
		var fp: Vector2 = (pr as Node2D).position + Vector2(0.0, -48.0 if k == "torch" else -24.0)
		arr[n] = Vector4(fp.x, fp.y, fr, 0.85)
		n += 1
	_dark_mat.set_shader_parameter("lights", arr)
	_dark_mat.set_shader_parameter("light_count", n)
	for key in _lanterns.keys():
		if not seen.has(key):
			var old: AnimatedSprite2D = _lanterns[key]
			if is_instance_valid(old):
				old.queue_free()
			_lanterns.erase(key)
	if not _dark_told and n > 0:
		_dark_told = true
		var game = get_parent()
		if game != null and game.has_method("_show_message"):
			if best_lvl > 0:
				game._show_message("어두운 방이다. 등불이 길을 비춘다")
			else:
				game._show_message("어두운 방이다... 등불(장신구)을 달면 더 멀리 보인다")


# 등불을 단 캐릭터의 손에 등불 그림 (pixelfx pickups/hand-lantern). 기준점 = 손잡이 고리
func _place_lantern(key: int, pl: Node2D, show: bool) -> void:
	var spr: AnimatedSprite2D = _lanterns.get(key, null)
	if spr != null and not is_instance_valid(spr):
		spr = null
	if not show:
		if spr != null:
			spr.visible = false
		return
	if spr == null:
		spr = fx_make("lantern")
		if spr == null:
			return   # 시트가 없으면 등불 그림 없이 빛만
		_lantern_root.add_child(spr)
		spr.play()
		_lanterns[key] = spr
	spr.visible = true
	var face: int = int(pl.get("facing")) if pl.get("facing") != null else 1
	spr.position = to_local(pl.global_position) + Vector2(14.0 * float(face), 0.0)


# 파티가 능력을 얻으면 해당 문이 열린다
func set_ability_gates(owned: Dictionary) -> void:
	for ab in ["seal_break", "key"]:
		var open: bool = bool(owned.get(ab, false))
		ability_open[ab] = open
		for s in _ability_shapes[ab]:
			s.set_deferred("disabled", open)
	queue_redraw()


func _build_breakables() -> void:
	var pal: Dictionary = PALETTES[clampi(zone - 1, 0, PALETTES.size() - 1)]
	for b in breakable_tiles:
		var wall := Breakable.new()
		var t: Vector2i = b["tile"]
		wall.key = b["key"]
		wall.position = Vector2(t.x * TILE + TILE / 2.0, t.y * TILE + TILE / 2.0)
		# 보통 벽과 똑같은 색으로 그린다 (맞기 전에는 티가 안 난다)
		wall.tile_col = pal["tile"]
		wall.line_col = pal["line"]
		wall.edge_col = pal["edge"]
		wall.top_edge = not _looks_solid(t.x, t.y - 1)
		wall.room = self
		wall.tile = t
		wall.need = String(b.get("need", "borg"))
		wall.hp = 1 if wall.need == "arden" or wall.need == "lisel" or wall.need == "plunge" else 2
		wall.broken.connect(_on_wall_broken.bind(t))
		add_child(wall)
		_secret_walls[t] = wall


# 숨은 벽 하나가 열리면 붙어 있는 같은 종류의 숨은 벽도 한꺼번에 열린다
func open_wall_group(start: Vector2i) -> void:
	if not _secret_walls.has(start):
		return
	var first = _secret_walls[start]
	if first == null or not is_instance_valid(first):
		return
	var need: String = first.need
	var stack: Array = [start]
	var seen: Dictionary = {}
	while stack.size() > 0:
		var t: Vector2i = stack.pop_back()
		if seen.has(t) or not _secret_walls.has(t):
			continue
		seen[t] = true
		var w = _secret_walls[t]
		if w == null or not is_instance_valid(w) or w.need != need:
			continue
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			stack.append(t + o)
	for t in seen:
		var w = _secret_walls[t]
		if w != null and is_instance_valid(w) and w.need == need:
			_secret_walls.erase(t)
			w.shatter()


# 갈고리를 고리에 걸었다 (player.gd _start_grapple). 가까운 사슬 셔터(n)를 끌어당겨 연다
func grapple_pull(hook_global: Vector2) -> void:
	for t in _secret_walls.keys():
		var w = _secret_walls.get(t)
		if w == null or not is_instance_valid(w) or w.need != "hook":
			continue
		if (w.global_position - hook_global).length() <= HOOK_PULL_REACH:
			open_wall_group(t)


# ---------------------------------------------------------------- 조건 상자 (h 기도 자리, t 전멸 상자)
func _build_cond_secrets() -> void:
	var keep: Array = []
	for sp in _kneel_spots:
		if collected_keys.has(String(sp["key"])):
			continue
		var mark := SecretMark.new()
		mark.position = Vector2(sp["pos"].x, float((sp["tile"] as Vector2i).y + 1) * TILE)   # 바닥 윗면 가운데
		mark.z_index = -1
		add_child(mark)
		sp["mark"] = mark
		keep.append(sp)
	_kneel_spots = keep
	var keep2: Array = []
	for sp in _purge_spots:
		if not collected_keys.has(String(sp["key"])):
			keep2.append(sp)
	_purge_spots = keep2


# 조건이 채워지면 main 에 알려 상자를 놓게 하고, 빛기둥 (pixelfx curse_purify) 을 띄운다
func _cond_reveal(sp: Dictionary) -> void:
	var pos: Vector2 = sp["pos"]
	fx_spawn_at(self, "curse_purify", to_global(pos + Vector2(0, 14)), false, 0.6)
	sfx("magic", 1.4, -4.0)
	var id: String = String(sp["id"])
	secret_appear.emit(_chest_kind(id), id, pos, String(sp["key"]))


func _update_cond_secrets(delta: float) -> void:
	var players: Array = get_tree().get_nodes_in_group("players")
	var i := 0
	while i < _kneel_spots.size():
		var sp: Dictionary = _kneel_spots[i]
		var mark = sp.get("mark")
		var base: Vector2 = to_global(mark.position) if mark != null and is_instance_valid(mark) else to_global(sp["pos"])
		var near: float = 0.0
		var kneeling: bool = false
		for p in players:
			var d: Vector2 = p.global_position - base
			var dist: float = d.length()
			if dist < KNEEL_GLOW:
				near = maxf(near, 1.0 - dist / KNEEL_GLOW)
			if absf(d.x) <= KNEEL_REACH and d.y < 0.0 and d.y > -64.0 and p.has_method("is_kneeling") and p.is_kneeling():
				kneeling = true
		if kneeling:
			sp["t"] = float(sp["t"]) + delta
		else:
			sp["t"] = maxf(float(sp["t"]) - delta * 2.0, 0.0)
		if mark != null and is_instance_valid(mark):
			mark.near = near
			mark.progress = clampf(float(sp["t"]) / KNEEL_TIME, 0.0, 1.0)
			mark.queue_redraw()
		if float(sp["t"]) >= KNEEL_TIME:
			if mark != null and is_instance_valid(mark):
				mark.queue_free()
			_kneel_spots.remove_at(i)
			_cond_reveal(sp)
			continue
		i += 1
	if not _purge_spots.is_empty():
		var alive: int = get_tree().get_nodes_in_group("enemies").size()
		if alive > 0:
			_purge_seen = true
			_purge_wait = 0.0
		elif _purge_seen:
			_purge_wait += delta
			if _purge_wait >= 0.6:   # 마지막 적이 쓰러지는 연출 뒤에
				for sp in _purge_spots:
					_cond_reveal(sp)
				_purge_spots.clear()


# 여는 캐릭터가 가까이 있으면 숨은 벽에 표시를 띄우고, 이안의 손잡이는 E 로 연다
func _update_secret_walls() -> void:
	var players: Array = get_tree().get_nodes_in_group("players")
	for t in _secret_walls.keys():
		var w = _secret_walls[t]
		if w == null or not is_instance_valid(w):
			_secret_walls.erase(t)
			continue
		var sense: float = 0.0
		var close: bool = false
		for p in players:
			var cid: String = String(p.get("char_id"))
			if w.need != "any" and w.need != "plunge" and cid != w.need:
				continue
			var d: float = (p.global_position - w.global_position).length()
			var reach: float = SECRET_SENSE * (0.5 if w.need == "any" or w.need == "plunge" else 1.0)
			if d < reach:
				sense = maxf(sense, 1.0 - d / reach)
			if w.need == "ian" and d < 52.0:
				close = true
				if p.has_method("wants_interact") and p.wants_interact():
					open_wall_group(t)
					break
		if is_instance_valid(w) and (absf(w.sense - sense) > 0.02 or w.close != close):
			w.sense = sense
			w.close = close
			w.queue_redraw()


func _on_wall_broken(key: String, tile: Vector2i) -> void:
	sfx("wall_break")   # 효과음
	broken_keys[key] = true
	_broken_tiles[tile] = true
	# 돌 부스러기 이펙트 (pixelfx). 아래가 벽이면 그 바닥에 맞춘다
	var foot := Vector2(tile.x * TILE + TILE / 2.0, (tile.y + 1) * TILE)
	fx_spawn_at(self, "wall_crumble", to_global(foot), false, 0.5)
	# 벽 뒤에 숨은 구멍이 붙어 있으면 같이 드러낸다
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = tile + o
		if fake_tiles.has(n):
			_reveal_fake(n)
	_wall_art.clear()
	queue_redraw()
	if _cover_node != null:
		_cover_node.queue_redraw()
	_redraw_breakables()
	wall_broken.emit(key)


# 바닥(벽/발판 위 빈칸)을 골라 장식을 놓는다. 입구·문·세이브·워프·상자 근처는 비워 둔다
func _place_props() -> void:
	if boss_id != "":
		_place_boss_fx()
		return   # 보스방은 비워 둔다
	var rows: int = map.size()
	var cols: int = (map[0] as String).length()
	var avoid: Array = []
	for v in _entries.values():
		avoid.append(v)
	for v in door_stands.values():
		avoid.append(v)
	for v in save_stands:
		avoid.append(v)
	for v in warp_stands:
		avoid.append(v)
	for sp in pickup_spawns:
		avoid.append(sp["pos"])
	for h in hints:
		if h is Array and h.size() >= 2:
			avoid.append(Vector2(float(h[0]) * TILE + TILE / 2.0, float(h[1]) * TILE))
	var cands: Array = []
	for r in range(2, rows - 1):
		var line: String = map[r]
		var below: String = map[r + 1]
		for c in range(2, cols - 2):
			if line[c] != "." or not (below[c] in ["#", "=", "-"]):
				continue
			if _cover_tiles.has(Vector2i(c, r)):
				continue   # 가짜 벽으로 덮인 숨은 구멍에는 장식을 두지 않는다
			if String(map[r - 1])[c] != ".":
				continue
			# 벽에 바짝 붙은 칸이나 한 칸짜리 틈은 피한다: 양옆 중 적어도 한쪽은 사람이 설 만큼 비어 있어야 (부순 뒤 떨어진 물건을 주울 수 있게, 2026-12-20)
			var open_l: bool = line[c - 1] == "." and String(map[r - 1])[c - 1] == "."
			var open_r: bool = line[c + 1] == "." and String(map[r - 1])[c + 1] == "."
			if not (open_l and open_r):
				continue
			var spot := Vector2(c * TILE + TILE / 2.0, (r + 1) * TILE)
			var ok := true
			for a in avoid:
				if absf(a.x - spot.x) < TILE * 3.0 and absf(a.y - spot.y) < TILE * 3.0:
					ok = false
					break
			if ok:
				cands.append({"pos": spot, "tall": String(map[r - 2])[c] == "."})
	if cands.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(room_id + ":props")
	# 섞기 (같은 방이면 늘 같은 순서)
	for i in range(cands.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = cands[i]
		cands[i] = cands[j]
		cands[j] = tmp
	var want: int = clampi(int(float(cands.size()) / 14.0), 2, 5)
	if kind == "hub":
		want = 2
	var picked: Array = []
	for cd in cands:
		if picked.size() >= want:
			break
		var p: Vector2 = cd["pos"]
		var far := true
		for q in picked:
			if absf(q["pos"].x - p.x) < TILE * 4.0 and absf(q["pos"].y - p.y) < TILE * 2.0:
				far = false
				break
		if not far:
			continue
		var k: String = String(PROP_KINDS[rng.randi_range(0, PROP_KINDS.size() - 1)])
		if k == "torch" and not bool(cd["tall"]):
			k = "candle"   # 천장이 낮으면 촛대
		var sub := ""
		if picked.is_empty() and SUB_ROOMS.has(room_id) and not sub_taken:
			sub = String(SUB_ROOMS[room_id])
			k = "torch" if bool(cd["tall"]) else "candle"
		picked.append({"pos": p, "kind": k, "sub": sub})
	prop_spots = picked
	for spot in prop_spots:
		var pr := Prop.new()
		pr.kind = spot["kind"]
		pr.sub = spot["sub"]
		pr.position = spot["pos"]
		# 불꽃은 pixelfx 시트 (fire/torch, fire/candle). 시트가 없으면 Prop._draw 가 도형으로 그린다
		if pr.kind == "torch" or pr.kind == "candle":
			var spr: AnimatedSprite2D = fx_make(pr.kind, false, 0.5)
			if spr != null:
				if pr.kind == "torch":
					spr.position = Vector2(0.0, -26.0)   # 벽에 걸린 횃불: 받침대 아래가 바닥에서 조금 위
				pr.add_child(spr)
				spr.play()
				spr.frame = rng.randi_range(0, 40)
				pr.has_sprite = true
		pr.broken.connect(_on_prop_broken)
		add_child(pr)


func _on_prop_broken(pr) -> void:
	var at: Vector2 = pr.global_position
	fx_spawn_at(self, "obj_break", at, false, 0.5)   # 부서지는 먼지와 파편 (pixelfx impacts/blunt-hit)
	if pr.kind == "barrel" or pr.kind == "crate":
		sfx("wall_break", 1.5, -6.0)   # 나무가 부서지는 소리
	else:
		sfx("hit", 1.6, -4.0)          # 쇠 받침대가 떨어지는 소리
	prop_broken.emit(at + Vector2(0.0, -20.0), String(pr.kind), String(pr.sub))
# 숨은 상자(T)가 들어 있는 작은 막힌 구멍(벽, 가짜 벽, 부서지는 벽으로 둘러싸인 빈칸)을 찾아
# 드러나기 전에는 벽으로 덮는다. 열린 공간과 이어져 있으면 덮지 않는다
func _cover_secret_pockets() -> void:
	var rows: int = map.size()
	var cols: int = (map[0] as String).length()
	for r in range(rows):
		for c in range(cols):
			if (map[r] as String)[c] != "T" or _cover_tiles.has(Vector2i(c, r)):
				continue
			var seen: Dictionary = {}
			var stack: Array = [Vector2i(c, r)]
			var closed: bool = true
			while stack.size() > 0:
				var t: Vector2i = stack.pop_back()
				if seen.has(t):
					continue
				if t.x < 0 or t.y < 0 or t.x >= cols or t.y >= rows:
					closed = false
					break
				var ch: String = (map[t.y] as String)[t.x]
				if ch != "." and ch != "T":
					continue
				if t.x == 0 or t.y == 0 or t.x == cols - 1 or t.y == rows - 1:
					closed = false   # 방 가장자리(출구)와 이어져 있다
					break
				seen[t] = true
				if seen.size() > SECRET_POCKET_MAX:
					closed = false
					break
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					stack.append(t + o)
			if not closed:
				continue
			for t in seen:
				_cover_tiles[t] = true
				fake_tiles[t] = false
	if fake_tiles.is_empty():
		return
	# 이미 부서진 벽 옆의 구멍은 처음부터 드러나 있다
	for t in _broken_tiles:
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _cover_tiles.has(t + o):
				_reveal_fake(t + o)
	_cover_node = FakeCover.new()
	_cover_node.room = self
	_cover_node.z_index = 4
	add_child(_cover_node)


# 그릴 때 이 칸을 벽으로 볼지 (위 칸이 벽처럼 보이면 윗면 테두리를 그리지 않는다)
func _looks_solid(c: int, r: int) -> bool:
	if r < 0:
		return true
	if r >= map.size() or c < 0 or c >= (map[r] as String).length():
		return false
	var ch: String = (map[r] as String)[c]
	if ch == "#" or ch == "f":
		return true
	if SECRET_WALLS.has(ch) and not _broken_tiles.has(Vector2i(c, r)):
		return true
	var t: Vector2i = Vector2i(c, r)
	return _cover_tiles.has(t) and not bool(fake_tiles.get(t, true))


# 덮개 노드가 부른다: 아직 안 드러난 가짜 벽/숨은 구멍을 진짜 벽과 똑같이 그린다
func draw_fake_cover(canvas: CanvasItem) -> void:
	var edge: Dictionary = {}
	for t in fake_tiles:
		if bool(fake_tiles[t]):
			continue
		draw_wall_tile(canvas, t.x, t.y, Vector2(t.x * TILE, t.y * TILE))
		if _cover_tiles.has(t):
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				edge[t + o] = true
	# 상자 그림(41px)은 칸(32px)보다 넓어서 옆 진짜 벽 위로 삐져나와 보인다.
	# 숨은 구멍 둘레의 진짜 벽도 덮개에서 한 번 더 그려 상자 끝이 비치지 않게 한다
	var rows: int = map.size()
	for t in edge:
		if t.y < 0 or t.y >= rows or t.x < 0 or t.x >= (map[t.y] as String).length():
			continue
		if (map[t.y] as String)[t.x] == "#":
			draw_wall_tile(canvas, t.x, t.y, Vector2(t.x * TILE, t.y * TILE))


# ---------------------------------------------------------------- 구역별 도트 그림
# 새 구역(9 이상)은 1~8구역 그림을 차례로 돌려 쓴다
func art_zone() -> int:
	return posmod(maxi(zone, 1) - 1, ART_ZONES) + 1


static func _art_tex(path: String) -> Texture2D:
	if _art_cache.has(path):
		return _art_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	_art_cache[path] = tex
	return tex


func has_wall_art() -> bool:
	return _wall_tex != null


func _setup_art() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 도트가 번지지 않게 (방의 자식도 따른다)
	var z: int = art_zone()
	_wall_tex = _art_tex(TILE_ART_DIR + "zone%d.png" % z)
	_door_tex = _art_tex(TILE_ART_DIR + "door_zone%d.png" % z)
	var far_tex: Texture2D = null
	var mid_tex: Texture2D = null
	if bg_art != "":
		# 방마다 다른 배경 (방 키 "bg": 이름 -> assets/bg/<이름>_far.png, <이름>_mid.png). 없으면 구역 배경
		far_tex = _art_tex(BG_ART_DIR + bg_art + "_far.png")
		mid_tex = _art_tex(BG_ART_DIR + bg_art + "_mid.png")
	if far_tex == null:
		far_tex = _art_tex(BG_ART_DIR + "zone%d_far.png" % z)
	if mid_tex == null:
		mid_tex = _art_tex(BG_ART_DIR + "zone%d_mid.png" % z)
	if far_tex == null or mid_tex == null:
		return
	_bg_ready = true
	var far := BgLayer.new()
	far.room = self
	far.tex = far_tex
	far.scroll = BG_FAR_SCROLL
	far.z_index = -20
	add_child(far)
	var mid := BgLayer.new()
	mid.room = self
	mid.tex = mid_tex
	mid.scroll = BG_MID_SCROLL
	mid.z_index = -10
	add_child(mid)
	# 방 전용 배경에 얹는 움직이는 그림 (배수관 물줄기 등). 그림 1칸 = 시트 1칸이라 2배로 보여 준다
	if BG_ART_FX.has(bg_art) and mid_tex != null:
		var many: int = int(ceil(width_px / 2.0 / float(mid_tex.get_width()))) + 2
		for af in BG_ART_FX[bg_art]:
			for ak in range(many):
				var asp: AnimatedSprite2D = fx_make(String(af[0]), false, 1.0)
				if asp == null:
					break
				asp.modulate = af[2]
				mid.glow = Color(0.0, 0.0, 0.0, 0.0)
				mid.add_child(asp)
				asp.play()
				asp.frame = (ak * 17) % 60
				mid.flames.append({"spr": asp, "base": af[1], "k": ak})
		return
	# 촛대 불꽃 (pixelfx 시트). mid 그림 한 장 너비마다 되풀이된다
	var fid: String = String(BG_FLAME_ID.get(z, "candle"))
	var spots: Array = BG_FLAMES.get(z, [])
	if spots.is_empty() or fx_frames(fid) == null:
		return
	mid.glow = BG_FLAME_GLOW.get(fid, Color(1.0, 0.7, 0.35))
	var copies: int = int(ceil(width_px / 2.0 / float(mid_tex.get_width()))) + 2
	var n: int = 0
	for b in spots:
		for k in range(copies):
			var spr: AnimatedSprite2D = fx_make(fid, false, float(BG_FLAME_SIZE.get(fid, 0.35)))
			if spr == null:
				return
			spr.modulate = Color(0.85, 0.85, 0.85)
			mid.add_child(spr)
			spr.play()
			spr.frame = (n * 7) % 30
			mid.flames.append({"spr": spr, "base": b, "k": k})
			n += 1


# 벽 한 칸을 그린다. 진짜 벽, 가짜 벽 덮개, 부서지는 벽이 모두 이 함수를 써서 똑같이 보인다.
# 다른 스레드에서 새 벽 문자를 만들어도 이 함수로 그리면 구역 기본 타일로 보인다.
# at = canvas 좌표에서 칸의 왼쪽 위, alpha = 드러난 가짜 벽처럼 흐리게 그릴 때
func draw_wall_tile(canvas: CanvasItem, c: int, r: int, at: Vector2, alpha: float = 1.0) -> void:
	if _wall_tex == null:
		var pal: Dictionary = PALETTES[clampi(zone - 1, 0, PALETTES.size() - 1)]
		var rect := Rect2(at, Vector2(TILE, TILE))
		var tc: Color = pal["tile"]
		canvas.draw_rect(rect, Color(tc.r, tc.g, tc.b, alpha))
		if alpha < 1.0:
			return
		canvas.draw_rect(rect, pal["line"], false, 1.0)
		if not _looks_solid(c, r - 1):
			canvas.draw_rect(Rect2(at.x, at.y, TILE, 4), pal["edge"])
		return
	var t := Vector2i(c, r)
	var info: Array = _wall_art.get(t, [])
	if info.is_empty():
		info = _wall_art_info(c, r)
		_wall_art[t] = info
	var dst := Rect2(at, Vector2(TILE, TILE))
	var mod: Color = WALL_DEEP_MOD if bool(info[5]) else Color(1, 1, 1)
	mod.a = alpha
	canvas.draw_texture_rect_region(_wall_tex, dst, Rect2(float(int(info[0]) * TILE), 0.0, TILE, TILE), mod)
	var om := Color(1, 1, 1, alpha)
	if int(info[3]) >= 0:
		canvas.draw_texture_rect_region(_wall_tex, dst, Rect2(6.0 * TILE, TILE, TILE, TILE), om)
	if int(info[4]) >= 0:
		canvas.draw_texture_rect_region(_wall_tex, dst, Rect2(7.0 * TILE, TILE, TILE, TILE), om)
	if int(info[2]) >= 0:
		canvas.draw_texture_rect_region(_wall_tex, dst, Rect2(float(4 + int(info[2])) * TILE, TILE, TILE, TILE), om)
	if int(info[1]) >= 0:
		canvas.draw_texture_rect_region(_wall_tex, dst, Rect2(float(int(info[1])) * TILE, TILE, TILE, TILE), om)


# 무늬 번호와 테두리 (-1 = 그리지 않음). 칸 자리로만 정하므로 가짜 벽도 진짜 벽과 같은 무늬가 나온다
func _wall_art_info(c: int, r: int) -> Array:
	var h: int = ((c * 73856093) ^ (r * 19349663)) & 0x7fffffff
	var up: bool = _art_solid(c, r - 1)
	var down: bool = _art_solid(c, r + 1)
	var left: bool = _art_solid(c - 1, r)
	var right: bool = _art_solid(c + 1, r)
	var deep: bool = (up and down and left and right
		and _art_solid(c - 1, r - 1) and _art_solid(c + 1, r - 1)
		and _art_solid(c - 1, r + 1) and _art_solid(c + 1, r + 1))
	return [
		int(WALL_PICK[h % WALL_PICK.size()]),
		-1 if up else (h >> 3) % 4,
		-1 if down else h % 2,
		-1 if left else 0,
		-1 if right else 0,
		deep,
	]


# 그림에서 벽으로 볼 칸 (방 밖은 벽으로 본다: 바깥 테두리에 윤곽을 그리지 않게)
func _art_solid(c: int, r: int) -> bool:
	if r < 0 or r >= map.size() or c < 0 or c >= (map[r] as String).length():
		return true
	return _looks_solid(c, r)


func _redraw_breakables() -> void:
	for ch in get_children():
		if ch is Breakable:
			ch.queue_redraw()


# 패럴랙스 배경 한 장. 카메라가 움직이면 scroll 비율만큼만 따라 움직인다 (방 크기만큼만 그린다)
class BgLayer extends Node2D:
	var room = null              # 방 (room.gd)
	var tex: Texture2D = null
	var scroll: float = 0.5
	var flames: Array = []       # {spr, base(그림 좌표), k(몇 번째 되풀이)}
	var glow: Color = Color(1.0, 0.7, 0.35)
	var _src: Vector2 = Vector2(-99999.0, -99999.0)

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		process_mode = Node.PROCESS_MODE_ALWAYS   # 대화·메뉴로 멈춘 동안에도 배경이 비지 않게 (처음 들어온 방에서 까맣게 보이던 것)

	func _process(_delta: float) -> void:
		if room == null or tex == null:
			return
		var d := Vector2.ZERO
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null:
			d = room.to_local(cam.get_screen_center_position()) - Vector2(room.width_px, room.height_px) * 0.5
		var tw: float = float(tex.get_width())
		var th: float = float(tex.get_height())
		var view_h: float = room.height_px / 2.0
		var slack: float = maxf(th - view_h, 0.0)
		var sx: float = fposmod(-d.x * (1.0 - scroll) / 2.0, tw)
		var sy: float = clampf(slack * 0.5 - d.y * (1.0 - scroll) * 0.15, 0.0, slack)
		var src := Vector2(floorf(sx), floorf(sy))
		if src == _src:
			return
		_src = src
		_place_flames(tw)
		queue_redraw()

	func _place_flames(tw: float) -> void:
		for f in flames:
			var spr: AnimatedSprite2D = f["spr"]
			var b: Vector2 = f["base"]
			var x: float = (b.x + float(int(f["k"])) * tw - _src.x) * 2.0
			var y: float = (b.y - _src.y) * 2.0
			spr.position = Vector2(x, y)
			spr.visible = x > -16.0 and x < room.width_px + 16.0 and y > 0.0 and y < room.height_px

	func _draw() -> void:
		if room == null or tex == null or _src.x < -9999.0:
			return
		var w: float = room.width_px
		var h: float = room.height_px
		var tw: float = float(tex.get_width())
		var th: float = float(tex.get_height())
		# 그림 한 장을 이어 붙여 방 크기만큼 채운다 (방 밖으로는 그리지 않는다)
		var y_art: float = _src.y
		var dy: float = 0.0
		while dy < h - 0.5:
			var v0: float = fposmod(y_art, th)
			var seg_h: float = minf(th - v0, (h - dy) / 2.0)
			var x_art: float = _src.x
			var dx: float = 0.0
			while dx < w - 0.5:
				var u0: float = fposmod(x_art, tw)
				var seg_w: float = minf(tw - u0, (w - dx) / 2.0)
				draw_texture_rect_region(tex, Rect2(dx, dy, seg_w * 2.0, seg_h * 2.0), Rect2(u0, v0, seg_w, seg_h))
				dx += seg_w * 2.0
				x_art += seg_w
			dy += seg_h * 2.0
			y_art += seg_h
		# 불꽃 둘레의 은은한 빛 (불꽃 시트는 자식이라 이 위에 그려진다)
		for f in flames:
			var spr: AnimatedSprite2D = f["spr"]
			if not spr.visible:
				continue
			if glow.a <= 0.0:
				continue
			var p: Vector2 = spr.position + Vector2(0.0, -14.0)
			draw_circle(p, 34.0, Color(glow.r, glow.g, glow.b, 0.04))
			draw_circle(p, 20.0, Color(glow.r, glow.g, glow.b, 0.06))


func _add_block(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.position + rect.size / 2.0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _draw() -> void:
	var cols: int = (map[0] as String).length()
	var pal: Dictionary = PALETTES[clampi(zone - 1, 0, PALETTES.size() - 1)]

	# 배경 (도트 배경이 있으면 BgLayer 자식 노드가 이 뒤에 그린다)
	if not _bg_ready:
		draw_rect(Rect2(0, 0, width_px, height_px), pal["bg"])
		for x in range(2, cols, 10):
			draw_rect(Rect2(x * TILE, 0, 24, height_px), pal["pillar"])
	if boss_id != "":
		_draw_boss_decor()

	# 벽 타일
	for r in range(map.size()):
		var line: String = map[r]
		for c in range(line.length()):
			var wall_ch: bool = line[c] == "#"
			if line[c] == "f":
				# 가짜 벽: 드러나기 전에는 진짜 벽과 똑같이 보이고, 드러나면 희미한 윤곽만 남는다
				if bool(fake_tiles.get(Vector2i(c, r), false)):
					draw_wall_tile(self, c, r, Vector2(c * TILE, r * TILE), 0.22)
				else:
					wall_ch = true
			if wall_ch:
				draw_wall_tile(self, c, r, Vector2(c * TILE, r * TILE))

	_draw_platforms(pal)
	_draw_stairs(pal)

	# 보스 문 (닫히면 쇠창살, 열리면 희미한 윤곽). 문 도트가 있으면 구역에 맞는 창살 그림
	if _door_tex != null:
		_draw_gate_doors()
	for side in ["left", "right"]:
		if _door_tex != null:
			break
		for t in gate_tiles[side]:
			var grect := Rect2(t.x * TILE, t.y * TILE, TILE, TILE)
			if gate_closed[side]:
				draw_rect(grect, Color(0.28, 0.24, 0.34))
				for i in range(4):
					draw_rect(Rect2(grect.position.x + 4 + i * 8, grect.position.y, 3, TILE), Color(0.6, 0.55, 0.7))
			else:
				draw_rect(grect, Color(0.5, 0.5, 0.7, 0.06))

	# 능력 문: 마법 봉인(보라색)과 잠긴 문(금색). 해당 능력이 있으면 열린다.
	for ab in ["seal_break", "key"]:
		if _door_tex != null:
			break
		var base: Color = Color(0.6, 0.3, 0.9) if ab == "seal_break" else Color(0.9, 0.75, 0.3)
		for t in ability_tiles[ab]:
			var arect := Rect2(t.x * TILE, t.y * TILE, TILE, TILE)
			if ability_open[ab]:
				draw_rect(arect, Color(base.r, base.g, base.b, 0.08))
			else:
				draw_rect(arect, Color(base.r * 0.45, base.g * 0.45, base.b * 0.45))
				draw_rect(arect, base, false, 2.0)
				draw_line(arect.position + Vector2(6, 6), arect.position + Vector2(26, 26), base, 2.0)
				draw_line(arect.position + Vector2(26, 6), arect.position + Vector2(6, 26), base, 2.0)

	_draw_veils()

	if kind == "hub":
		_draw_save_decor()
		_draw_warp_decor()
	_draw_doors()
	_draw_hints()

	# 세이브 지점의 파란 수정은 그리지 않는다 (2026-12-20: 여신상만 보이고, 다가가면 세이브 안내문은 그대로 뜬다)


# 얇은 발판: 나무 널빤지와 받침대. 난간 발판(-)은 위에 난간을 그린다
func _draw_platforms(pal: Dictionary) -> void:
	var plank: Color = (pal["edge"] as Color).darkened(0.15)
	var dark: Color = pal["line"]
	var edge: Color = pal["edge"]
	var rail_col: Color = Color(edge.r, edge.g, edge.b, 0.85)
	for run in platform_runs:
		var r: int = int(run["r"])
		var c0: int = int(run["c0"])
		var c1: int = int(run["c1"])
		var x0: float = float(c0 * TILE)
		var x1: float = float((c1 + 1) * TILE)
		var y: float = float(r * TILE)
		# 받침대 (두 칸마다 짧은 버팀목)
		var k: int = c0
		while k <= c1:
			var bx: float = float(k * TILE) + 13.0
			draw_colored_polygon(PackedVector2Array([Vector2(bx, y + 10.0), Vector2(bx + 6.0, y + 10.0), Vector2(bx + 3.0, y + 22.0)]), dark.lightened(0.1))
			k += 2
		# 배경과 헷갈리지 않게: 아래 그림자 + 두꺼운 판자 + 밝은 윗면 + 양 끝 쇠 마개
		draw_rect(Rect2(x0 + 2.0, y + 12.0, x1 - x0 - 4.0, 4.0), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(x0, y, x1 - x0, 10.0), plank)
		draw_rect(Rect2(x0, y + 10.0, x1 - x0, 3.0), dark)
		draw_rect(Rect2(x0, y, x1 - x0, 2.0), edge.lightened(0.35))
		for i in range(c1 - c0 + 2):
			draw_line(Vector2(x0 + float(i * TILE), y + 2.0), Vector2(x0 + float(i * TILE), y + 9.0), dark, 1.0)
		draw_rect(Rect2(x0, y, 4.0, 13.0), dark.lightened(0.05))
		draw_rect(Rect2(x1 - 4.0, y, 4.0, 13.0), dark.lightened(0.05))
		if bool(run["rail"]):
			# 난간: 위 손잡이 + 짧은 기둥들
			draw_line(Vector2(x0, y - 20.0), Vector2(x1, y - 20.0), rail_col, 3.0)
			var px: float = x0 + 2.0
			while px <= x1 - 2.0:
				draw_line(Vector2(px, y - 20.0), Vector2(px, y), rail_col, 2.0)
				px += 12.0
			draw_rect(Rect2(x0, y - 24.0, 5.0, 24.0), rail_col)
			draw_rect(Rect2(x1 - 5.0, y - 24.0, 5.0, 24.0), rail_col)


# 계단: 뾰족 아치가 새겨진 비스듬한 돌 받침 위에 디딤돌(16px)과 난간. 계단 밑은 비어 있어 걸어서 지나간다
const STAIR_BAND := 40.0     # 받침 띠 두께 (경사선 아래)
func _draw_stairs(pal: Dictionary) -> void:
	var stone: Color = (pal["tile"] as Color).lightened(0.04)
	var band_col: Color = (pal["tile"] as Color).darkened(0.18)
	var hollow: Color = (pal["tile"] as Color).darkened(0.55)
	var tread: Color = pal["edge"]
	var line_col: Color = pal["line"]
	var rail_col: Color = Color(tread.r, tread.g, tread.b, 0.85)
	for ch_data in stair_chains:
		var lo: Vector2 = ch_data["lo"]
		var hi: Vector2 = ch_data["hi"]
		var d: int = int(ch_data["dir"])
		var n: int = (ch_data["steps"] as Array).size()
		# 받침 띠 (경사선을 따라 내려온 돌 들보)
		# 바닥 속으로 파고들지 않게 띠 아랫선은 바닥 높이(lo.y)에서 끊는다
		var foot := Vector2(lo.x + float(d) * STAIR_BAND, lo.y)
		draw_colored_polygon(PackedVector2Array([lo, hi + Vector2(0, 8), hi + Vector2(0, STAIR_BAND), foot]), band_col)
		draw_line(foot, hi + Vector2(0, STAIR_BAND), line_col, 2.0)
		# 받침에 새긴 뾰족 아치 (칸마다 하나)
		for j in range(n):
			var cx: float = lo.x + float(d) * (float(j) + 0.5) * float(TILE)
			var sy: float = lo.y - (float(j) + 0.5) * float(TILE)   # 이 자리의 경사선 높이
			var yb: float = minf(sy + STAIR_BAND - 3.0, lo.y - 2.0)
			var ya: float = sy + 22.0
			if yb - ya < 6.0:
				continue
			var arch := PackedVector2Array([Vector2(cx - 8, yb), Vector2(cx - 8, ya), Vector2(cx - 5, ya - 6), Vector2(cx, ya - 10),
				Vector2(cx + 5, ya - 6), Vector2(cx + 8, ya), Vector2(cx + 8, yb)])
			draw_colored_polygon(arch, hollow)
			draw_polyline(arch, tread.darkened(0.25), 1.0)
		# 디딤돌: 한 칸에 두 개, 경사선이 디딤돌 가운데를 지나간다
		for i in range(n * 2):
			var xa: float = lo.x + float(d * i) * 16.0
			var xl: float = xa if d == 1 else xa - 16.0
			var top: float = lo.y - (float(i) + 0.5) * 16.0
			draw_rect(Rect2(xl, top, 16.0, minf(24.0, lo.y - top)), stone)
			draw_rect(Rect2(xl, top, 16.0, 3.0), tread)
			var riser_x: float = xl if d == 1 else xl + 16.0
			draw_line(Vector2(riser_x, top), Vector2(riser_x, top + 16.0), line_col, 1.0)
		# 난간: 경사선 위 22px 높이의 손잡이와 기둥, 위아래 끝에 굵은 기둥
		var rh := Vector2(0, -22.0)
		draw_line(lo + rh, hi + rh, rail_col, 3.0)
		for i in range(n + 1):
			var p: Vector2 = lo.lerp(hi, float(i) / float(maxi(n, 1)))
			draw_line(p, p + rh, rail_col, 2.0)
		draw_rect(Rect2(lo.x - 3.0, lo.y - 30.0, 6.0, 30.0), rail_col)
		draw_rect(Rect2(hi.x - 3.0, hi.y - 30.0, 6.0, 30.0), rail_col)


# 가짜 벽: 플레이어가 닿으면 이어진 가짜 벽 칸이 모두 드러난다
func _check_fake_walls() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		var lp: Vector2 = to_local(p.global_position)
		var pc: int = int(floor(lp.x / TILE))
		var pr: int = int(floor(lp.y / TILE))
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				var t := Vector2i(pc + dc, pr + dr)
				if fake_tiles.has(t) and not bool(fake_tiles[t]):
					var near := Rect2(t.x * TILE - 6, t.y * TILE - 6, TILE + 12, TILE + 12)
					if near.has_point(lp):
						_reveal_fake(t)


func _reveal_fake(start: Vector2i) -> void:
	if not fake_tiles.has(start) or bool(fake_tiles[start]):
		return
	var stack: Array = [start]
	var opened: Array = []
	while stack.size() > 0:
		var t: Vector2i = stack.pop_back()
		if not fake_tiles.has(t) or bool(fake_tiles[t]):
			continue
		fake_tiles[t] = true
		opened.append(t)
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			stack.append(t + o)
	# 드러날 때 작은 돌 부스러기와 소리 (방에 들어오자마자 이미 드러난 구멍은 조용히)
	if is_inside_tree() and _cover_node != null:
		sfx("wall_break", 1.35, -9.0)
		var bottom: Vector2i = start
		for t in opened:
			if t.y > bottom.y:
				bottom = t
		var foot := Vector2(start.x * TILE + TILE / 2.0, (bottom.y + 1) * TILE)
		fx_spawn_at(self, "wall_crumble", to_global(foot), false, 0.35)
	_wall_art.clear()
	queue_redraw()
	if _cover_node != null:
		_cover_node.queue_redraw()
	_redraw_breakables()


# 아직 안 드러난 가짜 벽을 사람·상자보다 위에 덮어 그리는 노드
# 기도 자리(h) 문양: 바닥에 새긴 작은 십자와 두 촛불 자국. 늘 아주 희미하고, 가까우면 빛나며 웅크린 만큼 고리가 찬다
class SecretMark extends Node2D:
	var near: float = 0.0       # 0~1 (가장 가까운 캐릭터)
	var progress: float = 0.0   # 0~1 (웅크린 시간)

	func _draw() -> void:
		var a: float = 0.22 + 0.6 * near
		var gold := Color(0.95, 0.82, 0.5, a)
		var carve := Color(0.1, 0.07, 0.05, 0.35 + 0.3 * near)
		# 바닥 윗면 위로 비스듬히 비치는 십자 (2px 도트)
		draw_rect(Rect2(-1, -14, 2, 12), carve)
		draw_rect(Rect2(-4, -10, 8, 2), carve)
		draw_rect(Rect2(-1, -15, 2, 12), gold)
		draw_rect(Rect2(-4, -11, 8, 2), gold)
		# 양옆 촛불 자국
		draw_rect(Rect2(-12, -4, 2, 4), carve)
		draw_rect(Rect2(10, -4, 2, 4), carve)
		if near > 0.2:
			draw_rect(Rect2(-12, -7, 2, 2), Color(1.0, 0.7, 0.3, a))
			draw_rect(Rect2(10, -7, 2, 2), Color(1.0, 0.7, 0.3, a))
		if progress > 0.0:
			draw_arc(Vector2(0, -8), 13.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 24, Color(1.0, 0.9, 0.6, 0.85), 2.0)


class FakeCover extends Node2D:
	var room = null   # 방 (room.gd). 타입을 안 붙여야 draw_fake_cover 를 부를 수 있다

	func _draw() -> void:
		if room != null:
			room.draw_fake_cover(self)


# ---------------------------------------------------------------- 숨은 벽 (SECRET_WALLS: 캐릭터마다 여는 방법이 다르다)
class Breakable extends StaticBody2D:
	signal broken(key: String)
	var key: String = ""
	var hp: int = 2
	var need: String = "borg"    # borg / any / arden / lisel / ian
	var sense: float = 0.0       # 0~1. 여는 캐릭터가 가까울수록 표시가 진해진다 (방이 매 프레임 넣어 준다)
	var close: bool = false      # 이안이 바로 옆에 있다 (E 안내)
	var _flash: float = 0.0
	var _t: float = 0.0
	# 방이 넣어 주는 벽 색 (보통 벽과 똑같이 보이게)
	var tile_col: Color = Color(0.42, 0.32, 0.30)
	var line_col: Color = Color(0.2, 0.14, 0.12)
	var edge_col: Color = Color(0.5, 0.4, 0.35)
	var top_edge: bool = false
	var room = null              # 방 (room.gd). 벽 도트가 있으면 보통 벽과 똑같은 그림으로 그린다
	var tile: Vector2i = Vector2i.ZERO

	func _ready() -> void:
		add_to_group("breakables")
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(32, 32)
		shape.shape = box
		add_child(shape)

	func _physics_process(delta: float) -> void:
		if _flash > 0.0:
			_flash = maxf(_flash - delta, 0.0)
			queue_redraw()
		if sense > 0.0:
			_t += delta
			queue_redraw()

	func rect() -> Rect2:
		return Rect2(global_position - Vector2(16, 16), Vector2(32, 32))

	# 공격이 닿았다. attacker = 때린/쏜 플레이어, heavy = 보르크의 무거운 근접 공격, ranged = 탄
	# 이 벽을 여는 공격이면 true (맞는 소리는 부른 쪽에서 낸다)
	func hit_by(attacker, heavy: bool, ranged: bool) -> bool:
		var cid: String = ""
		if attacker != null and is_instance_valid(attacker):
			cid = String(attacker.get("char_id"))
		var ok: bool = false
		match need:
			"any":
				ok = true
			"borg":
				ok = heavy and not ranged
			"arden":
				ok = ranged and cid == "arden"
			"lisel":
				ok = ranged and cid == "lisel"
			"plunge":
				ok = not ranged and attacker != null and is_instance_valid(attacker) and String(attacker.get("atk_kind")) == "plunge"
		if not ok:
			return false
		hit()
		return true

	# 예전 방식 (보르크의 무거운 공격)
	func hit() -> void:
		hp -= 1
		_flash = 0.12
		queue_redraw()
		if hp <= 0:
			if room != null and is_instance_valid(room):
				room.open_wall_group(tile)
			else:
				shatter()

	# 실제로 부서진다 (방의 open_wall_group 이 붙은 벽마다 부른다)
	func shatter() -> void:
		if is_queued_for_deletion():
			return
		var rs = load("res://scripts/room.gd")   # 안쪽 클래스에서는 바깥 static 함수(sfx)를 바로 부를 수 없다
		if need == "lisel" or need == "arden":
			rs.sfx("magic", 0.7 if need == "lisel" else 1.3, -4.0)   # 룬이 풀리는 / 장치가 풀리는 소리
		elif need == "ian":
			rs.sfx("door", 1.2, -3.0)   # 손잡이를 당기는 소리
		elif need == "hook":
			rs.sfx("door", 0.7, -2.0)   # 사슬에 끌려 셔터가 뜯겨 나가는 소리
		elif need == "plunge":
			rs.sfx("wall_break", 0.7, 0.0)   # 바닥이 무너지는 둔탁한 소리
		broken.emit(key)
		queue_free()

	func _draw() -> void:
		if need == "hook":
			_draw_shutter()
			return
		# 맞기 전에는 보통 벽과 똑같다. 한 번 맞으면 금이 가서 부서지는 벽인 걸 알 수 있다
		if room != null and room.has_wall_art():
			room.draw_wall_tile(self, tile.x, tile.y, Vector2(-16, -16))
			if _flash > 0.0:
				draw_rect(Rect2(-16, -16, 32, 32), Color(1, 1, 1, 0.75))
		else:
			var base: Color = Color(1, 1, 1) if _flash > 0.0 else tile_col
			draw_rect(Rect2(-16, -16, 32, 32), base)
			draw_rect(Rect2(-16, -16, 32, 32), line_col, false, 1.0)
			if top_edge:
				draw_rect(Rect2(-16, -16, 32, 4), edge_col)
		if hp < 2 and (need == "borg" or need == "any"):
			var crack: Color = line_col.darkened(0.4)
			draw_line(Vector2(-12, 10), Vector2(-2, 0), crack, 2.0)
			draw_line(Vector2(-2, 0), Vector2(8, -10), crack, 2.0)
			draw_line(Vector2(-2, 0), Vector2(6, 8), crack, 2.0)
		if sense > 0.0:
			_draw_sense()

	# 사슬 셔터(n): 숨지 않는다. 리벳 박힌 녹슨 쇠판에 굵은 사슬 고리 (고리에 갈고리를 걸면 뜯겨 나간다)
	func _draw_shutter() -> void:
		var dark := Color(0.13, 0.12, 0.14)
		var iron := Color(0.30, 0.29, 0.33)
		var light := Color(0.47, 0.46, 0.52)
		var rust := Color(0.45, 0.25, 0.14)
		draw_rect(Rect2(-16, -16, 32, 32), dark)
		draw_rect(Rect2(-14, -16, 28, 32), iron)
		# 세로 홈 3줄
		for x in [-8, 0, 8]:
			draw_rect(Rect2(x - 1, -16, 2, 32), dark)
			draw_rect(Rect2(x + 1, -16, 2, 32), light.darkened(0.25))
		# 가로 띠와 리벳 (2px 도트)
		draw_rect(Rect2(-14, -4, 28, 4), dark)
		draw_rect(Rect2(-14, -2, 28, 2), rust)
		for x in [-12, -4, 4, 12]:
			draw_rect(Rect2(x - 1, -11, 2, 2), light)
			draw_rect(Rect2(x - 1, 9, 2, 2), light)
		# 녹 얼룩
		draw_rect(Rect2(-12, 4, 4, 2), rust)
		draw_rect(Rect2(6, -14, 2, 4), rust)
		if _flash > 0.0:
			draw_rect(Rect2(-16, -16, 32, 32), Color(1, 1, 1, 0.6))

	# 여는 캐릭터에게만 보이는 작은 표시 (멀리서는 안 보이고 가까울수록 진해진다)
	func _draw_sense() -> void:
		var pulse: float = 0.75 + 0.25 * sin(_t * 4.0)
		var a: float = clampf(sense * 1.6, 0.0, 1.0) * pulse
		match need:
			"any":
				# 누구나: 가는 금
				var c0 := Color(0.05, 0.04, 0.04, a * 0.8)
				draw_line(Vector2(-8, -12), Vector2(-2, -3), c0, 1.0)
				draw_line(Vector2(-2, -3), Vector2(-5, 6), c0, 1.0)
				draw_line(Vector2(-2, -3), Vector2(6, 2), c0, 1.0)
			"plunge":
				# 금 간 바닥: 윗면에서 아래로 갈라진 금 (위에서 내리찍으라는 표시)
				var c5 := Color(0.05, 0.03, 0.02, a * 0.9)
				draw_line(Vector2(-10, -16), Vector2(-5, -9), c5, 1.5)
				draw_line(Vector2(-5, -9), Vector2(-8, -2), c5, 1.0)
				draw_line(Vector2(3, -16), Vector2(1, -10), c5, 1.5)
				draw_line(Vector2(1, -10), Vector2(7, -5), c5, 1.0)
				draw_line(Vector2(-5, -9), Vector2(1, -10), c5, 1.0)
			"borg":
				# 보르크: 속이 빈 듯한 굵은 금
				var c1 := Color(0.08, 0.05, 0.03, a * 0.9)
				draw_line(Vector2(-11, -11), Vector2(0, -2), c1, 2.0)
				draw_line(Vector2(0, -2), Vector2(-4, 10), c1, 2.0)
				draw_line(Vector2(0, -2), Vector2(10, 4), c1, 2.0)
			"arden":
				# 아르덴: 벽돌 틈에 숨은 작은 과녁
				var c2 := Color(0.95, 0.8, 0.4, a)
				draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 16, c2, 1.5)
				draw_arc(Vector2.ZERO, 3.0, 0.0, TAU, 10, c2, 1.5)
				draw_circle(Vector2.ZERO, 1.2, c2)
			"lisel":
				# 리젤: 희미한 봉인 룬
				var c3 := Color(0.75, 0.45, 1.0, a)
				draw_line(Vector2(0, -10), Vector2(8, 0), c3, 1.5)
				draw_line(Vector2(8, 0), Vector2(0, 10), c3, 1.5)
				draw_line(Vector2(0, 10), Vector2(-8, 0), c3, 1.5)
				draw_line(Vector2(-8, 0), Vector2(0, -10), c3, 1.5)
				draw_line(Vector2(0, -6), Vector2(0, 6), c3, 1.5)
				draw_line(Vector2(-4, 0), Vector2(4, 0), c3, 1.5)
			"ian":
				# 이안: 돌 틈의 열쇠 구멍처럼 반짝이는 손잡이. 바로 옆이면 E 안내
				var c4 := Color(0.6, 1.0, 0.7, a)
				draw_circle(Vector2(0, -3), 3.0, c4)
				draw_rect(Rect2(-1.5, -1, 3, 8), c4)
				if close:
					var font: Font = ThemeDB.fallback_font
					draw_string(font, Vector2(-5, -20), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 1.0, 0.85, pulse))


# ---------------------------------------------------------------- 부술 수 있는 장식 (횃불·촛대·통·나무 상자)
# 어떤 공격(근접, 원거리, 서브웨폰)으로도 한 번에 부서진다. 몸으로 막지는 않는다
class Prop extends Node2D:
	signal broken(prop)
	var kind: String = "torch"   # torch 벽 횃불 / candle 촛대 / barrel 통 / crate 나무 상자
	var sub: String = ""         # 처음 한 번 떨어뜨릴 서브웨폰 ("" 이면 없음)
	var has_sprite: bool = false
	var _done: bool = false
	var _t: float = 0.0

	var _tex: Texture2D = null   # 통·나무 상자 새 도트 (assets/sprites/hd/prop_<종류>.png)

	func _ready() -> void:
		add_to_group("props")   # 방의 자식이라 캐릭터(방 다음에 그려짐) 뒤에 보인다
		if kind == "barrel" or kind == "crate":
			var pp: String = "res://assets/sprites/hd/prop_%s.png" % kind
			if ResourceLoader.exists(pp):
				_tex = load(pp)
				has_sprite = true   # 그림은 한 번만 그리면 됨
				queue_redraw()

	func _process(delta: float) -> void:
		if not has_sprite or sub != "":
			_t += delta
			queue_redraw()

	# 맞는 범위 (전역 좌표). 횃불은 벽에 걸려 있어서 조금 위
	func rect() -> Rect2:
		match kind:
			"torch":
				return Rect2(global_position + Vector2(-14.0, -78.0), Vector2(28.0, 62.0))
			"candle":
				return Rect2(global_position + Vector2(-13.0, -44.0), Vector2(26.0, 44.0))
		return Rect2(global_position + Vector2(-15.0, -30.0), Vector2(30.0, 30.0))

	func hit() -> void:
		if _done:
			return
		_done = true
		remove_from_group("props")
		broken.emit(self)
		queue_free()

	func _draw() -> void:
		if sub != "":
			# 서브웨폰이 든 횃불: 은은한 금빛 고리로 표시
			var a: float = 0.18 + 0.1 * sin(_t * 3.0)
			draw_circle(Vector2(0.0, -48.0 if kind == "torch" else -24.0), 22.0, Color(1.0, 0.85, 0.4, a))
		# 통·나무 상자 새 도트 (assets/sprites/hd/prop_<종류>.png, PixelLab, 1배, 바닥 가운데 기준)
		if _tex != null:
			# 옆에서 본 새 그림(2026-12-27) + 바닥에 닿은 곳의 어두운 접지 그림자
			var tw: float = float(_tex.get_width())
			draw_rect(Rect2(-tw * 0.5 - 2.0, -2.0, tw + 4.0, 3.0), Color(0.0, 0.0, 0.0, 0.4))
			draw_texture(_tex, Vector2(-tw * 0.5, -float(_tex.get_height())))
			return
		match kind:
			"barrel":
				var wood := Color(0.42, 0.27, 0.15)
				draw_rect(Rect2(-12.0, -28.0, 24.0, 28.0), wood)
				draw_rect(Rect2(-14.0, -22.0, 28.0, 16.0), wood.lightened(0.08))
				draw_rect(Rect2(-14.0, -22.0, 28.0, 3.0), Color(0.3, 0.3, 0.34))
				draw_rect(Rect2(-14.0, -9.0, 28.0, 3.0), Color(0.3, 0.3, 0.34))
				draw_rect(Rect2(-12.0, -28.0, 24.0, 3.0), wood.darkened(0.3))
				draw_line(Vector2(-4.0, -27.0), Vector2(-4.0, -1.0), wood.darkened(0.25), 1.0)
				draw_line(Vector2(5.0, -27.0), Vector2(5.0, -1.0), wood.darkened(0.25), 1.0)
			"crate":
				var w2 := Color(0.5, 0.36, 0.2)
				draw_rect(Rect2(-14.0, -26.0, 28.0, 26.0), w2)
				draw_rect(Rect2(-14.0, -26.0, 28.0, 26.0), w2.darkened(0.45), false, 2.0)
				draw_line(Vector2(-13.0, -25.0), Vector2(13.0, -1.0), w2.darkened(0.35), 3.0)
				draw_line(Vector2(-14.0, -13.0), Vector2(14.0, -13.0), w2.darkened(0.3), 2.0)
			"torch":
				if has_sprite:
					return
				draw_rect(Rect2(-3.0, -40.0, 6.0, 18.0), Color(0.35, 0.24, 0.15))
				draw_rect(Rect2(-6.0, -30.0, 12.0, 4.0), Color(0.3, 0.3, 0.34))
				var fl: float = 4.0 * sin(_t * 12.0)
				draw_colored_polygon(PackedVector2Array([Vector2(-7.0, -40.0), Vector2(7.0, -40.0), Vector2(fl * 0.5, -62.0 - fl)]), Color(1.0, 0.55, 0.15))
				draw_colored_polygon(PackedVector2Array([Vector2(-3.0, -40.0), Vector2(3.0, -40.0), Vector2(0.0, -52.0)]), Color(1.0, 0.9, 0.5))
			"candle":
				if has_sprite:
					return
				draw_rect(Rect2(-10.0, -3.0, 20.0, 3.0), Color(0.75, 0.6, 0.25))
				draw_rect(Rect2(-4.0, -22.0, 8.0, 19.0), Color(0.9, 0.85, 0.75))
				var f2: float = 2.0 * sin(_t * 10.0)
				draw_colored_polygon(PackedVector2Array([Vector2(-3.0, -22.0), Vector2(3.0, -22.0), Vector2(f2 * 0.4, -32.0 - f2)]), Color(1.0, 0.7, 0.25))


# ================================================================ 함정
# 지도 문자
#   ^  가시: 바닥 위 칸에 둔다. 밟으면 피해를 받고 튕겨 오른다 (방어력 무시)
#   K  떨어지는 천장: 천장(벽) 바로 아래에 둔다. 가로로 이어진 K가 한 덩어리. 아래에 사람이 오면 흔들리다가 떨어진다
#   m  움직이는 가로 발판 + _ 가로 길: 같은 줄에서 이어진 _ 끝에서 끝까지 왕복한다
#   k  움직이는 세로 발판 + : 세로 길: 발판 맨 왼쪽 칸의 위아래로 이어진 : 끝에서 끝까지 왕복한다
#   ~  독 늪: 바닥을 한 칸 파서 넣는다. 들어가면 느려지고 조금씩 피해 (방어력 무시)
const SPIKE_DMG := 8            # 가시 피해 = SPIKE_DMG + 구역 x SPIKE_DMG_ZONE
const SPIKE_DMG_ZONE := 3
const CRUSH_DMG := 14           # 떨어지는 천장 피해 = CRUSH_DMG + 구역 x CRUSH_DMG_ZONE
const CRUSH_DMG_ZONE := 4
const SWAMP_DMG := 2            # 독 늪 피해 (SWAMP_TICK 초마다). 상태 이상(독)이 생기면 그쪽으로 바꿀 자리
const SWAMP_TICK := 0.5
const PLAT_SPEED := 80.0        # 움직이는 발판 속도 (px/초)
const PLAT_WAIT := 0.6          # 발판이 끝에서 멈추는 시간
const CRUSH_SHAKE := 0.45       # 떨어지기 전에 흔들리는 시간 (피할 틈)
const CRUSH_GRAVITY := 2600.0
const CRUSH_MAX_FALL := 1100.0
const CRUSH_HOLD := 0.9         # 바닥에 닿은 뒤 머무는 시간
const CRUSH_RISE := 110.0       # 다시 올라가는 속도 (px/초)
const CRUSH_REST := 0.8         # 다 올라간 뒤 다시 떨어질 수 있을 때까지
const TRAP_SOLID := ["#", "=", "-", "b", "x", "O", "R", "Y", "j", "f", "/", "\\", "M", "L", "g", "G"]

var spike_tiles: Array = []      # 가시 칸 Vector2i
var swamp_tiles: Dictionary = {} # 독 늪 칸 Vector2i -> true
var deep_tiles: Dictionary = {}  # 깊은 물 칸(v) Vector2i -> true. water_tiles 에도 들어간다. 심연 잠수 능력이 없으면 떠밀려 올라온다 (player.gd touch_deep)
var water_tiles: Dictionary = {} # 물 칸(w) Vector2i -> true. 플레이어는 물속에서 느리게 움직인다 (player.gd touch_water)
var water_rect: Rect2 = Rect2()  # 물 전체를 감싸는 사각형 (방 좌표). 거대어(boss.gd)가 이 안을 헤엄친다


func _build_traps() -> void:
	for r in range(map.size()):
		var line: String = map[r]
		var c := 0
		while c < line.length():
			var ch: String = line[c]
			if ch == "K" or ch == "m" or ch == "k":
				var start := c
				while c < line.length() and line[c] == ch:
					c += 1
				_make_trap(ch, r, start, c - 1)
				continue
			if ch == "^":
				spike_tiles.append(Vector2i(c, r))
			elif ch == "~":
				swamp_tiles[Vector2i(c, r)] = true
			elif ch == "w":
				water_tiles[Vector2i(c, r)] = true
			elif ch == "v":
				water_tiles[Vector2i(c, r)] = true
				deep_tiles[Vector2i(c, r)] = true
			c += 1
	_build_water()
	if spike_tiles.is_empty() and swamp_tiles.is_empty():
		return
	var ground := TrapNode.new()
	ground.room = self
	ground.kind = "ground"
	add_child(ground)
	if swamp_tiles.is_empty():
		return
	# 늪 겉면은 캐릭터 앞에 그린다 (발이 늪에 잠겨 보이게)
	var front := TrapNode.new()
	front.room = self
	front.kind = "swamp_front"
	front.z_index = 3
	add_child(front)
	# 거품과 김 (pixelfx nature/toxic-puddle). 늪 겉면 두 칸마다 하나
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(room_id + ":swamp")
	var n := 0
	for t in swamp_tiles:
		var tv: Vector2i = t
		if swamp_tiles.has(tv + Vector2i(0, -1)):
			continue
		n += 1
		if n % 2 == 0:
			continue
		var spr: AnimatedSprite2D = fx_make("swamp_bubble", rng.randf() < 0.5, 0.5)
		if spr == null:
			break
		spr.position = Vector2(tv.x * TILE + TILE, tv.y * TILE + 8.0)
		spr.modulate.a = 0.85
		front.add_child(spr)
		spr.play()
		spr.frame = rng.randi_range(0, 119)


func _trap_floor_below(r: int, c0: int, c1: int) -> int:
	var best: int = map.size()
	for c in range(c0, c1 + 1):
		var rr: int = r + 1
		while rr < map.size() and not TRAP_SOLID.has(_map_ch(rr, c)):
			rr += 1
		best = mini(best, rr)
	return best


func _make_trap(ch: String, r: int, c0: int, c1: int) -> void:
	var w: float = float((c1 - c0 + 1) * TILE)
	if ch == "K":
		var cr := TrapNode.new()
		cr.room = self
		cr.kind = "crusher"
		cr.position = Vector2(c0 * TILE, r * TILE)
		var floor_r: int = _trap_floor_below(r, c0, c1)
		cr.d = {"w": w, "drop": float((floor_r - r - 1) * TILE), "y": 0.0, "v": 0.0, "state": "idle", "t": CRUSH_REST}
		add_child(cr)
		return
	var line: String = map[r]
	var p0 := Vector2(c0 * TILE, r * TILE)
	var p1 := p0
	if ch == "m":
		var a: int = c0
		while a - 1 >= 0 and line[a - 1] == "_":
			a -= 1
		var b: int = c1
		while b + 1 < line.length() and line[b + 1] == "_":
			b += 1
		p0 = Vector2(a * TILE, r * TILE)
		p1 = Vector2((b + 1) * TILE - w, r * TILE)
	else:
		var top: int = r
		while top - 1 >= 0 and _map_ch(top - 1, c0) == ":":
			top -= 1
		var bot: int = r
		while bot + 1 < map.size() and _map_ch(bot + 1, c0) == ":":
			bot += 1
		p0 = Vector2(c0 * TILE, top * TILE)
		p1 = Vector2(c0 * TILE, bot * TILE)
	# 길(레일)
	var track := TrapNode.new()
	track.room = self
	track.kind = "track"
	track.d = {"a": p0 + Vector2(w * 0.5, 6.0), "b": p1 + Vector2(w * 0.5, 6.0), "w": w, "h": ch == "m"}
	add_child(track)
	# 발판 몸체: 얇은 발판과 같은 한쪽 방향 충돌 (S+점프로 내려갈 수 있다)
	var body := TrapPlatform.new()
	body.room = self
	body.w = w
	body.p0 = p0
	body.p1 = p1
	body.speed = PLAT_SPEED
	body.wait_time = PLAT_WAIT
	body.start_pos = Vector2(c0 * TILE, r * TILE)
	body.collision_layer = PLATFORM_LAYER
	body.collision_mask = 0
	body.sync_to_physics = true
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(w, PLATFORM_THICK)
	shape.shape = box
	shape.position = Vector2(w * 0.5, PLATFORM_THICK * 0.5)
	shape.one_way_collision = true
	shape.one_way_collision_margin = 8.0
	body.add_child(shape)
	add_child(body)


# 함정 노드가 매 물리 프레임 부른다
func _trap_step(n, delta: float) -> void:
	match String(n.kind):
		"ground":
			_check_ground_traps()
			if not swamp_tiles.is_empty():
				n.d["t"] = float(n.d.get("t", 0.0)) + delta
		"swamp_front":
			n.d["t"] = float(n.d.get("t", 0.0)) + delta
			n.queue_redraw()
		"crusher":
			_crusher_step(n, delta)
		"water":
			n.d["t"] = float(n.d.get("t", 0.0)) + delta
			_check_water()
			n.queue_redraw()
		"deep":
			n.d["t"] = float(n.d.get("t", 0.0)) + delta
			n.queue_redraw()


# 가시와 독 늪: 플레이어의 몸이 닿았는지
func _check_ground_traps() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		if bool(p.is_down):
			continue
		var hr: Rect2 = p.hurt_rect()
		var lr := Rect2(to_local(hr.position), hr.size)
		for t in spike_tiles:
			var tv: Vector2i = t
			var sr := Rect2(tv.x * TILE + 4.0, tv.y * TILE + 18.0, TILE - 8.0, TILE - 18.0)
			if lr.intersects(sr):
				var dir: float = signf(lr.get_center().x - (tv.x * TILE + TILE / 2.0))
				if dir == 0.0:
					dir = -float(p.facing)
				_hazard_hit(p, SPIKE_DMG + zone * SPIKE_DMG_ZONE, Vector2(dir * 200.0, -430.0))
				break
		if not swamp_tiles.is_empty():
			var foot := Vector2(lr.get_center().x, lr.end.y - 6.0)
			var ft := Vector2i(int(floor(foot.x / TILE)), int(floor(foot.y / TILE)))
			if swamp_tiles.has(ft) and p.has_method("touch_swamp"):
				p.touch_swamp(SWAMP_DMG, SWAMP_TICK)


# ---------------------------------------------------------------- 물 (w)
# 지도의 w 칸은 물. 벽이 아니라 지나갈 수 있지만, 플레이어는 물속에서 느리게 걷고 천천히 가라앉으며
# 점프 대신 짧게 헤엄쳐 오른다 (player.gd touch_water). 보스 자리 B 가 물 옆에 있으면 그 칸도 물로 친다.
# 그림은 셰이더 하나: 출렁이는 수면, 깊을수록 짙어지는 색(2px 도트 + 디더), 비스듬한 빛줄기, 수면 아래와 바닥의 물그림자,
# 물 뒤 그림의 흔들림. 수면에서 바닥까지 이어진 칸들을 네모 하나로 묶어 그린다 (_water_runs)
const WATER_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
varying vec2 lp;
varying vec3 info;
void vertex() {
	lp = VERTEX;
	info = vec3(COLOR.r, COLOR.g * 4096.0, UV.y);
}
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}
float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a);
}
float stepped(float v, float n, float b) {
	return floor(v * n + b) / n;
}
void fragment() {
	float t = floor(TIME * 12.0) / 12.0;
	vec2 cell = floor(lp / 2.0);
	vec2 c = cell * 2.0;
	float b = bayer4(cell);
	float y = floor(info.z / 2.0) * 2.0;
	float open = step(0.5, info.x);
	float wave = 1.5 * sin(c.x * 0.031 + t * 1.3) + 1.2 * sin(c.x * 0.074 - t * 1.9) + 0.7 * sin(c.x * 0.17 + t * 2.7);
	float d = y - floor(wave / 2.0 + 0.5) * 2.0 * open;
	if (open > 0.5 && d < 0.0) {
		discard;
	}
	float k = clamp(d / 330.0, 0.0, 1.0);
	float px = max(abs(dFdx(lp.x)), 0.01);
	float sway = floor(1.6 * sin(c.y * 0.045 + t * 1.7) + 1.0 * sin(c.y * 0.11 - t * 2.3 + c.x * 0.012) + 0.5) * min(d / 30.0, 1.0);
	vec3 back = textureLod(screen_tex, SCREEN_UV + vec2(sway * SCREEN_PIXEL_SIZE.x / px, 0.0), 0.0).rgb;
	float ks = stepped(k, 9.0, b);
	vec3 body = mix(vec3(0.07, 0.35, 0.42), vec3(0.012, 0.075, 0.15), sqrt(ks));
	vec3 col = mix(back * mix(vec3(0.82, 1.0, 1.02), vec3(0.5, 0.78, 0.92), ks), body, mix(0.34, 0.56, ks));
	float u = c.x + d * 0.55;
	float s = 0.55 * sin(u * 0.0205 + t * 0.21) + 0.3 * sin(u * 0.047 - t * 0.16 + 1.0) + 0.15 * sin(u * 0.101 + t * 0.3);
	s = clamp((s - 0.18) / 0.6, 0.0, 1.0) * pow(1.0 - k, 1.6);
	col += vec3(0.10, 0.25, 0.25) * stepped(s, 4.0, b);
	float net = 1.0 - abs(sin(c.x * 0.055 + 1.7 * sin(c.x * 0.021 + t * 0.8) + d * 0.09 + t * 0.5));
	float net2 = 1.0 - abs(sin(c.x * 0.043 - 1.4 * sin(c.x * 0.027 - t * 0.6) - d * 0.12 - t * 0.7));
	float ca = step(1.62, net + net2);
	col += vec3(0.10, 0.24, 0.23) * ca * open * step(b, 1.0 - d / 46.0);
	float fl = info.y - y;
	col += vec3(0.08, 0.18, 0.17) * step(0.86, net) * step(fl, 6.0) * (1.0 - k * 0.6);
	if (open > 0.5) {
		float gl = sin(c.x * 0.09 - t * 2.2) * sin(c.x * 0.037 + t * 1.1);
		if (d < 2.0) {
			col = mix(vec3(0.42, 0.78, 0.82), vec3(0.93, 1.0, 1.0), step(0.45, gl));
		} else if (d < 4.0) {
			col = mix(col, vec3(0.24, 0.6, 0.66), gl > 0.1 ? 0.85 : 0.5);
		} else if (d < 12.0) {
			col = mix(col, vec3(0.2, 0.55, 0.6), 0.34 * (1.0 - (d - 4.0) / 8.0) + (gl > 0.5 ? 0.12 : 0.0));
		}
	}
	COLOR = vec4(col, 1.0);
}
"""
const WATER_TOP_GAP := 4.0      # 잔잔할 때 수면은 물 칸 윗변보다 이만큼 아래
const DEEP_BODY := Color(0.02, 0.06, 0.16, 0.45)   # 깊은 물(v): 물 위에 한 겹 더
const DEEP_GLINT := Color(0.3, 0.55, 0.85, 0.35)


func _build_water() -> void:
	if water_tiles.is_empty():
		return
	for r in range(map.size()):
		var line: String = map[r]
		for c in range(line.length()):
			if line[c] == "B" and (water_tiles.has(Vector2i(c - 1, r)) or water_tiles.has(Vector2i(c + 1, r))):
				water_tiles[Vector2i(c, r)] = true
	var c0 := 99999
	var r0 := 99999
	var c1 := -1
	var r1 := -1
	for t in water_tiles:
		var tv: Vector2i = t
		c0 = mini(c0, tv.x)
		r0 = mini(r0, tv.y)
		c1 = maxi(c1, tv.x)
		r1 = maxi(r1, tv.y)
	water_rect = Rect2(c0 * TILE, r0 * TILE, (c1 - c0 + 1) * TILE, (r1 - r0 + 1) * TILE)
	# 물은 캐릭터 앞에 그린다 (몸이 물에 잠겨 보이게)
	var wn := TrapNode.new()
	wn.room = self
	wn.kind = "water"
	wn.z_index = 3
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	wn.material = mat
	add_child(wn)
	if not deep_tiles.is_empty():
		var dn := TrapNode.new()
		dn.room = self
		dn.kind = "deep"
		dn.z_index = 3
		add_child(dn)
	# 물 바닥에서 올라오는 거품 (pixelfx water/bubble-stream). 물 칸 밖으로 나가지 않게 잘라 낸다 (수면에 닿으면 사라짐)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(room_id + ":water")
	for run in _water_runs():
		var rr: Rect2 = run["rect"]
		if rr.size.y < 4.0 * TILE:
			continue   # 벽 밑 좁은 물길에는 거품을 두지 않는다
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.position = rr.position + Vector2(0.0, 8.0 if bool(run["open"]) else 0.0)
		clip.size = rr.size - Vector2(0.0, 8.0 if bool(run["open"]) else 0.0)
		wn.add_child(clip)
		var bx: float = rng.randf_range(40.0, 130.0)
		while bx < rr.size.x - 24.0:
			var spr: AnimatedSprite2D = fx_make("water_stream", rng.randf() < 0.5, 1.0)
			if spr == null:
				break
			spr.position = Vector2(floorf(bx / 2.0) * 2.0, clip.size.y)
			spr.modulate = Color(0.75, 0.95, 1.0, 0.6)
			clip.add_child(spr)
			spr.play()
			spr.frame = rng.randi_range(0, 79)
			bx += rng.randf_range(150.0, 300.0)


# 물 칸을 위아래로 이어진 네모들로 묶는다: {rect, open(위가 트인 수면인지)}. 높이가 같은 옆 칸끼리 합친다
func _water_runs() -> Array:
	var runs: Array = []
	var cols: int = (map[0] as String).length()
	for c in range(cols):
		var r := 0
		while r < map.size():
			if not water_tiles.has(Vector2i(c, r)):
				r += 1
				continue
			var r0 := r
			while water_tiles.has(Vector2i(c, r)):
				r += 1
			var open: bool = r0 == 0 or (map[r0 - 1] as String)[c] != "#"
			var merged := false
			for run in runs:
				var q: Rect2 = run["rect"]
				if bool(run["open"]) == open and is_equal_approx(q.end.x, float(c * TILE)) and is_equal_approx(q.position.y, float(r0 * TILE)) and is_equal_approx(q.size.y, float((r - r0) * TILE)):
					q.size.x += float(TILE)
					run["rect"] = q
					merged = true
					break
			if not merged:
				runs.append({"rect": Rect2(c * TILE, r0 * TILE, TILE, (r - r0) * TILE), "open": open})
	return runs


# 이 물 칸 바로 위 수면의 높이 (방 좌표 y). 한 방에 높이가 다른 물이 둘 있을 수 있어 water_rect 윗변을 쓰면 안 된다
func _water_surface(t: Vector2i) -> float:
	var r: int = t.y
	while water_tiles.has(Vector2i(t.x, r - 1)):
		r -= 1
	return float(r * TILE)


# 몸 가운데가 물 칸에 있으면 물속이다
func _check_water() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		if not p.has_method("touch_water"):
			continue
		var hr: Rect2 = p.hurt_rect()
		var mid: Vector2 = to_local(hr.get_center())
		var mt := Vector2i(int(floor(mid.x / TILE)), int(floor(mid.y / TILE)))
		if water_tiles.has(mt):
			p.touch_water(to_global(Vector2(mid.x, _water_surface(mt))))
			if deep_tiles.has(mt) and p.has_method("touch_deep"):
				p.touch_deep()


# 셰이더에 넘기는 값: UV.y = 수면에서 잰 깊이(px), COLOR.r = 트인 수면인지, COLOR.g = 물 깊이 / 4096
func _draw_water(n) -> void:
	for run in _water_runs():
		var q: Rect2 = run["rect"]
		var up: float = 8.0 if bool(run["open"]) else 0.0   # 물결이 솟는 만큼 위로 조금 더 그린다
		var gap: float = WATER_TOP_GAP if bool(run["open"]) else 0.0
		var y0: float = q.position.y - up + gap
		var info := Color(1.0 if bool(run["open"]) else 0.0, q.size.y / 4096.0, 0.0, 1.0)
		var pts := PackedVector2Array([Vector2(q.position.x, y0), Vector2(q.end.x, y0), q.end, Vector2(q.position.x, q.end.y)])
		var uvs := PackedVector2Array([Vector2(0.0, -up), Vector2(1.0, -up), Vector2(1.0, q.size.y - gap), Vector2(0.0, q.size.y - gap)])
		n.draw_polygon(pts, PackedColorArray([info, info, info, info]), uvs)


# 깊은 물(v, PC 지도): 새 물 위에 한 겹 더 짙은 남색과 천천히 흐르는 2px 사선 물결. 물 셰이더가 색을 덮으므로 따로 그린다
func _draw_deep(n) -> void:
	var k: int = int(float(n.d.get("t", 0.0)) * 6.0) % 8
	for w in deep_tiles:
		var tv: Vector2i = w
		var x: float = float(tv.x * TILE)
		var y: float = float(tv.y * TILE)
		var y0: float = y + (12.0 if not water_tiles.has(tv + Vector2i(0, -1)) else 0.0)
		n.draw_rect(Rect2(x, y0, TILE, y + TILE - y0), DEEP_BODY)
		for i in range(4):
			n.draw_rect(Rect2(x + float((i * 8 + k) % 32), y + float(i * 8), 6.0, 2.0), DEEP_GLINT)


# 함정 피해: 방어력을 무시한다 (take_damage 가 빼는 만큼 미리 더해 준다). 무적·회피 중에는 안 맞는다
func _hazard_hit(p, amount: int, knock: Vector2) -> void:
	if float(p.invincible) > 0.0 or bool(p.is_down) or int(p.hp) <= 0:
		return
	var before: int = int(p.hp)
	p.take_damage(amount + int(p.defense), knock)
	if int(p.hp) < before:
		fx_spawn_centered(self, "hit_spark", p.global_position, knock.x < 0.0, 0.6)


func _crusher_step(n, delta: float) -> void:
	var d: Dictionary = n.d
	var st: String = String(d["state"])
	d["t"] = float(d["t"]) + delta
	var t: float = float(d["t"])
	match st:
		"idle":
			if t >= CRUSH_REST and float(d["drop"]) > 0.0 and _crusher_sees_player(n):
				d["state"] = "shake"
				d["t"] = 0.0
				sfx("wall_break", 0.55, -16.0)   # 덜컹, 사슬이 풀리는 소리
		"shake":
			if t >= CRUSH_SHAKE:
				d["state"] = "fall"
				d["t"] = 0.0
				d["v"] = 0.0
		"fall":
			var v: float = minf(float(d["v"]) + CRUSH_GRAVITY * delta, CRUSH_MAX_FALL)
			d["v"] = v
			var y: float = float(d["y"]) + v * delta
			if y >= float(d["drop"]):
				y = float(d["drop"])
				d["state"] = "down"
				d["t"] = 0.0
				d["y"] = y
				_crusher_land(n)
			d["y"] = y
			_crusher_hurt(n)
		"down":
			if t >= CRUSH_HOLD:
				d["state"] = "rise"
				d["t"] = 0.0
		"rise":
			var y2: float = maxf(float(d["y"]) - CRUSH_RISE * delta, 0.0)
			d["y"] = y2
			if y2 <= 0.0:
				d["state"] = "idle"
				d["t"] = 0.0
	if st != "idle" or String(d["state"]) != "idle":
		n.queue_redraw()


func _crusher_sees_player(n) -> bool:
	var w: float = float(n.d["w"])
	var top: float = n.position.y + TILE * 0.5
	var bottom: float = n.position.y + TILE + float(n.d["drop"]) + 8.0
	for p in get_tree().get_nodes_in_group("players"):
		if bool(p.is_down):
			continue
		var lp: Vector2 = to_local(p.global_position)
		if lp.x > n.position.x - 10.0 and lp.x < n.position.x + w + 10.0 and lp.y > top and lp.y < bottom:
			return true
	return false


func _crusher_hurt(n) -> void:
	var w: float = float(n.d["w"])
	var block := Rect2(n.position.x + 3.0, n.position.y + float(n.d["y"]), w - 6.0, TILE)
	var cx: float = n.position.x + w * 0.5
	for p in get_tree().get_nodes_in_group("players"):
		if bool(p.is_down):
			continue
		var hr: Rect2 = p.hurt_rect()
		var lr := Rect2(to_local(hr.position), hr.size)
		if lr.intersects(block):
			var dir: float = 1.0 if lr.get_center().x >= cx else -1.0
			_hazard_hit(p, CRUSH_DMG + zone * CRUSH_DMG_ZONE, Vector2(dir * 340.0, -180.0))


func _crusher_land(n) -> void:
	var w: float = float(n.d["w"])
	var foot := Vector2(n.position.x + w * 0.5, n.position.y + TILE + float(n.d["drop"]))
	fx_spawn_at(self, "crusher_dust", to_global(foot), false, clampf(w / 96.0, 0.4, 0.8))   # 쿵 먼지 (pixelfx impacts/heavy-landing)
	# 가까이 있을 때만 크게 들리고 화면이 흔들린다
	var near := false
	for p in get_tree().get_nodes_in_group("players"):
		if to_local(p.global_position).distance_to(foot) < 520.0:
			near = true
			break
	sfx("wall_break", 0.6, -3.0 if near else -14.0)
	if near and get_parent() != null and get_parent().has_method("_shake_camera"):
		get_parent().call("_shake_camera", 4.0, 0.22)


# ---------------------------------------------------------------- 함정 그리기
# 도트 그림: tools/make_traps.py(가시·천장·발판), 독 늪 겉면은 pixelfx nature/bog-surface. 그림이 없으면 옛 도형으로 그린다
const TRAP_ART_DIR := "res://assets/traps/"
const SWAMP_COLS := 4         # swamp_*.png: 64x32 칸(늪 두 칸 너비) 4열, 24장
const SWAMP_FRAMES := 24
const SWAMP_FPS := 10.0


static func trap_tex(id: String) -> Texture2D:
	return _art_tex(TRAP_ART_DIR + id + ".png")


# 왼쪽 / 가운데 / 오른쪽 / 한 칸짜리 네 칸 그림을 너비 w 만큼 이어 그린다
static func draw_trap_row(ci: CanvasItem, tex: Texture2D, at: Vector2, w: float) -> void:
	var n: int = maxi(int(round(w / TILE)), 1)
	var h: float = float(tex.get_height())
	for i in range(n):
		var k: int = 3 if n == 1 else (0 if i == 0 else (2 if i == n - 1 else 1))
		ci.draw_texture_rect_region(tex, Rect2(at.x + float(i * TILE), at.y, TILE, h), Rect2(float(k * TILE), 0.0, TILE, h))


func _trap_draw(n) -> void:
	match String(n.kind):
		"ground":
			_draw_spikes(n)
			for t in swamp_tiles:
				var tv: Vector2i = t
				n.draw_rect(Rect2(tv.x * TILE, tv.y * TILE, TILE, TILE), Color(0.05, 0.08, 0.04))   # 늪 바닥 어둠 (겉면 그림이 위를 덮는다)
		"swamp_front":
			_draw_swamp_front(n)
		"water":
			_draw_water(n)
		"deep":
			_draw_deep(n)
		"crusher":
			_draw_crusher(n)
		"track":
			_draw_track(n)


func _draw_spikes(n: CanvasItem) -> void:
	var tex: Texture2D = trap_tex("spikes")
	if tex != null:
		for t in spike_tiles:
			var sv: Vector2i = t
			var k: int = posmod(sv.x * 7 + sv.y * 3 + int(float(sv.x) / 4.0), 4)
			n.draw_texture_rect_region(tex, Rect2(sv.x * TILE, sv.y * TILE, TILE, TILE), Rect2(float(k * TILE), 0.0, TILE, TILE))
		return
	var dark := Color(0.16, 0.15, 0.19)
	var steel := Color(0.52, 0.52, 0.6)
	var lit := Color(0.78, 0.78, 0.86)
	for t in spike_tiles:
		var tv: Vector2i = t
		var x: float = float(tv.x * TILE)
		var y: float = float(tv.y * TILE)
		n.draw_rect(Rect2(x, y + 27.0, TILE, 5.0), dark)
		for i in range(4):
			var bx: float = x + float(i * 8)
			# 왼쪽 면은 밝게, 오른쪽 면은 어둡게 (빛이 왼쪽 위에서)
			n.draw_colored_polygon(PackedVector2Array([Vector2(bx, y + 28.0), Vector2(bx + 4.0, y + 14.0), Vector2(bx + 4.0, y + 28.0)]), lit)
			n.draw_colored_polygon(PackedVector2Array([Vector2(bx + 4.0, y + 14.0), Vector2(bx + 8.0, y + 28.0), Vector2(bx + 4.0, y + 28.0)]), steel)
			n.draw_rect(Rect2(bx + 3.0, y + 14.0, 2.0, 2.0), Color(0.62, 0.12, 0.12))   # 녹슨 핏자국 끝


func _draw_swamp_front(n) -> void:
	var t: float = float(n.d.get("t", 0.0))
	var top_tex: Texture2D = trap_tex("swamp_top")
	var deep_tex: Texture2D = trap_tex("swamp_deep")
	if top_tex != null and deep_tex != null:
		var f: int = int(t * SWAMP_FPS) % SWAMP_FRAMES
		var src := Vector2(float((f % SWAMP_COLS) * TILE * 2), float(int(float(f) / float(SWAMP_COLS)) * TILE))
		for c in swamp_tiles:
			var cv: Vector2i = c
			var tex: Texture2D = deep_tex if swamp_tiles.has(cv + Vector2i(0, -1)) else top_tex
			n.draw_texture_rect_region(tex, Rect2(cv.x * TILE, cv.y * TILE, TILE, TILE), Rect2(src + Vector2(float(posmod(cv.x, 2) * TILE), 0.0), Vector2(TILE, TILE)))
		return
	var body := Color(0.22, 0.36, 0.08, 0.6)
	var glow := Color(0.66, 0.86, 0.18, 0.9)
	for s in swamp_tiles:
		var tv: Vector2i = s
		var x: float = float(tv.x * TILE)
		var y: float = float(tv.y * TILE)
		var top: bool = not swamp_tiles.has(tv + Vector2i(0, -1))
		var y0: float = y + (6.0 if top else 0.0)
		n.draw_rect(Rect2(x, y0, TILE, y + TILE - y0), body)
		if top:
			# 출렁이는 겉면: 4px 조각마다 높이를 조금씩 흔든다
			for i in range(8):
				var wy: float = round(1.5 * sin(t * 2.2 + float(tv.x * 8 + i) * 0.7))
				n.draw_rect(Rect2(x + float(i * 4), y0 + wy, 4.0, 2.0), glow)


func _draw_crusher(n) -> void:
	var w: float = float(n.d["w"])
	var y: float = float(n.d["y"])
	var sx: float = 0.0
	if String(n.d["state"]) == "shake":
		sx = 2.0 if int(float(n.d["t"]) * 30.0) % 2 == 0 else -2.0
	var body_tex: Texture2D = trap_tex("crusher")
	var chain_tex: Texture2D = trap_tex("chain")
	if body_tex != null and chain_tex != null:
		# 사슬: 덩어리 윗면에서 천장까지. 12px 마디가 덩어리와 함께 내려온다
		for lx in [6.0, w - 14.0]:
			var cy: float = y
			while cy > 0.0:
				var ch: float = minf(12.0, cy)
				n.draw_texture_rect_region(chain_tex, Rect2(round(float(lx) + sx), round(cy - ch), 8.0, ch), Rect2(0.0, 12.0 - ch, 8.0, ch))
				cy -= 12.0
		draw_trap_row(n, body_tex, Vector2(sx, round(y)), w)
		var face: Texture2D = trap_tex("crusher_face")
		if face != null and w >= TILE * 2.0:
			n.draw_texture(face, Vector2(round(w * 0.5 - 11.0) + sx, round(y) + 4.0))
		_draw_crusher_dust(n, w)
		return
	var iron := Color(0.24, 0.23, 0.28)
	var iron_lit := Color(0.4, 0.39, 0.46)
	var iron_dark := Color(0.12, 0.11, 0.14)
	var teeth := Color(0.6, 0.6, 0.68)
	# 사슬 (천장에서 덩어리까지)
	var chain := Color(0.34, 0.32, 0.36)
	var k: float = 0.0
	while k < y + 4.0:
		for cx in [10.0, w - 10.0]:
			n.draw_rect(Rect2(cx - 2.0 + sx, k, 4.0, 6.0), chain, false, 1.0)
		k += 6.0
	# 무쇠 덩어리
	var body := Rect2(sx, y, w, 22.0)
	n.draw_rect(body, iron)
	n.draw_rect(Rect2(sx, y, w, 3.0), iron_lit)
	n.draw_rect(Rect2(sx, y + 19.0, w, 3.0), iron_dark)
	n.draw_rect(body, iron_dark, false, 1.0)
	var bx: float = 6.0
	while bx < w - 4.0:
		n.draw_rect(Rect2(sx + bx, y + 8.0, 3.0, 3.0), iron_lit)   # 리벳
		bx += 16.0
	# 아래쪽 이빨
	var i: float = 0.0
	while i < w:
		n.draw_colored_polygon(PackedVector2Array([Vector2(sx + i, y + 22.0), Vector2(sx + i + 8.0, y + 22.0), Vector2(sx + i + 4.0, y + 32.0)]), teeth)
		n.draw_line(Vector2(sx + i + 4.0, y + 22.0), Vector2(sx + i + 4.0, y + 31.0), iron_dark, 1.0)
		i += 8.0
	_draw_crusher_dust(n, w)


# 흔들릴 때 위에서 떨어지는 돌가루
func _draw_crusher_dust(n, w: float) -> void:
	if String(n.d["state"]) == "shake":
		var ft: float = float(n.d["t"])
		for j in range(3):
			var px: float = w * (0.25 + 0.25 * float(j))
			n.draw_rect(Rect2(px, -4.0 + fmod(ft * 90.0 + float(j) * 7.0, 20.0), 2.0, 2.0), Color(0.6, 0.55, 0.5, 0.8))


func _draw_track(n) -> void:
	var a: Vector2 = n.d["a"]
	var b: Vector2 = n.d["b"]
	var rail: Texture2D = trap_tex("rail")
	var end_tex: Texture2D = trap_tex("rail_end")
	if rail != null and end_tex != null:
		var total: float = a.distance_to(b)
		n.draw_set_transform(a.round(), (b - a).angle(), Vector2.ONE)   # 길은 가로 아니면 세로라 도트가 뭉개지지 않는다
		var s: float = 0.0
		while s < total:
			var seg: float = minf(16.0, total - s)
			n.draw_texture_rect_region(rail, Rect2(s, -3.0, seg, 6.0), Rect2(0.0, 0.0, seg, 6.0))
			s += 16.0
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		n.draw_texture(end_tex, a.round() - Vector2(8.0, 8.0))
		n.draw_texture(end_tex, b.round() - Vector2(8.0, 8.0))
		return
	var col := Color(0.3, 0.28, 0.32, 0.8)
	n.draw_line(a, b, col, 2.0)
	for e in [a, b]:
		var ev: Vector2 = e
		n.draw_circle(ev, 5.0, Color(0.36, 0.33, 0.3))
		n.draw_circle(ev, 2.0, Color(0.18, 0.16, 0.16))


# 함정 노드 하나 (가시·늪 바닥, 늪 겉면, 떨어지는 천장, 길). 움직임과 그리기는 방(room.gd)이 맡는다
# ---------------------------------------------------------------- 갈고리 고리 (o)
# 천장이나 허공에 박힌 쇠고리. 갈고리 사슬 능력이 있으면 공중에서 E(RB)로 걸어 매달린다.
# 플레이어는 그룹 "grapple_hooks" 로 고리를 찾는다 (player.gd _update_hook_target)
func _build_hooks() -> void:
	for pt in hook_points:
		var h := HookNode.new()
		h.position = pt
		h.z_index = 2
		h.scale = Vector2(2.0, 2.0)   # 다른 도트처럼 2배
		h.add_to_group("grapple_hooks")
		add_child(h)


class HookNode extends Node2D:
	const IRON_DARK := Color(0.1, 0.1, 0.13)
	const IRON := Color(0.42, 0.44, 0.5)
	const IRON_LIGHT := Color(0.72, 0.75, 0.82)
	const RUST := Color(0.45, 0.25, 0.14)

	func _draw() -> void:
		# 벽에서 뻗은 쇠 받침 (위쪽 칸이 벽이면 천장에 박힌 것처럼 보인다)
		draw_rect(Rect2(-3, -16, 6, 8), IRON_DARK)
		draw_rect(Rect2(-2, -16, 4, 7), IRON)
		draw_rect(Rect2(-2, -16, 1, 7), IRON_LIGHT)
		draw_rect(Rect2(-6, -16, 12, 3), IRON_DARK)
		draw_rect(Rect2(-5, -16, 10, 2), RUST)
		# 고리: 둥근 쇠고리 (어두운 테두리 위에 쇠, 왼쪽 위는 밝게, 아래 오른쪽은 녹)
		var c := Vector2(0, -1)
		draw_arc(c, 6.0, 0.0, TAU, 12, IRON_DARK, 4.0)
		draw_arc(c, 6.0, 0.0, TAU, 12, IRON, 2.0)
		draw_arc(c, 6.0, PI * 1.05, PI * 1.55, 4, IRON_LIGHT, 2.0)
		draw_arc(c, 6.0, PI * 0.1, PI * 0.4, 3, RUST, 2.0)


class TrapNode extends Node2D:
	var room = null      # 방 (room.gd). 타입을 안 붙여야 _trap_step/_trap_draw 를 부를 수 있다
	var kind: String = ""
	var d: Dictionary = {}

	func _physics_process(delta: float) -> void:
		if room != null:
			room._trap_step(self, delta)

	func _draw() -> void:
		if room != null:
			room._trap_draw(self)


# 움직이는 발판: p0 와 p1 사이를 왕복한다 (위치는 발판 왼쪽 위 모서리)
class TrapPlatform extends AnimatableBody2D:
	var room = null
	var w: float = 64.0
	var p0: Vector2 = Vector2.ZERO
	var p1: Vector2 = Vector2.ZERO
	var start_pos: Vector2 = Vector2.ZERO
	var speed: float = 80.0
	var wait_time: float = 0.6
	var _len: float = 0.0
	var _s: float = 0.0
	var _dir: float = 1.0
	var _wait: float = 0.0

	func _ready() -> void:
		_len = p0.distance_to(p1)
		_s = clampf(p0.distance_to(start_pos), 0.0, _len)
		position = start_pos
		queue_redraw()

	func _physics_process(delta: float) -> void:
		if _len <= 0.0:
			return
		if _wait > 0.0:
			_wait -= delta
			return
		_s += _dir * speed * delta
		if _s >= _len:
			_s = _len
			_dir = -1.0
			_wait = wait_time
		elif _s <= 0.0:
			_s = 0.0
			_dir = 1.0
			_wait = wait_time
		position = p0 + (p1 - p0) * (_s / _len)

	func _draw() -> void:
		var tex: Texture2D = room.trap_tex("platform") if room != null else null
		if tex != null:
			room.draw_trap_row(self, tex, Vector2.ZERO, w)
			var hub: Texture2D = room.trap_tex("platform_hub")
			if hub != null:
				draw_texture(hub, Vector2(round(w * 0.5) - 8.0, -1.0))
			return
		var wood := Color(0.42, 0.29, 0.17)
		var iron := Color(0.26, 0.25, 0.3)
		draw_rect(Rect2(0.0, 0.0, w, 10.0), wood)
		draw_rect(Rect2(0.0, 0.0, w, 2.0), wood.lightened(0.25))
		draw_rect(Rect2(0.0, 10.0, w, 4.0), iron)
		var x: float = 0.0
		while x <= w:
			draw_line(Vector2(x, 1.0), Vector2(x, 9.0), wood.darkened(0.35), 1.0)
			x += 16.0
		# 양 끝 쇠붙이와 가운데 고리 (레일에 걸려 있다)
		draw_rect(Rect2(0.0, -1.0, 5.0, 15.0), iron)
		draw_rect(Rect2(w - 5.0, -1.0, 5.0, 15.0), iron)
		draw_circle(Vector2(w * 0.5, 6.0), 4.0, iron.lightened(0.2))
		draw_circle(Vector2(w * 0.5, 6.0), 1.5, iron.darkened(0.5))


# ---------------------------------------------------------------- 세이브 룸 / 워프 룸 장식
func _process(delta: float) -> void:
	if not fake_tiles.is_empty():
		_check_fake_walls()
	if not _secret_walls.is_empty():
		_update_secret_walls()
	if not _kneel_spots.is_empty() or not _purge_spots.is_empty():
		_update_cond_secrets(delta)
	if arena and _arena_state < 2:
		_update_arena()
	if dark:
		_update_darkness()
	if kind != "" or boss_id != "" or not door_stands.is_empty() or not veil_tiles.is_empty():
		_t += delta
		queue_redraw()


# 휴식처 석상 그림 한 장을 발밑 가운데(foot) 기준으로 2배로 그린다. 그림이 없으면 false
func _draw_statue(id: String, foot: Vector2, flip: bool = false) -> bool:
	var k: float = STATUE_PIXEL
	var tex: Texture2D = _art_tex(STATUE_DIR + "hd/" + id + ".png")   # 새 그림체(PixelLab, 1배)가 있으면 먼저
	if tex != null:
		k = 1.0
	else:
		tex = _art_tex(STATUE_DIR + id + ".png")
	if tex == null:
		return false
	var w: float = float(tex.get_width()) * k
	var h: float = float(tex.get_height()) * k
	var dst := Rect2(foot.x - w * 0.5, foot.y - h, w, h)
	if flip:
		draw_set_transform(Vector2(foot.x * 2.0, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(tex, dst, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_texture_rect(tex, dst, false)
	return true


# 세이브 룸 기둥: 머리 16줄 / 몸통 16줄(되풀이) / 받침 16줄 (statue_pillar.png 32x48)
func _draw_statue_pillar(cx: float, top_y: float, floor_y: float) -> bool:
	var tex: Texture2D = _art_tex(STATUE_DIR + "statue_pillar.png")
	if tex == null:
		return false
	var k: float = STATUE_PIXEL
	var w: float = 32.0 * k
	var x0: float = cx - w * 0.5
	var seg: float = 16.0 * k
	draw_texture_rect_region(tex, Rect2(x0, floor_y - seg, w, seg), Rect2(0, 32, 32, 16))
	var y: float = floor_y - seg
	while y - seg > top_y + seg:
		draw_texture_rect_region(tex, Rect2(x0, y - seg, w, seg), Rect2(0, 16, 32, 16))
		y -= seg
	var rest: float = y - (top_y + seg)
	if rest > 0.0:
		draw_texture_rect_region(tex, Rect2(x0, top_y + seg, w, rest), Rect2(0, 16, 32, rest / k))
	draw_texture_rect_region(tex, Rect2(x0, top_y, w, seg), Rect2(0, 0, 32, 16))
	return true


# 석상의 빛: 세이브 여신상이 받쳐 든 푸른 구슬, 워프 문 안의 포털 (pixelfx 시트, 계속 재생)
const SAVE_ORB_UP := 104.0    # 바닥에서 구슬 이펙트 기준점까지 (구슬 한가운데는 그보다 52 위 = 여신상의 모은 손)
const WARP_PORTAL_SIZE := 1.0
const SHOW_SAVE_ORB := true   # 여신상 손 위 빛나는 구슬 (2026-12-20: 파란 수정만 숨기고 구슬은 그대로)
const HD_SAVE_ORB_UP := 128.0   # 새 여신상(hd/statue_save.png): 모은 두 손 바로 위
const HD_WARP_PORTAL := Vector2(0.62, 22.0)   # 새 아치 문(hd/statue_warp.png): 포털 크기, 바닥에서 띄우는 높이
func _statue_hd(id: String) -> bool:
	return _art_tex(STATUE_DIR + "hd/" + id + ".png") != null


func _place_hub_fx() -> void:
	if kind != "hub":
		return
	if SHOW_SAVE_ORB and save_stands.size() > 0 and _art_tex(STATUE_DIR + "statue_save.png") != null:
		var s: Vector2 = save_stands[0]
		var orb: AnimatedSprite2D = fx_make("save_orb", false, 0.5)
		if orb != null:
			orb.position = Vector2(s.x, s.y + 28.0 - (HD_SAVE_ORB_UP if _statue_hd("statue_save") else SAVE_ORB_UP))
			add_child(orb)
			orb.play()
	if warp_stands.size() > 0 and _art_tex(STATUE_DIR + "statue_warp.png") != null:
		var w: Vector2 = warp_stands[0]
		var hd_arch: bool = _statue_hd("statue_warp")
		var portal: AnimatedSprite2D = fx_make("warp_portal", false, HD_WARP_PORTAL.x if hd_arch else WARP_PORTAL_SIZE)
		if portal != null:
			portal.position = Vector2(w.x, w.y + 28.0 - (HD_WARP_PORTAL.y if hd_arch else 6.0))
			add_child(portal)
			portal.play()


# 세이브 룸: 날개 달린 여신상과 떠오르는 푸른 빛 알갱이
func _draw_save_decor() -> void:
	var s: Vector2 = save_stands[0] if save_stands.size() > 0 else Vector2(width_px * 0.5, height_px - 130.0)
	var floor_y := s.y + 28.0
	# 도트 그림이 있으면 그것으로 (기둥 둘 + 여신상, 빛은 pixelfx 구슬)
	if _draw_statue("statue_save", Vector2(s.x, floor_y)):
		if not _statue_hd("statue_save"):   # 새 여신상은 옛 기둥과 그림체가 달라 기둥을 뺌
			for dx in [-250.0, 250.0]:
				_draw_statue_pillar(s.x + dx, 120.0, floor_y)
		draw_string(ThemeDB.fallback_font, Vector2(s.x - 60.0, floor_y - 282.0), "SAVE", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color(0.6, 0.85, 1.0, 0.9))
		return
	var stone := Color(0.16, 0.18, 0.28)
	var light := Color(0.28, 0.32, 0.46)
	# 양쪽 기둥
	for dx in [-250.0, 250.0]:
		draw_rect(Rect2(s.x + dx - 22, 120, 44, floor_y - 120), Color(0.12, 0.13, 0.21))
		draw_rect(Rect2(s.x + dx - 30, 120, 60, 14), light)
		draw_rect(Rect2(s.x + dx - 30, floor_y - 14, 60, 14), light)
	# 받침대 계단
	draw_rect(Rect2(s.x - 70, floor_y - 20, 140, 20), light)
	draw_rect(Rect2(s.x - 50, floor_y - 40, 100, 20), stone)
	# 여신상 몸통 / 머리 / 날개 / 팔
	draw_colored_polygon(PackedVector2Array([
		Vector2(s.x - 26, floor_y - 40), Vector2(s.x + 26, floor_y - 40),
		Vector2(s.x + 14, floor_y - 170), Vector2(s.x - 14, floor_y - 170)]), stone)
	draw_circle(Vector2(s.x, floor_y - 188), 15.0, light)
	for sd in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(s.x + sd * 12, floor_y - 160), Vector2(s.x + sd * 96, floor_y - 230),
			Vector2(s.x + sd * 78, floor_y - 120), Vector2(s.x + sd * 14, floor_y - 100)]), Color(0.2, 0.23, 0.36))
		draw_line(Vector2(s.x + sd * 14, floor_y - 150), Vector2(s.x + sd * 40, floor_y - 118), light, 4.0)
	# 푸른 빛 알갱이가 천천히 떠오른다
	for i in range(18):
		var ph := fposmod(_t * 0.35 + float(i) * 0.137, 1.0)
		var px := s.x + sin(float(i) * 2.3 + _t * 0.6) * (60.0 + float(i % 5) * 28.0)
		var py := floor_y - 20.0 - ph * 260.0
		var a := sin(ph * PI) * 0.9
		var sz := 3.0 + float(i % 3) * 1.5
		var c := Color(0.5, 0.8, 1.0, a)
		draw_colored_polygon(PackedVector2Array([
			Vector2(px, py - sz * 1.6), Vector2(px + sz, py), Vector2(px, py + sz * 1.6), Vector2(px - sz, py)]), c)
	draw_string(ThemeDB.fallback_font, Vector2(s.x - 60.0, floor_y - 262.0), "SAVE", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color(0.6, 0.85, 1.0, 0.9))


# 워프 룸: 아치 문, 양쪽의 그리핀 석상, 일렁이는 빛의 문
func _draw_warp_decor() -> void:
	var s: Vector2 = warp_stands[0] if warp_stands.size() > 0 else Vector2(width_px * 0.5, height_px - 130.0)
	var floor_y := s.y + 28.0
	# 도트 그림이 있으면 그것으로: 작아진 아치 문(128x184) + 그리핀 둘, 문 안의 빛은 pixelfx 포털
	if _draw_statue("statue_warp", Vector2(s.x, floor_y)):
		if not _statue_hd("statue_warp"):   # 새 아치 문은 옛 그리핀과 그림체가 달라 뺌
			_draw_statue("statue_griffin", Vector2(s.x - 112.0, floor_y))
			_draw_statue("statue_griffin", Vector2(s.x + 112.0, floor_y), true)
		draw_string(ThemeDB.fallback_font, Vector2(s.x - 60.0, floor_y - 196.0), "WARP", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color(0.8, 0.7, 1.0, 0.9))
		return
	var stone := Color(0.20, 0.17, 0.12)
	var light := Color(0.38, 0.32, 0.22)
	# 아치 문틀
	draw_rect(Rect2(s.x - 90, floor_y - 250, 28, 250), stone)
	draw_rect(Rect2(s.x + 62, floor_y - 250, 28, 250), stone)
	draw_rect(Rect2(s.x - 100, floor_y - 270, 200, 26), light)
	# 빛의 문 (천천히 일렁임)
	var pulse := 0.5 + 0.5 * sin(_t * 2.0)
	draw_rect(Rect2(s.x - 62, floor_y - 244, 124, 244), Color(0.35, 0.2, 0.7, 0.35 + 0.15 * pulse))
	for i in range(5):
		var w := 14.0 + float(i) * 18.0
		draw_arc(Vector2(s.x, floor_y - 120), w + pulse * 4.0, 0.0, TAU, 28, Color(0.7, 0.55, 1.0, 0.5 - float(i) * 0.08), 2.0)
	# 바닥 마법진
	draw_arc(Vector2(s.x, floor_y - 2), 46.0, 0.0, TAU, 32, Color(0.7, 0.55, 1.0, 0.6), 2.0)
	# 그리핀 석상 (양쪽)
	for sd in [-1.0, 1.0]:
		var gx: float = s.x + sd * 190.0
		draw_rect(Rect2(gx - 36, floor_y - 30, 72, 30), light)
		draw_colored_polygon(PackedVector2Array([
			Vector2(gx - 26, floor_y - 30), Vector2(gx + 26, floor_y - 30),
			Vector2(gx + 18, floor_y - 90), Vector2(gx - 18, floor_y - 90)]), stone)
		# 머리(문을 향해 있다)
		draw_circle(Vector2(gx - sd * 6.0, floor_y - 104), 14.0, stone)
		draw_colored_polygon(PackedVector2Array([
			Vector2(gx - sd * 16.0, floor_y - 108), Vector2(gx - sd * 34.0, floor_y - 100),
			Vector2(gx - sd * 16.0, floor_y - 96)]), Color(0.45, 0.36, 0.2))
		# 날개
		draw_colored_polygon(PackedVector2Array([
			Vector2(gx + sd * 8.0, floor_y - 84), Vector2(gx + sd * 62.0, floor_y - 150),
			Vector2(gx + sd * 50.0, floor_y - 70)]), Color(0.26, 0.22, 0.15))
	# 일렁이는 빛 알갱이
	for i in range(12):
		var ph := fposmod(_t * 0.5 + float(i) * 0.19, 1.0)
		var px := s.x + sin(float(i) * 1.7 + _t) * 50.0
		draw_circle(Vector2(px, floor_y - 10.0 - ph * 220.0), 2.5, Color(0.8, 0.7, 1.0, sin(ph * PI) * 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(s.x - 60.0, floor_y - 284.0), "WARP", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color(0.8, 0.7, 1.0, 0.9))


# 보스·결투장 문과 능력 문(M 봉인, L 자물쇠)을 구역 문 도트로 그린다
func _draw_gate_doors() -> void:
	for side in ["left", "right"]:
		var closed: bool = bool(gate_closed[side])
		for col in _gate_columns(gate_tiles[side]):
			_draw_gate_art(col, int(DOOR_ART["gate"] if closed else DOOR_ART["gate_open"]), Color(1, 1, 1, 1.0 if closed else 0.85))
	var glow := 0.85 + 0.15 * sin(_t * 3.0)
	for ab in ["seal_break", "key"]:
		var open: bool = bool(ability_open[ab])
		for col in _gate_columns(ability_tiles[ab]):
			if open:
				_draw_gate_art(col, int(DOOR_ART["frame_open"]), Color(1, 1, 1, 0.8))
			elif ab == "seal_break":
				_draw_gate_art(col, int(DOOR_ART[ab]), Color(glow, glow * 0.95, 1.0))   # 봉인은 숨 쉬듯 일렁인다
				var top: Vector2i = col[0]
				var h: float = float(col.size()) * TILE
				draw_rect(Rect2(top.x * TILE - 4.0, top.y * TILE, TILE + 8.0, h), Color(0.6, 0.3, 0.95, 0.06 + 0.05 * sin(_t * 3.0)))
			else:
				_draw_gate_art(col, int(DOOR_ART[ab]), Color(1, 1, 1))


# 문: 서 있는 자리에서 E를 누르면 다른 방으로 이동한다 (화살표는 위/아래 방향)
func _draw_doors() -> void:
	for d in door_stands.keys():
		var s: Vector2 = door_stands[d]
		var fy := s.y + 28.0
		var info: Dictionary = door_dest.get(d, {})
		var up: bool = String(info.get("dir", "down")) == "up"
		var pulse := 0.5 + 0.5 * sin(_t * 2.5)
		if bool(info.get("well", false)):
			_draw_well(s, fy)   # 숨겨진 진보스로 내려가는 옛 우물
			continue
		if _door_tex != null:
			# 구역 문 도트 (아래 가운데가 바닥). 문틈으로 새는 빛과 문 위에 떠 있는 화살표
			var dr: Rect2 = DOOR_ART["door"]
			var dw: float = dr.size.x * STATUE_PIXEL
			var dh: float = dr.size.y * STATUE_PIXEL
			draw_texture_rect_region(_door_tex, Rect2(s.x - dw / 2.0, fy - dh, dw, dh),
				Rect2(dr.position * STATUE_PIXEL, dr.size * STATUE_PIXEL))
			draw_rect(Rect2(s.x - 16.0, fy - 6.0, 32.0, 2.0), Color(0.8, 0.7, 1.0, 0.25 + 0.35 * pulse))
			var ay := fy - dh - 14.0 + sin(_t * 3.0) * 3.0
			var sg := -1.0 if up else 1.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(s.x, ay + sg * 9.0), Vector2(s.x - 10.0, ay - sg * 7.0), Vector2(s.x + 10.0, ay - sg * 7.0)]),
				Color(0.1, 0.06, 0.16, 0.8))
			draw_colored_polygon(PackedVector2Array([
				Vector2(s.x, ay + sg * 6.0), Vector2(s.x - 7.0, ay - sg * 5.0), Vector2(s.x + 7.0, ay - sg * 5.0)]),
				Color(0.85, 0.8, 1.0, 0.65 + 0.3 * pulse))
			continue
		draw_rect(Rect2(s.x - 22.0, fy - 72.0, 44.0, 72.0), Color(0.06, 0.05, 0.11))
		draw_rect(Rect2(s.x - 22.0, fy - 72.0, 44.0, 72.0), Color(0.55, 0.5, 0.82), false, 3.0)
		draw_rect(Rect2(s.x - 15.0, fy - 65.0, 30.0, 65.0), Color(0.35, 0.3, 0.75, 0.2 + 0.2 * pulse))
		var cy := fy - 38.0
		var sgn := -1.0 if up else 1.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(s.x, cy + sgn * 10.0), Vector2(s.x - 9.0, cy - sgn * 6.0), Vector2(s.x + 9.0, cy - sgn * 6.0)]),
			Color(0.85, 0.8, 1.0, 0.65 + 0.3 * pulse))


# 왕실 묘지의 옛 우물 (숨겨진 진보스 혼돈의 목소리로 내려가는 문). 봉인 중에는 사슬과 자홍 봉인 문양, 풀리면 검붉은 빛이 솟는다
func _draw_well(s: Vector2, fy: float) -> void:
	var stone := Color(0.32, 0.29, 0.36)
	var dark := Color(0.16, 0.14, 0.2)
	# 우물 지붕 기둥과 도르래 들보
	draw_rect(Rect2(s.x - 44.0, fy - 96.0, 8.0, 96.0), dark)
	draw_rect(Rect2(s.x + 36.0, fy - 96.0, 8.0, 96.0), dark)
	draw_rect(Rect2(s.x - 50.0, fy - 102.0, 100.0, 8.0), stone)
	draw_line(Vector2(s.x, fy - 94.0), Vector2(s.x, fy - 46.0), Color(0.45, 0.4, 0.35), 2.0)
	# 돌 테두리
	draw_rect(Rect2(s.x - 40.0, fy - 34.0, 80.0, 34.0), stone)
	for i in range(4):
		draw_line(Vector2(s.x - 40.0 + 20.0 * float(i), fy - 34.0), Vector2(s.x - 40.0 + 20.0 * float(i), fy), dark, 2.0)
	draw_line(Vector2(s.x - 40.0, fy - 17.0), Vector2(s.x + 40.0, fy - 17.0), dark, 2.0)
	draw_rect(Rect2(s.x - 44.0, fy - 40.0, 88.0, 8.0), stone.lightened(0.15))
	draw_rect(Rect2(s.x - 34.0, fy - 46.0, 68.0, 6.0), Color(0.02, 0.0, 0.03))   # 검은 우물 입
	var pulse := 0.5 + 0.5 * sin(_t * 2.0)
	if well_open:
		# 봉인이 풀렸다: 우물에서 검붉은 빛과 알갱이가 솟는다
		draw_rect(Rect2(s.x - 30.0, fy - 130.0, 60.0, 84.0), Color(1.0, 0.25, 0.6, 0.06 + 0.06 * pulse))
		for i in range(6):
			var ph := fposmod(_t * 0.5 + float(i) / 6.0, 1.0)
			draw_circle(Vector2(s.x - 24.0 + float(i) * 10.0, fy - 46.0 - ph * 90.0), 2.0, Color(1.0, 0.4, 0.75, sin(ph * PI) * 0.8))
		var ay := fy - 120.0 + sin(_t * 3.0) * 3.0
		draw_colored_polygon(PackedVector2Array([Vector2(s.x, ay + 6.0), Vector2(s.x - 7.0, ay - 5.0), Vector2(s.x + 7.0, ay - 5.0)]),
			Color(1.0, 0.6, 0.85, 0.65 + 0.3 * pulse))
	else:
		# 봉인: 엇갈린 사슬과 희미하게 숨 쉬는 문양
		var chain := Color(0.55, 0.52, 0.6)
		draw_line(Vector2(s.x - 42.0, fy - 40.0), Vector2(s.x + 42.0, fy - 6.0), chain, 3.0)
		draw_line(Vector2(s.x + 42.0, fy - 40.0), Vector2(s.x - 42.0, fy - 6.0), chain, 3.0)
		draw_arc(Vector2(s.x, fy - 22.0), 12.0, 0.0, TAU, 20, Color(0.9, 0.2, 0.55, 0.25 + 0.35 * pulse), 2.0)
		draw_arc(Vector2(s.x, fy - 22.0), 6.0, 0.0, TAU, 12, Color(0.9, 0.2, 0.55, 0.2 + 0.3 * pulse), 2.0)


# ---------------------------------------------------------------- 보스방 장식: 보스의 성격에 맞는 배경
# 도트 그림 assets/decor/boss/<이름>.png (python3 tools/boss_decor.py, 1픽셀 = 화면 2픽셀). 새 그림을 넣으면 아래 표에도 추가
# [칸 너비, 기준점 x, 기준점 y]  기준점은 그림 픽셀. 매다는 것은 위 가운데, 세우는 것은 발밑 가운데
const BOSS_DECOR_DIR := "res://assets/decor/boss/"
const BOSS_DECOR := {
	"banner": [62, 32, 0], "lantern": [22, 11, 0], "grave": [44, 22, 56], "mist": [256, 0, 40],
	"gear_big": [110, 55, 55], "gear_small": [78, 39, 39], "pendulum": [40, 20, 0],
	"shelf": [66, 33, 150], "tome": [34, 17, 12], "cage": [50, 25, 0], "chain": [7, 3, 0], "shackle": [20, 10, 0],
	"ribs": [150, 75, 84], "dragon_skull": [92, 46, 56], "throne": [78, 39, 142], "nest": [128, 64, 54], "eye": [34, 17, 13],
}


# 장식 한 칸을 그린다. at = 기준점 자리. 화면 2픽셀 칸에 맞춰서 움직여도 도트가 고르게 보인다
func _decor(id: String, at: Vector2, frame: int = 0, flip: bool = false, tint: Color = Color(1, 1, 1, 1)) -> void:
	var tex: Texture2D = _boss_decor_tex(id)
	if tex == null:
		return
	var d: Array = BOSS_DECOR[id]
	var fw: float = float(d[0])
	var fh: float = float(tex.get_height())
	var ax: float = float(d[1])
	if flip:
		ax = fw - ax
	var pos := Vector2(roundf(at.x / 2.0) * 2.0 - ax * 2.0, roundf(at.y / 2.0) * 2.0 - float(d[2]) * 2.0)
	var dst := Rect2(pos, Vector2(fw, fh) * 2.0)
	if flip:   # 너비가 음수면 좌우로 뒤집어 그린다
		dst = Rect2(pos, Vector2(-fw, fh) * 2.0)
	draw_texture_rect_region(tex, dst, Rect2(float(frame) * fw, 0.0, fw, fh), tint)


var _decor_cache: Dictionary = {}


func _boss_decor_tex(id: String) -> Texture2D:
	if not _decor_cache.has(id):
		var path: String = BOSS_DECOR_DIR + id + ".png"
		_decor_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _decor_cache[id]


# 천장에 매달린 줄이나 막대: 아래로 갈수록 크게 흔들리게 2픽셀 칸으로 그리고, 끝점을 돌려준다
func _decor_rope(top: Vector2, length: float, sway: float, wide: float, col: Color) -> Vector2:
	var y: float = 0.0
	while y < length:
		var k: float = y / length
		draw_rect(Rect2(roundf((top.x + sway * k) / 2.0) * 2.0 - wide * 0.5, top.y + y, wide, 2.0), col)
		y += 2.0
	return top + Vector2(sway, length)


# 천장에 매달린 쇠사슬: 고리 그림을 이어 붙인다
func _decor_chain(top: Vector2, links: int, sway: float) -> Vector2:
	for k in range(links):
		var f: float = float(k) / float(maxi(links, 1))
		_decor("chain", top + Vector2(sway * f, float(k) * 28.0))
	return top + Vector2(sway, float(links) * 28.0)


# 떠오르는 불씨·알갱이: 네모 도트
func _decor_motes(count: int, rise: float, speed: float, col: Color, floor_y: float) -> void:
	for i in range(count):
		var ph: float = fposmod(_t * speed + float(i) * 0.137, 1.0)
		var x: float = width_px * fposmod(float(i) * 0.381 + 0.05, 1.0) + sin(_t * 0.9 + float(i) * 1.7) * 14.0
		var sz: float = 4.0 if i % 3 == 0 else 2.0
		draw_rect(Rect2(roundf(x / 2.0) * 2.0, roundf((floor_y - ph * rise) / 2.0) * 2.0, sz, sz), Color(col.r, col.g, col.b, sin(ph * PI) * col.a))


# 보스방의 움직이는 빛 (pixelfx): 묘지의 도깨비불, 우물 밑바닥의 소용돌이
func _place_boss_fx() -> void:
	var floor_y: float = height_px - 3.0 * TILE
	match boss_id:
		"gravekeeper", "undertaker":
			for i in range(5):
				var wisp: AnimatedSprite2D = fx_attach(self, "bg_wisp", 0.5)
				if wisp == null:
					return
				wisp.position = Vector2(width_px * (0.13 + 0.185 * float(i)), floor_y - 92.0 - float((i * 37) % 70))
				wisp.frame = (i * 9) % 45
				wisp.modulate = Color(0.85, 1.0, 0.9, 0.75)
		"chaos":
			var vor: AnimatedSprite2D = fx_attach(self, "chaos_vortex", 1.5)
			if vor != null:
				vor.position = Vector2(width_px * 0.5, floor_y - 60.0)
				vor.speed_scale = 0.4
				vor.modulate = Color(0.75, 0.55, 0.7, 0.35)


func _draw_boss_decor() -> void:
	var floor_y: float = height_px - 3.0 * TILE
	var w: float = width_px
	match boss_id:
		"knight":   # 기사: 천장에 늘어진 칼 문장 군기
			for i in range(4):
				_decor("banner", Vector2(w * (0.17 + 0.22 * float(i)), 32.0))
		"captain":   # 도적: 흔들리는 등불, 쌓아 둔 약탈품
			for i in range(5):
				var lx: float = w * (0.1 + 0.2 * float(i))
				var ly: float = 110.0 + float(i % 2) * 50.0
				var end: Vector2 = _decor_rope(Vector2(lx, 0.0), ly, sin(_t * 1.6 + float(i)) * 10.0, 2.0, Color(0.17, 0.12, 0.10))
				draw_circle(end + Vector2(0.0, 40.0), 58.0, Color(1.0, 0.6, 0.25, 0.05))
				draw_circle(end + Vector2(0.0, 40.0), 34.0, Color(1.0, 0.65, 0.3, 0.08))
				_decor("lantern", end)
			for i in range(3):
				var cx: float = w * (0.2 + 0.3 * float(i))
				_decor_loot("prop_crate", Vector2(cx - 20.0, floor_y))
				_decor_loot("prop_barrel" if i % 2 == 0 else "prop_crate", Vector2(cx + 22.0, floor_y))
				_decor_loot("prop_crate", Vector2(cx - 2.0, floor_y - 36.0))
		"gravekeeper", "undertaker":   # 사령술사: 비석과 낮게 흐르는 안개 (도깨비불은 _place_boss_fx)
			for i in range(7):
				_decor("grave", Vector2(w * (0.075 + 0.142 * float(i)), floor_y), (i * 2) % 3, i % 2 == 1)
			for i in range(3):
				var mx: float = fposmod(_t * (9.0 + 5.0 * float(i)) + float(i) * 190.0, 512.0) - 512.0
				while mx < w:
					_decor("mist", Vector2(mx, floor_y + 4.0 - 26.0 * float(i)), 0, false, Color(1, 1, 1, 0.85 - 0.2 * float(i)))
					mx += 512.0
		"clockwarden":   # 기계: 맞물려 도는 톱니바퀴와 시계추
			var tick: int = int(_t * 7.0)
			_decor("gear_big", Vector2(w * 0.17, 150.0), tick % 8)
			_decor("gear_small", Vector2(w * 0.17 + 166.0, 208.0), 7 - tick % 8)
			_decor("gear_big", Vector2(w * 0.83, 150.0), 7 - tick % 8)
			_decor("gear_small", Vector2(w * 0.83 - 166.0, 208.0), tick % 8)
			var pend: float = sin(_t * 1.5) * 0.42
			var bob: Vector2 = _decor_rope(Vector2(w * 0.5, 0.0), cos(pend) * 210.0, sin(pend) * 210.0, 6.0, Color(0.36, 0.27, 0.12))
			_decor("pendulum", bob)
		"librarian":   # 마법사: 책장과 떠다니며 책장이 넘어가는 마법서
			for i in range(4):
				_decor("shelf", Vector2(w * (0.11 + 0.26 * float(i)), floor_y), i % 2)
			for i in range(6):
				var bp := Vector2(w * (0.12 + 0.152 * float(i)), 190.0 + float(i % 3) * 34.0 + sin(_t * 1.2 + float(i) * 1.7) * 18.0)
				draw_circle(bp, 30.0, Color(0.7, 0.45, 1.0, 0.07))
				var page: int = int(_t * 9.0 + float(i) * 11.0) % 30   # 가끔 한 장씩 넘긴다
				_decor("tome", bp, page if page < 6 else 0, i % 2 == 1)
			_decor_motes(16, 420.0, 0.07, Color(0.8, 0.6, 1.0, 0.6), floor_y)
		"warden":   # 간수: 사슬에 매달린 철창과 족쇄
			for i in range(4):
				var gx: float = w * (0.13 + 0.25 * float(i))
				_decor("cage", _decor_chain(Vector2(gx, 0.0), 3 + i % 2, sin(_t * 0.9 + float(i) * 1.3) * 7.0), i % 2, i >= 2)
			for i in range(3):
				var sx: float = w * (0.255 + 0.25 * float(i))
				_decor("shackle", _decor_chain(Vector2(sx, 0.0), 6 + (i * 2) % 3, sin(_t * 1.1 + float(i)) * 5.0))
		"wyrm":   # 용: 먼저 죽은 용의 뼈와 불씨
			_decor("ribs", Vector2(w * 0.24, floor_y))
			_decor("ribs", Vector2(w * 0.66, floor_y), 0, true)
			_decor("dragon_skull", Vector2(w * 0.46, floor_y))
			_decor_motes(22, floor_y - 40.0, 0.16, Color(1.0, 0.55, 0.2, 0.85), floor_y)
		"king":   # 왕: 옥좌와 높은 기둥
			for i in range(4):
				_draw_king_column(w * [0.09, 0.3, 0.7, 0.91][i], floor_y)
			_decor("throne", Vector2(w * 0.5, floor_y))
			_decor_motes(14, 500.0, 0.13, Color(0.7, 0.4, 1.0, 0.75), floor_y)
		"tempest":   # 폭풍의 여왕: 알이 든 둥지, 비스듬한 비, 가끔 번쩍이는 하늘
			var flash_k: float = maxf(sin(_t * 0.9) - 0.96, 0.0) * 25.0
			if flash_k > 0.0:
				draw_rect(Rect2(0, 0, w, floor_y), Color(0.7, 0.85, 1.0, flash_k * 0.12))
			for i in range(3):
				_decor("nest", Vector2(w * (0.17 + 0.33 * float(i)), floor_y + 2.0), 0, i == 1)
			for i in range(44):
				var rx: float = fposmod(float(i) * 61.3 + _t * 260.0, w + 200.0) - 100.0
				var ry: float = fposmod(float(i) * 97.1 + _t * 620.0, floor_y)
				for k in range(4):   # 두 픽셀 너비 도트 빗줄기
					draw_rect(Rect2(roundf(rx / 2.0) * 2.0 - 2.0 * float(k), roundf(ry / 2.0) * 2.0 + 6.0 * float(k), 2.0, 6.0), Color(0.6, 0.75, 1.0, 0.12 + 0.05 * float(k)))
		"chaos":   # 혼돈의 목소리: 우물 밑바닥. 벽에 박혀 깜박이는 눈들 (소용돌이는 _place_boss_fx)
			for i in range(9):
				var ep := Vector2(w * (0.08 + 0.105 * float(i)), floor_y - 150.0 - float((i * 53) % 220))
				var open: float = clampf(sin(_t * 0.7 + float(i) * 1.9) * 6.0 + 2.0, 0.0, 3.0)
				_decor("eye", ep, int(open), i % 2 == 1, Color(0.75, 0.7, 0.75, 1.0))
			_decor_motes(18, 520.0, 0.11, Color(1.0, 0.35, 0.65, 0.7), floor_y)


# 약탈품 더미: 부술 수 있는 상자·통과 헷갈리지 않게 어둡게
func _decor_loot(id: String, foot: Vector2) -> void:
	var key: String = "hd/" + id
	if not _decor_cache.has(key):
		var path: String = "res://assets/sprites/hd/" + id + ".png"
		_decor_cache[key] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _decor_cache[key]
	if tex != null:
		draw_texture(tex, Vector2(roundf(foot.x - float(tex.get_width()) * 0.5), foot.y - float(tex.get_height())), Color(0.6, 0.5, 0.52))


# 왕좌의 방 기둥: 머리 24줄 / 몸통 32줄 되풀이 / 받침 20줄
func _draw_king_column(x: float, floor_y: float) -> void:
	var tex: Texture2D = _boss_decor_tex("king_column")
	if tex == null:
		return
	var x0: float = roundf(x / 2.0) * 2.0 - 34.0
	var y: float = 32.0
	draw_texture_rect_region(tex, Rect2(x0, y, 68.0, 48.0), Rect2(0, 0, 34, 24))
	y += 48.0
	while y < floor_y - 40.0:
		var h: float = minf(64.0, floor_y - 40.0 - y)
		draw_texture_rect_region(tex, Rect2(x0, y, 68.0, h), Rect2(0, 24, 34, h * 0.5))
		y += h
	draw_texture_rect_region(tex, Rect2(x0, floor_y - 40.0, 68.0, 40.0), Rect2(0, 56, 34, 20))


# 그림자 장막: 검보라색 막 위로 흔들리는 빛줄기와 떠오르는 알갱이
func _draw_veils() -> void:
	for t in veil_tiles:
		var x0: float = float(t.x * TILE)
		var y0: float = float(t.y * TILE)
		draw_rect(Rect2(x0, y0, TILE, TILE), Color(0.07, 0.02, 0.12, 0.82))
		for i in range(3):
			var ph: float = _t * 2.6 + float(t.y) * 0.9 + float(i) * 2.1
			var lx: float = x0 + 7.0 + float(i) * 9.0 + sin(ph) * 3.0
			var lx2: float = x0 + 7.0 + float(i) * 9.0 + sin(ph + 1.2) * 3.0
			draw_line(Vector2(lx, y0), Vector2(lx2, y0 + TILE), Color(0.62, 0.32, 0.95, 0.35 + 0.25 * sin(ph * 0.7)), 2.0)
		var mote: float = fposmod(_t * 0.8 + float(t.x * 7 + t.y * 3) * 0.13, 1.0)
		draw_circle(Vector2(x0 + 16.0 + sin(_t * 3.0 + float(t.y)) * 6.0, y0 + TILE - mote * TILE), 2.0, Color(0.85, 0.6, 1.0, sin(mote * PI) * 0.8))


# 튜토리얼 안내문: 바닥 위 벽에 떠 있는 글자
func _draw_hints() -> void:
	var font := ThemeDB.fallback_font
	for h in hints:
		var text := String(h[2])
		# 능력 안내문: 능력을 얻으면 다른 글(없으면 숨김)
		if h.size() >= 4 and bool(abilities.get(String(h[3]), false)):
			if h.size() >= 5:
				text = String(h[4])
			else:
				continue
		var pos := Vector2(float(h[0]) * TILE, float(h[1]) * TILE + 18.0)
		var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		draw_rect(Rect2(pos.x - 8.0, pos.y - 20.0, sz.x + 16.0, 28.0), Color(0.02, 0.02, 0.06, 0.55))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.92, 0.7, 0.95))


# ---------------------------------------------------------------- pixelfx 이펙트 (스프라이트 시트 재생)
# assets/fx/<이름>.png 는 pixelfx 라이브러리로 뽑은 스프라이트 시트다 (같은 이름의 .json 은 원본 정보).
# 다른 스크립트에서는 const RoomFx := preload("res://scripts/room.gd") 로 불러서 쓴다.
#   RoomFx.fx_spawn_at(부모, "hit_spark", 기준점(전역 좌표), 왼쪽으로 뒤집기)  -> 한 번 재생하고 사라진다
#   RoomFx.fx_attach(노드, "proj_fire")  -> 노드에 붙어서 계속 반복 재생 (탄 모양)
# 시트 파일이 없으면 null 을 돌려주고, 그때는 예전처럼 코드로 그린 모양을 쓴다.
const FX_DIR := "res://assets/fx/"
const FX_PIXEL := 2.0   # 시트 1픽셀을 화면 2픽셀로 키운다 (도트가 고르게 보이도록 정수 배율)
# [칸 너비, 칸 높이, 열 수, 프레임 수, fps, 반복, 기준점 x, 기준점 y]  기준점 = 이펙트의 발밑(원점)
const FX_SHEETS := {
	"item_potion": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 붉은 색 (회복 물약)
	"item_hi_potion": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 분홍 (고급 회복 물약)
	"item_ether": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 푸른 색 (마나 물약)
	"item_antidote": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 초록 (해독제)
	"item_elixir": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 금빛 (부활의 영약)
	"vessel_hp": [64, 64, 9, 72, 30, true, 32, 56],  # pickups/gem-spin 붉은 보석 (생명의 결정)
	"vessel_mp": [64, 64, 9, 72, 30, true, 32, 56],  # pickups/gem-spin 보랏빛 (마나의 결정)
	"use_hp": [80, 104, 9, 58, 30, false, 40, 92],  # holy/heal 붉은 빛 (체력 물약을 마실 때)
	"use_mp": [80, 104, 9, 58, 30, false, 40, 92],  # holy/heal 푸른 빛 (마나 물약)
	"use_cure": [80, 104, 9, 58, 30, false, 40, 92],  # holy/heal 초록 빛 (해독제)
	"revive": [192, 160, 11, 145, 45, false, 96, 140],  # holy/resurrection (부활의 영약, 조금 빠르게)
	# 2026-12-16 물약 종류 늘리기 (pixelfx)
	"item_mega_potion": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 진홍 (최상급 회복 물약)
	"item_hi_ether": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 보랏빛 (고급 마나 물약)
	"item_panacea": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 진줏빛 (만병통치약)
	"item_might": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 주황 (힘의 물약)
	"item_ironskin": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 강철 빛 (강철 피부 물약)
	"item_haste": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 청록 (신속의 물약)
	"item_party_heal": [56, 72, 10, 72, 30, true, 28, 64],  # pickups/potion 분홍 (생명의 향수)
	"item_return_scroll": [72, 76, 9, 72, 30, true, 36, 70],  # pickups/return-scroll (pixelfx 새 효과, 떠 있는 귀환 두루마리)
	"use_might": [80, 104, 9, 58, 30, false, 40, 92],  # holy/heal 주황 (힘의 물약을 마실 때)
	"use_ironskin": [80, 104, 9, 58, 30, false, 40, 92],  # holy/heal 강철 빛 (강철 피부 물약)
	"use_haste": [80, 104, 9, 58, 30, false, 40, 92],  # holy/heal 청록 (신속의 물약)
	"buff_might": [56, 72, 7, 38, 24, true, 28, 64],  # status/buff-aura 칼 (pixelfx 새 효과, 힘의 물약이 도는 동안 발밑 고리·빛줄기)
	"buff_ironskin": [56, 72, 7, 38, 24, true, 28, 64],  # status/buff-aura 방패 (강철 피부 물약)
	"buff_haste": [56, 72, 7, 38, 24, true, 28, 64],  # status/buff-aura 날개 (신속의 물약)
	"recall_out": [136, 96, 6, 49, 30, false, 68, 80],  # arcane/blink-out 푸른 빛 (귀환 두루마리: 빛으로 흩어짐)
	"curse_aura": [56, 72, 9, 58, 24, true, 28, 64],  # status/curse-aura (새 효과, 저주 구역의 강해진 적 발밑 보랏빛 얼룩·연기·해골)
	"curse_fall": [112, 124, 11, 103, 30, false, 56, 108],  # shadow/curse-fall (새 효과, 저주가 내릴 때 해골이 찍히고 부서짐)
	"curse_purify": [224, 176, 9, 85, 30, false, 112, 148],  # holy/smite (저주 정화: 빛이 내리꽂힘)
	"blink": [112, 108, 7, 42, 30, false, 56, 94],  # pickups/collect-burst
	"boss_death": [280, 248, 9, 77, 20, false, 140, 206],  # shadow/dark-explosion
	"boss_intro": [208, 150, 10, 115, 30, false, 104, 122],  # spawn/spawn-portal (보스 등장 균열)
	"boss_rage": [208, 150, 7, 55, 30, false, 104, 124],  # arcane/mana-burst 핏빛 (2페이즈 돌입)
	"dust_kick": [96, 48, 4, 24, 30, false, 24, 40],  # impacts/dust-kick (벽 차기, 슬라이드 먼지)
	"dive_bubbles": [40, 120, 12, 43, 30, false, 20, 112],  # water/breath-bubbles (새 효과, 원본 tools/pixelfx/water/breath-bubbles.js): 잠수 중 숨 거품
	"hook_latch": [136, 80, 4, 16, 30, false, 44, 24],  # impacts/hit-spark 강철 색 (갈고리가 고리에 걸릴 때 쇳조각 불꽃, 기준점 = 고리)
	"enemy_death": [112, 92, 7, 49, 30, false, 56, 80],  # spawn/poof
	"heal_aoe": [256, 136, 6, 59, 20, false, 128, 104],  # holy/heal-aoe
	"hit_spark": [136, 80, 4, 16, 30, false, 44, 64],  # impacts/hit-spark
	"level_up": [176, 138, 8, 65, 20, false, 88, 114],  # ui/level-up
	"record_best": [152, 120, 7, 46, 30, false, 76, 60],  # ui/crit-number 금빛 "NEW BEST!" (랭킹 1위)
	"rush_clear": [204, 92, 6, 79, 30, false, 102, 46],  # ui/quest-complete "RUSH CLEAR" (보스 러시 결과 화면)
	"maze_clear": [204, 92, 6, 79, 30, false, 102, 46],  # ui/quest-complete 보라 "FLOOR CLEAR" (그림자 미궁 층을 비웠을 때, 화면 위 가운데)
	"maze_descend": [208, 150, 10, 115, 45, false, 104, 122],  # spawn/spawn-portal 핏빛 1.5배 빠르게 (그림자 미궁 새 층에 내려섰을 때 발밑 균열)
	"maze_rift": [152, 116, 8, 72, 30, true, 76, 106],  # arcane/portal 핏빛 (그림자 미궁 아래층으로 가는 균열, 층을 비우면 출구 앞에 열린다)
	"parry": [200, 112, 5, 31, 30, false, 100, 96],  # impacts/parry
	"pickup": [112, 108, 7, 42, 30, false, 56, 94],  # pickups/collect-burst
	"diary_page": [72, 76, 9, 72, 30, true, 36, 70],  # pickups/diary-page (pixelfx 새 효과, 떠 있는 왕의 일기장)
	"diary_collect": [112, 108, 7, 42, 30, false, 56, 94],  # pickups/collect-burst 보랏빛 (일기장을 주울 때)
	"proj_arrow": [112, 32, 3, 18, 30, true, 92, 16],  # projectiles/arrow
	"proj_fire": [136, 56, 4, 36, 30, true, 112, 28],  # fire/fireball
	"proj_ice": [176, 64, 3, 24, 30, true, 146, 32],  # ice/ice-lance
	"proj_lightning": [144, 60, 4, 24, 30, true, 108, 30],  # projectiles/plasma-shot
	"proj_orb": [144, 60, 4, 24, 30, true, 108, 30],  # projectiles/plasma-shot
	"torch": [72, 120, 10, 60, 30, true, 36, 94],  # fire/torch (부술 수 있는 벽 횃불)
	"candle": [56, 76, 13, 120, 30, true, 28, 64],  # fire/candle (부술 수 있는 촛대)
	"heart": [56, 60, 7, 36, 30, true, 28, 52],  # pickups/crystal-heart (크리스탈 하트 하나, pixelfx 새 효과)
	"coin": [56, 56, 7, 48, 30, true, 28, 48],  # pickups/coin-spin (골드)
	"obj_break": [128, 88, 5, 28, 30, false, 64, 72],  # impacts/blunt-hit (흙먼지 색, 장식이 부서질 때)
	"holy_flame": [80, 124, 12, 90, 30, true, 40, 94],  # fire/spirit-flame (푸른 색, 성수 불길)
	"title_sky": [320, 180, 9, 144, 12, true, 160, 180],  # weather/clouds (타이틀/엔딩 밤하늘)
	"title_torch": [72, 120, 9, 40, 20, true, 36, 94],  # fire/torch (타이틀 횃불)
	"title_embers": [384, 216, 7, 72, 12, true, 192, 216],  # weather/ember-drift (타이틀 불씨와 재, pixelfx 새 효과, 1.5배 = 화면 3배)
	"title_bat": [112, 80, 5, 29, 12, true, 56, 40],  # critters/bat (타이틀 하늘을 나는 박쥐)
	"end_firework": [240, 248, 9, 73, 20, false, 120, 100],  # explosions/firework-burst (엔딩 불꽃놀이)
	"ach_unlock": [220, 72, 5, 73, 30, false, 110, 36],  # ui/achievement 핏빛 리본 (업적 달성 알림, 화면 위 가운데)
	"ngplus_toast": [220, 72, 5, 73, 30, false, 110, 36],  # ui/achievement 보라 리본 "NEW GAME+ BEGINS" (2회차 시작)
	"dex_toast": [220, 72, 5, 73, 30, false, 110, 36],  # ui/achievement 양피지·갈색 리본 "BESTIARY NEW ENTRY" (몬스터 도감에 새로 기록)
	"weak_hit": [152, 120, 7, 46, 30, false, 76, 60],  # ui/crit-number 청록 "WEAK! x1.3" (약점 공격이 들어갔을 때)
	"ng_omen": [168, 128, 10, 127, 75, false, 84, 112],  # shadow/hex-sigil 2.5배 빠르게 (2회차 보스 특수 패턴 예고: 머리 위 저주 문양)
	"ng_hands": [200, 116, 8, 94, 30, false, 100, 100],  # shadow/grasping-hands (2회차 묘지기: 바닥에서 솟는 망자의 손)
	"ng_timestop": [196, 136, 9, 109, 45, false, 98, 118],  # arcane/time-stop 1.5배 빠르게 (2회차 시계탑 수호자: 시간 왜곡)
	"wall_crumble": [224, 112, 7, 51, 30, false, 68, 90],
	"gate_slam": [128, 96, 6, 43, 30, false, 64, 84],  # impacts/gate-slam (pixelfx 새 효과, 보스·결투장 쇠창살이 쾅 내려올 때)
	"gate_rise": [128, 96, 6, 43, 30, false, 64, 84],  # impacts/gate-slam mode rise (창살이 걷히며 돌가루가 떨어질 때)  # ice/ice-shatter (돌 색, 부서지는 순간부터)
	"lantern": [40, 40, 10, 90, 30, true, 20, 6],  # pickups/hand-lantern (새 효과, 어두운 방에서 등불을 단 캐릭터가 손에 든 등불)
	"arena_seal": [200, 220, 10, 82, 30, false, 100, 192],  # arcane/magic-circle-cast 그림자 색, 36번 프레임부터 (결투장 문이 닫힐 때)
	"trial_altar": [136, 100, 10, 60, 15, true, 68, 80],  # arcane/rune-circle 핏빛 (시련의 방 제단, 30fps 렌더의 한 칸 건너 프레임)
	"trial_goal": [136, 100, 10, 60, 15, true, 68, 80],  # arcane/rune-circle 금빛 (시련의 방 룬: 밟으면 사라짐)
	"trial_start": [208, 150, 7, 55, 30, false, 104, 124],  # arcane/mana-burst 핏빛 (시련 시작)
	"trial_clear": [204, 92, 6, 79, 30, false, 102, 46],  # ui/quest-complete "TRIAL CLEAR" (시련 달성)
	"trial_fail": [152, 120, 7, 46, 30, false, 76, 60],  # ui/crit-number 보랏빛 "TRIAL / FAILED" (시련 실패)
	"anvil_strike": [264, 136, 5, 43, 30, false, 132, 104],  # impacts/anvil-strike (새 효과, 대장간 강화·제작. 원본 tools/pixelfx/impacts/)
	"status_burn": [48, 56, 6, 29, 24, true, 24, 50],  # status/burn-overlay (화상: 몸에 붙는 불꽃)
	"status_poison": [48, 56, 7, 38, 24, true, 24, 50],  # status/poison-overlay (독: 초록 거품)
	"status_frost": [48, 56, 8, 48, 24, true, 24, 50],  # status/frost-overlay (빙결: 얼음 결정과 눈)
	"crusher_dust": [176, 80, 5, 49, 30, false, 88, 60],  # impacts/heavy-landing (떨어지는 천장이 바닥에 쿵)
	"swamp_bubble": [176, 100, 9, 120, 30, true, 88, 86],  # nature/toxic-puddle width 24 (독 늪 거품과 김)
	"bg_arcane": [56, 76, 10, 60, 15, true, 28, 64],  # fire/candle 보라 불꽃 (도서관 배경 촛대)
	"bg_wisp": [80, 124, 9, 45, 15, true, 40, 94],  # fire/spirit-flame 초록 도깨비불 (묘지 배경 벽 촛대)
	"bg_brazier": [112, 148, 8, 45, 15, true, 56, 136],  # fire/brazier (성벽 배경 화로)
	"save_orb": [136, 112, 8, 72, 30, true, 68, 104],  # arcane/arcane-orb 푸른 색 (세이브 여신상의 구슬)
	"warp_portal": [152, 116, 8, 72, 30, true, 76, 106],  # arcane/portal (워프 아치 문 안의 빛)
	"shield_block": [148, 104, 5, 34, 30, false, 40, 88],  # impacts/shield-block (쇳빛, 방패병이 막을 때)
	"dread_slam": [288, 208, 9, 97, 30, false, 144, 164],  # impacts/ground-slam (그림자 색, 흑기사 내려찍기)
	"dread_flame": [104, 112, 9, 72, 30, true, 52, 102],  # shadow/shadow-flames (흑기사 충격파 불길)
	"fish_splash": [176, 100, 7, 76, 30, false, 88, 78],  # water/splash (물에 들어가거나 거대어가 솟구칠 때 물보라)
	"fish_geyser": [184, 168, 12, 151, 30, false, 92, 146],  # water/geyser (거대어의 물기둥, 1.15초에 솟는다)
	"water_stream": [48, 176, 18, 80, 20, true, 24, 172],  # water/bubble-stream (새 효과: 수면선 없이 거품 줄기만, 어떤 깊이에도)
	"drain_fall": [56, 136, 13, 60, 30, true, 28, 118],  # water/drain-fall (새 효과: 배수관에서 떨어지는 물줄기, 수조 배경)
	"storm_strike": [240, 264, 11, 91, 30, false, 120, 228],  # lightning/lightning-strike (폭풍의 여왕 낙뢰: 바닥 문양이 차오르다 0.76초에 번개가 내리꽂힌다)
	"sub_shield": [96, 48, 3, 12, 30, true, 64, 24],  # projectiles/shield-throw (새 효과, 원본 tools/pixelfx/projectiles/shield-throw.js) 서브웨폰 날아가는 방패
	"sub_timestop": [196, 136, 9, 109, 30, false, 98, 118],  # arcane/time-stop 금빛 (서브웨폰 시간 멈추는 시계)
	"sub_thunder": [240, 264, 11, 91, 30, false, 120, 228],  # lightning/lightning-strike 보랏빛 (서브웨폰 번개 책, 18번 프레임부터 재생)
	"storm_cyclone": [196, 168, 8, 60, 30, true, 98, 152],  # nature/tornado height 96 (폭풍의 여왕이 보내는 회오리, 바닥을 따라 간다)
	"harpy_feathers": [160, 160, 10, 91, 30, false, 80, 60],  # holy/feather-burst 잿빛 푸른 깃털 (하피가 쓰러질 때, 여왕의 날갯짓)
	# 숨겨진 진보스 혼돈의 목소리 (chaoswell 방). 팔레트는 검붉은 자홍 (#08020a ~ #ffd0e8)
	"chaos_maw": [208, 130, 8, 97, 30, false, 104, 106],  # shadow/shadow-tendrils (바닥 웅덩이에서 촉수가 솟는다, 0.5초쯤 가장 높다)
	"chaos_burst": [280, 248, 11, 115, 30, false, 140, 206],  # shadow/dark-explosion (끌어당긴 뒤 터지는 혼돈, 0.77초에 터진다)
	"chaos_vortex": [168, 160, 10, 96, 30, true, 84, 150],  # shadow/void-orb (끌어당기는 동안 보스 몸에 붙는 소용돌이)
	"chaos_seal": [168, 128, 10, 127, 30, false, 84, 112],  # shadow/hex-sigil (옛 우물의 봉인 문양: 깨어날 때, 조건이 모자랄 때)
	# 근접 공격 (melee/*). 기준점은 공격하는 쪽 발밑, 오른쪽을 본다
	"slash": [136, 104, 8, 24, 40, false, 44, 92],  # melee/sword-slash (기본 베기, 강철 푸른빛)
	"slash_gold": [136, 104, 8, 24, 40, false, 44, 92],  # melee/sword-slash 금빛 (콤보 마무리)
	"slash_ember": [136, 104, 8, 24, 36, false, 44, 92],  # melee/sword-slash 불씨 색 (보르크의 묵직한 베기)
	"slash_up": [136, 104, 8, 24, 40, false, 44, 12],  # melee/sword-slash 위아래 뒤집음 (올려베기)
	"slash_blood": [136, 104, 8, 24, 36, false, 44, 92],  # melee/sword-slash 핏빛 (적의 베기)
	"slash_shadow": [136, 104, 8, 24, 36, false, 44, 92],  # melee/sword-slash 어둠 보라 (보스의 베기)
	"thrust": [196, 76, 8, 24, 40, false, 34, 62],  # melee/thrust (돌진 찌르기)
	"thrust_blood": [196, 76, 8, 24, 36, false, 34, 62],  # melee/thrust 핏빛 (보스 돌진 베기)
	"claw": [128, 96, 8, 28, 36, false, 36, 84],  # melee/claw-swipe (구울·가고일 같은 짐승의 할퀴기)
	"smash": [208, 112, 8, 57, 30, false, 80, 92],  # melee/hammer-smash 내려치는 순간부터 (내려찍기 착지)
	"smash_dark": [208, 112, 8, 57, 30, false, 80, 92],  # melee/hammer-smash 어둠 보라 (보스 내려찍기/도약 착지)
	"cleave": [208, 116, 8, 28, 40, false, 68, 96],  # melee/heavy-cleave 8~35프레임 (대검: 머리 위에서 바닥까지 내려찍는 불씨 궤적)
	"staff_sweep": [216, 84, 8, 24, 40, false, 104, 70],  # melee/spear-sweep 1~24프레임 보라 (지팡이: 낮고 넓게 쓸어내기)
	"slash_arcane": [136, 104, 5, 24, 40, false, 44, 92],  # melee/sword-slash 보라 마력 (리젤의 지팡이·완드 베기)
	"dagger_flurry": [148, 104, 5, 30, 40, false, 36, 86],  # melee/dagger-flurry 핏빛 (이안 단검 콤보 마무리: 잔칼질 뒤 큰 한 번)
	"crit_hit": [216, 136, 5, 28, 30, false, 84, 106],  # impacts/crit-hit (치명타가 터진 자리 금빛 섬광)
	"slash_h": [156, 48, 8, 24, 40, false, 40, 17],  # melee/sword-slash 뒤집어 납작하게 = 가로베기 (기준점 = 가슴 높이, 새 그림체 가로 휘두르기)
	"slash_h_ember": [156, 48, 8, 24, 36, false, 40, 17],  # 가로베기 불씨 색 (보르크)
	"slash_h_arcane": [156, 48, 5, 24, 40, false, 40, 17],  # 가로베기 보라 마력 (리젤)
	# 스킬 이펙트 팩 (2026-12-26): 사용자가 준 도트 이펙트를 tools/skill_fx.py 로 색·선·길이를 고친 시트
	"arc_h_steel": [138, 52, 8, 12, 40, false, 42, 25],  # 가로 베기 (아르덴·이안)
	"arc_v_steel": [102, 115, 8, 13, 40, false, 17, 75],  # 세로 베기 (아르덴·이안)
	"arc_up_steel": [92, 108, 8, 12, 40, false, 10, 55],  # 올려베기 (아르덴·이안)
	"arc_h_ember": [138, 52, 8, 12, 40, false, 42, 25],  # 가로 베기 (보르크)
	"arc_v_ember": [102, 115, 8, 13, 40, false, 17, 75],  # 세로 베기 (보르크)
	"arc_up_ember": [92, 108, 8, 12, 40, false, 10, 55],  # 올려베기 (보르크)
	"arc_h_arcane": [138, 52, 8, 12, 40, false, 42, 25],  # 가로 베기 (리젤)
	"arc_v_arcane": [102, 115, 8, 13, 40, false, 17, 75],  # 세로 베기 (리젤)
	"arc_up_arcane": [92, 108, 8, 12, 40, false, 10, 55],  # 올려베기 (리젤)
	"whirl_gold": [145, 97, 8, 14, 36, false, 69, 48],  # 회전 베기 마무리 (아르덴)
	"whirl_ember": [145, 97, 8, 14, 36, false, 69, 48],  # 회전 베기 마무리 (보르크)
	"whirl_arcane": [145, 97, 8, 14, 36, false, 69, 48],  # 회전 베기 마무리 (리젤)
	"flurry_venom": [201, 148, 8, 26, 60, false, 92, 70],  # 세 갈래 난무 (이안 콤보 마무리)
	"cleave_gold": [109, 110, 8, 13, 40, false, 32, 56],  # 대검 세로 베기 (아르덴)
	"plunge_gold": [118, 99, 8, 16, 30, false, 59, 62],  # 내려찍기 착지 (아르덴)
	"plunge_ember": [232, 200, 8, 24, 40, false, 119, 156],  # 내려찍기 착지: 대지 문양 (보르크)
	"plunge_arcane": [232, 200, 8, 24, 40, false, 119, 156],  # 내려찍기 착지: 마법진 (리젤)
	"plunge_venom": [127, 96, 8, 15, 30, false, 64, 75],  # 내려찍기 착지 (이안)
	"slam_ember": [127, 96, 8, 15, 30, false, 64, 75],  # 땅을 치는 순간 (보르크 S+K, 보스 지진)
	"guard_cross": [237, 215, 8, 31, 40, false, 112, 102],  # 아르덴 W+K 심판의 십자 문양
	"guard_whirl": [255, 133, 8, 29, 36, false, 128, 114],  # 보르크 W+K 핏빛 기세
	"riposte": [121, 100, 8, 12, 36, false, 30, 41],  # 받아치기 반격
	"smoke_vortex": [245, 193, 8, 30, 36, false, 122, 86],  # 이안 W+K 연막 소용돌이
	"venom_trap": [96, 72, 7, 49, 30, true, 48, 60],  # traps/venom-trap (이안 독 함정. 칸은 player.gd Trap 이 고른다)
	"venom_bite": [96, 72, 7, 14, 30, false, 48, 60],  # traps/venom-trap kind bite (독 함정이 적을 찌를 때)
	"cast_circle": [64, 90, 8, 17, 36, false, 40, 44],  # 마법을 쏘는 손앞 마법진 (코드에서 색을 입힘)
	"bolt_arcane": [70, 29, 8, 8, 24, true, 58, 14],  # 리젤 마탄
	"hit_magic": [121, 94, 8, 14, 36, false, 60, 47],  # 마법탄이 터지는 자리 (코드에서 색을 입힘)
	"ricochet": [100, 81, 8, 10, 36, false, 34, 58],  # 화살·단검·도끼가 벽에 튕기는 불꽃
	"deflect": [150, 120, 4, 20, 30, false, 46, 66],  # 받아치기 성공: 칼날에 부딪힌 힘이 온 쪽으로 튄다 (새 효과, 원본 tools/pixelfx/impacts/deflect.js)
	"guard_hit": [108, 96, 5, 19, 30, false, 36, 50],  # 방어 마법이 걸린 채 맞음: 빛 방패가 막고 부서짐 (새 효과, 원본 tools/pixelfx/impacts/guard-ward.js)
	"parry_ready": [40, 60, 5, 16, 30, false, 16, 36],  # 받아치기 자세: 칼날을 훑는 빛 (새 효과 impacts/blade-ready)
	"sub_dagger_fly": [150, 96, 3, 12, 30, true, 96, 48],  # 서브웨폰이 날아가는 모습 (새 효과, 원본 tools/pixelfx/projectiles/sub-throw.js)
	"sub_axe_fly": [150, 96, 3, 12, 30, true, 96, 48],
	"sub_flask_fly": [150, 96, 3, 12, 30, true, 96, 48],
	"sub_cross_fly": [150, 96, 3, 12, 30, true, 96, 48],
	"sub_shield_fly": [150, 96, 3, 12, 30, true, 96, 48],
	"sub_flask_burst": [180, 110, 4, 24, 30, false, 90, 92],  # 성수 병이 깨짐 (새 효과, 원본 tools/pixelfx/holy/flask-burst.js)
	"muzzle": [63, 40, 8, 9, 30, false, 4, 21],  # 활시위·포구 섬광 (코드에서 색을 입힘)
	"boss_sigil": [68, 20, 8, 12, 10, false, 33, 8],  # 보스 기둥 예고 문양
	"boss_pillar": [76, 185, 8, 24, 40, false, 38, 186],  # 보스 기둥 (코드에서 색을 입힘)
	"boss_crash": [230, 225, 8, 26, 36, false, 124, 167],  # 보스 도약 착지
	"boss_vortex": [245, 193, 8, 34, 30, false, 122, 86],  # 보스 탄 고리: 빨아들였다 터짐 (코드에서 색을 입힘)
	"boss_lance": [249, 75, 8, 24, 40, false, 2, 37],  # 간수장 사슬 찌르기
	"wave_ember": [104, 112, 9, 72, 30, true, 52, 102],  # pixelfx shadow/shadow-flames 불씨 색 (땅을 타는 충격파: 보르크 S+K, 보스 지진)
	# 보스 고유 기술 (2026-12-27, tools/boss_fx.py · tools/skill_fx.py)
	"boss_gate": [62, 85, 1, 1, 20, true, 31, 41],  # 문지기 기사가 떨어뜨리는 쇠창살 문
	"boss_bone": [85, 48, 8, 16, 20, true, 61, 24],  # 묘지기가 던지는 뼈
	"boss_book": [92, 62, 8, 16, 20, true, 61, 31],  # 사서의 마도서
	"boss_page": [30, 30, 8, 16, 20, true, 15, 15],  # 사서의 낱장
	"boss_ironball": [48, 48, 8, 16, 20, true, 24, 24],  # 간수장의 철구
	"boss_sword": [60, 100, 8, 16, 20, true, 30, 60],  # 왕의 그림자 검
	"boss_bomb": [54, 54, 8, 16, 20, true, 27, 27],  # 시계탑의 시한폭탄
	"boss_gear": [96, 70, 8, 16, 20, true, 61, 35],  # 시계탑의 톱니바퀴
	"boss_scythe": [103, 84, 8, 16, 20, true, 61, 42],  # 금서의 묘지기 낫
	"boss_feather": [84, 42, 8, 16, 20, true, 60, 21],  # 폭풍의 여왕 깃털
	"boss_skull": [88, 62, 8, 16, 20, true, 61, 31],  # 떠도는 원혼
	"boss_star": [112, 56, 8, 16, 20, true, 84, 28],  # 왕의 떨어지는 별
	"boss_flask": [38, 38, 8, 16, 20, true, 19, 19],  # 도적 대장의 독병
	"boss_cage": [72, 116, 1, 1, 20, true, 36, 61],  # 간수장의 우리
	"boss_coffin": [48, 94, 1, 1, 20, true, 24, 47],  # 떨어지는 관
	"boss_bell": [70, 71, 1, 1, 20, true, 35, 36],  # 조종
	"boss_pendulum": [72, 84, 1, 1, 20, true, 36, 53],  # 시계추
	"boss_clockhand": [202, 70, 1, 1, 20, true, 14, 35],  # 시곗바늘
	"warn_floor": [32, 32, 8, 12, 15, true, 0, 29],  # 예고: 바닥에서 타오르는 띠 (가로로 이어 그림, 코드에서 색)
	"warn_lane": [32, 24, 8, 12, 15, true, 0, 12],  # 예고: 나아가는 쪽 갈매기 줄
	"warn_mark": [44, 44, 8, 12, 15, true, 22, 40],  # 예고: 머리 위 느낌표
	"bone_hand": [144, 98, 8, 42, 15, false, 72, 82],  # 묘지기: 바닥에서 솟는 뼈 손
	"bone_spike": [244, 141, 8, 38, 15, false, 114, 124],  # 묘지기: 솟는 갈비뼈
	"miasma": [220, 86, 8, 30, 7.5, true, 114, 73],  # 독 안개
	"time_burst": [207, 190, 8, 32, 30, false, 109, 95],  # 시한폭탄 폭발
	"rune_burst": [178, 147, 8, 40, 30, false, 90, 122],  # 사서: 터지는 룬
	"frost_spikes": [257, 99, 7, 36, 15, false, 20, 84],  # 사서: 땅을 타는 얼음 가시
	"shadow_beam": [235, 89, 8, 18, 15, true, 15, 74],  # 왕: 어둠의 광선
	"gaze_beam": [235, 89, 8, 18, 15, true, 15, 74],  # 혼돈: 눈의 광선
	"gaze_eye": [86, 100, 8, 24, 7.5, true, 43, 93],  # 혼돈: 떠 있는 눈
	"reap": [129, 71, 8, 41, 36, false, 59, 62],  # 금서의 묘지기 낫 베기
	"tide_wave": [132, 63, 8, 26, 15, true, 72, 58],  # 거대어: 큰 물결 마루
	"undertow": [146, 161, 8, 12, 15, true, 123, 3],  # water/undertow (새 효과, 원본 tools/pixelfx/water/undertow.js) 거대어 해일의 물속 물살
	"fire_cone": [156, 113, 8, 15, 10, true, 12, 70],  # 비룡: 화염 숨결
	"king_rend": [203, 135, 8, 17, 40, false, 111, 110],  # 왕의 월식 베기 (이펙트 팩 M1)
	"solar_beam": [243, 131, 8, 30, 30, false, 40, 65],  # 비룡: 태양 광선, 7번 칸부터 나간다 (R3)
	"chain_bolt": [258, 167, 8, 26, 30, false, 24, 130],  # 폭풍의 여왕: 연쇄 번개 (R6)
	# 보스 새 기술 (2027-01-03, tools/boss_fx.py)
	"boss_key": [70, 88, 1, 1, 20, true, 35, 45],  # projectiles/boss-throw
	"boss_tomb": [60, 82, 1, 1, 20, true, 30, 41],  # projectiles/boss-throw
	"boss_bigskull": [62, 65, 8, 16, 20, true, 31, 34],  # projectiles/boss-throw
	"boss_trap": [56, 22, 1, 1, 20, true, 28, 13],  # projectiles/boss-throw
	"boss_cannonball": [28, 28, 1, 1, 20, true, 14, 14],  # projectiles/boss-throw
	"boss_jaw": [32, 134, 1, 1, 20, true, 16, 67],  # projectiles/boss-throw
	"boss_bubble": [46, 46, 8, 16, 20, true, 23, 23],  # projectiles/boss-throw
	"steam_vent": [157, 154, 8, 33, 20, false, 84, 133],  # water/geyser
	"x_slash": [126, 98, 8, 24, 30, false, 15, 83],  # melee/double-slash
	"soul_flame": [92, 100, 8, 18, 15, true, 46, 90],  # shadow/shadow-flames
	"heat_gust": [172, 74, 8, 18, 15, true, 11, 33],  # ice/frost-breath
	"water_vortex": [149, 165, 8, 15, 15, true, 76, 151],  # nature/tornado
	"cannon_burst": [252, 214, 8, 30, 20, false, 127, 181],  # explosions/dirt-explosion
	"wind_cut": [338, 52, 6, 18, 30, false, 5, 26],  # melee/cut-line
	# 몬스터 공격 (2026-12-26). arc_*_bone 은 색 없는 베기로, enemy.gd MOB_FX 가 종류마다 색을 입힌다
	"arc_h_bone": [138, 52, 8, 12, 40, false, 42, 25],
	"arc_v_bone": [102, 115, 8, 13, 40, false, 17, 75],
	"arc_up_bone": [92, 108, 8, 12, 40, false, 10, 55],
	"claw_venom": [128, 96, 5, 28, 36, false, 36, 84],  # melee/claw-swipe 독 초록 (구울)
	"claw_shadow": [128, 96, 5, 28, 36, false, 36, 84],  # melee/claw-swipe 그림자 보라 (그림자)
	"claw_frost": [128, 96, 5, 28, 36, false, 36, 84],  # melee/claw-swipe 서늘한 푸른색 (원령·하피)
	"mob_blink": [136, 96, 6, 49, 30, false, 68, 80],  # arcane/blink-out 보라 (마법사 순간이동, MOB_BLINK_FROM 번 프레임부터)
	"mob_bone": [120, 80, 3, 12, 30, true, 80, 40],  # projectiles/mob-shot (새 효과, 원본 tools/pixelfx/projectiles/mob-shot.js) 빙글빙글 도는 뼈
	"mob_knife": [120, 80, 3, 12, 30, true, 80, 40],  # 독 묻은 단검
	"mob_feather": [120, 80, 3, 12, 30, true, 80, 40],  # 하피 깃털
	"mob_crescent": [120, 80, 3, 12, 30, true, 80, 40],  # 얼음 검기 (마검사)
	"mob_skull": [120, 80, 3, 12, 30, true, 80, 40],  # 불타는 해골 혼 (마법사)
	# 리젤 지팡이 속성 기술 (tools/element_fx.py, 2026-12-27): 아래+K 앞으로 달리는 벽, 위+K 하늘에서 떨어지는 마법
	"spell_wall_fire": [148, 112, 5, 24, 30, true, 104, 100],  # projectiles/element-wall
	"spell_wall_ice": [148, 112, 5, 24, 30, true, 104, 100],  # projectiles/element-wall
	"spell_wall_volt": [148, 112, 5, 24, 30, true, 104, 100],  # projectiles/element-wall
	"spell_wall_arcane": [148, 112, 5, 24, 30, true, 104, 100],  # projectiles/element-wall
	"spell_drop_fire": [170, 192, 7, 38, 60, false, 124, 146],  # fire/meteor 의 떨어지는 불덩이
	"spell_fall_fire": [272, 232, 8, 72, 30, false, 150, 208],  # fire/meteor 의 폭발
	"spell_drop_ice": [170, 192, 7, 38, 60, false, 124, 146],  # fire/meteor 의 떨어지는 불덩이
	"spell_fall_ice": [272, 232, 8, 72, 30, false, 150, 208],  # fire/meteor 의 폭발
	"spell_fall_volt": [240, 264, 8, 48, 30, false, 120, 228],  # lightning/lightning-strike
	"spell_fall_arcane": [232, 172, 10, 114, 30, false, 124, 150, 96],  # arcane/star-fall, 앞 96칸은 초당 60장
	# 리젤 영창 (K 오래 누르기): 모으는 빛 · 커진 탄 · 터짐 · 월이 남기는 방어벽
	"spell_charge_fire": [120, 86, 6, 48, 30, true, 58, 57],  # arcane/spell-charge
	"spell_charge_ice": [120, 86, 6, 48, 30, true, 58, 57],  # arcane/spell-charge
	"spell_charge_volt": [120, 86, 6, 48, 30, true, 58, 57],  # arcane/spell-charge
	"spell_charge_arcane": [120, 86, 6, 48, 30, true, 58, 57],  # arcane/spell-charge
	"spell_big_fire": [136, 56, 4, 36, 30, true, 112, 28],  # fire/fireball
	"spell_big_ice": [176, 64, 3, 24, 30, true, 146, 32],  # ice/ice-lance
	"spell_big_volt": [144, 60, 4, 24, 30, true, 108, 30],  # projectiles/plasma-shot
	"spell_big_arcane": [136, 98, 8, 72, 30, true, 65, 50],  # arcane/arcane-orb
	"spell_burst_fire": [224, 200, 6, 34, 30, false, 112, 100],  # explosions/plasma-explosion
	"spell_burst_ice": [224, 200, 6, 34, 30, false, 112, 100],  # explosions/plasma-explosion
	"spell_burst_volt": [224, 200, 6, 34, 30, false, 112, 100],  # explosions/plasma-explosion
	"spell_burst_arcane": [224, 200, 6, 34, 30, false, 112, 100],  # explosions/plasma-explosion
	"spell_barrier_fire": [84, 104, 6, 24, 30, true, 42, 94],  # projectiles/element-barrier
	"spell_barrier_ice": [84, 104, 6, 24, 30, true, 42, 94],  # projectiles/element-barrier
	"spell_barrier_volt": [84, 104, 6, 24, 30, true, 42, 94],  # projectiles/element-barrier
	"spell_barrier_arcane": [84, 104, 6, 24, 30, true, 42, 94],  # projectiles/element-barrier
}
# 효과 중심이 기준점보다 얼마나 위에 있는지 (시트 픽셀). 맞은 자리 한가운데에 띄울 때 쓴다
const FX_CENTER_UP := {"boss_rage": 30.0, "hit_spark": 20.0, "blink": 30.0, "pickup": 30.0, "diary_collect": 30.0, "enemy_death": 17.0, "parry": 30.0, "crit_hit": 8.0}

static var _fx_cache: Dictionary = {}


static func fx_frames(id: String) -> SpriteFrames:
	if _fx_cache.has(id):
		return _fx_cache[id]
	var path: String = FX_DIR + id + ".png"
	if not FX_SHEETS.has(id) or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var m: Array = FX_SHEETS[id]
	var w: int = int(m[0])
	var h: int = int(m[1])
	var cols: int = int(m[2])
	var sf: SpriteFrames = SpriteFrames.new()
	sf.set_animation_speed(&"default", float(m[4]))
	sf.set_animation_loop(&"default", bool(m[5]))
	var fast: int = int(m[8]) if m.size() > 8 else 0   # 앞의 이만큼은 두 배 촘촘한 칸 (반 칸 길이)
	for i in range(int(m[3])):
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		var col: int = i % cols
		var row: int = int(float(i) / float(cols))
		at.region = Rect2(float(col * w), float(row * h), float(w), float(h))
		sf.add_frame(&"default", at, 0.5 if i < fast else 1.0)
	_fx_cache[id] = sf
	return sf


# ---------- 이펙트 시트 미리 읽기 (2026-12-27: 메테오 같은 큰 마법을 처음 쓸 때 화면이 멈칫하던 것) ----------
# 큰 시트는 파일을 풀어 그래픽 메모리에 올리는 데 30~110ms 가 걸린다. 쓰는 순간에 읽으면 그만큼 화면이 멈추므로
# 방에 들어갈 때·장비를 바꿀 때 곧 쓸 시트를 미리 읽어 둔다 (main.gd _warm_fx, player.gd fx_ids_for).
# PC 는 뒤쪽 스레드에서 두 장씩, 스레드가 없는 웹은 그 자리에서 (화면이 까만 방 이동 중이라 안 보인다)
const FX_WARM_COMMON := ["hit_spark", "hit_magic", "crit_hit", "weak_hit", "enemy_death", "status_burn", "status_poison", "status_frost",
	"level_up", "dex_toast", "ach_unlock", "coin", "heart", "obj_break", "pickup", "parry", "deflect", "guard_hit", "ricochet", "crusher_dust", "blink", "item_potion", "item_ether"]
const FX_WARM_BOSS := ["boss_intro", "boss_rage", "boss_death", "boss_sigil", "boss_crash", "warn_floor", "warn_lane", "warn_mark", "proj_orb"]
# 적 종류 → MOB_FX·SHOT_LOOK 밖에서 쓰는 큰 시트
const FX_WARM_ENEMY := {"dread_knight": ["dread_slam", "dread_flame"], "harpy": ["harpy_feathers"], "shade": ["mob_blink"], "shieldbearer": ["shield_block"]}
# 보스 기술 → 큰 시트. 새 기술에 큰 이펙트를 쓰면 여기에도 추가 (빠져도 처음 한 번 멈칫할 뿐 그림은 나온다)
const FX_WARM_SKILL := {
	"smash": ["smash_dark"], "charge": ["slash_shadow", "thrust_blood"], "gatefall": ["gate_slam", "boss_gate"], "frenzy": ["slash_shadow"],
	"slash_dash": ["thrust_blood"], "backstab": ["slash_shadow"], "smokebomb": ["boss_flask", "miasma"], "clonedance": ["thrust_blood"],
	"boneslam": ["smash_dark", "boss_bone"], "gravehands": ["bone_hand"], "bonerain": ["boss_bone"], "miasma": ["miasma", "claw_venom"], "ribs": ["bone_spike"],
	"piston": ["thrust"], "pendulum": ["boss_pendulum"], "timebomb": ["boss_bomb", "time_burst"], "rewind": ["ng_timestop"], "clockhands": ["boss_clockhand"], "gear": ["boss_gear"],
	"bookorbit": ["boss_book"], "pagestorm": ["boss_page"], "runeseal": ["rune_burst"], "frostverse": ["frost_spikes"],
	"chain": ["boss_lance"], "macecombo": ["slash_shadow", "smash_dark"], "ironball": ["boss_ironball"], "ballspin": ["boss_ironball"], "cagefall": ["boss_cage"], "quake": ["slam_ember", "wave_ember"],
	"breath": ["proj_fire", "fire_cone"], "tailsweep": ["arc_h_ember"], "clawrush": ["claw"], "firebombs": ["proj_fire"], "flyby": ["proj_fire", "slam_ember", "wave_ember"], "sunbeam": ["solar_beam"],
	"kingrend": ["king_rend"], "kingdash": ["slash_shadow", "dread_flame"], "shadowswords": ["boss_sword"], "darkbeam": ["shadow_beam"], "starfall": ["boss_star"], "nova": ["boss_vortex"],
	"breach": ["fish_splash"], "spit": ["fish_splash"], "pillar": ["fish_geyser"], "tidalwave": ["tide_wave", "undertow"],
	"cleave": ["cleave", "dread_slam", "dread_flame"], "greatsweep": ["arc_h_arcane"], "execute": ["boss_crash"], "volley": ["proj_arrow"],
	"swoop": ["claw"], "thunder": ["storm_strike"], "gust": ["harpy_feathers", "boss_feather"], "cyclone": ["storm_cyclone"], "featherfall": ["boss_feather"], "chainbolt": ["chain_bolt"],
	"reap": ["reap"], "scythe": ["boss_scythe"], "belltoll": ["boss_bell"], "coffins": ["boss_coffin"], "wisps": ["boss_skull"],
	"maw": ["chaos_maw"], "gaze": ["gaze_eye", "gaze_beam"], "tendrils": ["chaos_maw"], "voidpull": ["chaos_vortex", "chaos_burst"],
	"shieldpush": ["arc_h_steel"], "keyturn": ["boss_key", "proj_orb"], "bladefan": ["mob_knife"], "deathmark": ["x_slash"], "skullroll": ["boss_bigskull"], "tombs": ["boss_tomb", "boss_skull"],
	"steamvents": ["steam_vent"], "gearwall": ["boss_gear"], "bookpress": ["boss_jaw", "rune_burst"], "pagecage": ["boss_page"], "shackles": ["boss_trap"],
	"heatwind": ["heat_gust", "proj_fire"], "firewall": ["wave_ember"], "swordline": ["boss_sword"], "judgement": ["boss_pillar"], "whirlpool": ["water_vortex"], "bubblemines": ["boss_bubble"],
	"bombard": ["boss_cannonball", "cannon_burst"], "earthbreak": ["dread_flame", "crusher_dust"], "windcut": ["wind_cut"], "stormeye": ["storm_strike", "boss_feather"],
	"scythewheel": ["boss_scythe"], "requiem": ["candle", "soul_flame"], "implode": ["proj_orb"],
	"echo": ["dread_flame", "storm_cyclone", "bone_hand", "boss_sword", "boss_gear"],
	"ng_blades": ["ng_omen"], "ng_shadowstep": ["ng_omen"], "ng_tomestorm": ["ng_omen"], "ng_chainprison": ["ng_omen"], "ng_meteor": ["ng_omen"], "ng_maelstrom": ["ng_omen"],
	"ng_gravefield": ["ng_omen", "ng_hands"], "ng_timestop": ["ng_omen", "ng_timestop"], "ng_legion": ["ng_omen", "dread_slam", "dread_flame"],
	"ng_eclipse": ["ng_omen", "boss_vortex"], "ng_tempest": ["ng_omen", "storm_strike", "storm_cyclone"], "ng_chaos": ["ng_omen", "chaos_maw", "dread_flame"],
}
const FX_WARM_AT_ONCE := 2                 # 뒤에서 한꺼번에 읽는 장수
static var _warm_queue: Array = []         # 읽을 차례를 기다리는 시트 번호
static var _warm_busy: Array = []          # 스레드가 읽는 중인 시트 번호


static func fx_warm(ids: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var now: bool = OS.has_feature("web") or tree == null
	for x in ids:
		var id: String = String(x)
		if _fx_cache.has(id) or not FX_SHEETS.has(id):
			continue
		if now:
			fx_frames(id)
		elif not (id in _warm_queue) and not (id in _warm_busy):
			_warm_queue.append(id)
	if not _warm_queue.is_empty() and not tree.process_frame.is_connected(_fx_warm_step):
		tree.process_frame.connect(_fx_warm_step)


# 매 프레임: 다 읽은 시트를 한 장만 넘겨받고, 빈자리만큼 다음 시트를 맡긴다
static func _fx_warm_step() -> void:
	for id in _warm_busy:
		if ResourceLoader.load_threaded_get_status(FX_DIR + String(id) + ".png") != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_warm_busy.erase(id)
			var _tex: Resource = ResourceLoader.load_threaded_get(FX_DIR + String(id) + ".png")   # 이 변수가 잡고 있는 동안 fx_frames 의 load 는 바로 끝난다
			fx_frames(String(id))
			break
	while _warm_busy.size() < FX_WARM_AT_ONCE and not _warm_queue.is_empty():
		var next: String = String(_warm_queue.pop_front())
		var path: String = FX_DIR + next + ".png"
		if _fx_cache.has(next) or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			_warm_busy.append(next)
	if _warm_busy.is_empty() and _warm_queue.is_empty():
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_fx_warm_step)


# 시트 하나로 만든 이펙트 노드 (아직 어디에도 붙이지 않은 상태)
static func fx_make(id: String, flip: bool = false, size_mul: float = 1.0) -> AnimatedSprite2D:
	var sf: SpriteFrames = fx_frames(id)
	if sf == null:
		return null
	var m: Array = FX_SHEETS[id]
	var spr: AnimatedSprite2D = AnimatedSprite2D.new()
	spr.sprite_frames = sf
	spr.centered = false
	spr.offset = Vector2(-float(m[6]), -float(m[7]))
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var k: float = FX_PIXEL * size_mul
	spr.scale = Vector2(-k if flip else k, k)
	if not bool(m[5]):
		spr.animation_finished.connect(spr.queue_free)
	return spr


# 한 번 재생하고 사라지는 이펙트. pos 는 이펙트 기준점(발밑)의 전역 좌표
static func fx_spawn_at(parent: Node, id: String, pos: Vector2, flip: bool = false, size_mul: float = 1.0) -> AnimatedSprite2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var spr: AnimatedSprite2D = fx_make(id, flip, size_mul)
	if spr == null:
		return null
	spr.z_index = 5
	parent.add_child(spr)
	spr.global_position = pos
	spr.play()
	return spr


# 맞은 자리처럼 "효과의 한가운데"를 center 에 맞춰 띄운다
static func fx_spawn_centered(parent: Node, id: String, center: Vector2, flip: bool = false, size_mul: float = 1.0) -> AnimatedSprite2D:
	var up: float = float(FX_CENTER_UP.get(id, 0.0)) * FX_PIXEL * size_mul
	return fx_spawn_at(parent, id, center + Vector2(0.0, up), flip, size_mul)


# 탄이 부딪힌 자리: 마법탄은 그 탄 색의 파동, 쇠붙이는 튕기는 불꽃 (tools/skill_fx.py)
static func fx_impact(parent: Node, pos: Vector2, dir_x: float, magic: bool, col: Color, size_mul: float = 0.35) -> void:
	if magic:
		var spr: AnimatedSprite2D = fx_spawn_at(parent, "hit_magic", pos, dir_x < 0.0, size_mul)
		if spr != null:
			spr.self_modulate = col.lightened(0.25)
	else:
		fx_spawn_at(parent, "ricochet", pos, dir_x > 0.0, size_mul)   # 온 쪽으로 되튄다


# 받아쳐서 튕겨 나간 탄: 그림만 떼어 온 쪽 위로 빙글빙글 날리다가 사라지게 한다 (피해 없음)
static func fx_deflected(parent: Node, shot: Node2D, spr: Node2D, vel: Vector2) -> void:
	if parent == null or spr == null or not is_instance_valid(spr):
		return
	var from: Vector2 = shot.global_position
	spr.get_parent().remove_child(spr)
	parent.add_child(spr)
	spr.global_position = from
	spr.z_index = 5
	var dir: float = -signf(vel.x) if vel.x != 0.0 else 1.0
	var tw: Tween = spr.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "global_position:x", from.x + dir * 230.0, 0.5)
	tw.tween_property(spr, "global_position:y", from.y - 85.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "global_position:y", from.y + 10.0, 0.26).set_delay(0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(spr, "rotation", spr.rotation + dir * TAU * 2.0, 0.5)
	tw.tween_property(spr, "modulate:a", 0.0, 0.16).set_delay(0.34)
	tw.chain().tween_callback(spr.queue_free)


# 노드(탄 등)에 붙여 계속 재생한다
static func fx_attach(owner_node: Node2D, id: String, size_mul: float = 1.0) -> AnimatedSprite2D:
	var spr: AnimatedSprite2D = fx_make(id, false, size_mul)
	if spr == null:
		return null
	owner_node.add_child(spr)
	spr.play()
	return spr


# ---------- 효과음 (assets/sfx/*.wav, 코드로 합성한 소리) ----------
# 어디서든 이렇게 부른다:  RoomFx.sfx("hit")  /  RoomFx.sfx("jump", 1.2)  (음높이 배율)  /  RoomFx.sfx("save", 1.0, -4.0)  (볼륨 dB)
# 파일이 없으면 아무 소리도 내지 않는다. 같은 소리가 아주 짧은 간격으로 겹치면 한 번만 낸다.
const SFX_DIR := "res://assets/sfx/"
const SFX_VOLUME_DB := -6.0        # 전체 효과음 크기 (작게: -12, 크게: 0)
const SFX_PITCH_JITTER := 0.06     # 같은 소리가 단조롭지 않게 음높이를 조금씩 흔든다
const SFX_MIN_GAP_MS := 45         # 같은 소리의 최소 간격 (여러 적이 동시에 맞을 때 귀가 아프지 않게)
const SFX_MAX_VOICES := 16         # 동시에 울리는 효과음 최대 개수

static var _sfx_cache: Dictionary = {}
static var sfx_user_db: float = 0.0   # 설정 화면의 효과음 크기 (0 = 기본, 음수 = 작게). main.gd 가 정한다
static var _sfx_last: Dictionary = {}


# 자주 쓰는 소리를 미리 읽어 둔다 (처음 울리는 순간 파일을 읽지 않게)
static func sfx_warm(ids: Array) -> void:
	for id in ids:
		var path: String = SFX_DIR + String(id) + ".wav"
		if not _sfx_cache.has(id) and ResourceLoader.exists(path):
			_sfx_cache[id] = load(path) as AudioStream


static func sfx(id: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if sfx_user_db <= -60.0:
		return   # 설정에서 효과음을 껐다
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var now: int = Time.get_ticks_msec()
	if now - int(_sfx_last.get(id, -100000)) < SFX_MIN_GAP_MS or tree.get_nodes_in_group(&"sfx_voice").size() >= SFX_MAX_VOICES:
		return
	var stream: AudioStream = null
	if _sfx_cache.has(id):
		stream = _sfx_cache[id]
	else:
		var path: String = SFX_DIR + id + ".wav"
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		_sfx_cache[id] = stream
	if stream == null:
		return
	_sfx_last[id] = now
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = SFX_VOLUME_DB + sfx_user_db + volume_db
	p.pitch_scale = maxf(0.1, pitch * (1.0 + randf_range(-SFX_PITCH_JITTER, SFX_PITCH_JITTER)))
	p.process_mode = Node.PROCESS_MODE_ALWAYS   # 메뉴로 게임이 멈춰 있어도 울린다
	p.autoplay = true
	p.add_to_group(&"sfx_voice")
	p.finished.connect(p.queue_free)
	tree.root.add_child.call_deferred(p)



# ---------- 배경 음악 (assets/bgm/*.ogg, 코드로 작곡·합성한 곡, tools/make_bgm.py) ----------
# RoomScript.bgm("zone3")  -> 지금 곡에서 새 곡으로 겹쳐 넘어간다 (같은 곡이면 끊지 않고 그대로 이어서)
# RoomScript.bgm("")       -> 음악을 서서히 끈다
# 곡: zone1~zone8 (구역), hub (세이브·워프 휴식처), boss (보스전), boss_final (마지막 왕)
# 플레이어 두 개를 번갈아 써서 크로스페이드한다. 메뉴로 게임이 멈춰 있어도 계속 흐른다.
const BGM_DIR := "res://assets/bgm/"
const BGM_VOLUME_DB := -12.0       # 전체 배경 음악 크기 (작게: -18, 크게: -6). 효과음 크기는 SFX_VOLUME_DB
const BGM_FADE_SEC := 1.5          # 곡이 바뀔 때 겹쳐 넘어가는 시간(초)
const BGM_SILENT_DB := -60.0

static var _bgm_players: Array = []
static var _bgm_tweens: Array = [null, null]
static var _bgm_cur: int = 0
static var _bgm_id: String = ""
static var _bgm_cache: Dictionary = {}
static var bgm_user_db: float = 0.0   # 설정 화면의 배경 음악 크기 (0 = 기본, 음수 = 작게). main.gd 가 정한다


static func bgm(id: String, fade: float = BGM_FADE_SEC) -> void:
	if id == _bgm_id:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_bgm_make_players(tree)
	_bgm_id = id
	_bgm_fade(tree, _bgm_cur, BGM_SILENT_DB, fade, true)   # 지금 곡은 서서히 줄이고 멈춘다
	if id == "":
		return
	var stream: AudioStream = _bgm_stream(id)
	if stream == null:
		return
	_bgm_cur = 1 - _bgm_cur
	var p: AudioStreamPlayer = _bgm_players[_bgm_cur]
	_bgm_kill(_bgm_cur)
	p.stop()
	p.stream = stream
	p.volume_db = BGM_SILENT_DB
	if p.is_inside_tree():
		p.play()
	else:
		p.play.call_deferred()   # 막 만든 플레이어는 다음 프레임에 트리에 들어간다
	_bgm_fade(tree, _bgm_cur, _bgm_target_db(), fade, false)


# 설정에서 음악 크기를 바꿨을 때 지금 곡에 바로 적용한다
static func bgm_apply_volume() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or _bgm_id == "" or _bgm_players.size() != 2:
		return
	_bgm_fade(tree, _bgm_cur, _bgm_target_db(), 0.15, false)


static func _bgm_target_db() -> float:
	if bgm_user_db <= -60.0:
		return BGM_SILENT_DB
	return BGM_VOLUME_DB + bgm_user_db


# 방 데이터에 맞는 곡 이름
static func bgm_for_room(data: Dictionary) -> String:
	if data.has("bgm"):
		return String(data["bgm"])   # 방마다 곡을 따로 정할 수 있다 (지하 수로, 버려진 병영)
	if String(data.get("kind", "")) == "hub":
		return "hub"
	return "zone%d" % clampi(int(data.get("zone", 1)), 1, 8)


static func _bgm_make_players(tree: SceneTree) -> void:
	if _bgm_players.size() == 2 and is_instance_valid(_bgm_players[0]) and is_instance_valid(_bgm_players[1]):
		return
	_bgm_players.clear()
	_bgm_tweens = [null, null]
	for i in range(2):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "BgmPlayer%d" % i
		p.volume_db = BGM_SILENT_DB
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(p)
		_bgm_players.append(p)


static func _bgm_fade(tree: SceneTree, idx: int, to_db: float, sec: float, stop_after: bool) -> void:
	_bgm_kill(idx)
	var p: AudioStreamPlayer = _bgm_players[idx]
	var tw: Tween = tree.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(p, "volume_db", to_db, maxf(sec, 0.01))
	if stop_after:
		tw.tween_callback(p.stop)
	_bgm_tweens[idx] = tw


static func _bgm_kill(idx: int) -> void:
	var tw: Tween = _bgm_tweens[idx]
	if tw != null and tw.is_valid():
		tw.kill()
	_bgm_tweens[idx] = null


static func _bgm_stream(id: String) -> AudioStream:
	if _bgm_cache.has(id):
		return _bgm_cache[id]
	var stream: AudioStream = null
	var path: String = BGM_DIR + id + ".ogg"
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
		var ogg: AudioStreamOggVorbis = stream as AudioStreamOggVorbis
		if ogg != null:
			ogg.loop = true   # 곡 끝에서 처음으로 이음매 없이 돌아간다
	_bgm_cache[id] = stream
	return stream


# ---------- 상태 이상 (독 / 화상 / 빙결) ----------
# 플레이어·적·보스가 같은 규칙을 쓴다. 각 스크립트에는 이 이름의 함수가 있다:
#   apply_status(kind, duration, power)  상태 이상을 건다 (이미 걸려 있으면 시간과 세기 중 큰 쪽으로 갱신)
#   clear_status(kind)                   하나를 푼다. kind 가 "" 이면 전부 푼다 (해독제 등)
#   has_status(kind)                     걸려 있는지
# kind: "poison" 독 (1초마다 power 피해, 플레이어는 체력 1 아래로는 안 내려감)
#       "burn" 화상 (0.5초마다 power 피해, 빙결을 녹인다)
#       "freeze" 빙결 (움직임이 느려진다, 화상을 끈다)
# 숫자를 바꾸면 모든 캐릭터에 함께 적용된다.
const STATUS_INFO := {
	"poison": {"label": "독", "tick": 1.0, "max_time": 12.0, "color": Color(0.62, 1.0, 0.5), "fx": "status_poison"},
	"burn": {"label": "화상", "tick": 0.5, "max_time": 6.0, "color": Color(1.0, 0.62, 0.38), "fx": "status_burn"},
	"freeze": {"label": "빙결", "tick": 0.0, "max_time": 5.0, "color": Color(0.62, 0.85, 1.25), "fx": "status_frost", "slow": 0.5},
}


# st(상태 사전)에 상태 이상을 더한다. 새로 걸렸으면 true
static func status_add(st: Dictionary, kind: String, duration: float, power: int) -> bool:
	if not STATUS_INFO.has(kind) or duration <= 0.0:
		return false
	var info: Dictionary = STATUS_INFO[kind]
	# 불과 얼음은 서로를 지운다
	if kind == "burn":
		st.erase("freeze")
	elif kind == "freeze":
		st.erase("burn")
	duration = minf(duration, float(info["max_time"]))
	if st.has(kind):
		var cur: Dictionary = st[kind]
		cur["time"] = maxf(float(cur["time"]), duration)
		cur["power"] = maxi(int(cur["power"]), power)
		return false
	st[kind] = {"time": duration, "power": maxi(power, 1), "tick": float(info["tick"])}
	return true


# 시간을 흘리고, 이번 프레임에 들어갈 지속 피해를 종류별로 돌려준다 ({"poison": 3} 처럼). 끝난 상태는 지운다
static func status_tick(st: Dictionary, delta: float) -> Dictionary:
	var out: Dictionary = {}
	for kind in st.keys():
		var s: Dictionary = st[kind]
		s["time"] = float(s["time"]) - delta
		var tick_len: float = float(STATUS_INFO[kind]["tick"])
		if tick_len > 0.0:
			s["tick"] = float(s["tick"]) - delta
			if float(s["tick"]) <= 0.0:
				s["tick"] = float(s["tick"]) + tick_len
				out[kind] = int(s["power"])
		if float(s["time"]) <= 0.0:
			st.erase(kind)
	return out


# 움직임 배율 (빙결이면 느려진다). resist 0 = 그대로, 1 = 빙결이 전혀 듣지 않음 (보스는 0.5)
static func status_speed(st: Dictionary, resist: float = 0.0) -> float:
	if not st.has("freeze"):
		return 1.0
	var slow: float = float(STATUS_INFO["freeze"]["slow"])
	return 1.0 - (1.0 - slow) * (1.0 - resist)


# 몸 색 (스프라이트 self_modulate 에 곱한다). 걸린 상태 이상 색이 은은하게 깜빡인다
static func status_tint(st: Dictionary, t: float) -> Color:
	if st.is_empty():
		return Color(1, 1, 1)
	var c := Color(1, 1, 1)
	for kind in st.keys():
		var k: Color = STATUS_INFO[kind]["color"]
		c = Color(c.r * k.r, c.g * k.g, c.b * k.b)
	var pulse: float = 0.55 + 0.2 * sin(t * 6.0)
	return Color(1, 1, 1).lerp(c, pulse)


# 걸린 상태 이상마다 몸에 붙는 pixelfx 이펙트를 만들고, 풀린 것은 지운다.
# nodes: 캐릭터가 들고 있는 사전 (종류 -> 이펙트 노드), feet: 발밑의 로컬 좌표, size_mul: 몸 크기 배율 (플레이어 1.0)
static func status_fx_sync(owner_node: Node2D, st: Dictionary, nodes: Dictionary, feet: Vector2, size_mul: float = 1.0) -> void:
	for kind in nodes.keys():
		if not st.has(kind):
			var old = nodes[kind]
			if old != null and is_instance_valid(old):
				old.queue_free()
			nodes.erase(kind)
	for kind in st.keys():
		if nodes.has(kind):
			continue
		var spr: AnimatedSprite2D = fx_make(String(STATUS_INFO[kind]["fx"]), false, size_mul)
		if spr != null:
			spr.position = feet
			spr.z_index = 1
			owner_node.add_child(spr)
			spr.play()
		nodes[kind] = spr   # 시트가 없으면 null 로 기억 (몸 색만 바뀐다)


# HUD 등에 쓰는 짧은 글 ("독 4  빙결 2")
static func status_text(st: Dictionary) -> String:
	var parts := PackedStringArray()
	for kind in st.keys():
		parts.append("%s %d" % [String(STATUS_INFO[kind]["label"]), int(ceil(float(st[kind]["time"])))])
	return "  ".join(parts)


# ---------------------------------------------------------------- 아이템 아이콘 (도트)
# assets/items/<번호>.png (20x20, tools/make_items.py 로 생성). 장비는 ITEMS 번호 그대로,
# 소모품은 "use_<번호>", 서브웨폰은 "sub_<번호>". 파일이 없으면 null (그리는 쪽이 옛 도형으로 그린다)
const ITEM_ICON_SIZE := 20.0
static var _item_icon_cache: Dictionary = {}


const HD_ICON_SIZES := {1: 24, 2: 32, 3: 48}


static func item_icon(id: String) -> Texture2D:
	if id == "":
		return null
	if _item_icon_cache.has(id):
		return _item_icon_cache[id]
	var base := id.get_slice("+", 0)   # 대장간 강화품(번호+N)은 원래 장비 그림
	var tex: Texture2D = null
	var hd_path := "res://assets/items/hd/%s.png" % base   # 새 도트 아이콘 32x32 (PixelLab, 2026-12-20)
	var path := "res://assets/items/%s.png" % base
	if ResourceLoader.exists(hd_path):
		tex = load(hd_path) as Texture2D
	elif ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_item_icon_cache[id] = tex
	return tex


# 아이콘을 ctr 가운데에 정수 배(mul)로 그린다. 그렸으면 true. 그리는 쪽 CanvasItem 은 texture_filter NEAREST 로
static func draw_item_icon(ci: CanvasItem, id: String, ctr: Vector2, mul: int, tint: Color = Color(1, 1, 1)) -> bool:
	var tex: Texture2D = item_icon(id)
	if tex == null:
		return false
	var sz: float = ITEM_ICON_SIZE * float(maxi(mul, 1))
	if tex.get_width() == 32:   # 새 도트 아이콘: 2배 자리는 원래 크기(1:1)로 또렷하게
		sz = float(HD_ICON_SIZES.get(mul, 16 * mul))
	var pos := Vector2(round(ctr.x - sz * 0.5), round(ctr.y - sz * 0.5))
	ci.draw_texture_rect(tex, Rect2(pos, Vector2(sz, sz)), false, tint)
	return true


# ---------------------------------------------------------------- 방 꾸밈 (2026-12-19)
# 휑한 방을 채우는 구조물. 지도 문자 없이 방 이름 시드로 자동 배치 (같은 방은 늘 같은 모양)
#   바닥 배경: 부서진 기둥·기사 석상·잔해·해골·무기 걸이·항아리·책 더미 (밟지 않음, 캐릭터 뒤)
#   바닥 장애물: 무너진 석재·석관·쓰러진 기둥 (충돌 층 1, 1칸 높이라 걸어서 못 지나가고 뛰어 올라섬). 휴식처·보스방·결투장에는 없음
#   천장: 샹들리에(불꽃 pixelfx candle)·매달린 철창·깃발·거미줄, 앞쪽(캐릭터 앞)에 흔들리는 어두운 쇠사슬
# 문·입구·세이브·워프·상자·적·안내문·함정·계단·숨은 벽 둘레와 main 이 넘긴 decor_avoid 칸은 비운다
# 그림: tools/make_decor.py -> assets/decor/<이름>.png (2배로 그림, 돌 색은 구역 벽 색으로 물들임)
const DECOR_DIR := "res://assets/decor/"
const DECOR_PX := 2.0
const DECOR_FLOOR_H := {"column_broken": 4, "statue_knight": 3, "rubble": 1, "skulls": 1, "weapon_rack": 2, "urn": 1, "bookpile": 1}
const DECOR_SOLID_W := {"masonry": 2, "tomb": 2, "fallen_column": 3}   # 장애물 칸 너비 (높이는 1칸)
const DECOR_SOLID_H := {"masonry": 30.0, "tomb": 28.0, "fallen_column": 28.0}
# 구역별로 고르는 목록 (같은 이름을 여러 번 적으면 더 자주 나온다)
const DECOR_ZONE_FLOOR := {
	1: ["column_broken", "statue_knight", "rubble", "urn", "weapon_rack", "rubble"],
	2: ["column_broken", "statue_knight", "urn", "rubble", "weapon_rack"],
	3: ["skulls", "rubble", "urn", "column_broken", "skulls"],
	4: ["rubble", "column_broken", "urn", "rubble"],
	5: ["bookpile", "statue_knight", "bookpile", "urn", "column_broken"],
	6: ["weapon_rack", "skulls", "rubble", "weapon_rack", "urn"],
	7: ["rubble", "column_broken", "statue_knight", "rubble"],
	8: ["statue_knight", "column_broken", "urn", "statue_knight", "rubble"],
}
const DECOR_ZONE_SOLID := {
	1: ["masonry", "fallen_column"], 2: ["masonry", "fallen_column"], 3: ["tomb", "masonry", "tomb"], 4: ["masonry"],
	5: ["masonry", "fallen_column"], 6: ["masonry", "fallen_column"], 7: ["fallen_column", "masonry"], 8: ["fallen_column", "tomb"],
}
const DECOR_TINT_KEEP := {"banner": 0.85, "chandelier": 0.85, "weapon_rack": 0.8, "bookpile": 0.85, "skulls": 0.7, "cage": 0.7, "cobweb": 1.0}
const DECOR_BG_DARK := 0.78   # 바닥 배경 꾸밈은 조금 어둡게 (밟을 수 있는 것과 헷갈리지 않게)
static var _decor_tint_cache: Dictionary = {}


func _decor_tex(name: String) -> Texture2D:
	return _art_tex(DECOR_DIR + name + ".png")


# 구역 벽 그림의 평균 색 -> 꾸밈 돌 색을 그쪽으로 물들인다
func _decor_zone_tint() -> Color:
	var z: int = art_zone()
	if _decor_tint_cache.has(z):
		return _decor_tint_cache[z]
	var tint := Color(1, 1, 1)
	if _wall_tex != null:
		var img: Image = _wall_tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var acc := Color(0, 0, 0, 0)
			var n: int = 0
			for y in range(0, mini(img.get_height(), 32), 2):
				for x in range(0, img.get_width(), 4):
					var c: Color = img.get_pixel(x, y)
					if c.a > 0.5:
						acc += c
						n += 1
			if n > 0:
				acc /= float(n)
				var m: float = maxf(acc.r, maxf(acc.g, acc.b))
				if m > 0.01:
					tint = Color(1, 1, 1).lerp(Color(acc.r / m, acc.g / m, acc.b / m), 0.55)
	_decor_tint_cache[z] = tint
	return tint


func _decor_block_px(block: Dictionary, p: Vector2, rad: int) -> void:
	_decor_block_cell(block, int(floor(p.x / TILE)), int(floor((p.y - 1.0) / TILE)), rad)


func _decor_block_cell(block: Dictionary, c: int, r: int, rad: int) -> void:
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			block[Vector2i(c + dx, r + dy)] = true


func _decor_ch(c: int, r: int) -> String:
	if r < 0 or r >= map.size():
		return "#"
	var line: String = map[r]
	if c < 0 or c >= line.length():
		return "#"
	return line[c]


func _build_decor() -> void:
	if boss_id != "":
		return   # 보스방은 싸움 자리라 비워 둔다
	var rows: int = map.size()
	var cols: int = (map[0] as String).length()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(room_id + ":decor")
	var tint: Color = _decor_zone_tint()
	var z: int = clampi(art_zone(), 1, 8)
	# 비울 칸
	var block := {}
	var solid_block := {}
	for v in _entries.values():
		_decor_block_px(block, v, 3)
	for v in door_stands.values():
		_decor_block_px(block, v, 3)
	for v in save_stands:
		_decor_block_px(block, v, 4)
	for v in warp_stands:
		_decor_block_px(block, v, 4)
	for sp in pickup_spawns:
		_decor_block_px(block, sp["pos"], 2)
	for sp in prop_spots:
		_decor_block_px(block, sp["pos"], 1)
	for sp in _kneel_spots:
		var kt: Vector2i = sp["tile"]
		_decor_block_cell(block, kt.x, kt.y, 2)
	for sp in _purge_spots:
		_decor_block_px(block, sp["pos"], 2)
	for h in hints:
		if h is Array and h.size() >= 2:
			_decor_block_cell(block, int(h[0]), int(h[1]), 2)
			_decor_block_cell(block, int(h[0]), int(h[1]) + 2, 2)
	for a in decor_avoid:
		if a is Array and a.size() >= 2:
			_decor_block_cell(block, int(a[0]), int(a[1]), 2)
	for es in enemy_spawns:
		_decor_block_px(solid_block, es["pos"], 2)
	for r in range(rows):
		var line: String = map[r]
		for c in range(line.length()):
			var ch: String = line[c]
			if ch == "." or ch == "#" or ch == "=" or ch == "-":
				continue
			_decor_block_cell(block, c, r, 1)
			if ch == "/" or ch == "\\":
				# 계단 밑은 지나가는 길이라 바닥까지 비운다
				for rr in range(r, rows):
					_decor_block_cell(block, c, rr, 1)
	var root := Node2D.new()
	root.name = "Decor"
	add_child(root)
	var used: Array = []   # 놓은 칸 (서로 띄우기)
	# ---- 바닥 장애물 (휴식처·결투장·은신처 X)
	if kind != "hub" and not arena:
		var spool: Array = DECOR_ZONE_SOLID.get(z, ["masonry"])
		var want_s: int = rng.randi_range(2, 3)
		var scands: Array = []
		for r0 in range(3, rows - 1):
			for c0 in range(4, cols - 4):
				scands.append(Vector2i(c0, r0))
		_decor_shuffle(scands, rng)
		for sc in scands:
			if want_s <= 0:
				break
			var nm: String = String(spool[rng.randi_range(0, spool.size() - 1)])
			var w: int = int(DECOR_SOLID_W[nm])
			var c0: int = sc.x
			var r0: int = sc.y
			if c0 + w > cols - 4:
				continue
			var ok := true
			for c in range(c0 - 1, c0 + w + 1):
				# 장애물 칸과 양옆 한 칸: 빈칸, 아래는 벽, 위 2줄 비어 있음 (올라설 자리)
				if _decor_ch(c, r0) != "." or _decor_ch(c, r0 + 1) != "#":
					ok = false
					break
				if block.has(Vector2i(c, r0)) or solid_block.has(Vector2i(c, r0)):
					ok = false
					break
				for k in range(1, 3):
					if _decor_ch(c, r0 - k) != "." or block.has(Vector2i(c, r0 - k)):
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			# 근처에 높은 벽(돌 #)이 있으면 두지 않는다: 장애물을 디딤돌 삼아 능력 게이트(5칸 기둥 등)를 넘지 못하게
			for c in range(c0 - 3, c0 + w + 3):
				for k in range(1, 7):
					if _decor_ch(c, r0 - k) == "#":
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			for u in used:
				if absi(u.x - c0) < 7 and absi(u.y - r0) < 3:
					ok = false
					break
			if not ok:
				continue
			_decor_add_solid(root, nm, c0, r0, w, tint)
			used.append(Vector2i(c0, r0))
			for c in range(c0, c0 + w):
				_decor_block_cell(block, c, r0, 1)
			want_s -= 1
	# ---- 바닥 배경 꾸밈
	var fpool: Array = DECOR_ZONE_FLOOR.get(z, DECOR_ZONE_FLOOR[1])
	var fcands: Array = []
	for r in range(2, rows - 1):
		for c in range(3, cols - 3):
			if _decor_ch(c, r) != "." or not (_decor_ch(c, r + 1) in ["#", "-"]):
				continue
			if block.has(Vector2i(c, r)):
				continue
			fcands.append(Vector2i(c, r))
	_decor_shuffle(fcands, rng)
	var want_f: int = clampi(int(float(fcands.size()) / 8.0), 3, 8)
	if kind == "hub":
		want_f = mini(want_f, 2)
	for cell in fcands:
		if want_f <= 0:
			break
		var near := false
		for u in used:
			if absi(u.x - cell.x) < 4 and absi(u.y - cell.y) < 3:
				near = true
				break
		if near:
			continue
		var nm2: String = String(fpool[rng.randi_range(0, fpool.size() - 1)])
		var hgt: int = int(DECOR_FLOOR_H.get(nm2, 1))
		var room_ok := true
		for k in range(1, hgt):
			if _decor_ch(cell.x, cell.y - k) != ".":
				room_ok = false
				break
		if not room_ok or (hgt > 1 and _decor_ch(cell.x, cell.y + 1) != "#"):
			nm2 = "rubble" if z != 5 else "bookpile"   # 천장이 낮거나 난간 발판 위면 낮은 것만
		var spr := _decor_sprite(nm2, tint, DECOR_BG_DARK)
		if spr == null:
			continue
		spr.position = Vector2(cell.x * TILE + TILE / 2.0, (cell.y + 1) * TILE + 1.0)
		spr.z_index = -3
		if rng.randf() < 0.5:
			spr.flip_h = true
		root.add_child(spr)
		decor_spots.append({"name": nm2, "cell": cell, "solid": false})
		used.append(cell)
		want_f -= 1
	# ---- 천장: 샹들리에 · 철창 · 깃발
	var ccands: Array = []
	for r in range(1, rows - 6):
		for c in range(3, cols - 3):
			if _decor_ch(c, r) != "." or _decor_ch(c, r - 1) != "#":
				continue
			var clear: int = 0
			while clear < 9 and _decor_ch(c, r + clear) == "." and not block.has(Vector2i(c, r + clear)):
				clear += 1
			if clear >= 4:
				ccands.append({"cell": Vector2i(c, r), "clear": clear})
	var cdone: Array = []
	_decor_shuffle(ccands, rng)
	var want_ch: int = 1 if ccands.size() > 12 else 0
	if ccands.size() > 50 and rng.randf() < 0.7:
		want_ch = 2
	var want_bn: int = rng.randi_range(2, 4)
	var want_cg: int = 1 if z in [3, 4, 6, 8] else (1 if rng.randf() < 0.35 else 0)
	if kind == "hub":
		want_cg = 0
	for cd in ccands:
		var cell2: Vector2i = cd["cell"]
		var clear2: int = int(cd["clear"])
		var near2 := false
		for u in cdone:
			if absi(u.x - cell2.x) < 7:
				near2 = true
				break
		if near2:
			continue
		if want_ch > 0 and clear2 >= 8 and cell2.x > 6 and cell2.x < cols - 7:
			_decor_add_hanging(root, "chandelier", cell2, rng.randi_range(2, 3) * TILE, tint)
			want_ch -= 1
		elif want_cg > 0 and clear2 >= 6:
			_decor_add_hanging(root, "cage", cell2, rng.randi_range(1, 2) * TILE + 8, tint)
			want_cg -= 1
		elif want_bn > 0 and clear2 >= 4:
			_decor_add_hanging(root, "banner", cell2, 0, tint)
			want_bn -= 1
		else:
			continue
		cdone.append(cell2)
	# ---- 거미줄 (안쪽 위 구석)
	var webs: int = 0
	for r in range(1, rows - 2):
		if webs >= 4:
			break
		for c in range(1, cols - 1):
			if webs >= 4:
				break
			if _decor_ch(c, r) != "." or _decor_ch(c, r - 1) != "#" or block.has(Vector2i(c, r)):
				continue
			var left_wall: bool = _decor_ch(c - 1, r) == "#"
			var right_wall: bool = _decor_ch(c + 1, r) == "#"
			if not left_wall and not right_wall:
				continue
			if rng.randf() > 0.45:
				continue
			var web := _decor_sprite("cobweb", tint, 1.0)
			if web == null:
				break
			web.centered = false
			web.offset = Vector2.ZERO
			web.flip_h = right_wall and not left_wall
			web.position = Vector2(c * TILE + (TILE - 36.0 if web.flip_h else 0.0), r * TILE)
			web.z_index = -2
			root.add_child(web)
			webs += 1
	# ---- 앞쪽 쇠사슬 (캐릭터 앞, 어둡게, 가늘게)
	var fg: int = 0
	var want_fg: int = rng.randi_range(1, 2)
	for cd in ccands:
		if fg >= want_fg:
			break
		var cell3: Vector2i = cd["cell"]
		var far3 := true
		for u in cdone:
			if absi(u.x - cell3.x) < 4:
				far3 = false
				break
		if not far3 or int(cd["clear"]) < 5:
			continue
		var ch3 := DecorChain.new()
		ch3.length = float(rng.randi_range(2, mini(5, int(cd["clear"]) - 2)) * TILE)
		ch3.fore = true
		ch3.position = Vector2(cell3.x * TILE + TILE / 2.0, cell3.y * TILE)
		ch3.z_index = 20
		ch3.phase = rng.randf() * TAU
		root.add_child(ch3)
		cdone.append(cell3)
		fg += 1


func _decor_shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _decor_sprite(name: String, tint: Color, dark: float) -> Sprite2D:
	var tex: Texture2D = _decor_tex(name)
	if tex == null:
		return null
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.scale = Vector2(DECOR_PX, DECOR_PX)
	spr.centered = false
	spr.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())   # 발밑 가운데가 기준점
	var keep: float = float(DECOR_TINT_KEEP.get(name, 0.0))
	var t: Color = tint.lerp(Color(1, 1, 1), keep)
	spr.modulate = Color(t.r * dark, t.g * dark, t.b * dark, 1.0)
	return spr


# 올라설 수 있는 장애물: 칸 c0..c0+w-1, 줄 r0 (바닥 바로 위)
func _decor_add_solid(root: Node2D, name: String, c0: int, r0: int, w: int, tint: Color) -> void:
	var hpx: float = float(DECOR_SOLID_H.get(name, 28.0))
	var floor_y: float = (r0 + 1) * TILE
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(w * TILE - 4.0, hpx)
	shape.shape = rs
	body.position = Vector2(c0 * TILE + w * TILE / 2.0, floor_y - hpx / 2.0)
	body.add_child(shape)
	root.add_child(body)
	var spr := _decor_sprite(name, tint, 1.0)
	if spr != null:
		spr.position = Vector2(c0 * TILE + w * TILE / 2.0, floor_y + 1.0)
		spr.z_index = 0
		root.add_child(spr)
	decor_spots.append({"name": name, "cell": Vector2i(c0, r0), "solid": true, "w": w})


# 천장에 매단 것: 사슬 길이 drop px 아래에 그림 (깃발은 천장에 바로 붙음)
func _decor_add_hanging(root: Node2D, name: String, cell: Vector2i, drop: float, tint: Color) -> void:
	var tex: Texture2D = _decor_tex(name)
	if tex == null:
		return
	var top := Vector2(cell.x * TILE + TILE / 2.0, cell.y * TILE)
	var holder := DecorChain.new()
	holder.length = drop
	holder.position = top
	holder.z_index = -2
	holder.sway = 0.025 if name != "banner" else 0.012
	holder.phase = float(cell.x) * 0.7
	root.add_child(holder)
	var spr := _decor_sprite(name, tint, 0.9)
	spr.offset = Vector2(-tex.get_width() / 2.0, 0.0)   # 위 가운데가 기준점
	spr.position = Vector2(0.0, drop)
	holder.add_child(spr)
	if name == "chandelier":
		# 촛불 (pixelfx candle). 컵 자리: 그림 x 3,10,17,24,31 / y 3 (2배)
		for cx in [3, 10, 17, 24, 31]:
			var fl: AnimatedSprite2D = fx_make("candle", false, 0.3)
			if fl == null:
				break
			fl.position = Vector2((float(cx) - 16.5) * DECOR_PX, drop + 7.0)
			fl.play()
			fl.frame = (cx * 7) % 30
			holder.add_child(fl)
	decor_spots.append({"name": name, "cell": cell, "solid": false})


# 천장에서 늘어진 사슬 (매단 것의 부모). fore 면 캐릭터 앞에 그리는 어두운 사슬만
class DecorChain extends Node2D:
	var length: float = 64.0
	var fore: bool = false
	var sway: float = 0.03
	var phase: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		rotation = sin(_t * 0.9 + phase) * sway
		if fore:
			queue_redraw()

	func _draw() -> void:
		var col := Color(0.09, 0.08, 0.12, 0.92) if fore else Color(0.22, 0.22, 0.27)
		var hi := Color(0.2, 0.19, 0.26, 0.92) if fore else Color(0.4, 0.4, 0.47)
		var y: float = 0.0
		var i: int = 0
		while y < length:
			if i % 2 == 0:
				draw_rect(Rect2(-3.0, y, 6.0, 8.0), col)
				draw_rect(Rect2(-1.0, y + 2.0, 2.0, 4.0), Color(0, 0, 0, 0.0) if fore else Color(0.05, 0.05, 0.07))
				draw_rect(Rect2(-3.0, y, 2.0, 2.0), hi)
			else:
				draw_rect(Rect2(-1.0, y, 2.0, 8.0), hi)
			y += 7.0
			i += 1
		if fore:
			# 끝에 달린 갈고리
			draw_rect(Rect2(-4.0, length, 8.0, 3.0), col)
			draw_rect(Rect2(2.0, length - 6.0, 3.0, 9.0), col)
