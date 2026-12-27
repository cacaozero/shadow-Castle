extends CharacterBody2D
## 일반 적: 구역(zone)에 따라 강해지고, 종류(variant)마다 모양과 행동(ai)이 다르다.
## ai: melee(근접) / lunger(예고 후 돌진) / heavy(느리고 단단함) / shooter(직선 사격) / lobber(포물선 투척)
##     caster(떠서 거리를 벌리는 마법사) / spellblade(근접 + 마법 파동) / flyer(날아다님)
##     shield(앞을 막는 방패병) / bat(천장에 매달렸다 내리꽂음) / specter(벽을 뚫고 떠다니며 흐려짐) / dread(흑기사: 내려찍기 충격파 + 돌진)
## 평소엔 제자리 근처를 순찰하고, 플레이어를 발견하면 쫓아온다.

signal died(spawn_position: Vector2)
signal killed(pos: Vector2, xp: int)
signal weak_struck(kind: String)   # 약점 공격에 맞았다 (main.gd 몬스터 도감이 약점을 밝힌다)

const SIZE := Vector2(28, 40)
const RoomFx := preload("res://scripts/room.gd")   # pixelfx 이펙트 재생 (fx_ 로 시작하는 함수)
const OBSTACLE_JUMP := -480.0
# 구역별 세기 (레벨 곡선과 맞춘 값, 2026-12-12 밸런스). zf = 구역 - 1
const ZONE_HP_GROWTH := 0.5        # 체력 40 x (1 + 0.5 x zf)
const CONTACT_BASE := 12           # 몸통 피해 12 + 10 x zf (방어력이 높아도 25%는 들어간다: player.gd MIN_DAMAGE_RATE)
const CONTACT_PER_ZONE := 10
const SWING_CONTACT := 0.7         # 칼을 휘두르는 적(SWING_AIS)의 몸에 닿았을 때: 휘두르기보다 약하게 (2026-12-27)
const SHOT_BASE := 8               # 탄 피해 8 + 6 x zf
const SHOT_PER_ZONE := 6
const XP_GROWTH := 0.5             # 경험치 20 x (1 + 0.5 x zf)
# 저주 구역(main.gd "저주 구역")의 적: 더 단단하고 아프고 빠르지만 경험치를 더 준다
const CURSE_HP := 1.6
const CURSE_DMG := 1.35            # 몸통·탄 피해 배율
const CURSE_SPEED := 1.12
const CURSE_XP := 1.5
const CLIMB_JUMP := -600.0

# tint: 몸 색, hp/spd/dmg: 배율, ai: 행동, shape: 모양, shot: 쏘는 탄 정보
# status / status_time: 몸이 닿거나(바깥) 탄에 맞은(shot 안) 플레이어에게 거는 상태 이상 (poison 독, burn 화상, freeze 빙결)
const KINDS := {
	# ---- 1구역: 성문의 기사들
	"grunt": {"tint": Color(0.70, 0.20, 0.25), "hp": 1.0, "spd": 1.0, "dmg": 1.0, "ai": "melee", "shape": "knight"},
	"archer": {"tint": Color(0.30, 0.70, 0.40), "hp": 0.7, "spd": 1.0, "dmg": 1.0, "ai": "shooter", "shape": "archer",
		"shot": {"speed": 360.0, "cd": 1.8, "burst": 1, "dmg": 1.0, "color": Color(0.85, 0.75, 0.5)}},
	# ---- 2구역: 도적 (암행대)
	"soldier": {"tint": Color(0.75, 0.40, 0.20), "hp": 1.1, "spd": 1.0, "dmg": 1.0, "ai": "melee", "shape": "knight"},
	"thief": {"tint": Color(0.55, 0.15, 0.30), "hp": 0.7, "spd": 1.45, "dmg": 0.9, "ai": "lunger", "shape": "rogue", "dash": 560.0, "jumper": true},
	"knifer": {"tint": Color(0.80, 0.30, 0.40), "hp": 0.7, "spd": 1.2, "dmg": 1.0, "ai": "shooter", "shape": "rogue",
		"shot": {"speed": 520.0, "cd": 1.5, "burst": 2, "dmg": 0.8, "color": Color(0.9, 0.9, 1.0), "radius": 6.0, "status": "poison", "status_time": 4.0}},
	# ---- 3구역: 언데드 (묘지)
	"skeleton": {"tint": Color(0.80, 0.80, 0.70), "hp": 1.0, "spd": 1.0, "dmg": 1.0, "ai": "melee", "shape": "skeleton"},
	"ghoul": {"tint": Color(0.45, 0.60, 0.40), "hp": 0.85, "spd": 1.3, "dmg": 1.1, "ai": "lunger", "shape": "ghoul", "dash": 460.0, "hop": true, "jumper": true, "status": "poison", "status_time": 5.0},
	"bonethrower": {"tint": Color(0.85, 0.82, 0.70), "hp": 0.8, "spd": 0.9, "dmg": 1.0, "ai": "lobber", "shape": "skeleton",
		"shot": {"speed": 230.0, "lift": 380.0, "cd": 2.2, "burst": 1, "dmg": 1.1, "color": Color(0.92, 0.9, 0.8), "radius": 8.0, "lob": true}},
	# ---- 4구역: 기계 (시계탑)
	"automaton": {"tint": Color(0.70, 0.60, 0.25), "hp": 1.0, "spd": 1.0, "dmg": 1.0, "ai": "melee", "shape": "machine"},
	"sentinel": {"tint": Color(0.55, 0.50, 0.32), "hp": 2.2, "spd": 0.6, "dmg": 1.4, "ai": "heavy", "shape": "machine", "xp": 1.6},
	"turret": {"tint": Color(0.85, 0.72, 0.30), "hp": 1.0, "spd": 0.0, "dmg": 0.6, "ai": "shooter", "shape": "turret", "detect": 460.0,
		"keep_min": 0.0, "keep_max": 440.0,
		"shot": {"speed": 460.0, "cd": 2.4, "burst": 3, "dmg": 0.8, "color": Color(1.0, 0.85, 0.35), "radius": 6.0}},
	# ---- 5구역: 마법 (대도서관)
	"spellblade": {"tint": Color(0.40, 0.45, 0.90), "hp": 1.3, "spd": 1.0, "dmg": 1.1, "ai": "spellblade", "shape": "spellblade",
		"shot": {"speed": 380.0, "cd": 3.6, "burst": 1, "dmg": 1.3, "color": Color(0.5, 0.7, 1.0), "radius": 13.0, "status": "freeze", "status_time": 2.5}},
	"acolyte": {"tint": Color(0.55, 0.30, 0.70), "hp": 0.9, "spd": 0.9, "dmg": 1.0, "ai": "shooter", "shape": "mage", "keep_min": 130.0, "keep_max": 300.0,
		"shot": {"speed": 260.0, "cd": 2.6, "burst": 1, "dmg": 1.0, "color": Color(0.8, 0.5, 1.0), "radius": 10.0}},
	"mage": {"tint": Color(0.50, 0.30, 0.85), "hp": 0.65, "spd": 1.0, "dmg": 0.8, "ai": "caster", "shape": "mage", "hover": 54.0,
		"keep_min": 190.0, "keep_max": 340.0, "detect": 420.0,
		"shot": {"speed": 280.0, "cd": 2.3, "burst": 1, "dmg": 1.1, "color": Color(0.85, 0.55, 1.0), "radius": 10.0, "homing": 1.4}},
	# ---- 6구역: 감옥
	"guard": {"tint": Color(0.35, 0.50, 0.70), "hp": 1.5, "spd": 0.85, "dmg": 1.2, "ai": "heavy", "shape": "guard"},
	"prisoner": {"tint": Color(0.60, 0.55, 0.45), "hp": 0.7, "spd": 1.6, "dmg": 0.9, "ai": "lunger", "shape": "prisoner", "dash": 500.0, "hop": true, "jumper": true},
	"crossbow": {"tint": Color(0.40, 0.55, 0.65), "hp": 0.9, "spd": 0.9, "dmg": 1.0, "ai": "shooter", "shape": "archer", "keep_min": 140.0, "keep_max": 320.0,
		"shot": {"speed": 600.0, "cd": 2.6, "burst": 1, "dmg": 2.0, "color": Color(0.8, 0.8, 0.85)}},
	# ---- 7구역: 용의 둥지
	"gargoyle": {"tint": Color(0.45, 0.50, 0.50), "hp": 1.4, "spd": 1.0, "dmg": 1.2, "ai": "lunger", "shape": "gargoyle", "dash": 480.0, "hop": true, "jumper": true},
	"imp": {"tint": Color(0.80, 0.35, 0.20), "hp": 0.55, "spd": 1.3, "dmg": 0.9, "ai": "flyer", "shape": "imp", "status": "burn", "status_time": 2.0},
	"firedrake": {"tint": Color(0.75, 0.30, 0.15), "hp": 1.0, "spd": 0.9, "dmg": 1.0, "ai": "shooter", "shape": "drake", "keep_min": 130.0, "keep_max": 300.0,
		"shot": {"speed": 340.0, "cd": 2.6, "burst": 3, "dmg": 0.9, "color": Color(1.0, 0.55, 0.15), "radius": 9.0, "spread": 0.18, "status": "burn", "status_time": 2.5}},
	# ---- 8구역: 그림자
	"shade": {"tint": Color(0.30, 0.22, 0.45), "hp": 1.1, "spd": 1.3, "dmg": 1.2, "ai": "melee", "shape": "shade", "status": "freeze", "status_time": 2.0},
	# ---- 맵 확장 (지하 수로 / 버려진 병영)
	# 방패병: 정면 공격은 방패로 막는다(피해 1/6). 위에서 치거나 뒤를 잡거나, 방패 치기 직후를 노린다. 4번 막으면 방패가 튕겨 나간다
	"shieldbearer": {"tint": Color(0.45, 0.38, 0.30), "hp": 1.4, "spd": 0.8, "dmg": 1.1, "ai": "shield", "shape": "knight", "dash": 380.0, "xp": 1.4},
	# 천장 박쥐: 천장에 매달려 있다가 아래로 지나가면 내리꽂고 다시 올라간다
	"bat": {"tint": Color(0.30, 0.24, 0.36), "hp": 0.45, "spd": 1.6, "dmg": 0.8, "ai": "bat", "shape": "imp", "detect": 220.0, "xp": 0.7},
	# 원령: 벽을 뚫고 천천히 다가온다. 흐려진 동안은 맞지도 않고 때리지도 않는다
	"specter": {"tint": Color(0.48, 0.72, 0.78), "hp": 0.8, "spd": 0.75, "dmg": 1.1, "ai": "specter", "shape": "shade", "detect": 460.0, "xp": 1.2},
	# 흑기사(정예용): 대검 내려찍기(앞을 크게 베고 양옆으로 그림자 충격파) + 먼 거리 돌진
	"dread_knight": {"tint": Color(0.25, 0.20, 0.35), "hp": 1.8, "spd": 0.8, "dmg": 1.3, "ai": "dread", "shape": "knight", "dash": 520.0, "xp": 2.5,
		"sprite_scale": 2.6,
		"shot": {"speed": 300.0, "cd": 3.0, "burst": 1, "dmg": 1.3, "color": Color(0.7, 0.45, 1.0), "radius": 12.0}},
	# ---- 7구역 곁가지 (폭풍 둥지)
	# 하피: 플레이어 비스듬히 위에 떠서 깃털 3개를 부채꼴로 조준해 던지고, 가까우면 발톱으로 내리꽂았다가 다시 떠오른다
	"harpy": {"tint": Color(0.45, 0.46, 0.60), "hp": 0.75, "spd": 1.25, "dmg": 1.0, "ai": "harpy", "shape": "imp", "detect": 440.0, "xp": 1.2,
		"shot": {"speed": 330.0, "cd": 2.6, "burst": 3, "dmg": 0.8, "color": Color(0.80, 0.84, 0.98), "radius": 7.0, "spread": 0.22, "aim": true}},
}
# 약점 (몬스터 도감에 표시): 이 종류의 공격에 맞으면 피해 x WEAK_MULT.
# heavy 무거운 무기(대검·도끼·둔기·부수기 기술·투척 도끼), ranged 원거리(활·투척·서브웨폰·마탄), magic 마법(마탄·마법 기술),
# fire 불(화상 무기·파이어볼·성수 불길), frost 얼음(빙결 무기·얼음 파편), holy 성스러움(성수·십자가)
# 공격 쪽 태그는 player.gd _attack_tags / Wave.tags. 새 몬스터를 KINDS 에 넣으면 여기에도 추가
const WEAK_MULT := 1.3
# 2026-12-16: 무거운 무기에 몰린 약점을 나눔 (knifer·crossbow → 불, sentinel → 얼음)
const WEAKNESS := {"grunt": "heavy", "archer": "fire", "soldier": "ranged", "thief": "frost", "knifer": "fire",
	"skeleton": "heavy", "ghoul": "fire", "bonethrower": "holy", "automaton": "magic", "sentinel": "frost", "turret": "heavy",
	"spellblade": "heavy", "acolyte": "ranged", "mage": "ranged", "guard": "magic", "prisoner": "frost", "crossbow": "fire",
	"gargoyle": "heavy", "imp": "frost", "firedrake": "frost", "shade": "holy",
	"shieldbearer": "magic", "bat": "ranged", "specter": "holy", "dread_knight": "holy", "harpy": "ranged"}
