extends CharacterBody2D
## 일반 적: 구역(zone)에 따라 강해지고, 종류(variant)마다 모양과 행동(ai)이 다르다.
## ai: melee(근접) / lunger(예고 후 돌진) / heavy(느리고 단단함) / shooter(직선 사격) / lobber(포물선 투척)
##     caster(떠서 거리를 벌리는 마법사) / spellblade(근접 + 마법 파동) / flyer(날아다님)
## 평소엔 제자리 근처를 순찰하고, 플레이어를 발견하면 쫓아온다.

signal died(spawn_position: Vector2)
signal killed(pos: Vector2, xp: int)

const SIZE := Vector2(28, 40)
const RoomFx := preload("res://scripts/room.gd")   # pixelfx 이펙트 재생 (fx_ 로 시작하는 함수)
const OBSTACLE_JUMP := -480.0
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
	"turret": {"tint": Color(0.85, 0.72, 0.30), "hp": 1.0, "spd": 0.0, "dmg": 0.0, "ai": "shooter", "shape": "turret", "detect": 460.0,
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
}

@export var variant: String = "grunt"
@export var elite: bool = false       # 정예: 체력/공격력/경험치가 더 높다
@export var zone: int = 1             # 구역 번호 (클수록 강하다)
@export var hp_scale: float = 1.0     # 코옵 인원에 따른 체력 배율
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


func _ready() -> void:
	cfg = KINDS.get(variant, KINDS["grunt"])
	ai = String(cfg["ai"])
	shape_kind = String(cfg["shape"])
	hover = float(cfg.get("hover", 0.0))
	_ranged = ai in ["shooter", "lobber", "caster"]
	var zf := float(zone - 1)
	max_hp = int(round(40.0 * (1.0 + 0.45 * zf) * hp_scale * float(cfg["hp"])))
	contact_damage = int(round(float(10 + 3 * (zone - 1)) * float(cfg["dmg"])))
	xp_reward = int(round(20.0 * (1.0 + 0.4 * zf) * float(cfg.get("xp", 1.0))))
	move_speed *= float(cfg["spd"])
	patrol_speed *= float(cfg["spd"])
	detect_range = float(cfg.get("detect", detect_range))
	if elite:
		max_hp *= 2
		contact_damage = int(round(float(contact_damage) * 1.4))
		xp_reward *= 2
		move_speed *= 1.15
	hp = max_hp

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

	if hover > 0.0:
		var ty := _home_y - hover + sin(_t * 2.2) * 6.0
		velocity.y = clampf((ty - global_position.y) * 5.0, -200.0, 200.0)
	elif ai != "flyer" and not is_on_floor():
		velocity.y += gravity * delta

	var player = _find_player()
	_near_x = absf(player.global_position.x - global_position.x) if player != null else 9999.0
	_pose_atk = maxf(_pose_atk - delta, 0.0)

	if stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		_intended_vx = 0.0
		_wind = 0.0
		_dash_t = 0.0
		_burst_left = 0
	else:
		if ai == "flyer":
			_fly(player, delta)
		else:
			var dir := _decide_direction(player, delta)
			var speed := move_speed if _chasing else patrol_speed
			velocity.x = dir * speed
			_intended_vx = velocity.x
			if dir != 0.0:
				facing = int(dir)
			_special(player, delta)
		_update_burst(delta)
		if slow < 1.0:
			velocity.x *= slow
			if ai == "flyer":
				velocity.y *= slow

		# 접촉 피해 (모든 플레이어가 대상). 돌진 중에는 더 아프다
		if contact_damage > 0:
			var cdmg := contact_damage if _dash_t <= 0.0 else int(round(float(contact_damage) * 1.5))
			for pl in get_tree().get_nodes_in_group("players"):
				if hurt_rect().intersects(pl.hurt_rect()):
					var kdir := signf(pl.global_position.x - global_position.x)
					if kdir == 0.0:
						kdir = 1.0
					pl.take_damage(cdmg, Vector2(kdir * 300.0, -250.0), false, String(cfg.get("status", "")), float(cfg.get("status_time", 0.0)))

	move_and_slide()

	# 끼임 방지: 움직이려는데 계속 못 움직이면 점프하거나 반대로 돌아선다
	if ai != "flyer" and stun <= 0.0 and absf(_intended_vx) > 1.0 and absf(get_real_velocity().x) < 5.0 and is_on_floor() and _dash_t <= 0.0:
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


# 어느 쪽으로 움직일지 정한다 (-1 왼쪽, 0 멈춤, 1 오른쪽)
func _decide_direction(player, delta: float) -> float:
	var dir := 0.0
	_chasing = false

	if player != null:
		var dx: float = player.global_position.x - global_position.x
		var dy: float = player.global_position.y - global_position.y
		var dy_limit := 150.0 if hover <= 0.0 else 220.0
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
					if _shoot_cd <= 0.0 and absf(dy) < aim_dy and _burst_left <= 0:
						_start_shot()
						_shoot_cd = float(cfg["shot"]["cd"])
			else:
				var player_above := dy < -40.0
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
				return
			if _chasing and player != null and _cd <= 0.0 and is_on_floor():
				if absf(dx) > 90.0 and absf(dx) < 340.0 and absf(dy) < 80.0:
					facing = 1 if dx > 0.0 else -1
					_wind = 0.45   # 칼날에 마력을 모은다
					_cd = float(cfg["shot"]["cd"])
		"caster":
			if _chasing and player != null and _tp_cd <= 0.0 and absf(dx) < 110.0:
				_teleport_away(dx)