const WEAK_NAMES := {"heavy": "무거운 무기", "ranged": "원거리", "magic": "마법", "fire": "불", "frost": "얼음", "holy": "성스러움"}
const WEAK_HINTS := {"heavy": "대검·도끼·둔기, 부수기 기술, 투척 도끼", "ranged": "활·투척 무기·서브웨폰·마탄 (K, L)",
	"magic": "마탄과 마법 기술 (리젤)", "fire": "화상 무기(연회 칼 등), 파이어볼, 성수 불길", "frost": "빙결 무기, 얼음 파편", "holy": "성수·십자가, 은검·성자의 묵주를 낀 공격"}
const FLOATERS := ["flyer", "bat", "specter", "harpy"]   # 중력을 받지 않는 종류
const HARPY_HOVER := Vector2(150.0, -130.0)   # 하피가 머무는 자리 (플레이어에게서 옆으로, 위로)
const HARPY_DIVE := 0.55          # 하피 내리꽂기 시간 (초)
const SHIELD_BREAK_HITS := 4      # 방패병이 이만큼 막으면 방패가 튕겨 나가 잠깐 무방비


@export var variant: String = "grunt"
@export var elite: bool = false       # 정예: 체력/공격력/경험치가 더 높다
@export var zone: int = 1             # 구역 번호 (클수록 강하다)
@export var hp_scale: float = 1.0     # 코옵 인원에 따른 체력 배율
@export var cursed: bool = false      # 저주 구역의 적 (main.gd 가 정한다, 이미 있는 적은 make_cursed())
@export var move_speed: float = 70.0
@export var patrol_speed: float = 45.0
@export var gravity: float = 1500.0
@export var detect_range: float = 320.0
@export var patrol_range: float = 150.0

var cfg: Dictionary = {}
var ai: String = "melee"
var shape_kind: String = "knight"
var max_hp: int = 40
var contact_damage: int = 10
var xp_reward: int = 20
var hp: int = 40
var facing: int = -1
var stun: float = 0.0
var flash: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO
var patrol_dir: int = 1
var pace_timer: float = 1.0
var jump_cooldown: float = 0.0
var taunt_time: float = 0.0
var taunt_target = null
var hover: float = 0.0

var _patrol_origin_x: float = 0.0
var _home_y: float = 0.0
var _chasing: bool = false
var _intended_vx: float = 0.0
var _stuck_time: float = 0.0
var _shoot_cd: float = 1.0
var _ranged: bool = false
var _wind: float = 0.0          # 공격 직전 예고 시간
var _dash_t: float = 0.0
var _dash_dir: float = 1.0
var _cd: float = 1.0
var _tp_cd: float = 0.0
var _burst_left: int = 0
var _burst_t: float = 0.0
var _burst_idx: int = 0
var _t: float = 0.0
var _spr: Sprite2D = null        # 도트 스프라이트 (시트가 있으면 도형 대신 사용)
var _pose_atk: float = 0.0       # 공격 동작을 보여 줄 남은 시간
var _near_x: float = 9999.0      # 가장 가까운 플레이어까지 가로 거리
var statuses: Dictionary = {}    # 걸린 상태 이상 (room.gd STATUS_INFO). apply_status / clear_status / has_status
var _status_fx: Dictionary = {}  # 상태 이상 이펙트 노드
var _guard_open: float = 0.0     # 방패병: 방패를 내린 남은 시간 (이때는 앞에서도 맞는다)
var _guard_hits: int = 0         # 방패병: 연속으로 막은 횟수
var _turn_t: float = 0.0         # 방패병: 뒤돌아서는 데 걸린 시간 (느리게 돈다)
var _bat_state: int = -1         # 박쥐: -1 자리 찾기 전, 0 매달림, 1 내리꽂기, 2 돌아가기
var _roost: Vector2 = Vector2.ZERO
var _dive_to: Vector2 = Vector2.ZERO
var _dive_t: float = 0.0
var _fade: float = 1.0           # 원령: 보이는 정도 (0 투명 ~ 1)
var _recover: float = 0.0        # 흑기사: 내려찍은 뒤 굳어 있는 시간
var _dread_move: int = 0         # 흑기사: 0 내려찍기, 1 돌진
var _shot_mult: float = 1.0      # 탄 피해 배율 (저주)
var _curse_on: bool = false      # 저주 강화를 이미 받았는지
var _curse_fx = null             # 발밑 저주 이펙트 (pixelfx curse_aura)


func _ready() -> void:
	cfg = KINDS.get(variant, KINDS["grunt"])
	ai = String(cfg["ai"])
	shape_kind = String(cfg["shape"])
	hover = float(cfg.get("hover", 0.0))
	_ranged = ai in ["shooter", "lobber", "caster"]
	var zf := float(zone - 1)
	max_hp = int(round(40.0 * (1.0 + ZONE_HP_GROWTH * zf) * hp_scale * float(cfg["hp"])))
	contact_damage = int(round(float(CONTACT_BASE + CONTACT_PER_ZONE * (zone - 1)) * float(cfg["dmg"])))
	xp_reward = int(round(20.0 * (1.0 + XP_GROWTH * zf) * float(cfg.get("xp", 1.0))))
	move_speed *= float(cfg["spd"])
	patrol_speed *= float(cfg["spd"])
	detect_range = float(cfg.get("detect", detect_range))
	if elite:
		max_hp *= 2
		contact_damage = int(round(float(contact_damage) * 1.4))
		xp_reward *= 2
		move_speed *= 1.15
	hp = max_hp
	if cursed:
		make_cursed()

	spawn_position = global_position
	_home_y = global_position.y
	_patrol_origin_x = global_position.x
	patrol_dir = 1 if randf() < 0.5 else -1
	facing = patrol_dir
	_shoot_cd = 0.8 + randf()
	_cd = 0.8 + randf()
	_t = randf() * 6.0

	add_to_group("enemies")
	collision_layer = 4  # 적
	collision_mask = 1 | 8 | 16   # 땅, 얇은 발판(8), 그림자 장막(16)과 충돌
	if ai == "specter":
		collision_mask = 0   # 원령은 벽을 뚫고 다닌다
	floor_max_angle = deg_to_rad(50.0)   # 계단(45도)을 걸어 오를 수 있게
	floor_snap_length = 18.0

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = SIZE
	shape.shape = rect
	add_child(shape)
	_setup_sprite()


func _physics_process(delta: float) -> void:
	if global_position.y > 1500.0:
		queue_free()  # 구덩이에 떨어지면 사라진다
		return

	_t += delta
	if not statuses.is_empty() or not _status_fx.is_empty():
		_update_status(delta)
		if is_queued_for_deletion():
			return
	var slow: float = RoomFx.status_speed(statuses)   # 빙결이면 움직임과 공격 준비가 느려진다
	stun = maxf(stun - delta, 0.0)
	flash = maxf(flash - delta, 0.0)
	jump_cooldown = maxf(jump_cooldown - delta, 0.0)
	taunt_time = maxf(taunt_time - delta, 0.0)
	_shoot_cd = maxf(_shoot_cd - delta * slow, 0.0)
	_cd = maxf(_cd - delta * slow, 0.0)
	_tp_cd = maxf(_tp_cd - delta, 0.0)
	_guard_open = maxf(_guard_open - delta, 0.0)

	if hover > 0.0:
		var ty := _home_y - hover + sin(_t * 2.2) * 6.0
		velocity.y = clampf((ty - global_position.y) * 5.0, -200.0, 200.0)
	elif not (ai in FLOATERS) and not is_on_floor():
		velocity.y += gravity * delta

	var player = _find_player()
	_near_x = absf(player.global_position.x - global_position.x) if player != null else 9999.0
	_pose_atk = maxf(_pose_atk - delta, 0.0)

	if stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		if ai in FLOATERS:
			velocity.y = move_toward(velocity.y, 0.0, 900.0 * delta)
			if ai == "bat" and _bat_state >= 0:
				_bat_state = 2   # 맞으면 자리로 돌아간다
		_intended_vx = 0.0
		_wind = 0.0
		_dash_t = 0.0
		_burst_left = 0
		_strike_t = -1.0
	else:
		if ai == "flyer":
			_fly(player, delta)
		elif ai == "bat":
			_bat(player, delta)
		elif ai == "specter":
			_specter(player, delta)
		elif ai == "harpy":
			_harpy(player, delta)
		elif _wind > 0.0 or _dash_t > 0.0 or _recover > 0.0:
			# 기술을 쓰는 중(예고·돌진·숨 고르기)에는 방향·높이를 다시 맞추지 않는다 (2026-12-20):
			# 예고를 시작할 때 정한 방향으로만 나가고, 플레이어가 점프로 피해도 따라 뛰지 않는다
			_intended_vx = 0.0
			_special(player, delta)
		else:
			var dir := _decide_direction(player, delta)
			var speed := move_speed if _chasing else patrol_speed
			velocity.x = dir * speed
			_intended_vx = velocity.x
			if dir != 0.0:
				if ai == "shield" and int(dir) != facing and _dash_t <= 0.0:
					# 방패병은 천천히 돌아선다 (그 사이 등을 노릴 수 있다)
					_turn_t += delta
					velocity.x = 0.0
					_intended_vx = 0.0
					if _turn_t >= 0.55:
						_turn_t = 0.0
						facing = int(dir)
				else:
					_turn_t = 0.0
					facing = int(dir)
			_special(player, delta)
			if _ranged and _strike_t >= 0.0 and _strike_t < 0.3 and hover <= 0.0:
				velocity.x = 0.0   # 쏘는 자세가 끝날 때까지는 발을 떼지 않는다 (미끄러져 보이지 않게)
				_intended_vx = 0.0
		if ai in ["flyer", "specter"]:
			_touch_strike(player, delta)
		_update_burst(delta)
		if slow < 1.0:
			velocity.x *= slow
			if ai == "flyer":
				velocity.y *= slow

		# 접촉 피해 (모든 플레이어가 대상). 돌진 중에는 더 아프다
		if contact_damage > 0 and (ai != "specter" or _fade > 0.5):
			var cdmg := contact_damage if _dash_t <= 0.0 else int(round(float(contact_damage) * 1.5))
			if ai in SWING_AIS:
				cdmg = maxi(int(round(float(contact_damage) * SWING_CONTACT)), 1)
			for pl in get_tree().get_nodes_in_group("players"):
				if hurt_rect().intersects(pl.hurt_rect()) and not pl.contact_safe():
					var kdir := signf(pl.global_position.x - global_position.x)
					if kdir == 0.0:
						kdir = 1.0
					var hp_before: int = int(pl.hp)
					pl.take_damage(cdmg, Vector2(kdir * 300.0, -250.0), false, String(cfg.get("status", "")), float(cfg.get("status_time", 0.0)))
					if int(pl.hp) < hp_before:
						if not _ranged and not (ai in SWING_AIS) and _strike_t < 0.0 and _wind <= 0.0:
							_strike(1)   # 부딪쳐 때릴 때도 공격 동작을 보여 준다
						elif ai in ["bat", "harpy"] and _strike_t >= 0.0:
							_mob_fx(1)   # 내리꽂아 닿는 순간의 할퀴기
						_melee_hit_fx(pl, kdir)   # 실제로 맞았을 때만 할퀴기/베기 이펙트

	move_and_slide()
	_keep_in_room(delta)

	# 끼임 방지: 움직이려는데 계속 못 움직이면 점프하거나 반대로 돌아선다
	if not (ai in FLOATERS) and stun <= 0.0 and absf(_intended_vx) > 1.0 and absf(get_real_velocity().x) < 5.0 and is_on_floor() and _dash_t <= 0.0:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if _stuck_time > 0.4:
		_stuck_time = 0.0
		if _chasing and jump_cooldown <= 0.0:
			_jump(OBSTACLE_JUMP)
		else:
			patrol_dir = -patrol_dir

	_update_sprite()
	queue_redraw()


# 방 밖으로 나가지 못하게 한다 (2026-12-18). 가장자리 출구 칸·벽을 통과하는 원령·밀려난 적 모두
# 방 왼쪽/오른쪽 끝 한 칸 안쪽에서 멈추고 돌아선다. 나는 적은 천장·바닥 한 칸 안쪽까지만.
# 걷는 적은 바닥 구덩이로 떨어지는 것은 그대로 둔다 (위 y > 1500 에서 사라짐).
# 2026-12-19: 벽 속에 박히면(가장자리로 밀려난 자리가 두꺼운 벽 속 등) 마지막으로 서 있던 빈자리나
# 가장 가까운 빈자리로 옮긴다. 벽을 지나다니는 원령은 빼고, 0.25초마다 한 번만 검사한다.
const ROOM_EDGE_PAD := 44.0
const WALL_CHECK_TIME := 0.25
var _wall_check: float = 0.0
var _last_free: Vector2 = Vector2.INF   # 마지막으로 벽 밖에 있던 자리 (방 기준 좌표)

func _room_size() -> Vector2:
	var room = get_parent()
	if room == null or not ("width_px" in room):
		return Vector2.ZERO
	return Vector2(float(room.width_px), float(room.height_px))

func _keep_in_room(delta: float) -> void:
	var rs: Vector2 = _room_size()
	var w: float = rs.x
	var h: float = rs.y
	if w <= 0.0:
		return
	var moved: bool = false
	var lo: float = ROOM_EDGE_PAD
	var hi: float = w - ROOM_EDGE_PAD
	if position.x < lo:
		position.x = lo
		velocity.x = maxf(velocity.x, 0.0)
		patrol_dir = 1
		moved = true
	elif position.x > hi:
		position.x = hi
		velocity.x = minf(velocity.x, 0.0)
		patrol_dir = -1
		moved = true
	if ai in FLOATERS and h > 0.0:
		var cy: float = clampf(position.y, ROOM_EDGE_PAD, h - ROOM_EDGE_PAD)
		if cy != position.y:
			position.y = cy
			moved = true
	if ai == "specter":
		return   # 원령은 원래 벽을 지나다닌다
	_wall_check -= delta
	if not moved and _wall_check > 0.0:
		return
	_wall_check = WALL_CHECK_TIME
	if _spot_free(global_position):
		_last_free = position
		return
	var spot: Vector2 = _find_free_spot(rs)
	if spot != Vector2.INF:
		position = spot
		velocity = Vector2.ZERO
		_last_free = spot

# 벽 속에 박혔을 때 옮겨 갈 빈자리 (방 기준 좌표). 없으면 Vector2.INF
func _find_free_spot(rs: Vector2) -> Vector2:
	var parent_off: Vector2 = global_position - position
	if _last_free != Vector2.INF and _spot_free(_last_free + parent_off):
		return _last_free
	var dirs: Array = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	# 방 가운데 쪽을 먼저 본다
	if position.x > rs.x * 0.5:
		dirs = [Vector2(-1, 0), Vector2(-1, -1), Vector2(-1, 1), Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(1, -1), Vector2(1, 1)]
	var r: float = 16.0
	while r <= 320.0:
		for dv in dirs:
			var p: Vector2 = position + (dv as Vector2) * r
			if p.x < ROOM_EDGE_PAD or p.x > rs.x - ROOM_EDGE_PAD or p.y < ROOM_EDGE_PAD or p.y > rs.y - 8.0:
				continue
			if _spot_free(p + parent_off):
				return p
		r += 16.0
	return Vector2.INF


# 어느 쪽으로 움직일지 정한다 (-1 왼쪽, 0 멈춤, 1 오른쪽)
func _decide_direction(player, delta: float) -> float:
	var dir := 0.0
	_chasing = false

	if player != null:
		var dx: float = player.global_position.x - global_position.x
		var dy: float = player.global_position.y - global_position.y
		var dy_limit := 150.0 if hover <= 0.0 else 220.0
		if _barrel != null:
			dy_limit = 340.0   # 돔형 포탑은 위아래로도 조준
		if absf(dx) < detect_range and absf(dy) < dy_limit:
			_chasing = true
			dir = signf(dx) if absf(dx) > 10.0 else 0.0

			if _ranged and (is_on_floor() or hover > 0.0):
				# 사격/마법: 적당한 거리를 두고 쏜다
				var kmin: float = float(cfg.get("keep_min", 110.0))
				var kmax: float = float(cfg.get("keep_max", 280.0))
				facing = 1 if dx > 0.0 else -1
				if kmin > 0.0 and absf(dx) < kmin:
					dir = -signf(dx)   # 너무 가까우면 물러난다
				elif absf(dx) < kmax:
					dir = 0.0
					var aim_dy := 90.0 if hover <= 0.0 else 150.0
					if _barrel != null:
						aim_dy = 340.0
					if _shoot_cd <= 0.0 and absf(dy) < aim_dy and _burst_left <= 0:
						_start_shot()
						_shoot_cd = float(cfg["shot"]["cd"])
			else:
				# 플레이어가 더 높은 땅에 서 있을 때만 뛰어 올라간다. 플레이어가 그냥 점프한 것이면 따라 뛰지 않는다 (2026-12-20)
				var player_above: bool = dy < -40.0 and bool(player.is_on_floor())
				if player_above and is_on_floor():
					if absf(dx) < 140.0 and jump_cooldown <= 0.0 and _head_clear():
						_jump(CLIMB_JUMP)
					elif absf(dx) <= 24.0 and not _head_clear():
						# 플레이어 바로 아래인데 머리 위가 막혀 올라갈 수 없으면 왔다 갔다 한다
						pace_timer -= delta
						if pace_timer <= 0.0:
							patrol_dir = -patrol_dir
							pace_timer = 1.0
						dir = float(patrol_dir)

	if not _chasing:
		# 순찰: 처음 위치 근처를 왔다 갔다 한다
		dir = float(patrol_dir)
		var offset := global_position.x - _patrol_origin_x
		if absf(offset) > patrol_range and signf(offset) == dir:
			patrol_dir = -patrol_dir
			dir = float(patrol_dir)

	# 장애물과 절벽 처리 (떠 있는 적은 상관없다)
	if dir != 0.0 and is_on_floor() and hover <= 0.0:
		if _wall_ahead(dir):
			if _chasing and not _ranged:
				if bool(cfg.get("jumper", false)):
					if jump_cooldown <= 0.0:
						_jump(OBSTACLE_JUMP)  # 점프형 몬스터만 쫓는 중에 뛰어넘는다
				else:
					dir = 0.0  # 그 외에는 장애물 앞에서 멈춘다
			else:
				patrol_dir = -patrol_dir  # 순찰 중이면 돌아선다
				dir = float(patrol_dir)
		elif not _ground_ahead(dir):
			if _chasing:
				dir = 0.0  # 절벽 끝에서 멈춘다
			else:
				patrol_dir = -patrol_dir
				dir = float(patrol_dir)

	return dir


# ---------------------------------------------------------------- 종류별 특수 행동
func _special(player, delta: float) -> void:
	var dx := 0.0
	var dy := 0.0
	if player != null:
		dx = player.global_position.x - global_position.x
		dy = player.global_position.y - global_position.y
	match ai:
		"melee", "heavy":
			# 붙으면 느낌표와 함께 칼을 들어 올렸다가(예고), 휘두르는 그 순간에 피해가 들어간다 (2026-12-20)
			if _wind > 0.0:
				_wind -= delta
				velocity.x = 0.0
				if _wind <= 0.0:
					_swing()
				return
			if _recover > 0.0:
				_recover -= delta
				velocity.x = 0.0
				return
			if _chasing and player != null and _cd <= 0.0 and absf(dx) < SWING_RANGE and absf(dy) < 56.0:
				facing = 1 if dx > 0.0 else -1
				_wind = SWING_WIND_HEAVY if ai == "heavy" else SWING_WIND
				_cd = 1.5 + randf() * 0.8
		"lunger":
			if _dash_t > 0.0:
				_dash_t -= delta
				velocity.x = _dash_dir * float(cfg.get("dash", 520.0))
				return
			if _wind > 0.0:
				_wind -= delta
				velocity.x = 0.0
				if _wind <= 0.0:
					_dash_t = 0.28
					_dash_dir = float(facing)
					_strike(1)   # 덤벼드는 순간의 동작과 궤적
					if cfg.get("hop", false) and is_on_floor():
						velocity.y = -300.0
				return
			if _chasing and player != null and _cd <= 0.0 and is_on_floor():
				if absf(dx) < 240.0 and absf(dx) > 60.0 and absf(dy) < 60.0:
					facing = 1 if dx > 0.0 else -1
					_wind = 0.4   # 몸을 낮추는 예고 동작
					_cd = 2.6 + randf()
		"spellblade":
			if _wind > 0.0:
				_wind -= delta
				velocity.x = 0.0
				if _wind <= 0.0:
					_start_shot()
					_recover = 0.35   # 칼을 휘두른 자세로 잠깐 멈춘다
				return
			if _recover > 0.0:
				_recover -= delta
				velocity.x = 0.0
				return
			if _chasing and player != null and _cd <= 0.0 and is_on_floor():
				if absf(dx) > 90.0 and absf(dx) < 340.0 and absf(dy) < 80.0:
					facing = 1 if dx > 0.0 else -1
					_wind = 0.45   # 칼날에 마력을 모은다
					_charge_fx()
					_cd = float(cfg["shot"]["cd"])
		"caster":
			if _chasing and player != null and _tp_cd <= 0.0 and absf(dx) < 110.0:
				_teleport_away(dx)
		"shield":
			if _dash_t > 0.0:
				_dash_t -= delta
				velocity.x = _dash_dir * float(cfg.get("dash", 380.0))
				if _dash_t <= 0.0:
					_guard_open = 0.8   # 방패 치기 직후에는 방패가 벌어져 있다
				return
			if _guard_open > 0.0:
				velocity.x = 0.0
				return
			if _wind > 0.0:
				_wind -= delta
				velocity.x = 0.0
				if _wind <= 0.0:
					_dash_t = 0.2
					_dash_dir = float(facing)
					_pose_atk = 0.3
					_strike(1)
					RoomFx.sfx("swing", 0.7, -4.0)
				return
			if _chasing and player != null and _cd <= 0.0 and is_on_floor():
				if absf(dx) < 95.0 and absf(dy) < 60.0 and signf(dx) == float(facing):
					_wind = 0.5   # 방패를 끌어당기는 예고 동작
					_cd = 2.2 + randf()
		"dread":
			if _dash_t > 0.0:
				_dash_t -= delta
				velocity.x = _dash_dir * float(cfg.get("dash", 520.0))
				if _dash_t <= 0.0:
					_recover = 0.45
				return
			if _wind > 0.0:
				_wind -= delta
				velocity.x = 0.0
				if _wind <= 0.0:
					if _dread_move == 0:
						_dread_slam()
					else:
						_dash_t = 0.32
						_dash_dir = float(facing)
						_pose_atk = 0.32
						_strike(5)
						RoomFx.sfx("swing", 0.6)
				return
			if _recover > 0.0:
				_recover -= delta
				velocity.x = 0.0
				return
			if _chasing and player != null and _cd <= 0.0 and is_on_floor():
				if absf(dx) < 120.0 and absf(dy) < 80.0:
					facing = 1 if dx > 0.0 else -1
					_dread_move = 0
					_wind = 0.7   # 대검을 머리 위로 든다
					_cd = 2.6 + randf() * 0.8
					RoomFx.sfx("magic", 0.6, -6.0)
				elif absf(dx) < 320.0 and absf(dy) < 60.0:
					facing = 1 if dx > 0.0 else -1
					_dread_move = 1
					_wind = 0.5
					_cd = 2.4 + randf()


# 칼을 휘두르는 적(melee/heavy): 휘두르는 그림(공격 행)과 같은 순간에 앞쪽 상자 안 플레이어에게 피해
const SWING_AIS := ["melee", "heavy"]
const SHOOT_TELL := 0.45   # 쏘는 적: 이만큼 전부터 시위를 당기고 느낌표
const SWING_RANGE := 58.0
const SWING_WIND := 0.4
const SWING_WIND_HEAVY := 0.55