# 마법사: 플레이어가 코앞에 오면 반대쪽으로 순간이동한다
func _teleport_away(dx: float) -> void:
	_tp_cd = 3.5
	var away := -signf(dx) if dx != 0.0 else 1.0
	for side in [away, -away]:
		var target := global_position + Vector2(side * 240.0, 0.0)
		if _spot_free(target):
			global_position = target
			facing = int(-side)
			flash = 0.15
			return


func _spot_free(pos: Vector2) -> bool:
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
	var spd: float = float(sh.get("speed", 360.0))
	var dir := Vector2(float(facing), 0.0)
	var count: int = int(sh.get("burst", 1))
	var spread: float = float(sh.get("spread", 0.0))
	if spread > 0.0:
		dir = dir.rotated((float(_burst_idx) - float(count - 1) / 2.0) * spread * float(facing))
	b.velocity = dir * spd
	b.damage = int(round(float(6 + 2 * (zone - 1)) * float(sh.get("dmg", 1.0))))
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


func take_damage(amount: int, knock: Vector2) -> void:
	hp -= amount
	if ai == "heavy":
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
	RoomFx.sfx("enemy_die")   # 효과음
	queue_free()


# ---------------------------------------------------------------- 도트 스프라이트
# assets/sprites/enemy_<종류>.png 가 있으면 도형 대신 그린다 (tools/make_sprites.py 로 생성)
# 시트: 48x48 프레임, 4열 x 4행 (걷기 4, 예고 2, 공격 2, 맞음 1). 그림은 오른쪽을 본다
const SPRITE_COLS := 4
const SPRITE_ROWS := 4


func _setup_sprite() -> void:
	var path := "res://assets/sprites/enemy_%s.png" % variant
	if not ResourceLoader.exists(path):
		return
	_spr = Sprite2D.new()
	_spr.texture = load(path)
	_spr.hframes = SPRITE_COLS
	_spr.vframes = SPRITE_ROWS
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.scale = Vector2(2.0, 2.0)
	_spr.show_behind_parent = true   # 체력 바와 느낌표는 그림 위에
	add_child(_spr)


func _update_sprite() -> void:
	if _spr == null:
		return
	var row := 0
	var col := 0
	if stun > 0.0:
		row = 3
	elif _wind > 0.0:
		row = 1
		col = int(_t * 10.0) % 2
	elif _pose_atk > 0.0 or _burst_left > 0 or _dash_t > 0.0:
		row = 2
		col = 0 if _pose_atk > 0.15 or _dash_t > 0.0 else 1
	elif _ranged and _chasing and _shoot_cd < 0.35:
		row = 1   # 활시위를 당기는 모습
		col = int(_t * 10.0) % 2
	elif not _ranged and _chasing and _near_x < 46.0:
		row = 2   # 붙어서 휘두르기
		col = int(_t * 6.0) % 2
	elif absf(velocity.x) > 5.0:
		col = int(_t * 8.0) % 4
	_spr.frame = row * SPRITE_COLS + col
	_spr.flip_h = facing < 0
	var m := Color(1, 1, 1)
	if elite:
		m = Color(1.25, 1.15, 0.9)
	if flash > 0.0:
		m = Color(2.6, 2.6, 2.6)
	elif _wind > 0.0:
		m = m.lightened(0.2 + 0.15 * sin(_t * 40.0))
	if not statuses.is_empty() and flash <= 0.0:
		m = m * RoomFx.status_tint(statuses, _t)   # 독은 초록, 화상은 주황, 빙결은 푸르게
	_spr.self_modulate = m


# ---------------------------------------------------------------- 그리기 (임시 도형, 스프라이트가 없는 종류만)
func _draw() -> void:
	var tint: Color = cfg.get("tint", Color(0.7, 0.2, 0.25))
	if elite:
		tint = tint.lightened(0.25)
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
	# 공격 예고: 머리 위 느낌표
	if _wind > 0.0:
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
	var _fx = null   # pixelfx 탄 그림 (시트가 없으면 null 이고 아래 _draw 로 그린다)

	func _ready() -> void:
		if radius > 0.0:
			_fx = RoomFx.fx_attach(self, "proj_orb", clampf(radius / 12.0, 0.6, 1.2))
			if _fx != null:
				_fx.self_modulate = color.lightened(0.25)
		else:
			_fx = RoomFx.fx_attach(self, "proj_arrow", 0.6)
		if _fx != null:
			_fx.rotation = velocity.angle()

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
			queue_free()
			return
		global_position = next_pos
		var half := Vector2(10.0, 4.0) if radius <= 0.0 else Vector2(radius, radius)
		var box := Rect2(global_position - half, half * 2.0)
		for p in get_tree().get_nodes_in_group("players"):
			if box.intersects(p.hurt_rect()):
				p.take_damage(damage, Vector2(signf(velocity.x) * 200.0, -150.0), radius > 0.0 and gravity <= 0.0, status, status_time)  # 구슬 모양 마법탄은 마법 피해
				queue_free()
				return
		if _fx != null:
			_fx.rotation = velocity.angle()
		queue_redraw()

	func _draw() -> void:
		if _fx != null:
			return
		if radius > 0.0:
			draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.9))
			draw_circle(Vector2.ZERO, radius * 0.5, Color(1, 1, 1, 0.9))
			draw_circle(-velocity.normalized() * radius * 0.9, radius * 0.7, Color(color.r, color.g, color.b, 0.3))
			return
		var dir := signf(velocity.x)
		draw_line(Vector2(-10.0 * dir, 0.0), Vector2(10.0 * dir, 0.0), color, 3.0)
		draw_circle(Vector2(10.0 * dir, 0.0), 3.0, Color(0.9, 0.9, 0.9))