func _swing() -> void:
	_strike(1)
	_pose_atk = 0.3
	_recover = 0.35
	RoomFx.sfx("swing", 0.8 if ai == "heavy" else 1.0, -5.0)
	var f := float(facing)
	var reach: float = 64.0 if ai == "heavy" else 56.0
	var box := Rect2(global_position + Vector2(-SIZE.x * 0.5 if f > 0.0 else -reach, -SIZE.y * 0.5 - 8.0), Vector2(reach + SIZE.x * 0.5, SIZE.y + 12.0))
	var dmg := int(round(float(contact_damage) * (1.25 if ai == "heavy" else 1.1)))
	for pl in get_tree().get_nodes_in_group("players"):
		if box.intersects(pl.hurt_rect()):
			var hp_before: int = int(pl.hp)
			pl.take_damage(dmg, Vector2(f * 320.0, -250.0), false, String(cfg.get("status", "")), float(cfg.get("status_time", 0.0)))
			if int(pl.hp) < hp_before:
				_melee_hit_fx(pl, f)


# 흑기사: 대검을 내려찍는다. 앞을 크게 베고, 양옆으로 그림자 불길 충격파가 땅을 타고 달려간다
func _dread_slam() -> void:
	_strike(1)
	_pose_atk = 0.45
	_recover = 0.6
	var feet := global_position + Vector2(0.0, SIZE.y / 2.0)
	RoomFx.fx_spawn_at(get_parent(), "dread_slam", feet + Vector2(float(facing) * 44.0, 0.0), facing < 0, 0.8)   # pixelfx impacts/ground-slam (그림자 색)
	RoomFx.sfx("wall_break", 0.6)
	var f := float(facing)
	var box := Rect2(global_position + Vector2(-20.0 if f > 0.0 else -110.0, -60.0), Vector2(130.0, 82.0))
	for pl in get_tree().get_nodes_in_group("players"):
		if box.intersects(pl.hurt_rect()):
			pl.take_damage(int(round(float(contact_damage) * 1.6)), Vector2(f * 420.0, -320.0))
	var sh: Dictionary = cfg["shot"]
	for side in [-1.0, 1.0]:
		var b := Bolt.new()
		b.ground = true
		b.position = feet + Vector2(side * 30.0, -4.0)   # 바닥 바로 위 (바닥 면에 붙으면 벽으로 잡힌다)
		b.velocity = Vector2(side * float(sh.get("speed", 300.0)), 0.0)
		b.damage = int(round(float(SHOT_BASE + SHOT_PER_ZONE * (zone - 1)) * float(sh.get("dmg", 1.0)) * _shot_mult))
		b.color = sh.get("color", Color(0.7, 0.45, 1.0))
		b.radius = float(sh.get("radius", 12.0))
		b.life = 1.6
		get_parent().add_child(b)


# 박쥐: 천장에 매달려 있다가 아래로 플레이어가 지나가면 내리꽂고 자리로 돌아간다
func _bat(player, delta: float) -> void:
	if _bat_state < 0:
		_find_roost()
	_chasing = false
	match _bat_state:
		0:
			velocity = Vector2.ZERO
			global_position = global_position.lerp(_roost, clampf(10.0 * delta, 0.0, 1.0))
			if player != null and _cd <= 0.0:
				var d: Vector2 = player.global_position - global_position
				if absf(d.x) < detect_range and d.y > 20.0 and d.y < 420.0:
					_bat_state = 1
					_dive_to = player.global_position + Vector2(signf(d.x) * 30.0, 0.0)
					_dive_t = 0.0
					facing = 1 if d.x > 0.0 else -1
					_strike(1, false, false)
					RoomFx.sfx("dodge", 1.6, -8.0)
		1:
			_chasing = true
			_dive_t += delta
			var v := _dive_to - global_position
			velocity = v.normalized() * move_speed * 3.2
			_pose_atk = 0.2
			if v.length() < 18.0 or _dive_t > 1.4 or is_on_floor() or is_on_wall():
				_bat_state = 2
		2:
			var back := _roost - global_position
			velocity = back.normalized() * move_speed * 1.6 + Vector2(sin(_t * 9.0) * 60.0, 0.0)
			if back.length() < 10.0:
				_bat_state = 0
				_cd = 1.2 + randf() * 0.8
	if absf(velocity.x) > 5.0:
		facing = 1 if velocity.x > 0.0 else -1


func _find_roost() -> void:
	_bat_state = 0
	var from := global_position
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, -640.0), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_roost = from + Vector2(0.0, -160.0)
	else:
		_roost = (hit["position"] as Vector2) + Vector2(0.0, 36.0)   # 발(그림 위쪽)이 천장에 닿게
	global_position = _roost


# 원령: 벽을 무시하고 천천히 다가온다. 주기적으로 흐려져 맞지 않는다
func _specter(player, _delta: float) -> void:
	_chasing = false
	_fade = clampf(0.55 + 0.75 * sin(_t * 1.25), 0.0, 1.0)
	var target := Vector2(_patrol_origin_x + sin(_t * 0.6) * patrol_range * 0.6, _home_y - 30.0 + sin(_t * 1.4) * 10.0)
	var speed := patrol_speed
	if player != null:
		var d: Vector2 = player.global_position - global_position
		if d.length() < detect_range:
			_chasing = true
			target = player.global_position + Vector2(0.0, -6.0)
			speed = move_speed * (1.8 if _fade < 0.35 else 1.0)   # 흐려진 동안 더 빨리 다가온다
			if d.length() < 60.0 and _fade > 0.5:
				_pose_atk = 0.2
	var v := target - global_position
	velocity = v.normalized() * minf(speed, v.length() * 3.0)
	if absf(velocity.x) > 3.0:
		facing = 1 if velocity.x > 0.0 else -1


# 하피: 플레이어 비스듬히 위에 떠서 깃털을 조준해 던진다. 가까우면 발톱으로 내리꽂았다가 다시 떠오른다
func _harpy(player, delta: float) -> void:
	_chasing = false
	if _dash_t > 0.0:
		# 내리꽂기: 정한 자리로 빠르게 (돌진 중에는 몸통 피해 1.5배)
		_dash_t -= delta
		_chasing = true
		var dv := _dive_to - global_position
		velocity = dv.normalized() * move_speed * 3.4 if dv.length() > 10.0 else Vector2.ZERO
		if is_on_floor() or is_on_wall():
			_dash_t = 0.0
		return
	if _wind > 0.0:
		# 내리꽂기 예고: 날개를 치켜들고 잠깐 멈칫 (살짝 떠오른다)
		_wind -= delta
		velocity = Vector2(0.0, -40.0)
		if _wind <= 0.0:
			_dash_t = HARPY_DIVE
			_strike(1, false, false)
			RoomFx.sfx("dodge", 1.4, -6.0)
		return
	var target := Vector2(_patrol_origin_x + sin(_t * 0.7) * patrol_range, _home_y - 70.0 + sin(_t * 1.9) * 12.0)
	var speed := patrol_speed
	if player != null:
		var d: Vector2 = player.global_position - global_position
		if absf(d.x) < detect_range and absf(d.y) < 320.0:
			_chasing = true
			var side: float = -signf(d.x) if d.x != 0.0 else 1.0
			target = player.global_position + Vector2(side * HARPY_HOVER.x + sin(_t * 1.3) * 30.0, HARPY_HOVER.y + sin(_t * 2.6) * 14.0)
			speed = move_speed
			facing = 1 if d.x > 0.0 else -1
			if _shoot_cd <= 0.0 and _burst_left <= 0 and d.length() < detect_range:
				_start_shot()
				_shoot_cd = float(cfg["shot"].get("cd", 2.6)) + randf() * 0.6
			elif _cd <= 0.0 and absf(d.x) < 230.0 and d.y > 30.0:
				_wind = 0.35
				_dive_to = player.global_position + Vector2(signf(d.x) * 40.0, 10.0)
				_cd = 3.2 + randf()
				return
	var v := target - global_position
	velocity = v.normalized() * minf(speed, v.length() * 4.0)
	if not _chasing and absf(velocity.x) > 5.0:
		facing = 1 if velocity.x > 0.0 else -1


# 플레이어가 실제로 맞았을 때: 휘두른 궤적은 _strike 가 이미 그렸으므로 맞은 자리에 불꽃만 짧게
func _melee_hit_fx(pl, kdir: float) -> void:
	if _ranged:
		return   # 원거리 적은 부딪혀도 베지 않는다
	RoomFx.fx_spawn_centered(get_parent(), "hit_spark", pl.global_position + Vector2(-kdir * 6.0, -4.0), kdir < 0.0, 0.6 if ai == "heavy" or ai == "dread" else 0.45)


# 마법사: 플레이어가 코앞에 오면 반대쪽으로 순간이동한다
func _teleport_away(dx: float) -> void:
	_tp_cd = 3.5
	var away := -signf(dx) if dx != 0.0 else 1.0
	for side in [away, -away]:
		var target := global_position + Vector2(side * 240.0, 0.0)
		if _spot_free(target):
			_blink_fx()   # 사라진 자리
			global_position = target
			_blink_fx()   # 나타난 자리
			facing = int(-side)
			flash = 0.15
			return


func _spot_free(pos: Vector2) -> bool:
	# 방 밖(벽이 없는 허공)으로 순간이동하지 않게 방 안쪽인지도 본다
	var rs: Vector2 = _room_size()
	if rs.x > 0.0:
		var local: Vector2 = pos - (global_position - position)
		if local.x < ROOM_EDGE_PAD or local.x > rs.x - ROOM_EDGE_PAD or local.y < 8.0 or local.y > rs.y - 8.0:
			return false
	var sh := RectangleShape2D.new()
	sh.size = SIZE - Vector2(4.0, 4.0)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = sh
	q.collision_mask = 1
	q.transform = Transform2D(0.0, pos)
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


# 임프: 하늘을 날아다니며 따라온다
func _fly(player, _delta: float) -> void:
	_chasing = false
	var target := Vector2(_patrol_origin_x + sin(_t * 0.8) * patrol_range, _home_y - 40.0 + sin(_t * 1.7) * 14.0)
	var speed := patrol_speed
	if player != null:
		var d: Vector2 = player.global_position - global_position
		if absf(d.x) < detect_range and absf(d.y) < 260.0:
			_chasing = true
			target = player.global_position + Vector2(sin(_t * 3.0) * 36.0, -30.0)
			speed = move_speed
	var v := target - global_position
	velocity = v.normalized() * minf(speed, v.length() * 4.0)
	if absf(velocity.x) > 5.0:
		facing = 1 if velocity.x > 0.0 else -1


# ---------------------------------------------------------------- 사격
func _start_shot() -> void:
	var sh: Dictionary = cfg["shot"]
	_burst_left = int(sh.get("burst", 1))
	_burst_idx = 0
	_burst_t = 0.0


func _update_burst(delta: float) -> void:
	if _burst_left <= 0:
		return
	_burst_t -= delta
	if _burst_t <= 0.0:
		_fire_one()
		_burst_left -= 1
		_burst_idx += 1
		_burst_t = 0.13


func _fire_one() -> void:
	RoomFx.sfx("shoot", 0.8, -8.0)   # 효과음 (적이 쏘는 소리는 작게)
	_pose_atk = 0.3
	var sh: Dictionary = cfg["shot"]
	var b := Bolt.new()
	b.position = global_position + Vector2(facing * 18.0, -4.0)
	if _barrel == null:
		_strike(5 if ai == "harpy" else 1, _burst_idx > 0)
		var look: Array = SHOT_LOOK.get(variant, ["", 0.5, Vector2(26.0, -8.0)])
		b.fx_id = String(look[0])
		b.fx_size = float(look[1])
		var hand: Vector2 = look[2]   # 그림 속 손·활·지팡이 끝에서 나와 제 길로 들어선다 (맞는 판정은 그대로)
		b.from = Vector2(hand.x * float(facing), hand.y) - Vector2(facing * 18.0, -4.0)
	var spd: float = float(sh.get("speed", 360.0))
	var dir := Vector2(float(facing), 0.0)
	if _barrel != null:   # 돔형 포탑: 포구에서 포신이 가리키는 쪽으로
		b.position = _turret_muzzle()
		dir = Vector2.from_angle(_aim)
		var mz: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "muzzle", b.position, false, 0.45)   # 포구 불꽃 (포신이 가리키는 쪽)
		if mz != null:
			mz.rotation = _aim
			mz.self_modulate = Color(1.0, 0.72, 0.35)
	if bool(sh.get("aim", false)) and _barrel == null:
		var tp = _find_player()   # 하피 깃털: 가장 가까운 플레이어를 노린다
		if tp != null and tp.global_position.distance_to(b.position) > 1.0:
			dir = (tp.global_position - b.position).normalized()
	var count: int = int(sh.get("burst", 1))
	var spread: float = float(sh.get("spread", 0.0))
	if spread > 0.0:
		dir = dir.rotated((float(_burst_idx) - float(count - 1) / 2.0) * spread * float(facing))
	b.velocity = dir * spd
	b.damage = int(round(float(SHOT_BASE + SHOT_PER_ZONE * (zone - 1)) * float(sh.get("dmg", 1.0)) * _shot_mult))
	b.color = sh.get("color", Color(0.85, 0.75, 0.5))
	b.radius = float(sh.get("radius", 0.0))
	b.homing = float(sh.get("homing", 0.0))
	b.status = String(sh.get("status", ""))
	b.status_time = float(sh.get("status_time", 0.0))
	if sh.get("lob", false):
		b.velocity = Vector2(float(facing) * spd, -float(sh.get("lift", 360.0)))
		b.gravity = 900.0
		b.life = 3.0
	get_parent().add_child(b)


func _jump(power: float) -> void:
	if not bool(cfg.get("jumper", false)):
		return   # 점프로 쫓아오는 것은 도적/구울/죄수/가고일 같은 일부 몬스터뿐이다
	velocity.y = power
	jump_cooldown = 0.8


func _wall_ahead(dir: float) -> bool:
	var from := global_position + Vector2(0.0, 8.0)
	var to := from + Vector2(signf(dir) * (SIZE.x / 2.0 + 10.0), 0.0)
	var q := PhysicsRayQueryParameters2D.create(from, to, 1)
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _ground_ahead(dir: float) -> bool:
	var from := global_position + Vector2(signf(dir) * (SIZE.x / 2.0 + 6.0), SIZE.y / 2.0 - 2.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 26.0), 1)
	if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
		return true
	# 얇은 발판(한쪽 방향 충돌)은 광선에 잡히지 않을 수 있어서, 몸을 한 칸 앞으로 옮겨 아래로 움직여 보는 시험으로 확인한다
	var ahead: Transform2D = global_transform.translated(Vector2(signf(dir) * (SIZE.x + 6.0), 0.0))
	return test_move(ahead, Vector2(0.0, 26.0))


func _head_clear() -> bool:
	var from := global_position + Vector2(0.0, -SIZE.y / 2.0 - 2.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, -130.0), 1)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


# 도발당했으면 그 플레이어를, 아니면 가장 가까운 플레이어를 목표로 삼는다
func _find_player():
	if taunt_time > 0.0 and taunt_target != null and is_instance_valid(taunt_target) and taunt_target.is_in_group("players"):
		return taunt_target
	var best = null
	var best_d := INF
	for pl in get_tree().get_nodes_in_group("players"):
		var d: float = absf(pl.global_position.x - global_position.x) + absf(pl.global_position.y - global_position.y) * 0.5
		if d < best_d:
			best_d = d
			best = pl
	return best


func set_taunt(target, duration: float) -> void:
	taunt_target = target
	taunt_time = duration


func apply_stun(duration: float) -> void:
	stun = maxf(stun, duration)


func hurt_rect() -> Rect2:
	return Rect2(global_position - SIZE / 2.0, SIZE)


# ---------------------------------------------------------------- 상태 이상 (독 / 화상 / 빙결)
# 규칙과 숫자는 room.gd STATUS_INFO. power 는 한 번에 들어가는 지속 피해
func apply_status(kind: String, duration: float, power: int = 1) -> void:
	if hp <= 0:
		return
	RoomFx.status_add(statuses, kind, duration, power)


func clear_status(kind: String = "") -> void:
	if kind == "":
		statuses.clear()
	else:
		statuses.erase(kind)


func has_status(kind: String) -> bool:
	return statuses.has(kind)


func _update_status(delta: float) -> void:
	var dots: Dictionary = RoomFx.status_tick(statuses, delta)
	RoomFx.status_fx_sync(self, statuses, _status_fx, Vector2(0.0, SIZE.y / 2.0), SIZE.y / 56.0)
	var total: int = 0
	for kind in dots.keys():
		total += int(dots[kind])
	if total > 0:
		take_dot(total)
# 방패병: 앞에서 오는 공격인지 (밀려나는 방향이 방패 반대쪽이면 앞에서 맞은 것)
func _shield_blocks(knock: Vector2) -> bool:
	if ai != "shield" or _guard_open > 0.0 or _dash_t > 0.0 or stun > 0.0 or absf(knock.x) < 1.0:
		return false
	return signf(knock.x) == -float(facing)


# 플레이어가 때리기 직전에 부른다 (player.gd). 공격 태그에 약점이 있으면 배율을 돌려주고 "WEAK!" 표시
var _weak_fx_cd: int = 0
func weak_mult(tags: Array) -> float:
	var w: String = String(WEAKNESS.get(variant, ""))
	if w == "" or not tags.has(w):
		return 1.0
	if ai == "specter" and _fade < 0.35:
		return 1.0   # 흐려진 원령은 맞지 않는다
	weak_struck.emit(w)
	var now: int = Time.get_ticks_msec()
	if now > _weak_fx_cd:
		_weak_fx_cd = now + 900   # 연타해도 글씨가 겹치지 않게
		RoomFx.fx_spawn_at(get_parent(), "weak_hit", global_position + Vector2(0.0, -SIZE.y * 0.5 - 40.0), false, 0.45)
	return WEAK_MULT


func take_damage(amount: int, knock: Vector2) -> void:
	if ai == "specter" and _fade < 0.35:
		return   # 흐려진 원령은 맞지 않는다
	if _shield_blocks(knock):
		hp -= maxi(int(round(float(amount) / 6.0)), 1)
		velocity = knock * 0.15
		flash = 0.06
		_guard_hits += 1
		RoomFx.fx_spawn_at(get_parent(), "shield_block", global_position + Vector2(0.0, SIZE.y / 2.0), facing < 0, 0.7)   # pixelfx impacts/shield-block (쇳빛)
		RoomFx.sfx("parry", 0.9)
		if _guard_hits >= SHIELD_BREAK_HITS:
			_guard_hits = 0
			_guard_open = 1.4   # 방패가 튕겨 나갔다
			stun = maxf(stun, 0.6)
			RoomFx.fx_spawn_centered(get_parent(), "parry", global_position, facing < 0)
			RoomFx.sfx("wall_break", 1.3, -4.0)
		if hp <= 0:
			_die()
		return
	hp -= amount
	if ai == "heavy" or ai == "dread":
		velocity = knock * 0.3   # 무거운 적은 잘 밀리지 않는다
		stun = maxf(stun, 0.12)
	else:
		velocity = knock
		stun = maxf(stun, 0.3)
	flash = 0.12
	RoomFx.fx_spawn_centered(get_parent(), "hit_spark", global_position, knock.x < 0.0)   # 맞은 자리 불꽃 (pixelfx)
	RoomFx.sfx("hit", 0.85 if ai == "heavy" else 1.0)   # 효과음
	if hp <= 0:
		_die()


# 독 같은 지속 피해 (경직 없음)
func take_dot(amount: int) -> void:
	hp -= amount
	flash = 0.08
	if hp <= 0:
		_die()


func _die() -> void:
	if is_queued_for_deletion():
		return
	died.emit(spawn_position)
	killed.emit(global_position, xp_reward)
	RoomFx.fx_spawn_at(get_parent(), "enemy_death", global_position + Vector2(0.0, SIZE.y / 2.0))   # 보랏빛 연기로 사라짐 (pixelfx)
	if variant == "harpy":
		RoomFx.fx_spawn_centered(get_parent(), "harpy_feathers", global_position, false, 0.5)   # 깃털이 흩날린다 (pixelfx holy/feather-burst)
	RoomFx.sfx("enemy_die")   # 효과음
	queue_free()


# ---------------------------------------------------------------- 도트 스프라이트
# assets/sprites/enemy_<종류>.png 가 있으면 도형 대신 그린다 (tools/make_sprites.py 로 생성)
# 시트: 48x48 프레임, 4열 x 4행 (걷기 4, 예고 2, 공격 2, 맞음 1). 그림은 오른쪽을 본다
const SPRITE_COLS := 4
const SPRITE_ROWS := 4


# 공격을 힘차게 보이게: 예고 때 몸을 떨며 힘을 모으고, 내려치는 순간 앞으로 내딛으며 늘어났다 돌아온다
const PUNCH_TIME := 0.1       # 타격 순간 늘어나는 시간
const PUNCH_STRETCH := 0.16   # 가로로 늘어나는 비율
const PUNCH_LUNGE := 6.0      # 앞으로 내딛는 거리 (픽셀)
var _spr_scale0 := Vector2.ONE
var _spr_pos0 := Vector2.ZERO
var _punch_row := -1
# 2026-12-20: 다리를 땅에 붙이고 상체만 움직이는 4장 공격 시트(tools/pixellab_hd.py SWING)를 쓰는 적.
# 예고 1행 4장은 예고 시간 동안 차례로(들어 올림 → 버팀), 공격 2행 4장은 공격 동작 시간 동안 차례로. 몸을 늘이거나 떨지 않는다
const SWING4 := ["grunt", "soldier", "skeleton", "automaton", "guard", "sentinel", "dread_knight"]
var _wind0 := 0.0
var _atk0 := 0.0
var _swing4 := false
var _punch_at := -10.0


# 돔형 포탑 (새 그림체): 움직이지 않는 돔 위에서 포신이 플레이어를 따라 돌며 조준해 쏜다
const TURRET_DOME := "res://assets/sprites/hd/turret_dome.png"
const TURRET_BARREL := "res://assets/sprites/hd/turret_barrel.png"
const TURRET_PIVOT_UP := 39.0      # 발에서 포신 축까지 높이 (돔 가운데)
const TURRET_BARREL_PIVOT := Vector2(10.0, 9.0)   # 포신 그림에서 도는 축 (뒤쪽 끝)
const TURRET_MUZZLE := 38.0        # 축에서 포구까지 거리
const TURRET_TURN := 3.5           # 조준 회전 속도 (초당 라디안)
var _barrel: Sprite2D = null
var _aim := 0.0


func _setup_turret() -> bool:
	if variant != "turret" or not ResourceLoader.exists(TURRET_DOME) or not ResourceLoader.exists(TURRET_BARREL):
		return false
	_spr = Sprite2D.new()
	_spr.texture = load(TURRET_DOME)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.position = Vector2(0.0, SIZE.y / 2.0 - _spr.texture.get_height() / 2.0)   # 돔 바닥 = 발
	_spr.show_behind_parent = true
	_barrel = Sprite2D.new()
	_barrel.texture = load(TURRET_BARREL)
	_barrel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_barrel.centered = false
	_barrel.offset = -TURRET_BARREL_PIVOT
	_barrel.position = Vector2(0.0, SIZE.y / 2.0 - TURRET_PIVOT_UP)
	_barrel.scale = Vector2(0.8, 0.8)
	_barrel.show_behind_parent = true
	add_child(_barrel)   # 포신이 먼저 = 돔 뒤에서 튀어나옴
	add_child(_spr)
	_spr_scale0 = _spr.scale
	_spr_pos0 = _spr.position
	_aim = 0.0 if facing > 0 else PI
	return true


func _turret_muzzle() -> Vector2:
	return global_position + _barrel.position + Vector2.from_angle(_aim) * TURRET_MUZZLE


func _update_turret(delta: float) -> void:
	var tp = _find_player()
	if tp != null:
		var want: float = (tp.global_position - (global_position + _barrel.position)).angle()
		var diff: float = wrapf(want - _aim, -PI, PI)
		_aim += clampf(diff, -TURRET_TURN * delta, TURRET_TURN * delta)
	facing = 1 if cos(_aim) >= 0.0 else -1
	_barrel.rotation = _aim
	_barrel.flip_v = cos(_aim) < 0.0
	_barrel.offset = Vector2(-TURRET_BARREL_PIVOT.x, -TURRET_BARREL_PIVOT.y if not _barrel.flip_v else -(float(_barrel.texture.get_height()) - TURRET_BARREL_PIVOT.y))
	var recoil: float = clampf(_pose_atk / 0.3, 0.0, 1.0) * 5.0   # 쏠 때 포신이 뒤로 밀림
	_barrel.position = Vector2(0.0, SIZE.y / 2.0 - TURRET_PIVOT_UP) - Vector2.from_angle(_aim) * recoil
	var m := Color(1, 1, 1)
	if elite:
		m = Color(1.25, 1.15, 0.9)
	if flash > 0.0:
		m = Color(2.6, 2.6, 2.6)
	elif _shoot_cd < 0.35:
		m = m.lightened(0.15 + 0.15 * sin(_t * 40.0))   # 쏘기 직전 달아오름
	_spr.self_modulate = m
	_barrel.self_modulate = m


func _setup_sprite() -> void:
	if _setup_turret():
		return
	# 새 그림체 시트(assets/sprites/hd, 96칸 1배, tools/pixellab_hd.py enemy)가 있으면 먼저 쓴다. 행 순서와 발 위치는 같음
	var path := "res://assets/sprites/hd/enemy_%s.png" % variant
	var hd := ResourceLoader.exists(path)
	if not hd:
		path = "res://assets/sprites/enemy_%s.png" % variant
	if not ResourceLoader.exists(path):
		return
	_spr = Sprite2D.new()
	_spr.texture = load(path)
	_spr.hframes = SPRITE_COLS
	_spr.vframes = SPRITE_ROWS
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sc: float = float(cfg.get("sprite_scale", 2.0))
	_spr.scale = Vector2(sc, sc) * (0.5 if hd else 1.0)
	_spr.position = Vector2(0.0, -(sc - 2.0) * 10.0)   # 큰 그림도 발이 바닥에 닿게 (시트 발 위치는 가운데에서 10픽셀 아래)
	_spr.show_behind_parent = true   # 체력 바와 느낌표는 그림 위에
	add_child(_spr)
	_spr_scale0 = _spr.scale
	_spr_pos0 = _spr.position
	_swing4 = hd and variant in SWING4
	_sheet = _spr.texture
	var act_path := "res://assets/sprites/hd/enemy_%s_act.png" % variant
	if hd and ResourceLoader.exists(act_path):
		_act = load(act_path)


# ---------------------------------------------------------------- 공격 동작 시트 (2026-12-26, tools/enemy_rig.py)
# assets/sprites/hd/enemy_<종류>_act.png: 160x128칸 8열. 가운데가 걷기 시트 칸의 가운데와 같다
# 0행 예고 8장(예고 시간에 맞춰 차례로, 마지막에서 버팀), 1행 타격 8장(0~1 타격 순간, 2~3 뻗은 채 버팀, 4~7 거두기),
# 2행 서서 숨쉬기(mage 는 떠 있기, bat 은 거꾸로 매달리기), 3행 걷기(spellblade), 4·5행 두 번째 공격(harpy 깃털, dread_knight 돌진)
const ACT_COLS := 8
const ACT_CELL_H := 128
const STRIKE_ENDS := [0.04, 0.10, 0.18, 0.27, 0.33, 0.39, 0.45, 0.51]   # 타격 8장이 끝나는 시각 (초)
var _sheet: Texture2D = null     # 걷기·맞음 시트
var _act: Texture2D = null       # 공격 동작 시트 (없으면 예전 그림 그대로)
var _strike_t := -1.0            # 타격 동작을 시작한 뒤 지난 시간 (음수 = 타격 중 아님)
var _strike_row := 1
var _touch_cd := 0.0
var _tell_fx := false            # 쏘기 전 마법진을 이미 띄웠는지

# 휘두르는 순간의 이펙트: [이펙트, 크기, 자리(앞쪽, 아래), 색]. 색 없는 시트(arc_*_bone·hit_magic·muzzle)만 색을 입힌다.
# "행" 5 = 두 번째 공격은 "<종류>:5". 새 몬스터를 넣으면 여기에도 추가 (없으면 _mob_fx 가 기본 베기)
const MOB_FX := {
	"grunt": [["arc_v_bone", 0.39, Vector2(4.0, 5.0), Color(1.0, 0.55, 0.45)]],
	"soldier": [["arc_v_bone", 0.46, Vector2(4.0, 7.0), Color(1.0, 0.70, 0.32)]],
	"skeleton": [["arc_v_bone", 0.39, Vector2(4.0, 5.0), Color(0.86, 0.90, 0.80)]],
	"automaton": [["arc_h_bone", 0.42, Vector2(14.0, 2.0), Color(1.0, 0.84, 0.40)]],
	"shade": [["claw_shadow", 0.6, Vector2(-2.0, 24.0), Color.WHITE]],
	"guard": [["arc_v_bone", 0.46, Vector2(4.0, 5.0), Color(0.60, 0.76, 1.0)], ["crusher_dust", 0.3, Vector2(42.0, 20.0), Color.WHITE]],
	"sentinel": [["slam_ember", 0.42, Vector2(30.0, 20.0), Color.WHITE], ["crusher_dust", 0.45, Vector2(14.0, 20.0), Color.WHITE]],
	"thief": [["arc_h_bone", 0.45, Vector2(12.0, -4.0), Color(1.0, 0.34, 0.40)]],
	"ghoul": [["claw_venom", 0.6, Vector2(-2.0, 24.0), Color.WHITE]],
	"prisoner": [["claw", 0.55, Vector2(0.0, 24.0), Color.WHITE]],
	"gargoyle": [["claw", 0.65, Vector2(-2.0, 26.0), Color.WHITE]],
	"spellblade": [["arc_v_bone", 0.48, Vector2(4.0, 5.0), Color(0.50, 0.82, 1.0)]],
	"shieldbearer": [["hit_magic", 0.32, Vector2(34.0, -2.0), Color(1.0, 0.86, 0.55)]],
	"dread_knight": [["arc_v_bone", 0.64, Vector2(6.0, -3.0), Color(0.76, 0.52, 1.0)]],
	"dread_knight:5": [["arc_h_bone", 0.62, Vector2(20.0, -8.0), Color(0.76, 0.52, 1.0)]],
	"harpy": [["claw_frost", 0.5, Vector2(0.0, 26.0), Color.WHITE]],
	"harpy:5": [["arc_h_bone", 0.32, Vector2(12.0, -2.0), Color(0.72, 0.80, 1.0)]],
	"bat": [["claw", 0.36, Vector2(0.0, 18.0), Color.WHITE]],
	"imp": [["claw", 0.42, Vector2(0.0, 18.0), Color.WHITE]],
	"specter": [["claw_frost", 0.55, Vector2(2.0, 24.0), Color.WHITE]],
	"archer": [["muzzle", 0.35, Vector2(24.0, -11.0), Color(1.0, 0.92, 0.70)]],
	"crossbow": [["muzzle", 0.45, Vector2(24.0, -12.0), Color(0.80, 0.90, 1.0)]],
	"knifer": [["arc_h_bone", 0.3, Vector2(12.0, -10.0), Color(0.62, 1.0, 0.45)]],
	"bonethrower": [["arc_v_bone", 0.29, Vector2(4.0, -1.0), Color(0.92, 0.88, 0.74)]],
	"acolyte": [["hit_magic", 0.24, Vector2(42.0, -11.0), Color(0.80, 0.50, 1.0)]],
	"mage": [["hit_magic", 0.26, Vector2(42.0, -22.0), Color(0.85, 0.55, 1.0)]],
	"firedrake": [["muzzle", 0.6, Vector2(28.0, -10.0), Color(1.0, 0.62, 0.20)]],
}
# 쏘는 탄의 모습: [이펙트(빈 글자 = 예전 구슬·화살), 크기, 그림 속에서 나오는 자리]
const SHOT_LOOK := {
	"archer": ["", 0.5, Vector2(24.0, -11.0)],
	"crossbow": ["", 0.5, Vector2(24.0, -12.0)],
	"knifer": ["mob_knife", 0.5, Vector2(26.0, -10.0)],
	"bonethrower": ["mob_bone", 0.5, Vector2(20.0, -10.0)],
	"acolyte": ["", 0.5, Vector2(42.0, -11.0)],
	"mage": ["mob_skull", 0.5, Vector2(42.0, -22.0)],
	"spellblade": ["mob_crescent", 0.5, Vector2(34.0, -4.0)],
	"firedrake": ["proj_fire", 0.4, Vector2(28.0, -10.0)],
	"harpy": ["mob_feather", 0.5, Vector2(20.0, -2.0)],
}
# 주문을 모으는 자리 (마법진)
const CHARGE_AT := {"mage": Vector2(4.0, -40.0), "acolyte": Vector2(2.0, -36.0), "spellblade": Vector2(-6.0, -38.0)}
const MOB_BLINK_FROM := 14


# 타격 동작 시작: 뻗은 그림과 궤적이 피해가 들어가는 순간과 같이 나온다. keep = 연달아 쏘는 중이면 뻗은 자세를 이어 간다
func _strike(row: int, keep: bool = false, fx: bool = true) -> void:
	_strike_row = row
	if keep and _strike_t >= 0.0:
		_strike_t = minf(_strike_t, 0.1)
		return
	if _act != null:
		_strike_t = 0.0
	if fx:
		_mob_fx(row)


# 몸에 붙여서 돌진할 때도 궤적이 따라간다. 땅을 치는 먼지는 그 자리에 남긴다
func _mob_fx(row: int) -> void:
	var key: String = variant if row == 1 else "%s:%d" % [variant, row]
	var list: Array = MOB_FX.get(key, [["arc_v_bone", 0.39, Vector2(4.0, 5.0), Color(1.0, 0.7, 0.6)]])
	for e in list:
		var id: String = String(e[0])
		var at: Vector2 = Vector2((e[2] as Vector2).x * float(facing), (e[2] as Vector2).y)
		var spr: AnimatedSprite2D = null
		if id in ["crusher_dust", "slam_ember"]:
			spr = RoomFx.fx_spawn_at(get_parent(), id, global_position + at, facing < 0, float(e[1]))
		else:
			spr = RoomFx.fx_make(id, facing < 0, float(e[1]))
			if spr != null:
				add_child(spr)
				spr.position = at
				spr.z_index = 5
				spr.play()
		if spr != null:
			spr.self_modulate = e[3]


# 마법사·수도승·마검사: 주문을 모으는 동안 지팡이·칼 끝에 도는 마법진
func _charge_fx() -> void:
	if not CHARGE_AT.has(variant):
		return
	var spr: AnimatedSprite2D = RoomFx.fx_make("cast_circle", facing < 0, 0.36)
	if spr == null:
		return
	var at: Vector2 = CHARGE_AT[variant]
	add_child(spr)
	spr.position = Vector2(at.x * float(facing), at.y)
	spr.z_index = 5
	spr.self_modulate = MOB_FX[variant][0][3]
	spr.play()


func _blink_fx() -> void:
	var spr: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "mob_blink", global_position + Vector2(0.0, SIZE.y / 2.0), false, 0.6)
	if spr != null:
		spr.frame = MOB_BLINK_FROM   # 빛으로 터지는 순간부터


# 임프·원령: 코앞까지 오면 발톱을 휘두르는 모습을 보여 준다 (피해는 예전처럼 몸이 닿을 때만)
func _touch_strike(player, delta: float) -> void:
	_touch_cd = maxf(_touch_cd - delta, 0.0)
	if player == null or _touch_cd > 0.0 or _strike_t >= 0.0 or (ai == "specter" and _fade < 0.5):
		return
	var d: Vector2 = player.global_position - global_position
	if d.length() < 52.0:
		if absf(d.x) > 4.0:
			facing = 1 if d.x > 0.0 else -1
		_touch_cd = 1.1
		_strike(1)


# 공격 동작 시트에서 지금 보여 줄 칸 (행 x 8 + 열). 걷기·맞음처럼 예전 시트를 쓸 때는 -1
func _act_frame(delta: float) -> int:
	if _strike_t >= 0.0:
		_strike_t += delta
		if _dash_t > 0.0 or _burst_left > 0 or (ai == "bat" and _bat_state == 1):
			_strike_t = minf(_strike_t, 0.2)   # 돌진·연사 중에는 뻗은 채로
		var sliding: bool = absf(velocity.x) > 5.0 and _dash_t <= 0.0 and hover <= 0.0 and not (ai in FLOATERS)
		if _strike_t >= float(STRIKE_ENDS[ACT_COLS - 1]) or (_strike_t > 0.35 and sliding):
			_strike_t = -1.0
	if stun > 0.0:
		return -1
	if _wind > 0.0:
		_wind0 = maxf(_wind0, _wind)
		var wr: int = 4 if ai == "dread" and _dread_move == 1 else 0
		return wr * ACT_COLS + clampi(int((1.0 - _wind / maxf(_wind0, 0.01)) * float(ACT_COLS)), 0, ACT_COLS - 1)
	_wind0 = 0.0
	if _strike_t >= 0.0:
		var c := 0
		while c < ACT_COLS - 1 and _strike_t >= float(STRIKE_ENDS[c]):
			c += 1
		return _strike_row * ACT_COLS + c
	var still: bool = absf(velocity.x) <= 5.0
	if (_ranged or ai == "harpy") and _chasing and _shoot_cd > 0.0 and _shoot_cd < SHOOT_TELL and (still or hover > 0.0 or ai == "harpy"):
		if not _tell_fx:
			_tell_fx = true
			_charge_fx()
		return (4 if ai == "harpy" else 0) * ACT_COLS + clampi(int((1.0 - _shoot_cd / SHOOT_TELL) * float(ACT_COLS)), 0, ACT_COLS - 1)
	_tell_fx = false
	if ai == "bat":
		return 2 * ACT_COLS + int(_t * 5.0) % ACT_COLS if _bat_state <= 0 else -1
	if ai == "caster":
		return 2 * ACT_COLS + int(_t * 8.0) % ACT_COLS
	if ai in FLOATERS:
		return -1
	if still:
		return 2 * ACT_COLS + int(_t * 7.0) % ACT_COLS
	if ai == "spellblade":
		var w: int = int(_t * 11.0) % ACT_COLS
		return 3 * ACT_COLS + (w if velocity.x * float(facing) > 0.0 else ACT_COLS - 1 - w)
	return -1


func _use_sheet(act: bool) -> void:
	var tex: Texture2D = _act if act else _sheet
	if _spr.texture == tex:
		return
	_spr.frame = 0
	_spr.texture = tex
	_spr.hframes = ACT_COLS if act else SPRITE_COLS
	_spr.vframes = int(float(tex.get_height()) / float(ACT_CELL_H)) if act else SPRITE_ROWS


func _update_sprite() -> void:
	if _spr == null:
		return
	if _barrel != null:
		_update_turret(get_physics_process_delta_time())
		return
	var row := 0
	var col := 0
	var af: int = _act_frame(get_physics_process_delta_time()) if _act != null else -1
	if _act != null:
		_use_sheet(af >= 0)
	if af >= 0:
		_spr.frame = af
		_spr.flip_h = facing < 0
		_spr.scale = _spr_scale0
		_spr.position = _spr_pos0
		_punch_row = -1
		_tint_sprite()
		return
	if ai == "bat" and stun <= 0.0:
		if _bat_state <= 0:
			row = 1   # 거꾸로 매달린 모습
			col = int(_t * 2.0) % 2
		elif _bat_state == 1:
			row = 2
			col = int(_t * 12.0) % 2
		else:
			col = int(_t * 12.0) % 4
	elif stun > 0.0:
		row = 3
	elif _wind > 0.0:
		row = 1
		col = int(_t * 10.0) % 2
		if _swing4:
			if _wind > _wind0:
				_wind0 = _wind
			col = clampi(int((1.0 - _wind / maxf(_wind0, 0.01)) * 4.0), 0, 3)
	elif _pose_atk > 0.0 or _burst_left > 0 or _dash_t > 0.0:
		row = 2
		col = 0 if _pose_atk > 0.15 or _dash_t > 0.0 else 1
		if _swing4:
			if _pose_atk > _atk0:
				_atk0 = _pose_atk
			col = 0 if _dash_t > 0.0 else clampi(int((1.0 - _pose_atk / maxf(_atk0, 0.01)) * 4.0), 0, 3)
	elif _ranged and _chasing and _shoot_cd < SHOOT_TELL:
		row = 1   # 활시위를 당기는 모습: 들어 올림 → 끝까지 당김
		col = 0 if _shoot_cd > SHOOT_TELL * 0.5 else 1
	elif absf(velocity.x) > 5.0 or ai == "specter":
		col = int(_t * 8.0) % 4
		if velocity.x * float(facing) < -5.0:
			col = 3 - int(_t * 6.0) % 4   # 플레이어를 보며 물러날 때는 걷기를 거꾸로 = 뒷걸음질
	if row != 1:
		_wind0 = 0.0
	if row != 2:
		_atk0 = 0.0
	_spr.frame = row * SPRITE_COLS + col
	_spr.flip_h = facing < 0
	if row == 2 and _punch_row != 2:
		_punch_at = _t
	_punch_row = row
	var pk: float = clampf(1.0 - (_t - _punch_at) / PUNCH_TIME, 0.0, 1.0) if row == 2 else 0.0
	_spr.scale = _spr_scale0 * Vector2(1.0 + PUNCH_STRETCH * pk, 1.0 - PUNCH_STRETCH * 0.5 * pk)
	_spr.position = _spr_pos0 + Vector2(float(facing) * PUNCH_LUNGE * pk, 0.0)
	if (_ranged or _swing4) and (row == 1 or row == 2):
		_spr.scale = _spr_scale0   # 쏘는 적은 몸을 늘이거나 떨지 않는다 (활을 쏘는 그림 그대로)
		_spr.position = _spr_pos0
	elif row == 1 and ai != "bat":
		_spr.position.x += sin(_t * 70.0) * 1.0   # 힘을 모으며 부르르 떤다
	_tint_sprite()


func _tint_sprite() -> void:
	var m := Color(1, 1, 1)
	if elite:
		m = Color(1.25, 1.15, 0.9)
	if cursed:
		m = m * Color(1.1, 0.82, 1.3)   # 저주: 보랏빛
	if flash > 0.0:
		m = Color(2.6, 2.6, 2.6)
	elif _wind > 0.0:
		m = m.lightened(0.2 + 0.15 * sin(_t * 40.0))
	elif ai == "shield" and _guard_open > 0.0:
		m = m.darkened(0.15)   # 방패를 내려 무방비
	if ai == "specter":
		m.a = 0.15 + 0.85 * _fade
	if not statuses.is_empty() and flash <= 0.0:
		m = m * RoomFx.status_tint(statuses, _t)   # 독은 초록, 화상은 주황, 빙결은 푸르게
	_spr.self_modulate = m


# 저주 구역의 적으로 바꾼다. 체력은 지금 남은 비율을 지킨 채 늘어난다 (스폰 때도, 저주가 막 내렸을 때도 쓴다)
func make_cursed() -> void:
	if _curse_on:
		return
	_curse_on = true
	cursed = true
	var ratio: float = float(hp) / float(maxi(max_hp, 1))
	max_hp = int(round(float(max_hp) * CURSE_HP))
	hp = maxi(1, int(round(float(max_hp) * ratio)))
	contact_damage = int(round(float(contact_damage) * CURSE_DMG))
	_shot_mult = CURSE_DMG
	xp_reward = int(round(float(xp_reward) * CURSE_XP))
	move_speed *= CURSE_SPEED
	patrol_speed *= CURSE_SPEED
	var big: float = float(cfg.get("sprite_scale", 2.0)) / 2.0
	_curse_fx = RoomFx.fx_attach(self, "curse_aura", big)
	if _curse_fx != null:
		_curse_fx.position = Vector2(0.0, SIZE.y * 0.5)   # 이펙트 기준점 = 발밑
		_curse_fx.show_behind_parent = true   # 몸(스프라이트) 뒤에, 해골은 머리 위로 보인다
		move_child(_curse_fx, 0)   # 스프라이트보다 먼저 그려지게
		_curse_fx.frame = randi() % 50   # 여러 마리가 똑같이 깜박이지 않게
	queue_redraw()


# ---------------------------------------------------------------- 그리기 (임시 도형, 스프라이트가 없는 종류만)
func _draw() -> void:
	var tint: Color = cfg.get("tint", Color(0.7, 0.2, 0.25))
	if elite:
		tint = tint.lightened(0.25)
	if cursed:
		tint = tint.lerp(Color(0.6, 0.3, 0.85), 0.45)
	var col := Color(1, 1, 1) if flash > 0.0 else tint
	var f := float(facing)
	var winding := _wind > 0.0
	if winding:
		col = col.lightened(0.35 + 0.2 * sin(_t * 40.0))

	var shape_name := shape_kind if _spr == null else "sprite"
	match shape_name:
		"sprite":
			pass   # 몸은 _spr 이 그린다
		"rogue":
			draw_rect(Rect2(-10, -8, 20, 28), col)
			draw_colored_polygon(PackedVector2Array([Vector2(-12, -8), Vector2(12, -8), Vector2(8, -22), Vector2(f * 2.0, -28), Vector2(-8, -22)]), col.darkened(0.25))
			draw_rect(Rect2(f * 4.0 - 5.0, -18, 10, 5), Color(0.04, 0.02, 0.05))
			draw_rect(Rect2(f * 6.0 - 2.0, -17, 4, 2), Color(1, 0.9, 0.3))
			draw_colored_polygon(PackedVector2Array([Vector2(-f * 8.0, -8), Vector2(-f * 26.0, -4 + sin(_t * 9.0) * 3.0), Vector2(-f * 8.0, -2)]), Color(0.85, 0.15, 0.2))
			draw_line(Vector2(f * 8.0, 2), Vector2(f * 24.0 if _wind <= 0.0 else -f * 6.0, -4), Color(0.9, 0.92, 1.0), 3.0)
		"skeleton":
			draw_circle(Vector2(0, -13), 8.0, col)
			draw_rect(Rect2(f * 3.0 - 5.0, -16, 4, 4), Color(0.1, 0.05, 0.05))
			draw_rect(Rect2(f * 3.0 + 2.0, -16, 4, 4), Color(0.1, 0.05, 0.05))
			draw_line(Vector2(0, -5), Vector2(0, 8), col, 3.0)
			for i in range(3):
				draw_line(Vector2(-9, -2 + i * 5), Vector2(9, -2 + i * 5), col, 2.0)
			draw_line(Vector2(-5, 8), Vector2(-7, 20), col, 3.0)
			draw_line(Vector2(5, 8), Vector2(7, 20), col, 3.0)
			draw_line(Vector2(f * 8.0, 0), Vector2(f * 20.0, -6), col.darkened(0.3), 3.0)
		"ghoul":
			draw_colored_polygon(PackedVector2Array([Vector2(-12, 20), Vector2(-14, -2), Vector2(-4, -14), Vector2(f * 10.0, -10), Vector2(12, 20)]), col)
			draw_circle(Vector2(f * 8.0, -12), 7.0, col.lightened(0.1))
			draw_rect(Rect2(f * 10.0 - 2.0, -14, 4, 3), Color(1, 0.9, 0.2))
			draw_line(Vector2(f * 6.0, -2), Vector2(f * 24.0, 8 + (0 if _wind <= 0.0 else -10)), col.darkened(0.3), 4.0)
		"machine":
			draw_rect(Rect2(-12, 10, 8, 10), col.darkened(0.4))
			draw_rect(Rect2(4, 10, 8, 10), col.darkened(0.4))
			for i in range(8):
				var a := _t * 1.2 + float(i) * TAU / 8.0
				draw_line(Vector2.from_angle(a) * 12.0, Vector2.from_angle(a) * 18.0, col.darkened(0.15), 5.0)
			draw_circle(Vector2(0, -2), 14.0, col)
			draw_circle(Vector2(f * 4.0, -4), 6.0, Color(0.1, 0.07, 0.04))
			draw_circle(Vector2(f * 4.0, -4), 4.0, Color(1.0, 0.85, 0.3))
			if variant == "sentinel":
				draw_rect(Rect2(f * 8.0 - 4.0, -14, 8, 30), col.darkened(0.3))
		"turret":
			draw_colored_polygon(PackedVector2Array([Vector2(-14, 20), Vector2(14, 20), Vector2(8, 4), Vector2(-8, 4)]), col.darkened(0.3))
			draw_circle(Vector2(0, 0), 11.0, col)
			draw_line(Vector2(0, 0), Vector2(f * 24.0, -2), col.lightened(0.2), 7.0)
			draw_circle(Vector2(0, 0), 4.0, Color(1.0, 0.4, 0.2) if _burst_left > 0 else Color(0.2, 0.15, 0.1))
		"mage":
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(14, 20), Vector2(-14, 20)]), col)
			draw_circle(Vector2(0, -13), 7.0, Color(0.86, 0.8, 0.74))
			draw_colored_polygon(PackedVector2Array([Vector2(-11, -16), Vector2(11, -16), Vector2(4, -20), Vector2(-f * 8.0, -34)]), col.darkened(0.3))
			var orb: Color = cfg["shot"]["color"]
			draw_line(Vector2(f * 12.0, 18), Vector2(f * 12.0, -14), Color(0.45, 0.32, 0.2), 2.0)
			draw_circle(Vector2(f * 12.0, -17), 4.0 + (2.0 if _burst_left > 0 or _shoot_cd < 0.4 else 0.0), orb)
		"spellblade":
			draw_rect(Rect2(-14, -20, 28, 40), col)
			draw_rect(Rect2(-12, -20, 24, 11), col.lightened(0.15))
			draw_rect(Rect2(f * 6.0 - 4.0, -15, 8, 3), Color(0.7, 0.9, 1.0))
			draw_colored_polygon(PackedVector2Array([Vector2(-f * 12.0, -14), Vector2(-f * 28.0, 16), Vector2(-f * 10.0, 18)]), col.darkened(0.35))
			var tip := Vector2(f * 26.0, -10) if _wind <= 0.0 else Vector2(f * 14.0, -34)
			draw_line(Vector2(f * 10.0, 0), tip, Color(0.6, 0.8, 1.0), 4.0)
			draw_circle(tip, 4.0 + (3.0 * sin(_t * 30.0) if _wind > 0.0 else 0.0), Color(0.6, 0.85, 1.0, 0.8))
		"guard":
			draw_rect(Rect2(-15, -20, 30, 40), col)
			draw_rect(Rect2(-12, -22, 24, 14), col.lightened(0.1))
			for i in range(3):
				draw_line(Vector2(-6.0 + float(i) * 6.0, -20), Vector2(-6.0 + float(i) * 6.0, -10), Color(0.1, 0.1, 0.12), 2.0)
			draw_rect(Rect2(f * 6.0 - 4.0, -14, 8, 3), Color(1, 0.4, 0.3))
			draw_rect(Rect2(f * 10.0 - 6.0, -6, 12, 22), col.darkened(0.35))
			draw_line(Vector2(-f * 8.0, 0), Vector2(-f * 20.0, -16), Color(0.3, 0.3, 0.34), 4.0)
			draw_circle(Vector2(-f * 20.0, -18), 6.0, Color(0.4, 0.4, 0.45))
		"prisoner":
			draw_rect(Rect2(-10, -6, 20, 26), col)
			draw_circle(Vector2(f * 2.0, -12), 8.0, col.lightened(0.15))
			draw_rect(Rect2(f * 4.0 - 2.0, -14, 4, 3), Color(1, 0.3, 0.2))
			draw_arc(Vector2(-f * 12.0, 4), 5.0, 0.0, TAU, 10, Color(0.6, 0.6, 0.65), 2.0)
			draw_line(Vector2(f * 8.0, -2), Vector2(f * 22.0, 6 + (0 if _wind <= 0.0 else -12)), col.darkened(0.2), 4.0)
		"gargoyle":
			draw_rect(Rect2(-12, -12, 24, 32), col)
			draw_circle(Vector2(f * 2.0, -16), 9.0, col.lightened(0.1))
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -18), Vector2(-14, -30), Vector2(-2, -22)]), col.darkened(0.2))
			draw_colored_polygon(PackedVector2Array([Vector2(8, -18), Vector2(14, -30), Vector2(2, -22)]), col.darkened(0.2))
			for sd in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(sd * 10.0, -8), Vector2(sd * 30.0, -22), Vector2(sd * 26.0, 4)]), col.darkened(0.3))
			draw_rect(Rect2(f * 5.0 - 2.0, -18, 4, 3), Color(1, 0.5, 0.2))
		"imp":
			var flap := sin(_t * 18.0) * 8.0
			draw_circle(Vector2(0, 0), 10.0, col)
			for sd in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(sd * 8.0, -2), Vector2(sd * 26.0, -14 + flap), Vector2(sd * 22.0, 6)]), col.darkened(0.3))
			draw_colored_polygon(PackedVector2Array([Vector2(-6, -8), Vector2(-9, -18), Vector2(-2, -10)]), col.lightened(0.2))
			draw_colored_polygon(PackedVector2Array([Vector2(6, -8), Vector2(9, -18), Vector2(2, -10)]), col.lightened(0.2))
			draw_rect(Rect2(f * 3.0 - 2.0, -3, 4, 3), Color(1, 0.95, 0.4))
		"drake":
			draw_colored_polygon(PackedVector2Array([Vector2(-f * 10.0, 6), Vector2(-f * 28.0, 16), Vector2(-f * 10.0, 14)]), col.darkened(0.2))
			draw_rect(Rect2(-12, -4, 24, 24), col)
			draw_colored_polygon(PackedVector2Array([Vector2(f * 8.0, -8), Vector2(f * 26.0, -6), Vector2(f * 24.0, 0), Vector2(f * 8.0, 2)]), col.lightened(0.1))
			var mouth := _burst_left > 0 or _shoot_cd < 0.35
			if mouth:
				draw_circle(Vector2(f * 26.0, -3), 4.0 + 2.0 * sin(_t * 25.0), Color(1.0, 0.6, 0.2, 0.85))
			draw_rect(Rect2(f * 12.0 - 2.0, -9, 4, 3), Color(1, 0.9, 0.3))
			for i in range(3):
				draw_colored_polygon(PackedVector2Array([Vector2(-f * 2.0 - f * float(i) * 6.0, -4), Vector2(-f * 5.0 - f * float(i) * 6.0, -12), Vector2(-f * 8.0 - f * float(i) * 6.0, -4)]), col.lightened(0.3))
		"shade":
			var wob := sin(_t * 5.0) * 3.0
			draw_colored_polygon(PackedVector2Array([Vector2(-14, 20 + wob), Vector2(-12, -6), Vector2(0, -22), Vector2(12, -6), Vector2(14, 20 - wob), Vector2(0, 14)]), Color(col.r, col.g, col.b, 0.85))
			draw_rect(Rect2(f * 3.0 - 6.0, -10, 4, 5), Color(0.9, 0.7, 1.0))
			draw_rect(Rect2(f * 3.0 + 2.0, -10, 4, 5), Color(0.9, 0.7, 1.0))
		"archer":
			draw_rect(Rect2(-SIZE / 2.0, SIZE), col)
			draw_rect(Rect2(f * 6.0 - 2.0, -10.0, 4.0, 4.0), Color(1, 0.9, 0.5))
			draw_line(Vector2(f * 10.0, -2.0), Vector2(f * 22.0, -2.0), Color(0.6, 0.45, 0.25), 3.0)
		_:
			draw_rect(Rect2(-SIZE / 2.0, SIZE), col)
			draw_rect(Rect2(f * 6.0 - 2.0, -10.0, 4.0, 4.0), Color(1, 0.9, 0.5))
			draw_line(Vector2(f * 10.0, 4.0), Vector2(f * 24.0, -6.0), Color(0.85, 0.88, 0.95), 3.0)

	if elite:
		draw_rect(Rect2(-SIZE.x / 2.0, -SIZE.y / 2.0 - 4.0, SIZE.x, 3.0), Color(1.0, 0.85, 0.3))
	# 공격 예고: 머리 위 느낌표 (쏘는 적은 시위를 당기는 동안)
	if _wind > 0.0 or (_ranged and _chasing and _shoot_cd < SHOOT_TELL and _shoot_cd > 0.0 and stun <= 0.0):
		draw_rect(Rect2(-2, -SIZE.y / 2.0 - 22.0, 4, 10), Color(1.0, 0.25, 0.2))
		draw_rect(Rect2(-2, -SIZE.y / 2.0 - 9.0, 4, 4), Color(1.0, 0.25, 0.2))

	# 체력 바 (피해를 입었을 때만)
	if hp < max_hp:
		draw_rect(Rect2(-16.0, -34.0, 32.0, 4.0), Color(0.15, 0.1, 0.1))
		draw_rect(Rect2(-16.0, -34.0, 32.0 * float(hp) / float(max_hp), 4.0), Color(0.9, 0.3, 0.3))


# ---------------------------------------------------------------- 적이 쏘는 탄 (화살/단검/마탄/뼈/불덩이)
class Bolt extends Node2D:
	var velocity: Vector2 = Vector2.ZERO
	var damage: int = 6
	var life: float = 2.5
	var color: Color = Color(0.85, 0.75, 0.5)
	var radius: float = 0.0       # 0이면 화살 모양, 아니면 구슬
	var gravity: float = 0.0
	var homing: float = 0.0
	var status: String = ""       # 맞은 플레이어에게 거는 상태 이상 (poison/burn/freeze)
	var status_time: float = 0.0
	var ground: bool = false      # 땅을 타고 달리는 충격파 (흑기사). 바닥이 끊기면 사라진다
	var fx_id: String = ""        # 탄 그림 (enemy.gd SHOT_LOOK). 비어 있으면 구슬·화살
	var fx_size: float = 0.5
	var from: Vector2 = Vector2.ZERO   # 그림이 손끝에서 나와 제 길로 들어서는 동안의 어긋남 (판정과 상관없음)
	var _from_t: float = 0.0
	var _fx = null   # pixelfx 탄 그림 (시트가 없으면 null 이고 아래 _draw 로 그린다)

	func _ready() -> void:
		if ground:
			_fx = RoomFx.fx_attach(self, "dread_flame", 0.36)   # pixelfx shadow/shadow-flames
			return
		if fx_id != "":
			_fx = RoomFx.fx_attach(self, fx_id, fx_size)
		if _fx != null:
			pass
		elif radius > 0.0:
			_fx = RoomFx.fx_attach(self, "proj_orb", clampf(radius / 12.0, 0.6, 1.2))
			if _fx != null:
				_fx.self_modulate = color.lightened(0.25)
		else:
			_fx = RoomFx.fx_attach(self, "proj_arrow", 0.5)
		if _fx != null:
			_aim_fx(0.0)

	# 날아가는 쪽을 보게 돌린다. 왼쪽으로 날 때는 뒤집어서 해골·단검이 거꾸로 서지 않게
	func _aim_fx(delta: float) -> void:
		_from_t += delta
		_fx.rotation = velocity.angle()
		_fx.scale.y = absf(_fx.scale.y) * (-1.0 if velocity.x < 0.0 else 1.0)
		_fx.position = from * clampf(1.0 - _from_t / 0.16, 0.0, 1.0)

	func _physics_process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		if homing > 0.0:
			homing -= delta
			var best = null
			var best_d := INF
			for pl in get_tree().get_nodes_in_group("players"):
				var d: float = global_position.distance_to(pl.global_position)
				if d < best_d:
					best_d = d
					best = pl
			if best != null:
				var want: Vector2 = (best.global_position - global_position).normalized() * maxf(velocity.length(), 200.0)
				velocity = velocity.lerp(want, clampf(2.4 * delta, 0.0, 1.0))
		if gravity > 0.0:
			velocity.y += gravity * delta
		var next_pos := global_position + velocity * delta
		var q := PhysicsRayQueryParameters2D.create(global_position, next_pos, 1)
		if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
			_impact()
			queue_free()
			return
		global_position = next_pos
		var half := Vector2(10.0, 4.0) if radius <= 0.0 else Vector2(radius, radius)
		var box := Rect2(global_position - half, half * 2.0)
		if ground:
			var dq := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -4.0), global_position + Vector2(0.0, 24.0), 1 | 8)
			if get_world_2d().direct_space_state.intersect_ray(dq).is_empty():
				queue_free()   # 절벽 끝
				return
			box = Rect2(global_position + Vector2(-14.0, -44.0), Vector2(28.0, 44.0))
		for p in get_tree().get_nodes_in_group("players"):
			if box.intersects(p.hurt_rect()):
				if p.has_method("dodges_shots") and p.dodges_shots():
					continue   # 회피 중: 사라지지 않고 몸을 통과해 계속 날아간다
				var parried: bool = p.has_method("parries") and p.parries()
				p.take_damage(damage, Vector2(signf(velocity.x) * 200.0, -150.0), radius > 0.0 and gravity <= 0.0, status, status_time)  # 구슬 모양 마법탄은 마법 피해
				if parried and not ground:
					RoomFx.fx_deflected(get_parent(), self, _fx, velocity)   # 받아친 탄은 튕겨 날아간다
				elif radius > 0.0:
					_impact()
				queue_free()
				return
		if _fx != null and not ground:
			_aim_fx(delta)
		queue_redraw()

	# 부딪힌 자리: 구슬은 그 색 파동, 화살은 튕기는 불꽃
	func _impact() -> void:
		if not ground:
			RoomFx.fx_impact(get_parent(), global_position, velocity.x, radius > 0.0 and not (fx_id in ["mob_knife", "mob_bone", "mob_feather"]), color, 0.32)

	func _draw() -> void:
		if _fx != null:
			return
		if ground:
			draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(0, -36 - sin(life * 30.0) * 4.0), Vector2(12, 0)]), Color(color.r, color.g, color.b, 0.85))
			return
		if radius > 0.0:
			draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.9))
			draw_circle(Vector2.ZERO, radius * 0.5, Color(1, 1, 1, 0.9))
			draw_circle(-velocity.normalized() * radius * 0.9, radius * 0.7, Color(color.r, color.g, color.b, 0.3))
			return
		var dir := signf(velocity.x)
		draw_line(Vector2(-10.0 * dir, 0.0), Vector2(10.0 * dir, 0.0), color, 3.0)
		draw_circle(Vector2(10.0 * dir, 0.0), 3.0, Color(0.9, 0.9, 0.9))
