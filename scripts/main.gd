extends Node2D
## 9단계 최종 빌드 메인: 로컬 코옵(최대 4인) + 캐릭터 4종 + 22개 방 + 보스 8종 + 대화/스토리 + 엔딩

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const RoomScript := preload("res://scripts/room.gd")
const RoomsData := preload("res://scripts/rooms_data.gd")
const BossScript := preload("res://scripts/boss.gd")

const START_ROOM := "room1"
const SAVE_PATH := "user://savegame.json"   # 세이브 파일 (윈도우: %APPDATA%/Godot/app_userdata/<프로젝트 이름>/)
const SAVE_VERSION := 1
const MAX_PLAYERS := 4
const REVIVE_TIME := 3.0          # 쓰러진 동료가 되살아나기까지 시간
const ENEMY_HP_PER_EXTRA := 0.5   # 인원이 1명 늘 때마다 적 체력이 늘어나는 비율
const BOSS_HP_PER_EXTRA := 0.6    # 인원이 1명 늘 때마다 보스 체력이 늘어나는 비율
const SHARD_TOTAL := 5            # 그림자 조각 개수 (모두 모으면 진 엔딩)
const DJ_GATE_ROOMS := ["rest3", "tut2", "tut3"]   # 지도에 "이단 점프 필요" 표시를 할 방 (높은 기둥/천장 구멍은 지도 문자로 알 수 없어서 직접 적는다)
# 벽 타기(높은 굴뚝)와 슬라이드(바닥 아래 낮은 통로)가 필요한 방도 지도 문자로 알 수 없어서 직접 적는다
const ABILITY_GATE_ROOMS := {"wall_climb": ["tut1", "rest1"], "slide": ["hall2", "cata1"]}
const ROSTER := ["arden", "borg", "lisel", "ian"]
# 보스 등장 컷인에 이름 아래로 나오는 칭호
const BOSS_TITLES := {"knight": "성문을 지키는 기사", "captain": "진홍의 그림자 대장", "gravekeeper": "망자의 묘지기",
	"clockwarden": "시계탑의 파수꾼", "librarian": "금서고의 사서", "warden": "지하 감옥의 간수",
	"wyrm": "그림자 비룡", "king": "그림자 성의 주인",
	"leviathan": "수로에 잠든 거대어", "commander": "흑기사단의 단장"}
const BOSS_BAR_W := 640.0   # 화면 아래 보스 체력 바 너비
const ZONE_NAMES := ["Castle Entrance", "Great Hall", "Catacombs", "Clock Tower", "Grand Library", "Prison", "Ramparts", "Throne Approach"]

const PROLOGUE := [
	["내레이션", "빛의 왕이 다스리던 왕국은 하룻밤 사이 그림자에 잠겼다."],
	["내레이션", "왕은 백성을 구하려 그림자와 계약했고, 그 대가로 성은 밤마다 모습을 바꾸는 저주의 성이 되었다."],
	["아르덴", "…이 저주는 내가 끝낸다."],
]
const ENDING_NORMAL := [
	["내레이션", "왕이 쓰러지자 성을 뒤덮던 어둠이 걷히기 시작했다."],
	["내레이션", "하지만 그림자의 본체는 사라지지 않았다. 성의 깊은 곳에서 그것은 다시 조용히 숨을 쉬고 있었다."],
	["리젤", "…끝난 게 아니야. 흩어진 그림자의 조각들이 아직 이 성 어딘가에 남아 있어."],
	["아르덴", "그렇다면 다시 돌아와야겠군."],
]
const ENDING_TRUE := [
	["내레이션", "아르덴이 모아 온 다섯 개의 그림자 조각이 왕의 유해 곁에서 빛나기 시작했다."],
	["내레이션", "조각들은 하나로 합쳐졌고, 성을 짓누르던 그림자의 본체가 부드러운 빛 속에서 정화되었다."],
	["그림자의 왕", "…이제야 약속을 지킬 수 있겠군. 백성들이여, 이제 돌아가도 좋다."],
	["내레이션", "그리고 오랜 밤이 끝나고, 왕국에 아침이 찾아왔다."],
]
# 엔딩 크레딧 (머리말, 이름...) 자유롭게 고쳐도 된다
const CREDITS := [
	["기획 · 감독", "내일은 게임 개발자"],
	["프로그래밍 · 도트 · 사운드", "Claude (Anthropic) 와 함께 만든 바이브 코딩"],
	["이펙트", "pixelfx  (Patch · Hugo Duprez, MIT 라이선스)"],
	["엔진", "Godot Engine"],
]

var players: Array = [null, null, null, null]  # 1~4번 플레이어 (인덱스 0~3)
var cam: Camera2D
var room = null
var current_room_id: String = ""

var _font: SystemFont
var _dialogue = null
var _body_colors: Array = [Color(0.85, 0.85, 0.9), Color(1.0, 0.6, 0.6), Color(0.6, 1.0, 0.65), Color(0.6, 0.8, 1.0)]
var _huds: Dictionary = {}       # 번호별 체력/MP 바와 서브웨폰 액자
var _xp_bar: Dictionary = {}
var _name_label1: Label
var _shard_label: Label
var _combo_label: Label
var _boss_root: Control
var _boss_bar: Dictionary = {}
var _boss_trail_tw: Tween = null   # 체력 바의 깎인 부분(밝은 꼬리)이 늦게 따라오는 움직임
var _boss_fill_tw: Tween = null    # 컷인 뒤 체력 바가 차오르는 움직임
var _boss_cutin: CanvasLayer = null   # 보스 등장 컷인 (위아래 검은 띠와 이름)
var _status_panel: ColorRect
var _status_label: Label
var _room_label: Label
var _msg_label: Label
var _prompt_label: Label
var _fade: ColorRect

var _unlocked: Array = ["arden"]  # 파티에 합류한 캐릭터
var _party_abilities: Dictionary = {"dash": false, "double_jump": false, "air_dash": false, "glide": false, "seal_break": false, "key": false, "wall_climb": false, "slide": false}
var _collected: Dictionary = {}  # 이미 얻은 상자/조각/보스 보상 (이번 실행 동안만 기억)
var _broken: Dictionary = {}     # 이미 부순 벽
var _cleared: Dictionary = {}    # 쓰러뜨린 보스방
var _seen: Dictionary = {}       # 이미 본 방 소개 대화
var _shards: int = 0
var _entry_pos: Vector2 = Vector2.ZERO
var _transitioning: bool = false
var _save_room_id: String = START_ROOM
var _save_pos: Vector2 = Vector2.ZERO
var _msg_token: int = 0
var _warps: Array = []           # 지금까지 찾은 워프 룸 (방 번호 순서대로)
var _warp_menu = null
var _inv_menu = null
var _bag: Array = []   # 파티 공용 가방 (아이템 번호 목록)
const BAG_MAX := 48
var _map_view = null
var _visited: Dictionary = {}    # 들어가 본 방 (지도에 표시된다)
var _room_info: Dictionary = {}  # 방 번호 -> 지도용 정보 (세이브/워프/상자/숨은 상자/부서지는 벽/능력 게이트). 시작할 때 한 번 만든다
var _minimap = null
var _warp_block_until: int = 0   # 메뉴를 닫은 직후 바로 다시 열리지 않게
var _loaded_p1: Dictionary = {}  # 세이브 파일에서 읽은 1번 플레이어 정보 (캐릭터, 레벨, 경험치)
var _new_game_confirm_until: int = 0  # F9를 한 번 더 누르면 새 게임
# 재화(골드): 파티 공용. 적·장식·상자에서 떨어지고 상점에서 쓴다 (상점은 add_gold(-가격))
var gold: int = 0
var _res_label: Label            # 하트 / 골드 / 서브웨폰 표시
var _res_text: String = ""
const SUB_DROP_CHANCE := 0.04    # 장식을 부술 때 아무 서브웨폰이나 나올 확률
const POTION_DROP_CHANCE := 0.05   # 적을 쓰러뜨렸을 때 물약이 나올 확률
const PROP_POTION_CHANCE := 0.03   # 장식을 부술 때 물약이 나올 확률
var _shop_menu = null
var _shop_stand: Vector2 = Vector2.INF   # 지금 방의 상인 위치 (휴식처에만 있다)

const SETTINGS_PATH := "user://settings.cfg"   # 설정 (음악/효과음 크기, 전체 화면). 세이브와 따로 저장
var _opt_bgm: int = 10    # 배경 음악 크기 0~10 (10 = 기본 크기, 0 = 끔)
var _opt_sfx: int = 10    # 효과음 크기 0~10
var _opt_full: bool = false
var _opt_win: int = 0     # 창 크기 (WINDOW_SIZES 번호). 전체 화면이 아닐 때 쓴다
const WINDOW_SIZES := [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
static var _applied_win: int = -1   # 마지막으로 맞춘 창 크기 (장면을 다시 불러도 창을 또 옮기지 않게)
var _options = null       # 설정 / 일시정지 메뉴 (OptionsMenu)
var _play_time: float = 0.0   # 플레이 시간(초). 세이브에 함께 저장, 엔딩 크레딧에 표시
var _title = null

# ---- 도전 요소: 보스 재도전 / 보스전 타임어택 기록 / 수집률
const REMATCH_XP := 0.5         # 재도전에서 받는 경험치 (처음 처치의 절반)
var _boss_times: Dictionary = {}   # 보스 번호 -> 가장 빠른 처치 시간(초). 처음 싸움과 재도전 모두 잰다
var _rush_best: float = 0.0        # 보스 연속 도전 최고 기록(초). 0 = 아직 없음
var _boss_clock: float = 0.0       # 지금 보스전 시간 (메뉴로 멈춘 동안은 세지 않는다)
var _boss_clock_on: bool = false
var _rematch: Dictionary = {}      # 재도전 중: {"room": 싸울 방, "queue": 남은 방, "return": 돌아갈 방, "rush": 연속 도전인지, "total": 누적 시간}
var _rematch_menu = null
static var _skip_title: bool = false   # F9 새 게임처럼 바로 시작할 때는 타이틀을 건너뛴다


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.05, 0.04, 0.08))

	# 한글이 깨지지 않도록 시스템 글꼴을 쓴다
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])

	# 카메라는 살아 있는 플레이어들의 가운데를 따라간다
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	add_child(cam)
	cam.make_current()

	_make_hud()
	_dialogue = DialogueBox.new()
	add_child(_dialogue)
	_dialogue.build(_font)
	_warp_menu = WarpMenu.new()
	add_child(_warp_menu)
	_warp_menu.build(_font)
	_warp_menu.chosen.connect(_on_warp_chosen)
	_rematch_menu = WarpMenu.new()   # 보스 재도전 메뉴 (워프 메뉴와 같은 모양)
	add_child(_rematch_menu)
	_rematch_menu.build(_font)
	_rematch_menu.set_title("기억의 회랑  -  다시 싸울 보스를 고르세요", 640.0)
	_rematch_menu.chosen.connect(_on_rematch_chosen)
	_inv_menu = InvMenu.new()
	add_child(_inv_menu)
	_inv_menu.build(_font)
	_map_view = MapView.new()
	add_child(_map_view)
	_map_view.build(_font)
	_shop_menu = ShopMenu.new()
	add_child(_shop_menu)
	_shop_menu.build(_font)
	_shop_menu.closed.connect(_on_shop_closed)
	_options = OptionsMenu.new()
	add_child(_options)
	_options.build(_font)
	_options.option_changed.connect(_on_title_option)
	_options.keys_changed.connect(_save_settings)
	_options.pause_action.connect(_on_pause_action)
	_options.closed.connect(_on_options_closed)
	_build_room_info()

	# 장비 보관함은 static 이라 장면을 다시 불러와도 남는다. 새로 시작할 때 비운다
	PlayerScript.GEAR.clear()
	_load_settings()
	if _skip_title:
		_skip_title = false
		_start_game(false)
	else:
		_show_title()


# 타이틀 화면을 띄우고, 고른 메뉴에 따라 이어하기 / 새 게임 / 종료
func _show_title() -> void:
	RoomScript.bgm("hub", 1.0)
	_title = TitleScreen.new()
	add_child(_title)
	_title.option_changed.connect(_on_title_option)
	_title.settings_requested.connect(_open_options_from_title)
	_title.build(_font, FileAccess.file_exists(SAVE_PATH), _save_summary(), _opt_bgm, _opt_sfx, _opt_full)
	var action: String = await _title.chosen
	if action == "quit":
		get_tree().quit()
		return
	if action == "new" and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_fade.color.a = 1.0
	_title.queue_free()
	_title = null
	_start_game(action == "continue")
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # 프롤로그 대화로 멈춰도 화면은 밝아진다
	tw.tween_property(_fade, "color:a", 0.0, 0.6)


func _on_title_option(key: String, value: int) -> void:
	match key:
		"bgm":
			_opt_bgm = clampi(value, 0, 10)
		"sfx":
			_opt_sfx = clampi(value, 0, 10)
		"full":
			_opt_full = value != 0
		"win":
			_opt_win = clampi(value, 0, WINDOW_SIZES.size() - 1)
	_apply_settings()
	_save_settings()


# ---------------------------------------------------------------- 설정 / 일시정지 메뉴
func _open_options_from_title() -> void:
	_options.open(false, _opt_bgm, _opt_sfx, _opt_full, _opt_win)


# 게임 중 Esc (패드 1번은 Back): 계속하기 / 설정 / 타이틀로 / 게임 종료
func _open_pause() -> void:
	if _transitioning or room == null or _title != null or get_tree().paused:
		return
	_options.open(true, _opt_bgm, _opt_sfx, _opt_full, _opt_win)


func _on_options_closed() -> void:
	if _title != null:
		_title.resume()


func _on_pause_action(action: String) -> void:
	match action:
		"quit":
			get_tree().quit()
		"title":
			# 저장하지 않은 진행은 버리고 타이틀로 (장면을 다시 불러온다. 이어하기는 세이브 파일에서)
			PlayerScript.GEAR.clear()
			PlayerScript.SUBS.clear()
			PlayerScript.HEARTS = PlayerScript.HEART_START
			PlayerScript.reset_pouch()
			_skip_title = false
			get_tree().paused = false
			get_tree().reload_current_scene()


# 실제 게임 시작. want_continue 면 세이브 파일을 읽고, 아니면(또는 읽지 못하면) 처음부터
func _start_game(want_continue: bool) -> void:
	PlayerScript.SUBS.clear()
	PlayerScript.HEARTS = PlayerScript.HEART_START
	PlayerScript.reset_pouch()   # 물약 주머니, 생명/마나의 결정
	var continued := false
	if want_continue:
		continued = _read_save_file()
	var p1 = _spawn_player(1)
	_shard_label.text = "Shadow Shards  %d / %d" % [_shards, SHARD_TOTAL]
	if continued:
		_apply_p1_save(p1)
		_load_room(_save_room_id, "P")
		_place_players(_save_pos)
		var alive: Array = _alive()
		if alive.size() > 0:
			_update_camera(alive)
		cam.reset_smoothing()
		_refresh_status()
		_show_message("Save loaded   (F9 twice: new game)")
		return
	_load_room(START_ROOM, "P")
	_save_room_id = START_ROOM
	_save_pos = players[0].global_position
	_begin_game()


func add_gold(n: int) -> void:
	gold = maxi(gold + n, 0)
	_update_res_hud()


func _begin_game() -> void:
	await get_tree().process_frame
	await _say(PROLOGUE)
	await _room_intro()


# ---------------------------------------------------------------- 대화
func _say(lines: Array) -> void:
	if lines.is_empty():
		return
	_dialogue.start(lines)
	await _dialogue.finished


# 방에 처음 들어왔을 때의 대화와 동료 합류
func _room_intro() -> void:
	if room == null or _seen.has(current_room_id):
		return
	_seen[current_room_id] = true
	if not room.intro.is_empty():
		await _say(room.intro)
	if room.unlock_char != "":
		_unlock_char(room.unlock_char)


# ---------------------------------------------------------------- 캐릭터 / 플레이어 관리
func _actives() -> Array:
	var out: Array = []
	for p in players:
		if p != null:
			out.append(p)
	return out


func _alive() -> Array:
	var out: Array = []
	for p in players:
		if p != null and not p.is_down:
			out.append(p)
	return out


func _party_level() -> int:
	var best := 1
	for p in _actives():
		best = maxi(best, p.level)
	return best


func _tag(slot: int) -> String:
	return "P%d: " % slot if _actives().size() > 1 else ""


func _unlock_char(id: String) -> void:
	if _unlocked.has(id):
		return
	_unlocked.append(id)
	var cname: String = PlayerScript.CHARS[id]["name"]
	_show_message("%s joined the party!   (Q / LB: switch character)" % cname)
	_refresh_status()


# 다른 플레이어가 쓰고 있지 않은 캐릭터를 고른다 (없으면 첫 번째 캐릭터)
func _free_char(exclude) -> String:
	var used: Array = []
	for p in _actives():
		if p != exclude:
			used.append(p.char_id)
	for id in ROSTER:
		if _unlocked.has(id) and not used.has(id):
			return id
	return _unlocked[0]


func _switch_char(p) -> void:
	var used: Array = []
	for q in _actives():
		if q != p:
			used.append(q.char_id)
	var start: int = ROSTER.find(p.char_id)
	for i in range(1, ROSTER.size()):
		var id: String = ROSTER[(start + i) % ROSTER.size()]
		if _unlocked.has(id) and not used.has(id):
			p.set_character(id)
			_set_name(p)
			_show_message("%s%s" % [_tag(p.player_id), p.char_name()])
			_refresh_status()
			return
	_show_message("No other character available")


func _set_name(p) -> void:
	var slot: int = p.player_id
	if slot == 1:
		_name_label1.text = p.char_name()
		_name_label1.modulate = p.body_color
	else:
		_huds[slot]["name"].text = "P%d  %s" % [slot, p.char_name()]
		_huds[slot]["name"].modulate = p.body_color


func _spawn_player(slot: int) -> Node:
	var p = PlayerScript.new()
	p.player_id = slot
	p.char_id = _free_char(null)
	# 늦게 합류해도 파티의 레벨과 얻은 능력에 맞춘다
	p.level = _party_level()
	p.abilities = _party_abilities.duplicate()
	p.hp_changed.connect(_on_hp_changed.bind(slot))
	p.mp_changed.connect(_on_mp_changed.bind(slot))
	p.combo_changed.connect(_on_combo_changed.bind(slot))
	p.xp_changed.connect(_on_xp_changed.bind(slot))
	p.level_up.connect(_on_level_up.bind(slot))
	p.stats_changed.connect(_refresh_status)
	p.died.connect(_on_player_died.bind(slot))
	p.notice.connect(func(t: String) -> void: _show_message(_tag(slot) + t))   # 물약을 마셨다 등

	var start := Vector2(200, 540)
	if room != null:
		var alive: Array = _alive()
		if alive.size() > 0:
			start = alive[0].global_position + Vector2(0, -10)
		else:
			start = room.get_entry("P")
	p.position = start
	add_child(p)
	players[slot - 1] = p
	if slot > 1:
		_huds[slot]["root"].visible = true
	_set_name(p)
	_refresh_status()
	return p


func _try_join(slot: int) -> void:
	if slot < 2 or slot > MAX_PLAYERS or players[slot - 1] != null:
		return
	if _transitioning or room == null or _alive().is_empty():
		return
	var p = _spawn_player(slot)
	_show_message("P%d joined as %s  (Lv %d)" % [slot, p.char_name(), p.level])


func _leave(slot: int) -> void:
	if slot < 2 or slot > MAX_PLAYERS:
		return
	var p = players[slot - 1]
	if p == null:
		return
	p.queue_free()
	players[slot - 1] = null
	_huds[slot]["root"].visible = false
	_show_message("P%d left" % slot)
	_refresh_status()
	if _alive().is_empty() and not _actives().is_empty():
		_party_wipe()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			_open_map()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_I:
			_open_inventory(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_BRACKETLEFT:
			_open_inventory(2)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F9:
			_request_new_game()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_open_pause()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			_status_panel.visible = not _status_panel.visible
			if _status_panel.visible:
				_refresh_status()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_try_join(2)   # 2번: 키보드 오른쪽 영역(방향키)
		elif event.keycode == KEY_BACKSPACE:
			_leave(2)
	elif event is InputEventJoypadButton and event.pressed:
		var slot: int = event.device + 1  # 패드 1번 = 2번 플레이어 ...
		if event.button_index == JOY_BUTTON_BACK and slot == 1:
			_open_pause()   # 1번 패드의 Back = 일시정지 메뉴 (2번 이후 패드의 Back 은 나가기)
		elif event.button_index == JOY_BUTTON_START and players[slot - 1] != null:
			_open_map()
		elif event.button_index == JOY_BUTTON_RIGHT_STICK and players[slot - 1] != null:
			_open_inventory(slot)
		elif slot >= 2 and slot <= MAX_PLAYERS:
			if event.button_index == JOY_BUTTON_BACK:
				_leave(slot)
			elif players[slot - 1] == null:
				_try_join(slot)


# ---------------------------------------------------------------- 매 프레임
func _physics_process(_delta: float) -> void:
	if room != null:
		_play_time += _delta   # 메뉴/대화로 멈춰 있는 동안은 세지 않는다
		if _boss_clock_on:
			_boss_clock += _delta   # 보스전 시간 (타임어택 기록)
	if _transitioning or room == null:
		return
	var alive: Array = _alive()
	if alive.is_empty():
		return

	_update_camera(alive)
	_constrain_players(alive)
	_update_res_hud()   # 서브웨폰을 던지면 하트가 줄어든다

	# 캐릭터 교체
	for p in alive:
		if p.wants_switch():
			_switch_char(p)

	# 방 가장자리: 한 명이라도 출구에 닿으면 모두 함께 이동한다
	for p in alive:
		var px: float = p.global_position.x
		if px > room.width_px - 6.0 and room.exits.has("right"):
			_go(room.exits["right"], "l")
			return
		if px < 6.0 and room.exits.has("left"):
			_go(room.exits["left"], "r")
			return

	# 구덩이에 떨어지면 방 입구로 돌아온다
	for p in alive:
		if p.global_position.y > room.height_px + 40.0:
			_on_player_fell(p)
			if _transitioning:
				return

	# 세이브 지점 근처에서 상호작용 키
	var near_any := false
	for p in alive:
		var spk = _sub_pickup_near(p)
		if spk != null:
			# 바닥의 서브웨폰: 닿기만 해서는 안 바뀌고, 상호작용 키로 골라 줍는다 (들던 것은 그 자리에 떨어진다)
			near_any = true
			var cur_sid: String = PlayerScript.sub_of(String(p.char_id))
			if cur_sid == String(spk.id):
				_prompt_label.text = "%s (already equipped)" % _sub_label(String(spk.id))
			elif cur_sid == "":
				_prompt_label.text = "Press E (Enter / RB) to take %s" % _sub_label(String(spk.id))
			else:
				_prompt_label.text = "Press E (Enter / RB) to swap %s -> %s" % [_sub_label(cur_sid), _sub_label(String(spk.id))]
			if p.wants_interact() and cur_sid != String(spk.id):
				_take_sub(p, spk)
				break
			continue
		var sp := _save_stand_near(p)
		if sp != Vector2.INF:
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) to save"
			if p.wants_interact():
				_save_game(sp)
				break
		elif _warp_stand_near(p) != Vector2.INF:
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) to warp"
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_open_warp_menu()
				break
		elif _shop_near(p):
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) to shop"
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_open_shop(p)
				break
		else:
			var dg := _door_near(p)
			if dg != "":
				near_any = true
				_prompt_label.text = "Press E (Enter / RB) to enter the door"
				if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
					_use_door(dg)
					break
	_prompt_label.visible = near_any


func _update_camera(alive: Array) -> void:
	var sum := Vector2.ZERO
	for p in alive:
		sum += p.global_position
	cam.global_position = sum / float(alive.size())


# 둘 이상일 때는 화면 밖으로 혼자 멀리 가지 못하게 화면 안으로 붙잡아 둔다
func _constrain_players(alive: Array) -> void:
	if alive.size() < 2:
		return
	var c := cam.get_screen_center_position()
	var half := get_viewport_rect().size * 0.5 / cam.zoom
	var left := c.x - half.x
	var right := c.x + half.x
	for p in alive:
		var gp: Vector2 = p.global_position
		var v: Vector2 = p.velocity
		if gp.x < left:
			gp.x = left
			v.x = maxf(v.x, 0.0)
		elif gp.x > right:
			gp.x = right
			v.x = minf(v.x, 0.0)
		else:
			continue
		p.global_position = gp
		p.velocity = v


# ---------------------------------------------------------------- 방 불러오기
func _load_room(id: String, entry: String) -> void:
	if room != null:
		remove_child(room)
		room.queue_free()

	current_room_id = id
	_boss_clock_on = false
	# 보스 재도전: 재도전 방이면 쓰러뜨린 보스도 다시 나온다. 다른 방으로 걸어 나가면 재도전은 끝
	var rematch_here: bool = not _rematch.is_empty() and String(_rematch.get("room", "")) == id
	if not _rematch.is_empty() and not rematch_here:
		_rematch.clear()
	var cleared_now: bool = bool(_cleared.get(id, false)) and not rematch_here
	room = RoomScript.new()
	room.setup(id, RoomsData.ROOMS[id], cleared_now)
	room.broken_keys = _broken            # 같은 사전을 공유해서 부순 벽이 기억된다
	room.abilities = _party_abilities     # 능력이 있으면 마법 봉인/잠긴 문이 열린다
	room.prop_broken.connect(_on_prop_broken)   # 횃불/촛대/통/나무 상자 -> 하트·골드
	room.sub_taken = _collected.has(id + ":sub")   # 이 방의 서브웨폰을 이미 주웠으면 금빛 횃불을 보통 횃불로
	add_child(room)
	move_child(room, 0)  # 맨 뒤에 그려지도록

	for entry_data in room.enemy_spawns:
		_spawn_enemy(entry_data)
	_boss_root.visible = false
	if _boss_cutin != null and is_instance_valid(_boss_cutin):
		_boss_cutin.queue_free()   # 컷인 도중 방을 떠나면 (쓰러짐 등) 지운다
	_boss_cutin = null
	if room.boss_id != "" and not cleared_now:
		_spawn_boss(room.boss_spawn)
	# 쓰러뜨린 보스의 보상을 아직 못 먹었다면 다시 놓아 둔다
	if room.boss_id != "" and cleared_now and not _collected.has(id + ":boss_drop"):
		var drop: String = BossScript.BOSSES[room.boss_id]["drop"]
		if drop != "":
			_spawn_pickup("item", drop, room.boss_spawn + Vector2(0, -10), id + ":boss_drop")
	for sp in room.pickup_spawns:
		if not _collected.has(sp["key"]):
			_spawn_pickup(sp["kind"], sp["id"], sp["pos"], sp["key"])

	_place_players(room.get_entry(entry))

	# 카메라는 방 밖을 비추지 않는다
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(room.width_px)
	cam.limit_bottom = int(room.height_px)
	var alive: Array = _alive()
	if alive.size() > 0:
		_update_camera(alive)
	cam.reset_smoothing()

	_room_label.text = room.display_name
	_visited[id] = true
	# 배경 음악: 아직 안 쓰러뜨린 보스 방은 조용히(긴장감), 그 밖에는 구역/휴식처 곡
	if room.boss_id != "" and not cleared_now:
		RoomScript.bgm("", 2.0)
	else:
		RoomScript.bgm(RoomScript.bgm_for_room(RoomsData.ROOMS[id]))
	if room.warp_stands.size() > 0 and not _warps.has(id):
		_warps.append(id)
		_show_message("Warp Room registered")
	_place_merchant()


# 살아 있는 플레이어들을 입구 근처에 나란히 세운다
func _place_players(pos: Vector2) -> void:
	_entry_pos = pos
	var alive: Array = _alive()
	var n := alive.size()
	for i in range(n):
		var p = alive[i]
		p.global_position = pos + Vector2((float(i) - float(n - 1) / 2.0) * 28.0, 0.0)
		p.velocity = Vector2.ZERO


func _spawn_enemy(data: Dictionary) -> void:
	var enemy = EnemyScript.new()
	enemy.position = data["pos"]
	enemy.variant = data["variant"]
	enemy.elite = bool(data["elite"])
	enemy.zone = room.zone
	# 인원이 많을수록 적 체력이 늘어난다
	var extra := float(maxi(_actives().size() - 1, 0))
	enemy.hp_scale = 1.0 + ENEMY_HP_PER_EXTRA * extra
	enemy.killed.connect(_on_enemy_killed)
	enemy.killed.connect(_on_enemy_unique_drop.bind(String(data["variant"]), bool(data["elite"])))   # 몬스터 고유 전리품
	room.add_child(enemy)


func _spawn_boss(pos: Vector2) -> void:
	var boss = BossScript.new()
	boss.boss_id = room.boss_id
	boss.zone = room.zone   # 구역이 깊을수록 기술 피해가 세진다
	boss.position = pos
	var extra := float(maxi(_actives().size() - 1, 0))
	boss.hp_scale = 1.0 + BOSS_HP_PER_EXTRA * extra
	boss.fight_started.connect(_on_boss_fight_started)
	boss.defeated.connect(_on_boss_defeated)
	boss.hp_changed.connect(_on_boss_hp_changed)
	boss.summon.connect(_on_boss_summon)
	boss.phase_changed.connect(_on_boss_phase_changed)
	room.add_child(boss)


func _on_boss_fight_started() -> void:
	_boss_clock = 0.0   # 타임어택: 보스가 깨어날 때부터 잰다 (등장 연출 시간은 뺀다)
	_boss_clock_on = true
	var bname: String = BossScript.BOSSES[room.boss_id]["name"]
	room.set_gate("left", true)  # 전투 중에는 들어온 문이 닫힌다
	_boss_bar["label"].text = bname
	_boss_bar["phase"].text = ""
	_boss_bar["fill"].color = Color(0.7, 0.2, 0.25)
	_place_boss_ticks(BossScript.BOSSES[room.boss_id]["phases"])
	_prompt_label.visible = false
	var boss_song: String = "boss_" + String(room.boss_id)   # 보스마다 전용 곡 (assets/bgm/boss_<id>.ogg)
	if not ResourceLoader.exists(RoomScript.BGM_DIR + boss_song + ".ogg"):
		boss_song = "boss"   # 전용 곡이 없으면 공용 보스 곡 (문지기 기사)
	RoomScript.bgm(boss_song, 0.4)
	_shake_camera(6.0, 0.6)   # 포효
	_play_boss_cutin(bname, String(BOSS_TITLES.get(room.boss_id, "")))


# 보스 등장 컷인: 위아래 검은 띠가 내려오고, 붉은 띠 위로 이름이 미끄러져 들어온다.
# 보스는 이 동안(boss.gd INTRO_TIME) 가만히 있고 피해를 받지 않는다. 끝나면 체력 바가 차오르며 나타난다
func _play_boss_cutin(bname: String, title: String) -> void:
	if _boss_cutin != null and is_instance_valid(_boss_cutin):
		_boss_cutin.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	_boss_cutin = layer
	var vs := get_viewport().get_visible_rect().size

	var top := ColorRect.new()
	top.color = Color(0, 0, 0, 0.92)
	top.size = Vector2(vs.x, 70.0)
	top.position = Vector2(0, -70.0)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top)
	var bottom := ColorRect.new()
	bottom.color = Color(0, 0, 0, 0.92)
	bottom.size = Vector2(vs.x, 70.0)
	bottom.position = Vector2(0, vs.y)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bottom)

	# 이름이 놓이는 띠
	var band := Control.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.position = Vector2(vs.x, vs.y * 0.5 - 60.0)
	band.modulate = Color(1, 1, 1, 0)
	layer.add_child(band)
	var band_bg := ColorRect.new()
	band_bg.color = Color(0.08, 0.0, 0.03, 0.78)
	band_bg.size = Vector2(vs.x, 120.0)
	band_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(band_bg)
	for ly in [0.0, 116.0]:
		var line := ColorRect.new()
		line.color = Color(0.75, 0.12, 0.15)
		line.position = Vector2(0, ly)
		line.size = Vector2(vs.x, 4.0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_child(line)
	var sub := Label.new()
	sub.text = title
	sub.add_theme_font_override("font", _font)
	sub.add_theme_font_size_override("font_size", 20)
	sub.modulate = Color(0.95, 0.6, 0.6)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, 14.0)
	sub.size = Vector2(vs.x, 28.0)
	band.add_child(sub)
	var big := Label.new()
	big.text = bname.to_upper()
	big.add_theme_font_override("font", _font)
	big.add_theme_font_size_override("font_size", 46)
	big.add_theme_color_override("font_outline_color", Color(0.3, 0.0, 0.05))
	big.add_theme_constant_override("outline_size", 8)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.position = Vector2(0, 44.0)
	big.size = Vector2(vs.x, 60.0)
	band.add_child(big)

	var tw := layer.create_tween()
	tw.set_parallel(true)
	tw.tween_property(top, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bottom, "position:y", vs.y - 70.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(band, "position:x", 0.0, 0.4).set_delay(0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(band, "modulate:a", 1.0, 0.25).set_delay(0.25)
	tw.chain().tween_interval(1.25)
	tw.chain().tween_property(band, "position:x", -vs.x * 0.35, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(band, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(top, "position:y", -70.0, 0.4)
	tw.parallel().tween_property(bottom, "position:y", vs.y, 0.4)
	tw.chain().tween_callback(_show_boss_bar)
	tw.chain().tween_callback(layer.queue_free)


# 컷인이 끝나면 아래쪽 보스 체력 바가 빈 칸에서 가득 차오르며 나타난다
func _show_boss_bar() -> void:
	if room == null or room.boss_id == "" or _cleared.get(current_room_id, false):
		return
	_boss_root.visible = true
	_boss_root.modulate.a = 0.0
	var full: float = _boss_bar["fill"].size.x
	_boss_bar["fill"].size.x = 0.0
	_boss_bar["trail"].size.x = 0.0
	_boss_fill_tw = _boss_root.create_tween()
	_boss_fill_tw.set_parallel(true)
	_boss_fill_tw.tween_property(_boss_root, "modulate:a", 1.0, 0.25)
	_boss_fill_tw.tween_property(_boss_bar["fill"], "size:x", full, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_boss_fill_tw.tween_property(_boss_bar["trail"], "size:x", full, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# 페이즈 표시 눈금 (체력 바에서 다음 페이즈가 시작되는 자리)
func _place_boss_ticks(phases: Array) -> void:
	for t in _boss_bar["ticks"]:
		t.queue_free()
	_boss_bar["ticks"] = []
	for th in phases:
		var tick := ColorRect.new()
		tick.color = Color(1.0, 0.85, 0.5, 0.9)
		tick.position = Vector2(BOSS_BAR_W * float(th) - 1.0, -3.0)
		tick.size = Vector2(3.0, 22.0)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_boss_bar["bg"].add_child(tick)
		_boss_bar["ticks"].append(tick)


# 보스가 분노해 다음 페이즈로 넘어갔다: 화면이 흔들리고 붉게 번쩍이며 체력 바 색이 바뀐다
func _on_boss_phase_changed(new_phase: int) -> void:
	_shake_camera(12.0, 0.8)
	_boss_bar["fill"].color = Color(0.95, 0.15, 0.2) if new_phase == 2 else Color(0.75, 0.15, 0.85)
	_boss_bar["phase"].text = "PHASE %d" % new_phase
	var flash := ColorRect.new()
	flash.color = Color(0.9, 0.05, 0.1, 0.35)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_root.get_parent().add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.6)
	tw.tween_callback(flash.queue_free)


# 화면 흔들림: strength(픽셀)에서 0으로 줄어든다
func _shake_camera(strength: float, duration: float) -> void:
	if cam == null:
		return
	var tw := create_tween()
	tw.tween_method(_shake_step, strength, 0.0, duration)


func _shake_step(amount: float) -> void:
	if cam != null:
		cam.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))


func _on_boss_defeated(pos: Vector2) -> void:
	_boss_clock_on = false
	var fight_time: float = maxf(_boss_clock - BossScript.INTRO_TIME, 0.0)
	var record_msg: String = _record_boss_time(room.boss_id, fight_time)
	if not _rematch.is_empty():
		_rematch_defeated(pos, fight_time, record_msg)
		return
	_cleared[current_room_id] = true
	var boss_id: String = room.boss_id
	var cfg: Dictionary = BossScript.BOSSES[boss_id]
	room.set_gate("left", false)
	room.set_gate("right", false)
	_boss_root.visible = false
	_transitioning = true   # 연출이 끝날 때까지 방 이동/세이브를 막는다
	RoomScript.bgm("", 1.2)   # 보스 곡을 끄고 잠깐 조용히

	for p in _actives():
		p.gain_xp(int(cfg["xp"]))
		if p.is_down:
			p.revive_at(pos, 1.0)  # 보스를 쓰러뜨리면 쓰러진 동료도 일어난다
		else:
			p.restore_full()
	var drop: String = cfg["drop"]
	if drop != "":
		_spawn_pickup("item", drop, pos + Vector2(0, -10), current_room_id + ":boss_drop")
	# 보스는 큰 하트와 골드 무더기를 남긴다
	_spawn_drop("big_heart", pos + Vector2(0, -20))
	for i in range(6):
		_spawn_drop("gold", pos + Vector2(0, -20), _gold_amount(15, 30))
	_show_message("%s Defeated!   처치 시간 %s%s" % [cfg["name"], _fmt_clock(fight_time), record_msg])

	await get_tree().create_timer(1.6).timeout
	var outro: Array = RoomsData.ROOMS[current_room_id].get("outro", [])
	await _say(outro)

	var reward: String = cfg["reward"]
	if reward != "":
		_grant_ability(reward)
	if boss_id == "king":
		await _run_ending()
		return
	if current_room_id != "" and RoomsData.ROOMS.has(current_room_id):
		RoomScript.bgm(RoomScript.bgm_for_room(RoomsData.ROOMS[current_room_id]), 3.0)
	_transitioning = false


# 파티 전체가 능력을 얻는다
func _grant_ability(id: String) -> void:
	var msg := ""
	for p in _actives():
		msg = p.unlock_ability(id)
	_party_abilities[id] = true
	if room != null:
		room.set_ability_gates(_party_abilities)
	_show_message(msg)
	_refresh_status()


func _on_boss_hp_changed(current: int, maximum: int) -> void:
	var w: float = _boss_bar["width"] * float(current) / float(maxi(maximum, 1))
	if _boss_fill_tw != null and _boss_fill_tw.is_valid():
		_boss_fill_tw.kill()   # 차오르는 중에 맞으면 바로 실제 체력으로
		_boss_root.modulate.a = 1.0
	_boss_bar["fill"].size.x = w
	# 깎인 만큼은 밝은 꼬리로 잠깐 남았다가 따라 줄어든다
	if _boss_trail_tw != null and _boss_trail_tw.is_valid():
		_boss_trail_tw.kill()
	if _boss_bar["trail"].size.x < w:
		_boss_bar["trail"].size.x = w
		return
	_boss_trail_tw = _boss_root.create_tween()
	_boss_trail_tw.tween_interval(0.35)
	_boss_trail_tw.tween_property(_boss_bar["trail"], "size:x", w, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# 보스가 졸개를 소환한다 (너무 많으면 소환하지 않는다)
func _on_boss_summon(positions: Array) -> void:
	if room == null or get_tree().get_nodes_in_group("enemies").size() >= 7:
		return
	for pos in positions:
		_spawn_enemy({"pos": pos, "variant": room.enemy_variant, "elite": false})


func _on_enemy_killed(pos: Vector2, xp: int) -> void:
	var best_luck := 0
	for p in _actives():
		p.gain_xp(xp)  # 경험치는 모두에게 똑같이 들어간다
		if not p.is_down:
			best_luck = maxi(best_luck, p.luck)
	# 행운이 높을수록 아이템이 더 자주 떨어진다
	var chance := 0.15 + float(best_luck) * 0.005
	if randf() < chance:
		var party_chars: Array = []
		for pp in _actives():
			party_chars.append(pp.char_id)
		_spawn_pickup("item", PlayerScript.roll_drop(party_chars, room.zone if room != null else 1), pos + Vector2(0, -8), "")
	# 하트와 골드 (경험치가 많은 적일수록 골드가 많다)
	var r := randf()
	if r < 0.06:
		_spawn_drop("big_heart", pos)
	elif r < 0.36:
		_spawn_drop("heart", pos)
	if randf() < 0.55:
		_spawn_drop("gold", pos, _gold_amount(3, 7) + int(xp / 6.0))
	# 물약 (가끔): 회복 물약이 가장 흔하고, 깊은 구역일수록 고급 물약이 섞인다
	if randf() < POTION_DROP_CHANCE:
		_spawn_drop("potion", pos, 0, _roll_potion())


# 떨어뜨릴 물약 종류: 회복 물약 > 마나 물약 > 해독제, 3구역부터 고급 회복 물약
# 몬스터 고유 전리품: 이 몬스터 종류만 떨어뜨리는 장비 (player.gd ITEMS 의 "monster"). 정예는 훨씬 잘 나온다
func _on_enemy_unique_drop(pos: Vector2, _xp: int, variant: String, is_elite: bool) -> void:
	var uid := ""
	for k in PlayerScript.ITEMS.keys():
		if String(PlayerScript.ITEMS[k].get("monster", "")) == variant:
			uid = String(k)
			break
	if uid == "":
		return
	var best_luck := 0
	for p in _actives():
		if not p.is_down:
			best_luck = maxi(best_luck, p.luck)
	var chance: float = (PlayerScript.UNIQUE_DROP_ELITE if is_elite else PlayerScript.UNIQUE_DROP_CHANCE) + float(best_luck) * 0.0005
	if randf() < chance:
		_spawn_pickup("item", uid, pos + Vector2(10, -8), "")


func _roll_potion() -> String:
	var z: int = room.zone if room != null else 1
	var r := randf()
	if z >= 3 and r < 0.2:
		return "hi_potion"
	if r < 0.6:
		return "potion"
	if r < 0.85:
		return "ether"
	return "antidote"


# 구역이 깊을수록 골드가 많다 (1구역 x1 ... 8구역 약 x5)
# 골드 양이 구역마다 늘어나는 비율 (2026-12-13 밸런스: 0.6 -> 1.0, 상점 값을 따라가도록)
const GOLD_PER_ZONE := 1.0


func _gold_amount(lo: int, hi: int) -> int:
	var z: int = room.zone if room != null else 1
	return int(round(float(randi_range(lo, hi)) * (1.0 + GOLD_PER_ZONE * float(z - 1))))


# 하트 / 큰 하트 / 골드 / 서브웨폰을 튀어 오르게 떨어뜨린다 (바닥에 내려앉고, 서브웨폰 말고는 12초 뒤 사라짐)
func _spawn_drop(kind: String, pos: Vector2, value: int = 0, id: String = "", key: String = "") -> void:
	if room == null:
		return
	var pk := Pickup.new()
	pk.kind = kind
	pk.id = id
	pk.key = key
	pk.value = value
	pk.dropped = true
	pk.falls = true
	pk.vel = Vector2(randf_range(-110.0, 110.0), randf_range(-380.0, -260.0))
	pk.life = -1.0 if kind == "sub" else 12.0
	pk.position = pos
	pk.collected.connect(_on_pickup_collected)
	room.add_child(pk)


# 횃불·촛대·통·나무 상자가 부서졌다. 횃불/촛대는 하트가, 통/상자는 골드가 잘 나온다
func _on_prop_broken(pos: Vector2, kind: String, sub: String) -> void:
	var sub_key: String = current_room_id + ":sub"
	if sub != "" and not _collected.has(sub_key):
		_spawn_drop("sub", pos, 0, sub, sub_key)
		return
	if randf() < SUB_DROP_CHANCE:
		var all: Array = PlayerScript.SUBWEAPONS.keys()
		_spawn_drop("sub", pos, 0, String(all[randi() % all.size()]))
		return
	if randf() < PROP_POTION_CHANCE:
		_spawn_drop("potion", pos, 0, _roll_potion())
		return
	var heart_side: bool = kind == "torch" or kind == "candle"
	var r := randf()
	if r < 0.08:
		_spawn_drop("big_heart", pos)
	elif r < (0.65 if heart_side else 0.3):
		_spawn_drop("heart", pos)
	elif r < 0.92:
		_spawn_drop("gold", pos, _gold_amount(2, 6) * (1 if heart_side else 2))


func _spawn_pickup(kind: String, id: String, pos: Vector2, key: String) -> void:
	if room == null:
		return
	var pk := Pickup.new()
	pk.kind = kind
	pk.id = id
	pk.key = key
	pk.position = pos
	if kind == "item":
		pk.color = PlayerScript.slot_color(PlayerScript.ITEMS[id]["slot"])
	pk.collected.connect(_on_pickup_collected)
	room.add_child(pk)


func _on_pickup_collected(pk, who) -> void:
	var pkind: String = String(pk.kind)
	# 하트와 골드는 자주 줍기 때문에 메시지 없이 소리와 작은 반짝임만
	if pkind == "heart" or pkind == "big_heart" or pkind == "gold":
		RoomScript.fx_spawn_centered(room, "pickup", pk.global_position + Vector2(0, -14), false, 0.5)
		if pkind == "gold":
			RoomScript.sfx("pickup", 1.5, -4.0)
			add_gold(int(pk.value))
		else:
			RoomScript.sfx("heal", 1.6 if pkind == "heart" else 1.2, -6.0)
			PlayerScript.add_hearts(5 if pkind == "big_heart" else 1)
			_update_res_hud()
		return
	if pkind == "potion":
		_collect_potion(String(pk.id), who, pk.global_position)
		return
	RoomScript.fx_spawn_centered(room, "pickup", pk.global_position)   # 주울 때 반짝임 (pixelfx)
	RoomScript.sfx("chest" if pkind == "chest" else ("level_up" if pkind == "ability" or pkind == "maxup" else "pickup"))   # 효과음
	var msg := ""
	if pkind == "chest":
		for i in range(3):
			_spawn_drop("gold", pk.global_position, _gold_amount(4, 9))   # 상자에서 골드도 쏟아진다
	match pkind:
		"ability":
			_grant_ability(pk.id)
			msg = ""
		"maxup":
			# 생명/마나의 결정: 파티 모두의 최대 체력/마나가 영구히 늘어난다
			var mu: Dictionary = PlayerScript.MAX_UP.get(String(pk.id), {})
			if not mu.is_empty():
				var st: String = String(mu["stat"])
				PlayerScript.MAX_UPS[st] = int(PlayerScript.MAX_UPS.get(st, 0)) + 1
				for ap in _actives():
					ap.on_max_up(st, int(mu["amount"]))
				msg = "%s!  최대 %s +%d" % [String(mu["name"]), "체력" if st == "hp" else "마나", int(mu["amount"])]
		"shard":
			_shards += 1
			_shard_label.text = "Shadow Shards  %d / %d" % [_shards, SHARD_TOTAL]
			msg = "Shadow Shard  %d / %d" % [_shards, SHARD_TOTAL]
		_:
			msg = who.auto_equip(pk.id)
			if msg == "":
				if _bag.size() < BAG_MAX:
					_bag.append(pk.id)
					msg = "Found: %s  (bag - I key)" % PlayerScript.ITEMS[pk.id]["name"]
				else:
					msg = "Bag full - left %s behind" % PlayerScript.ITEMS[pk.id]["name"]
	if pk.key != "":
		_collected[pk.key] = true
		if String(pk.key).contains(":T") and msg != "":
			msg = "Secret found!  " + msg   # 숨겨진 상자 (가짜 벽 / 부서지는 벽 / 계단 아래)
	if msg != "":
		_show_message(_tag(who.player_id) + msg)


# 플레이어 몸에 닿아 있는 바닥 서브웨폰 (여럿이면 가장 가까운 것). 없으면 null
func _sub_pickup_near(p) -> Variant:
	var best = null
	var best_d: float = INF
	for pk in get_tree().get_nodes_in_group("sub_pickups"):
		if pk.is_queued_for_deletion() or not pk.touches(p):
			continue
		var d: float = pk.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = pk
	return best


func _sub_label(sid: String) -> String:
	return String(PlayerScript.SUBWEAPONS.get(sid, {}).get("label", sid))


# 서브웨폰을 골라 줍는다. 들고 있던 서브웨폰은 그 자리 바닥에 떨어져서 다시 바꿔 들 수 있다
func _take_sub(who, pk) -> void:
	var cid: String = String(who.char_id)
	var new_sid: String = String(pk.id)
	var old_sid: String = PlayerScript.sub_of(cid)
	var at: Vector2 = pk.global_position
	PlayerScript.SUBS[cid] = new_sid
	if String(pk.key) != "":
		_collected[pk.key] = true   # 방에 정해진 서브웨폰(금빛 횃불)은 한 번 주우면 다시 나오지 않는다
	pk.remove_from_group("sub_pickups")
	pk.queue_free()
	if old_sid != "":
		_spawn_drop("sub", at + Vector2(0, -6), 0, old_sid)
	RoomScript.fx_spawn_centered(room, "pickup", at + Vector2(0, -14))   # 주울 때 반짝임 (pixelfx)
	RoomScript.sfx("pickup")
	var sw: Dictionary = PlayerScript.SUBWEAPONS.get(new_sid, {})
	var cost: int = int(sw.get("hearts", 1))
	var msg: String = "Subweapon: %s  (%d heart%s, L / ; / RT)" % [_sub_label(new_sid), cost, "" if cost == 1 else "s"]
	if old_sid != "":
		msg += "   - dropped %s" % _sub_label(old_sid)
	_show_message(_tag(who.player_id) + msg)
	_update_res_hud()


# 물약을 주웠다: 주머니에 넣고, 가득 찼으면 그 자리에서 마신다 (마실 필요도 없으면 골드로)
func _collect_potion(pid: String, who, at: Vector2) -> void:
	if not PlayerScript.CONSUMABLES.has(pid):
		return
	RoomScript.fx_spawn_centered(room, "pickup", at + Vector2(0, -14), false, 0.5)
	RoomScript.sfx("pickup", 1.2, -2.0)
	var c: Dictionary = PlayerScript.CONSUMABLES[pid]
	if PlayerScript.pouch_add(pid):
		_show_message(_tag(who.player_id) + "%s  x%d   (R 마시기 / F 고르기)" % [String(c["name"]), PlayerScript.pouch_count(pid)])
		_update_res_hud()
	elif not who.apply_consumable(pid):
		var g: int = maxi(int(int(c["price"]) / 4.0), 5)
		add_gold(g)
		_show_message(_tag(who.player_id) + "%s 주머니가 가득 - %d G 로 바꿨습니다" % [String(c["name"]), g])


func _on_player_fell(p) -> void:
	p.take_damage(15, Vector2.ZERO)
	if _transitioning or p.is_down:
		return
	p.global_position = _entry_pos
	p.velocity = Vector2.ZERO


func _respawn_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("set_taunt") and not e.has_method("apply_stun"):
			continue  # 보스는 건드리지 않는다
		e.remove_from_group("enemies")
		e.queue_free()
	for entry_data in room.enemy_spawns:
		_spawn_enemy(entry_data)


# ---------------------------------------------------------------- 방 이동 (페이드)
func _go(next_id: String, entry: String) -> void:
	_transitioning = true
	_prompt_label.visible = false
	for p in _actives():
		p.set_physics_process(false)

	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	await tw.finished

	_load_room(next_id, entry)

	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.25)
	await tw2.finished

	await _room_intro()

	for p in _alive():
		p.set_physics_process(true)
	_transitioning = false


# ---------------------------------------------------------------- 세이브 / 쓰러짐 / 전멸
func _save_stand_near(p) -> Vector2:
	for sp in room.save_stands:
		if absf(p.global_position.x - sp.x) < 48.0 and absf(p.global_position.y - sp.y) < 60.0:
			return sp
	return Vector2.INF


func _warp_stand_near(p) -> Vector2:
	for sp in room.warp_stands:
		if absf(p.global_position.x - sp.x) < 48.0 and absf(p.global_position.y - sp.y) < 60.0:
			return sp
	return Vector2.INF


func _door_near(p) -> String:
	for d in room.door_stands.keys():
		var sp: Vector2 = room.door_stands[d]
		if absf(p.global_position.x - sp.x) < 30.0 and absf(p.global_position.y - sp.y) < 60.0:
			return String(d)
	return ""


func _use_door(dg: String) -> void:
	var info: Dictionary = room.door_dest.get(dg, {})
	if info.is_empty() or _transitioning:
		return
	_warp_block_until = Time.get_ticks_msec() + 700
	RoomScript.sfx("door")   # 효과음
	_go(String(info["to"]), "d" + String(info["at"]))


func _open_map() -> void:
	if _transitioning or room == null:
		return
	RoomScript.sfx("ui_ok")   # 효과음
	_map_view.open(_map_state())


# 지도와 미니맵이 그릴 때 쓰는 현재 상태
func _map_state() -> Dictionary:
	var frac := Vector2(0.5, 0.5)
	var alive: Array = _alive()
	if room != null and alive.size() > 0 and room.width_px > 0.0 and room.height_px > 0.0:
		var lp: Vector2 = room.to_local(alive[0].global_position)
		frac = Vector2(clampf(lp.x / room.width_px, 0.0, 1.0), clampf(lp.y / room.height_px, 0.0, 1.0))
	return {
		"rooms": RoomsData.ROOMS,
		"info": _room_info,
		"visited": _visited,
		"cleared": _cleared,
		"collected": _collected,
		"broken": _broken,
		"abilities": _party_abilities,
		"current": current_room_id,
		"frac": frac,
		"font": _font,
	}


# 방 지도 문자열을 한 번 훑어서 지도에 표시할 것들을 모아 둔다 (키 형식은 room.gd _parse 와 같다)
func _build_room_info() -> void:
	_room_info.clear()
	for rid in RoomsData.ROOMS.keys():
		var id: String = String(rid)
		var d: Dictionary = RoomsData.ROOMS[id]
		var chests: Array = d.get("chests", [])
		var secrets: Array = d.get("secrets", [])
		var items: Array = []     # 눈에 보이는 상자/조각/능력 오브
		var hidden: Array = []    # 숨겨진 상자(T)
		var breaks: Array = []    # 부서지는 벽(b)
		var gates: Array = []     # 지나가려면 필요한 능력
		var has_save := false
		var has_warp := false
		var nc := 0
		var ns := 0
		var nh := 0
		var m: Array = d.get("map", [])
		for r in range(m.size()):
			var line: String = String(m[r])
			for c in range(line.length()):
				var ch: String = line[c]
				match ch:
					"S":
						has_save = true
					"W":
						has_warp = true
					"C":
						if nc < chests.size():
							items.append("%s:C%d" % [id, nc])
						nc += 1
					"T":
						if ns < secrets.size():
							hidden.append("%s:T%d" % [id, ns])
						ns += 1
					"H":
						items.append("%s:H%d" % [id, nh])
						nh += 1
					"D":
						items.append("%s:D" % id)
					"J":
						items.append("%s:J" % id)
					"U":
						items.append("%s:U" % id)
					"V":
						items.append("%s:V" % id)
					"b", "x", "O", "R", "Y":
						breaks.append("%s:b%d_%d" % [id, c, r])   # 숨은 벽 (room.gd SECRET_WALLS)
					"Z":
						if not gates.has("dash"):
							gates.append("dash")
					"M":
						if not gates.has("seal_break"):
							gates.append("seal_break")
					"L":
						if not gates.has("key"):
							gates.append("key")
		if DJ_GATE_ROOMS.has(id) and not gates.has("double_jump"):
			gates.append("double_jump")
		for gab in ABILITY_GATE_ROOMS.keys():
			if (ABILITY_GATE_ROOMS[gab] as Array).has(id) and not gates.has(String(gab)):
				gates.append(String(gab))
		_room_info[id] = {"save": has_save, "warp": has_warp, "items": items, "hidden": hidden, "breaks": breaks, "gates": gates}


func _open_inventory(slot: int) -> void:
	if _transitioning or room == null or get_tree().paused:
		return
	var acts: Array = _actives()
	if acts.is_empty():
		return
	# 파티 캐릭터 목록 (합류한 캐릭터만) 과 레벨: 조종 중이 아닌 캐릭터는 가장 높은 레벨로 보여 준다
	var roster: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			roster.append(id)
	var top_lv := 1
	var levels := {}
	for p in acts:
		top_lv = maxi(top_lv, int(p.level))
		levels[p.char_id] = int(p.level)
	for id in roster:
		if not levels.has(id):
			levels[id] = top_lv
	var start_char: String = String(acts[0].char_id)
	if players[slot - 1] != null:
		start_char = String(players[slot - 1].char_id)
	RoomScript.sfx("ui_ok")   # 효과음
	_inv_menu.open(roster, start_char, levels, acts, _bag, BAG_MAX)


func _open_warp_menu() -> void:
	var entries: Array = []
	for id in _warps:
		var d: Dictionary = RoomsData.ROOMS[id]
		var zi: int = clampi(int(d.get("zone", 1)) - 1, 0, ZONE_NAMES.size() - 1)
		entries.append({"id": id, "label": "구역 %d   %s" % [int(d.get("zone", 1)), ZONE_NAMES[zi]]})
	if _cleared_boss_rooms().size() > 0:
		entries.append({"id": "@rematch", "label": "★ 보스 재도전  (기억의 회랑)"})
	_prompt_label.visible = false
	_warp_menu.open(entries, current_room_id)


func _on_warp_chosen(id: String) -> void:
	_warp_block_until = Time.get_ticks_msec() + 500
	if id == "@rematch":
		_open_rematch_menu()
		return
	if id == "" or id == current_room_id or _transitioning:
		return
	RoomScript.sfx("warp")   # 효과음
	_go(id, "P")


# ---------------------------------------------------------------- 보스 재도전 / 타임어택
# 워프 석상 메뉴 맨 아래 "보스 재도전"에서 연다. 쓰러뜨린 보스와 다시 싸우거나(한 명), 쓰러뜨린 보스 모두와 차례로 싸운다(연속 도전).
# 재도전은 보상 아이템/능력/엔딩 없이 경험치 절반과 골드만 준다. 이기면 출발한 방으로 돌아오고, 전멸해도 잃는 것이 없다
func _cleared_boss_rooms() -> Array:
	var out: Array = []
	for rid in RoomsData.ROOMS.keys():
		var id: String = String(rid)
		if String(RoomsData.ROOMS[id].get("boss", "")) != "" and bool(_cleared.get(id, false)):
			out.append(id)
	return out


func _open_rematch_menu() -> void:
	var rooms: Array = _cleared_boss_rooms()
	if rooms.is_empty() or _transitioning:
		return
	var entries: Array = []
	if rooms.size() >= 2:
		var rush_txt: String = _fmt_clock(_rush_best) if _rush_best > 0.0 else "-"
		entries.append({"id": "@rush", "label": "보스 연속 도전  (%d명)     최고 %s" % [rooms.size(), rush_txt]})
	for id in rooms:
		var bid: String = String(RoomsData.ROOMS[id]["boss"])
		var best: float = float(_boss_times.get(bid, 0.0))
		entries.append({"id": id, "label": "%s     최고 %s" % [String(BossScript.BOSSES[bid]["name"]), _fmt_clock(best) if best > 0.0 else "-"]})
	_prompt_label.visible = false
	_rematch_menu.open(entries, "")


func _on_rematch_chosen(id: String) -> void:
	_warp_block_until = Time.get_ticks_msec() + 500
	if id == "" or _transitioning:
		return
	var queue: Array = []
	var rush := id == "@rush"
	if rush:
		queue = _cleared_boss_rooms()
	else:
		queue = [id]
	if queue.is_empty():
		return
	var first: String = String(queue.pop_front())
	_rematch = {"room": first, "queue": queue, "return": current_room_id, "rush": rush, "total": 0.0}
	RoomScript.sfx("warp")   # 효과음
	_go(first, _rematch_entry(first))
	_show_message("보스 연속 도전 시작!" if rush else "보스 재도전")


# 보스방에 들어오던 쪽 입구 (보통 왼쪽, 막다른 보스방은 오른쪽)
func _rematch_entry(id: String) -> String:
	var ex: Dictionary = RoomsData.ROOMS[id].get("exits", {})
	return "l" if ex.has("left") else "r"


# 재도전에서 보스를 쓰러뜨렸다: 보상은 경험치 절반과 골드. 연속 도전이면 다음 보스로, 아니면 출발한 방으로
func _rematch_defeated(pos: Vector2, fight_time: float, record_msg: String) -> void:
	var cfg: Dictionary = BossScript.BOSSES[room.boss_id]
	var rush: bool = bool(_rematch.get("rush", false))
	room.set_gate("left", false)
	room.set_gate("right", false)
	_boss_root.visible = false
	_transitioning = true
	RoomScript.bgm("", 1.2)
	for p in _actives():
		p.gain_xp(int(float(cfg["xp"]) * REMATCH_XP))
		if p.is_down:
			p.revive_at(pos, 1.0)
		elif not rush:
			p.restore_full()   # 연속 도전은 보스 사이에 회복하지 않는다
	add_gold(_gold_amount(20, 40))
	_rematch["total"] = float(_rematch.get("total", 0.0)) + fight_time
	_show_message("재도전 승리: %s   %s%s" % [String(cfg["name"]), _fmt_clock(fight_time), record_msg])
	await get_tree().create_timer(2.6).timeout
	if _rematch.is_empty():
		_transitioning = false
		return
	var queue: Array = _rematch.get("queue", [])
	if rush and queue.size() > 0:
		var nxt: String = String(queue.pop_front())
		_rematch["room"] = nxt
		_go(nxt, _rematch_entry(nxt))
		return
	var back: String = String(_rematch.get("return", _save_room_id))
	var done_msg := ""
	if rush:
		var total: float = float(_rematch.get("total", 0.0))
		if _rush_best <= 0.0 or total < _rush_best:
			done_msg = "보스 연속 도전 완료!  %s   신기록!" % _fmt_clock(total)
			_rush_best = total
		else:
			done_msg = "보스 연속 도전 완료!  %s   (최고 %s)" % [_fmt_clock(total), _fmt_clock(_rush_best)]
	if not RoomsData.ROOMS.has(back):
		back = _save_room_id
	await _go(back, "P")
	_write_save_file()   # 기록을 바로 남긴다 (세이브 지점은 그대로)
	if done_msg != "":
		_show_message(done_msg)


# 보스전 기록을 남기고, 처치 메시지 뒤에 붙일 말을 돌려준다
func _record_boss_time(bid: String, t: float) -> String:
	if bid == "" or t <= 0.0:
		return ""
	var old: float = float(_boss_times.get(bid, 0.0))
	if old <= 0.0 or t < old:
		_boss_times[bid] = t
		return "   신기록!" if old > 0.0 else ""
	return "   (최고 %s)" % _fmt_clock(old)


# 초 -> "1:23.4" (보스전 기록용)
func _fmt_clock(sec: float) -> String:
	var m: int = int(sec / 60.0)
	var r: float = sec - float(m) * 60.0
	return "%d:%04.1f" % [m, r]


# 수집률: 들어가 본 방, 상자와 조각, 숨은 상자, 쓰러뜨린 보스를 모두 같은 무게로 센다
func _collection_progress() -> Dictionary:
	return MapPainter.progress(_map_state())


# ---------------------------------------------------------------- 상점 (휴식처의 떠돌이 상인)
# 휴식처(세이브 석상과 워프 석상이 있는 방)에는 두 석상 사이에 상인이 선다. 지도 문자를 따로 쓰지 않는다
func _place_merchant() -> void:
	_shop_stand = Vector2.INF
	if room == null or room.kind != "hub" or room.save_stands.is_empty() or room.warp_stands.is_empty():
		return
	var s: Vector2 = room.save_stands[0]
	var w: Vector2 = room.warp_stands[0]
	var x: float = (s.x + w.x) * 0.5
	# 문과 겹치면 문에서 조금 떨어뜨린다
	for d in room.door_stands.keys():
		var dp: Vector2 = room.door_stands[d]
		if absf(dp.y - s.y) < 40.0 and absf(dp.x - x) < 72.0:
			x = dp.x + (72.0 if x >= dp.x else -72.0)
	_shop_stand = Vector2(x, s.y)
	var m := Merchant.new()
	m.position = Vector2(x, s.y + 28.0)   # 발밑(바닥 높이)
	room.add_child(m)


func _shop_near(p) -> bool:
	if _shop_stand == Vector2.INF:
		return false
	return absf(p.global_position.x - _shop_stand.x) < 40.0 and absf(p.global_position.y - _shop_stand.y) < 60.0


# 휴식처 구역이 깊을수록 더 좋은 장비를 판다. 파티가 쓸 수 없는 장비는 늘어놓지 않는다
# 목록: 소모품(어디서나) -> 이 구역 한정 상품(ITEMS 의 shop_zone, ★) -> 공통 장비
func _shop_stock() -> Array:
	var zone: int = int(RoomsData.ROOMS[current_room_id].get("zone", 1))
	var cap: float = ShopMenu.SCORE_CAP_BASE + ShopMenu.SCORE_CAP_PER_ZONE * float(zone - 1)
	var party: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			party.append(id)
	var groups := {}   # 무리(부위 + 무기/재질 종류) -> 고른 아이템 목록
	for k in PlayerScript.ITEMS.keys():
		var id: String = String(k)
		var it: Dictionary = PlayerScript.ITEMS[id]
		if int(it.get("drop", 0)) <= 0 or PlayerScript.item_score(id) > cap:
			continue
		if it.has("zone_min"):   # 후반 전리품은 적에게서만 얻는다
			continue
		if not PlayerScript.usable_by_any(party, id):
			continue
		var g: String = String(it["slot"]) + ":" + String(it.get("wtype", it.get("atype", "")))
		if not groups.has(g):
			groups[g] = []
		groups[g].append(id)
	var out: Array = []
	for g in groups.keys():
		var arr: Array = groups[g]
		arr.sort_custom(func(a, b): return PlayerScript.item_score(String(a)) > PlayerScript.item_score(String(b)))
		# 무리마다 가장 좋은 것 1개 (반지/귀걸이는 2개)
		var slot: String = String(PlayerScript.ITEMS[String(arr[0])]["slot"])
		var take: int = 2 if slot == "ring" or slot == "earring" else 1
		for i in range(mini(take, arr.size())):
			out.append(String(arr[i]))
	out.sort_custom(_shop_sort_less)
	# 이 구역 한정 상품 (다른 휴식처에서는 팔지 않는다)
	var local: Array = []
	for k in PlayerScript.ITEMS.keys():
		var lid: String = String(k)
		if int(PlayerScript.ITEMS[lid].get("shop_zone", 0)) == zone and PlayerScript.usable_by_any(party, lid):
			local.append(lid)
	local.sort_custom(_shop_sort_less)
	out = local + out
	# 맨 위에 소모품 ("use:" 로 시작하는 번호. 사면 가방이 아니라 물약 주머니로 들어간다)
	var uses: Array = []
	for cid in PlayerScript.POUCH_ORDER:
		uses.append("use:" + String(cid))
	return uses + out


func _shop_sort_less(a, b) -> bool:
	var sa: int = InvMenu.SLOT_ORDER.find(String(PlayerScript.ITEMS[a]["slot"]))
	var sb: int = InvMenu.SLOT_ORDER.find(String(PlayerScript.ITEMS[b]["slot"]))
	if sa != sb:
		return sa < sb
	return PlayerScript.item_score(String(a)) < PlayerScript.item_score(String(b))


func _open_shop(p) -> void:
	if _transitioning or room == null or get_tree().paused:
		return
	var roster: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			roster.append(id)
	var top_lv := 1
	var levels := {}
	for a in _actives():
		top_lv = maxi(top_lv, int(a.level))
		levels[a.char_id] = int(a.level)
	for id in roster:
		if not levels.has(id):
			levels[id] = top_lv
	_prompt_label.visible = false
	RoomScript.sfx("ui_ok")   # 효과음
	_shop_menu.open(self, _shop_stock(), roster, String(p.char_id), levels, _actives(), _bag, BAG_MAX)


func _on_shop_closed() -> void:
	_warp_block_until = Time.get_ticks_msec() + 500


func _save_game(sp: Vector2) -> void:
	_save_room_id = current_room_id
	_save_pos = sp
	for p in _actives():
		if p.is_down:
			p.revive_at(sp, 1.0)  # 쉬면 쓰러진 동료도 일어난다
		else:
			p.restore_full()
	_respawn_enemies()  # 쉬면 적이 다시 나타난다
	RoomScript.sfx("save")   # 효과음
	if _write_save_file():
		_show_message("Game Saved  (HP restored)")


# ---------------------------------------------------------------- 파일 세이브 / 로드
# 저장하는 것: 세이브 지점(방, 위치), 1번 플레이어 캐릭터/레벨/경험치, 캐릭터별 장비, 가방,
# 합류한 동료, 능력, 그림자 조각, 들어가 본 방, 찾은 워프 룸, 먹은 상자, 부순 벽, 쓰러뜨린 보스, 본 대화
func _write_save_file() -> bool:
	var gear := {}
	for cid in PlayerScript.GEAR.keys():
		gear[cid] = PlayerScript.GEAR[cid].duplicate()
	var p1 = players[0]
	var p1_char := "arden"
	var p1_level := 1
	var p1_xp := 0
	if p1 != null:
		p1_char = String(p1.char_id)
		p1_level = int(p1.level)
		p1_xp = int(p1.xp)
	var data := {
		"version": SAVE_VERSION,
		"room": _save_room_id,
		"pos": [_save_pos.x, _save_pos.y],
		"p1": {"char": p1_char, "level": p1_level, "xp": p1_xp},
		"gear": gear,
		"bag": _bag.duplicate(),
		"unlocked": _unlocked.duplicate(),
		"abilities": _party_abilities.duplicate(),
		"shards": _shards,
		"visited": _visited.duplicate(),
		"warps": _warps.duplicate(),
		"collected": _collected.duplicate(),
		"broken": _broken.duplicate(),
		"cleared": _cleared.duplicate(),
		"seen": _seen.duplicate(),
		"gold": gold,
		"hearts": PlayerScript.HEARTS,
		"subs": PlayerScript.SUBS.duplicate(),
		"pouch": PlayerScript.POUCH.duplicate(),
		"max_ups": PlayerScript.MAX_UPS.duplicate(),
		"play_time": _play_time,
		"boss_times": _boss_times.duplicate(),
		"rush_best": _rush_best,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		_show_message("Save FAILED  (%s)" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


# 세이브 파일이 있으면 읽어서 진행 상황을 되돌린다. 없거나 깨졌으면 false (새 게임)
func _read_save_file() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file is broken, starting a new game: " + SAVE_PATH)
		return false
	var d: Dictionary = parsed
	var rid: String = String(d.get("room", START_ROOM))
	if not RoomsData.ROOMS.has(rid):
		push_warning("Save room not found, starting a new game: " + rid)
		return false
	_save_room_id = rid
	_save_pos = Vector2.ZERO
	var pa = d.get("pos", [])
	if pa is Array and pa.size() >= 2:
		_save_pos = Vector2(float(pa[0]), float(pa[1]))

	var p1d = d.get("p1", {})
	if p1d is Dictionary:
		_loaded_p1 = p1d

	# 캐릭터별 장비 (없어진 아이템 번호는 빈칸으로)
	var gd = d.get("gear", {})
	if gd is Dictionary:
		for cid in gd.keys():
			if not PlayerScript.CHARS.has(String(cid)) or not (gd[cid] is Dictionary):
				continue
			var src: Dictionary = gd[cid]
			var slots: Dictionary = PlayerScript.gear_of(String(cid))
			for k in PlayerScript.EQUIP_KEYS:
				if not src.has(k):
					continue
				var item: String = String(src[k])
				if item == "" or PlayerScript.ITEMS.has(item):
					slots[k] = item

	_bag.clear()
	var bd = d.get("bag", [])
	if bd is Array:
		for item in bd:
			if PlayerScript.ITEMS.has(String(item)) and _bag.size() < BAG_MAX:
				_bag.append(String(item))

	var ud = d.get("unlocked", [])
	if ud is Array:
		_unlocked.clear()
		for id in ROSTER:
			if ud.has(id):
				_unlocked.append(id)
		if _unlocked.is_empty():
			_unlocked.append("arden")

	var ad = d.get("abilities", {})
	if ad is Dictionary:
		for k in _party_abilities.keys():
			_party_abilities[k] = bool(ad.get(k, false))

	_shards = clampi(int(d.get("shards", 0)), 0, SHARD_TOTAL)
	gold = maxi(int(d.get("gold", 0)), 0)
	_visited = _true_set(d.get("visited", {}))
	_collected = _true_set(d.get("collected", {}))
	_broken = _true_set(d.get("broken", {}))
	_cleared = _true_set(d.get("cleared", {}))
	_seen = _true_set(d.get("seen", {}))
	PlayerScript.HEARTS = clampi(int(d.get("hearts", PlayerScript.HEART_START)), 0, PlayerScript.HEART_MAX)
	PlayerScript.SUBS.clear()
	var sd = d.get("subs", {})
	if sd is Dictionary:
		for cid in sd.keys():
			var sid: String = String(sd[cid])
			if PlayerScript.CHARS.has(String(cid)) and PlayerScript.SUBWEAPONS.has(sid):
				PlayerScript.SUBS[String(cid)] = sid
	_play_time = maxf(float(d.get("play_time", 0.0)), 0.0)
	_boss_times.clear()
	var btd = d.get("boss_times", {})
	if btd is Dictionary:
		for k in btd.keys():
			if BossScript.BOSSES.has(String(k)) and float(btd[k]) > 0.0:
				_boss_times[String(k)] = float(btd[k])
	_rush_best = maxf(float(d.get("rush_best", 0.0)), 0.0)
	# 물약 주머니와 생명/마나의 결정 (옛 세이브에는 없다: 시작 물약 그대로)
	var pd = d.get("pouch", null)
	if pd is Dictionary:
		PlayerScript.POUCH.clear()
		for k in pd.keys():
			var cid: String = String(k)
			if PlayerScript.CONSUMABLES.has(cid):
				PlayerScript.POUCH[cid] = clampi(int(pd[k]), 0, int(PlayerScript.CONSUMABLES[cid]["max"]))
	var md = d.get("max_ups", {})
	if md is Dictionary:
		PlayerScript.MAX_UPS = {"hp": maxi(int(md.get("hp", 0)), 0), "mp": maxi(int(md.get("mp", 0)), 0)}

	_warps.clear()
	var wd = d.get("warps", [])
	if wd is Array:
		for id in wd:
			var wid: String = String(id)
			if RoomsData.ROOMS.has(wid) and not _warps.has(wid):
				_warps.append(wid)
	return true


# 저장해 둔 "키: true" 사전을 다시 만든다
func _true_set(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v.keys():
			if bool(v[k]):
				out[String(k)] = true
	return out


# 1번 플레이어의 캐릭터/레벨/경험치를 되돌린다 (체력과 마나는 가득)
func _apply_p1_save(p) -> void:
	var lv: int = clampi(int(_loaded_p1.get("level", 1)), 1, PlayerScript.MAX_LEVEL)
	p.level = lv
	p.xp = maxi(int(_loaded_p1.get("xp", 0)), 0)
	var cid: String = String(_loaded_p1.get("char", "arden"))
	if PlayerScript.CHARS.has(cid) and _unlocked.has(cid):
		p.set_character(cid)
	p.recalc_stats()
	p.restore_full()
	p._emit_xp()
	_set_name(p)


# F9 두 번: 세이브 파일을 지우고 처음부터
func _request_new_game() -> void:
	var now: int = Time.get_ticks_msec()
	if now > _new_game_confirm_until:
		_new_game_confirm_until = now + 3000
		_show_message("Press F9 again to ERASE the save and start a new game")
		return
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	PlayerScript.GEAR.clear()
	PlayerScript.SUBS.clear()
	PlayerScript.HEARTS = PlayerScript.HEART_START
	PlayerScript.reset_pouch()   # 물약 주머니, 생명/마나의 결정
	_skip_title = true   # 다시 불러온 뒤 타이틀 없이 바로 새 게임
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_player_died(slot: int) -> void:
	var p = players[slot - 1]
	if p == null:
		return
	p.down()
	if _alive().is_empty():
		_party_wipe()
	else:
		_revive_later(slot)


# 동료가 살아 있으면 잠시 뒤 그 옆에서 절반 체력으로 되살아난다
func _revive_later(slot: int) -> void:
	await get_tree().create_timer(REVIVE_TIME).timeout
	while _transitioning:
		await get_tree().process_frame
	var p = players[slot - 1]
	if p == null or not p.is_down:
		return
	var alive: Array = _alive()
	if alive.is_empty():
		return
	p.revive_at(alive[0].global_position + Vector2(0, -10), 0.5)
	_show_message("P%d revived" % slot)


# 모두 쓰러지면 마지막 세이브 지점에서 다시 시작한다
func _party_wipe() -> void:
	if _transitioning:
		return
	_transitioning = true
	_boss_clock_on = false
	if not _rematch.is_empty():
		_rematch.clear()   # 재도전 중 전멸: 잃는 것 없이 세이브 지점으로
		_show_message("재도전 실패...  다시 도전해 보세요")
	_prompt_label.visible = false
	for p in _actives():
		p.set_physics_process(false)

	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.5)
	await tw.finished

	_load_room(_save_room_id, "P")
	for p in _actives():
		p.revive()
	_place_players(_save_pos)
	var alive: Array = _alive()
	if alive.size() > 0:
		_update_camera(alive)
	cam.reset_smoothing()

	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.4)
	await tw2.finished

	for p in _alive():
		p.set_physics_process(true)
	_transitioning = false


# ---------------------------------------------------------------- 엔딩
# 마지막 보스(왕)를 쓰러뜨리면: 엔딩 대화 -> 화면이 어두워지고 -> 크레딧이 올라간다 -> THE END -> 타이틀로
func _run_ending() -> void:
	RoomScript.bgm("hub", 3.0)
	var true_end: bool = _shards >= SHARD_TOTAL
	await _say(ENDING_TRUE if true_end else ENDING_NORMAL)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 1.2)
	await tw.finished
	var es := EndScreen.new()
	add_child(es)
	var sub: String = "진 엔딩  -  왕국에 아침이 찾아왔다"
	if not true_end:
		sub = "노멀 엔딩  -  그림자 조각 %d개를 모두 모으면 진 엔딩" % SHARD_TOTAL
	es.build(_font, true_end, _credit_lines(true_end), sub)
	get_tree().paused = true


# 크레딧 줄 목록. [종류, 글자]  종류: title 큰 제목, sub 부제, h 머리말, n 이름, gap 빈 줄
func _credit_lines(true_end: bool) -> Array:
	var c: Array = []
	c.append(["title", "그림자 성"])
	c.append(["sub", "SHADOW CASTLE"])
	c.append(["gap", ""])
	for row in CREDITS:
		c.append(["h", String(row[0])])
		for i in range(1, row.size()):
			c.append(["n", String(row[i])])
		c.append(["gap", ""])
	c.append(["h", "함께 싸운 영웅들"])
	c.append(["n", "아르덴  -  기사"])
	c.append(["n", "보르크  -  전사"])
	c.append(["n", "리젤  -  마법사"])
	c.append(["n", "이안  -  도적"])
	c.append(["gap", ""])
	c.append(["h", "쓰러뜨린 성의 주인들"])
	for bid in BossScript.BOSSES.keys():
		c.append(["n", String(BossScript.BOSSES[bid]["name"])])
	c.append(["gap", ""])
	c.append(["h", "이번 모험의 기록"])
	c.append(["n", "플레이 시간   %s" % _fmt_time(_play_time)])
	c.append(["n", "파티 레벨   %d" % _party_level()])
	c.append(["n", "탐험한 방   %d / %d" % [_visited.size(), RoomsData.ROOMS.size()]])
	c.append(["n", "그림자 조각   %d / %d" % [_shards, SHARD_TOTAL]])
	c.append(["n", "수집률   %d%%" % int(_collection_progress()["percent"])])
	c.append(["n", "엔딩   %s" % ("진 엔딩" if true_end else "노멀 엔딩")])
	c.append(["gap", ""])
	c.append(["gap", ""])
	c.append(["sub", "플레이해 주셔서 감사합니다"])
	return c


# 초 -> "1:02:03"
func _fmt_time(sec: float) -> String:
	var h: int = int(sec / 3600.0)
	var m: int = int(fmod(sec, 3600.0) / 60.0)
	var r: int = int(fmod(sec, 60.0))
	return "%d:%02d:%02d" % [h, m, r]


# ---------------------------------------------------------------- 설정 (user://settings.cfg)
func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		_opt_bgm = clampi(int(cf.get_value("audio", "bgm", 10)), 0, 10)
		_opt_sfx = clampi(int(cf.get_value("audio", "sfx", 10)), 0, 10)
		_opt_full = bool(cf.get_value("video", "fullscreen", false))
		_opt_win = clampi(int(cf.get_value("video", "window_size", 0)), 0, WINDOW_SIZES.size() - 1)
		# 바꾼 키 (예: p1_jump = 물리 키코드)
		for pid in [1, 2]:
			for act in PlayerScript.KEY_ACTIONS:
				var k: String = "p%d_%s" % [pid, act]
				if cf.has_section_key("keys", k):
					var code: int = int(cf.get_value("keys", k, 0))
					if code > 0:
						PlayerScript.set_key(pid, String(act), code)
	_apply_settings()


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "bgm", _opt_bgm)
	cf.set_value("audio", "sfx", _opt_sfx)
	cf.set_value("video", "fullscreen", _opt_full)
	cf.set_value("video", "window_size", _opt_win)
	for pid in PlayerScript.KEY_BINDS.keys():
		var binds: Dictionary = PlayerScript.KEY_BINDS[pid]
		for act in binds.keys():
			cf.set_value("keys", "p%d_%s" % [int(pid), String(act)], int(binds[act]))
	cf.save(SETTINGS_PATH)


func _apply_settings() -> void:
	RoomScript.bgm_user_db = _vol_db(_opt_bgm)
	RoomScript.sfx_user_db = _vol_db(_opt_sfx)
	RoomScript.bgm_apply_volume()
	var mode: int = DisplayServer.window_get_mode()
	var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if _opt_full and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not _opt_full:
		if is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_applied_win = -1
		if _applied_win == -1 and _opt_win == 0:
			_applied_win = 0   # 기본 크기면 처음 켤 때 창을 건드리지 않는다 (에디터 안에서 실행할 때도 안전)
		elif _applied_win != _opt_win:
			_apply_window_size()


# 창 크기를 바꾸고 화면 가운데로 옮긴다 (모니터보다 크면 모니터에 맞춘다)
func _apply_window_size() -> void:
	_applied_win = _opt_win
	if DisplayServer.get_name() == "headless":
		return
	var want: Vector2i = WINDOW_SIZES[_opt_win]
	var scr: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	if scr.size.x > 0 and scr.size.y > 0:
		want = Vector2i(mini(want.x, scr.size.x), mini(want.y, scr.size.y))
	DisplayServer.window_set_size(want)
	if scr.size.x > 0 and scr.size.y > 0:
		DisplayServer.window_set_position(scr.position + (scr.size - want) / 2)


# 0~10 단계를 dB 로 (10 = 0dB 기본 크기, 0 = 끔)
func _vol_db(level: int) -> float:
	if level <= 0:
		return -80.0
	return linear_to_db(float(level) / 10.0)


# 타이틀의 "이어하기" 옆에 보여 줄 세이브 요약 (레벨, 구역, 플레이 시간, 조각)
func _save_summary() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return ""
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var d: Dictionary = parsed
	var lv: int = 1
	var p1d = d.get("p1", {})
	if p1d is Dictionary:
		lv = int(p1d.get("level", 1))
	var rid: String = String(d.get("room", START_ROOM))
	var zone_txt: String = ""
	if RoomsData.ROOMS.has(rid):
		var z: int = clampi(int(RoomsData.ROOMS[rid].get("zone", 1)), 1, ZONE_NAMES.size())
		zone_txt = String(ZONE_NAMES[z - 1])
	return "Lv %d    %s    %s    조각 %d/%d" % [lv, zone_txt, _fmt_time(float(d.get("play_time", 0.0))), int(d.get("shards", 0)), SHARD_TOTAL]


# ---------------------------------------------------------------- HUD
func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	# 체력·MP 두 줄 (예전 기력 바는 없앴다. 기술은 MP를 쓴다) + 경험치
	var hp_bar := _make_bar(layer, Vector2(16, 14), Color(0.85, 0.25, 0.3))
	var mp_bar := _make_bar(layer, Vector2(16, 34), Color(0.3, 0.55, 0.95))
	_xp_bar = _make_bar(layer, Vector2(16, 54), Color(0.45, 0.8, 0.45))
	_huds[1] = {"hp": hp_bar, "mp": mp_bar}

	_name_label1 = Label.new()
	_name_label1.position = Vector2(350, 10)
	_name_label1.add_theme_font_size_override("font_size", 20)
	layer.add_child(_name_label1)

	# 이름 아래 사각 액자: 지금 서브웨폰 아이콘, 액자 밑에 하트 개수
	var frame1 := SubFrame.new()
	frame1.game = self
	frame1.slot = 1
	frame1.position = Vector2(352, 38)
	layer.add_child(frame1)
	_huds[1]["sub"] = frame1

	# 2~4번 플레이어용 작은 바 (합류하면 나타난다)
	_huds[2] = _make_compact_hud(layer, "P2", Vector2(940, 14), _body_colors[1])
	_huds[3] = _make_compact_hud(layer, "P3", Vector2(16, 536), _body_colors[2])
	_huds[4] = _make_compact_hud(layer, "P4", Vector2(940, 536), _body_colors[3])

	var hint := Label.new()
	hint.position = Vector2(16, 112)
	hint.text = "P1: A/D Move  Space Jump  Shift Dodge  J Attack  W+J Uplift  Tap dir+J Thrust  Air S+J Plunge  K/W+K/S+K Ranged(MP)  L Subweapon(Hearts)  Q Switch  E Save  Tab Status"
	hint.add_theme_font_size_override("font_size", 14)
	hint.modulate = Color(1, 1, 1, 0.6)
	layer.add_child(hint)

	var hint2 := Label.new()
	hint2.position = Vector2(16, 132)
	hint2.text = "P2: Enter to join (Arrows, Ctrl Jump, . Attack, / Dodge, , Special, ; Sub, ] Switch)   Gamepad: any button joins (A Jump, X Attack, B Dodge, Y Special, RT Sub, LB Switch, RB Save)"
	hint2.add_theme_font_size_override("font_size", 13)
	hint2.modulate = Color(1, 1, 1, 0.45)
	layer.add_child(hint2)

	_room_label = Label.new()
	_room_label.position = Vector2(16, 156)
	_room_label.modulate = Color(0.8, 0.8, 1.0, 0.8)
	layer.add_child(_room_label)

	# 미니맵 (오른쪽 위, 2번 플레이어 체력 바 아래)
	_minimap = MiniMap.new()
	_minimap.game = self
	layer.add_child(_minimap)

	_shard_label = Label.new()
	_shard_label.position = Vector2(16, 180)
	_shard_label.text = "Shadow Shards  0 / %d" % SHARD_TOTAL
	_shard_label.add_theme_font_size_override("font_size", 14)
	_shard_label.modulate = Color(0.8, 0.6, 1.0, 0.8)
	layer.add_child(_shard_label)

	_res_label = Label.new()
	_res_label.position = Vector2(16, 200)
	_res_label.add_theme_font_size_override("font_size", 15)
	_res_label.modulate = Color(1.0, 0.85, 0.8, 0.9)
	layer.add_child(_res_label)

	_combo_label = Label.new()
	_combo_label.position = Vector2(900, 196)   # 미니맵 아래
	_combo_label.add_theme_font_size_override("font_size", 40)
	_combo_label.modulate = Color(1.0, 0.9, 0.5)
	_combo_label.visible = false
	layer.add_child(_combo_label)

	# 보스 체력 바 (화면 아래 가운데, 이름은 바 위 왼쪽)
	_boss_root = Control.new()
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.visible = false
	layer.add_child(_boss_root)
	_boss_bar = _make_boss_bar(_boss_root)

	# 상태창 (Tab)
	_status_panel = ColorRect.new()
	_status_panel.position = Vector2(160, 130)
	_status_panel.size = Vector2(832, 300)
	_status_panel.color = Color(0.05, 0.04, 0.1, 0.92)
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.visible = false
	layer.add_child(_status_panel)
	_status_label = Label.new()
	_status_label.position = Vector2(24, 16)
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_panel.add_child(_status_label)

	_prompt_label = Label.new()
	_prompt_label.position = Vector2(480, 560)
	_prompt_label.text = "Press E (Enter / RB) to save"
	_prompt_label.visible = false
	layer.add_child(_prompt_label)

	_msg_label = Label.new()
	_msg_label.position = Vector2(200, 250)
	_msg_label.add_theme_font_size_override("font_size", 20)
	_msg_label.visible = false
	layer.add_child(_msg_label)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


# 아래쪽 보스 체력 바: 테두리, 깎인 부분 꼬리(trail), 체력(fill), 이름(label), 페이즈(phase), 페이즈 눈금(ticks)
func _make_boss_bar(parent: Control) -> Dictionary:
	var vs := get_viewport().get_visible_rect().size
	var bar_pos := Vector2((vs.x - BOSS_BAR_W) * 0.5, vs.y - 40.0)
	var frame := ColorRect.new()
	frame.color = Color(0.0, 0.0, 0.0, 0.75)
	frame.position = bar_pos - Vector2(4, 4)
	frame.size = Vector2(BOSS_BAR_W + 8.0, 24.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.08, 0.12)
	bg.position = bar_pos
	bg.size = Vector2(BOSS_BAR_W, 16.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var trail := ColorRect.new()
	trail.color = Color(1.0, 0.85, 0.6)
	trail.size = Vector2(BOSS_BAR_W, 16.0)
	trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(trail)
	var fill := ColorRect.new()
	fill.color = Color(0.7, 0.2, 0.25)
	fill.size = Vector2(BOSS_BAR_W, 16.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	var lab := Label.new()
	lab.position = Vector2(0, -34)
	lab.add_theme_font_override("font", _font)
	lab.add_theme_font_size_override("font_size", 22)
	lab.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lab.add_theme_constant_override("outline_size", 6)
	bg.add_child(lab)
	var ph := Label.new()
	ph.position = Vector2(BOSS_BAR_W - 120.0, -30)
	ph.size = Vector2(120.0, 24.0)
	ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ph.add_theme_font_size_override("font_size", 16)
	ph.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	ph.add_theme_constant_override("outline_size", 5)
	ph.modulate = Color(1.0, 0.45, 0.4)
	bg.add_child(ph)
	return {"bg": bg, "fill": fill, "trail": trail, "label": lab, "phase": ph, "ticks": [], "width": BOSS_BAR_W}


func _make_compact_hud(layer: CanvasLayer, title: String, pos: Vector2, color: Color) -> Dictionary:
	var root := Control.new()
	root.position = pos
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	layer.add_child(root)

	var name_label := Label.new()
	name_label.text = title
	name_label.modulate = color
	root.add_child(name_label)

	var hp := _make_bar(root, Vector2(0, 26), Color(0.85, 0.25, 0.3), 150.0)
	var mp := _make_bar(root, Vector2(0, 42), Color(0.3, 0.55, 0.95), 150.0)
	for b in [hp, mp]:
		b["label"].visible = false
	# 작은 서브웨폰 액자 (바 오른쪽, 밑에 하트 개수)
	var frame := SubFrame.new()
	frame.game = self
	frame.slot = title.substr(1).to_int()
	frame.small = true
	frame.position = Vector2(158, 4)
	root.add_child(frame)
	return {"root": root, "name": name_label, "hp": hp, "mp": mp, "sub": frame}


func _make_bar(parent: Node, pos: Vector2, color: Color, width: float = 200.0) -> Dictionary:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(width, 12)
	bg.color = Color(0.15, 0.12, 0.2)
	parent.add_child(bg)

	var fill := ColorRect.new()
	fill.size = Vector2(width, 12)
	fill.color = color
	bg.add_child(fill)

	var lab := Label.new()
	lab.position = Vector2(width + 8.0, -7)
	lab.add_theme_font_size_override("font_size", 14)
	bg.add_child(lab)
	return {"fill": fill, "label": lab, "width": width}


func _set_bar(bar: Dictionary, current: int, maximum: int, caption: String) -> void:
	bar["fill"].size.x = bar["width"] * float(current) / float(maxi(maximum, 1))
	bar["label"].text = "%s %d / %d" % [caption, current, maximum]


# 골드 / 물약 / 상태 이상 한 줄 (바뀔 때만 글자를 고친다). 서브웨폰과 하트는 이름 아래 액자(SubFrame)가 그린다
func _update_res_hud() -> void:
	if _res_label == null:
		return
	var parts := PackedStringArray()
	parts.append("Gold %d" % gold)
	# 물약: 플레이어별로 고른 것과 개수, 부활의 영약 개수
	for pp in _actives():
		var sel: String = String(pp.pouch_sel)
		if PlayerScript.pouch_count(sel) <= 0:
			sel = ""
			for cid in PlayerScript.POUCH_ORDER:
				if String(cid) != "elixir" and PlayerScript.pouch_count(String(cid)) > 0:
					sel = String(cid)
					break
		if sel == "":
			parts.append("P%d 물약 -" % pp.player_id)
		else:
			parts.append("P%d %s x%d" % [pp.player_id, String(PlayerScript.CONSUMABLES[sel]["name"]), PlayerScript.pouch_count(sel)])
	if PlayerScript.pouch_count("elixir") > 0:
		parts.append("영약 x%d" % PlayerScript.pouch_count("elixir"))
	for p in _actives():
		if not p.statuses.is_empty():
			parts.append("P%d [%s]" % [p.player_id, RoomScript.status_text(p.statuses)])   # 상태 이상과 남은 초
	var t: String = "    ".join(parts)
	if t != _res_text:
		_res_text = t
		_res_label.text = t


func _show_message(text: String) -> void:
	_msg_token += 1
	var token := _msg_token
	_msg_label.text = text
	_msg_label.visible = true
	await get_tree().create_timer(2.2).timeout
	if token == _msg_token:
		_msg_label.visible = false


func _on_hp_changed(current: int, maximum: int, slot: int) -> void:
	_set_bar(_huds[slot]["hp"], current, maximum, "HP")


func _on_mp_changed(current: int, maximum: int, slot: int) -> void:
	_set_bar(_huds[slot]["mp"], current, maximum, "MP")


func _on_combo_changed(count: int, slot: int) -> void:
	if slot != 1:
		return
	_combo_label.visible = count >= 2
	_combo_label.text = "%d HIT" % count


func _on_xp_changed(level: int, current: int, needed: int, slot: int) -> void:
	if slot == 1:
		_set_bar(_xp_bar, current, needed, "Lv %d  XP" % level)
	_refresh_status()


func _on_level_up(level: int, slot: int) -> void:
	var gains: String = ""
	for p in _actives():
		if p.player_id == slot:
			gains = String(p.level_gains)
	if gains != "":
		_show_message("%sLEVEL UP!  Lv %d   %s" % [_tag(slot), level, gains])
	else:
		_show_message("%sLEVEL UP!  Lv %d  (HP/MP restored)" % [_tag(slot), level])


func _item_name(id: String) -> String:
	if id == "":
		return "-"
	return PlayerScript.ITEMS[id]["name"]


func _refresh_status() -> void:
	if _status_label == null:
		return
	var lines := PackedStringArray()
	lines.append("STATUS   (Tab to close)     I : Inventory / Equipment")
	var count := 0
	for p in _actives():
		count += 1
		lines.append("")
		lines.append("P%d  %s   Lv %d   XP %d/%d   HP %d/%d   MP %d/%d" % [
			p.player_id, p.char_name(), p.level, p.xp, p.xp_needed(), p.hp, p.max_hp, p.mp, p.max_mp])
		lines.append("      STR %d  CON %d  INT %d  MND %d  LCK %d      ATK %d  MAG %d  DEF %d  MDEF %d" % [
			p.stats["str"], p.stats["con"], p.stats["int"], p.stats["mnd"], p.stats["lck"], p.atk, p.mag, p.defense, p.mdef])
		lines.append("      %s  /  %s  /  %s" % [
			_item_name(p.equipment["weapon"]), _item_name(p.equipment["shield"]), _item_name(p.equipment["armor"])])
	lines.append("")
	var ab := PackedStringArray()
	var ab_names := {"dash": "Dash", "double_jump": "Double Jump", "air_dash": "Air Dash", "glide": "Glide", "seal_break": "Seal Break", "key": "Key", "wall_climb": "Wall Climb", "slide": "Slide"}
	for k in ab_names.keys():
		ab.append("%s %s" % [ab_names[k], "ON" if _party_abilities[k] else "-"])
	# 능력이 8개라 한 줄에 4개씩 두 줄로
	lines.append("Abilities:  " + "   ".join(ab.slice(0, 4)))
	lines.append("            " + "   ".join(ab.slice(4)))
	lines.append("Shadow Shards:  %d / %d" % [_shards, SHARD_TOTAL])
	# 수집률과 보스전 최고 기록 (타임어택)
	var pr: Dictionary = _collection_progress()
	lines.append("수집률 %d%%   방 %d/%d   상자·조각 %d/%d   숨은 상자 %d/%d   보스 %d/%d" % [
		int(pr["percent"]), int(pr["rooms"]), int(pr["rooms_total"]), int(pr["items"]), int(pr["items_total"]),
		int(pr["hidden"]), int(pr["hidden_total"]), int(pr["bosses"]), int(pr["bosses_total"])])
	var recs := PackedStringArray()
	for bid in BossScript.BOSSES.keys():
		if _boss_times.has(bid):
			recs.append("%s %s" % [String(BossScript.BOSSES[bid]["name"]), _fmt_clock(float(_boss_times[bid]))])
	if _rush_best > 0.0:
		recs.append("연속 도전 %s" % _fmt_clock(_rush_best))
	var rec_lines := 0
	if recs.size() > 0:
		lines.append("최고 기록:  " + "   ".join(recs.slice(0, 5)))
		rec_lines = 1
		if recs.size() > 5:
			lines.append("            " + "   ".join(recs.slice(5)))
			rec_lines = 2
	_status_label.text = "\n".join(lines)
	_status_panel.size = Vector2(832, 178 + 62 * maxi(count, 1) + 22 * rec_lines)


# ---------------------------------------------------------------- 대화창
class DialogueBox extends CanvasLayer:
	signal finished
	var lines: Array = []
	var index: int = 0
	var _panel: ColorRect
	var _name: Label
	var _text: Label
	var _hint: Label
	var _active: bool = false
	var _opened_at: int = 0

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS  # 게임이 멈춘 동안에도 동작한다
		visible = false

	func build(font: Font) -> void:
		_panel = ColorRect.new()
		_panel.color = Color(0.03, 0.02, 0.07, 0.93)
		_panel.position = Vector2(110, 456)
		_panel.size = Vector2(932, 170)
		add_child(_panel)

		_name = Label.new()
		_name.position = Vector2(26, 12)
		_name.add_theme_font_override("font", font)
		_name.add_theme_font_size_override("font_size", 24)
		_panel.add_child(_name)

		_text = Label.new()
		_text.position = Vector2(26, 52)
		_text.size = Vector2(880, 90)
		_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_text.add_theme_font_override("font", font)
		_text.add_theme_font_size_override("font_size", 22)
		_panel.add_child(_text)

		_hint = Label.new()
		_hint.position = Vector2(800, 140)
		_hint.text = "Space / J / A  >>"
		_hint.add_theme_font_size_override("font_size", 14)
		_hint.modulate = Color(1, 1, 1, 0.5)
		_panel.add_child(_hint)

	func start(new_lines: Array) -> void:
		lines = new_lines
		index = 0
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		_show_line()
		get_tree().paused = true

	func _show_line() -> void:
		var l: Array = lines[index]
		var speaker := String(l[0])
		_name.text = speaker
		_text.text = String(l[1])
		_name.modulate = _speaker_color(speaker)

	func _speaker_color(s: String) -> Color:
		match s:
			"내레이션":
				return Color(0.7, 0.7, 0.8)
			"아르덴":
				return Color(0.85, 0.9, 1.0)
			"보르크":
				return Color(1.0, 0.75, 0.5)
			"리젤":
				return Color(0.85, 0.7, 1.0)
			"이안":
				return Color(0.7, 1.0, 0.75)
		return Color(1.0, 0.55, 0.55)

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 300:
			return  # 열리자마자 누르고 있던 키로 넘어가 버리지 않게
		var go := false
		if event is InputEventKey and event.pressed and not event.echo:
			go = event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_Z, KEY_E]
		elif event is InputEventMouseButton and event.pressed:
			go = true
		elif event is InputEventJoypadButton and event.pressed:
			go = event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]
		if go:
			get_viewport().set_input_as_handled()
			_advance()

	func _advance() -> void:
		index += 1
		if index >= lines.size():
			_active = false
			visible = false
			get_tree().paused = false
			finished.emit()
		else:
			_show_line()


# ---------------------------------------------------------------- 지도 화면 (M / 패드 Start)
# ---------------------------------------------------------------- 인벤토리 / 장비창 (I)
# 왼쪽: 캐릭터별 장비 11칸 (헬멧 상의 하의 장갑 신발 / 귀걸이 x2 반지 x2 / 무기 방패)
# 오른쪽: 파티 공용 가방. 직업마다 쓸 수 있는 무기/방어구가 다르고, 양손 무기를 들면 방패 칸이 막힌다.
class InvMenu extends CanvasLayer:
	const PS := preload("res://scripts/player.gd")
	const RS := preload("res://scripts/room.gd")   # 효과음 (RS.sfx)
	const ORIGIN := Vector2(40, 24)
	const PANEL_SIZE := Vector2(1072, 620)
	const SLOT_POS := [Vector2(40, 86), Vector2(40, 166), Vector2(40, 246), Vector2(40, 326), Vector2(40, 406),
		Vector2(336, 86), Vector2(336, 166), Vector2(336, 246), Vector2(336, 326), Vector2(110, 490), Vector2(226, 490)]
	const BAG_POS := Vector2(650, 86)
	const COLS := 8
	const ROWS := 6
	const ITEM_STATS := ["atk", "mag", "def", "str", "con", "int", "mnd", "lck", "hp", "mp"]
	const STAT_NAMES := {"atk": "공격력", "mag": "마법력", "def": "방어력", "str": "힘", "con": "체질", "int": "지능", "mnd": "정신력", "lck": "행운", "hp": "체력", "mp": "마나"}
	const SLOT_ORDER := ["weapon", "shield", "helmet", "armor", "pants", "gloves", "boots", "ring", "earring"]

	var font: Font
	var _canvas: Control
	var _active: bool = false
	var _opened_at: int = 0
	var _chars: Array = []
	var _ci: int = 0
	var _levels: Dictionary = {}
	var _actives: Array = []
	var _bag: Array = []
	var _bag_max: int = 48
	var _zone: String = "bag"
	var _ei: int = 0
	var _bi: int = 0
	var _msg: String = ""
	var _msg_until: int = 0
	var _armed: int = -1
	var _stick_next: int = 0

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(f: Font) -> void:
		font = f
		_canvas = InvCanvas.new()
		_canvas.menu = self
		add_child(_canvas)

	func open(chars: Array, start_char: String, levels: Dictionary, actives: Array, bag: Array, bag_max: int) -> void:
		_chars = chars
		_levels = levels
		_actives = actives
		_ci = maxi(chars.find(start_char), 0)
		_bag = bag
		_bag_max = bag_max
		_zone = "bag"
		_bi = 0
		_ei = 0
		_armed = -1
		_msg = ""
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _close() -> void:
		_active = false
		visible = false
		get_tree().paused = false

	func _process(_delta: float) -> void:
		if _active:
			_canvas.queue_redraw()

	func _char() -> String:
		return String(_chars[_ci])

	func _gear() -> Dictionary:
		return PS.gear_of(_char())

	func _level() -> int:
		return int(_levels.get(_char(), 1))

	# 장비가 바뀌면 지금 그 캐릭터를 조종 중인 플레이어의 능력치를 다시 계산한다
	func _changed() -> void:
		for p in _actives:
			p.recalc_stats()
			p.queue_redraw()

	func _say(text: String) -> void:
		_msg = text
		_msg_until = Time.get_ticks_msec() + 2600

	# ---------- 위치 계산
	func slot_rect(i: int) -> Rect2:
		var v: Vector2 = SLOT_POS[i]
		return Rect2(ORIGIN + v, Vector2(64, 64))

	func bag_rect(i: int) -> Rect2:
		var col: int = i % COLS
		var row: int = int(floor(float(i) / float(COLS)))
		return Rect2(ORIGIN + BAG_POS + Vector2(float(col) * 50.0, float(row) * 50.0), Vector2(46, 46))

	func selected_id() -> String:
		if _zone == "equip":
			return String(_gear().get(String(PS.EQUIP_KEYS[_ei]), ""))
		if _bi < _bag.size():
			return String(_bag[_bi])
		return ""

	# ---------- 입력
	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var dir := Vector2i.ZERO
		var ok := false
		var cancel := false
		var discard := false
		var sort_it := false
		var step := 0
		if event is InputEventKey and event.pressed:
			if event.echo and event.keycode not in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_A, KEY_S, KEY_D]:
				get_viewport().set_input_as_handled()
				return
			match event.keycode:
				KEY_UP, KEY_W:
					dir = Vector2i(0, -1)
				KEY_DOWN, KEY_S:
					dir = Vector2i(0, 1)
				KEY_LEFT, KEY_A:
					dir = Vector2i(-1, 0)
				KEY_RIGHT, KEY_D:
					dir = Vector2i(1, 0)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_BACKSPACE, KEY_I, KEY_BRACKETLEFT, KEY_TAB:
					cancel = true
				KEY_X, KEY_DELETE:
					discard = true
				KEY_T:
					sort_it = true
				KEY_Q, KEY_PAGEUP:
					step = -1
				KEY_E, KEY_PAGEDOWN:
					step = 1
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					dir = Vector2i(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					dir = Vector2i(0, 1)
				JOY_BUTTON_DPAD_LEFT:
					dir = Vector2i(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					dir = Vector2i(1, 0)
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_RIGHT_STICK:
					cancel = true
				JOY_BUTTON_X:
					discard = true
				JOY_BUTTON_Y:
					sort_it = true
				JOY_BUTTON_LEFT_SHOULDER:
					step = -1
				JOY_BUTTON_RIGHT_SHOULDER:
					step = 1
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 \
				and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
			if Time.get_ticks_msec() >= _stick_next:
				_stick_next = Time.get_ticks_msec() + 180
				if event.axis == JOY_AXIS_LEFT_X:
					dir = Vector2i(1 if event.axis_value > 0.0 else -1, 0)
				else:
					dir = Vector2i(0, 1 if event.axis_value > 0.0 else -1)
		elif event is InputEventMouseMotion:
			if _hit(event.position):
				_armed = -1
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.pressed:
			if _hit(event.position):
				if event.button_index == MOUSE_BUTTON_LEFT:
					ok = true
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					if _zone == "bag":
						discard = true
					else:
						ok = true
			get_viewport().set_input_as_handled()
			if not (ok or discard):
				return
		else:
			if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
				get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		if cancel:
			_close()
		elif step != 0:
			if _chars.size() > 1:
				_ci = (_ci + step + _chars.size()) % _chars.size()
				_say("%s  (%s)" % [String(PS.CHARS[_char()]["name"]), String(PS.CHARS[_char()]["job"])])
		elif dir != Vector2i.ZERO:
			_move(dir)
		elif ok:
			_confirm()
		elif discard:
			_discard()
		elif sort_it:
			_bag.sort_custom(_sort_less)
			_say("가방을 정리했습니다")

	func _sort_less(a, b) -> bool:
		var sa: int = SLOT_ORDER.find(String(PS.ITEMS[a]["slot"]))
		var sb: int = SLOT_ORDER.find(String(PS.ITEMS[b]["slot"]))
		if sa != sb:
			return sa < sb
		return PS.item_score(String(a)) > PS.item_score(String(b))

	func _hit(pos: Vector2) -> bool:
		for i in range(PS.EQUIP_KEYS.size()):
			if slot_rect(i).has_point(pos):
				_zone = "equip"
				_ei = i
				return true
		for i in range(_bag_max):
			if bag_rect(i).has_point(pos):
				_zone = "bag"
				_bi = i
				return true
		return false

	func _move(dir: Vector2i) -> void:
		RS.sfx("ui_move")   # 효과음
		_armed = -1
		if _zone == "bag":
			var col: int = _bi % COLS
			var row: int = int(floor(float(_bi) / float(COLS)))
			if dir.x != 0:
				var nc: int = col + dir.x
				if nc < 0:
					_zone = "equip"
					_ei = 5 + clampi(row, 0, 3)
				elif nc < COLS:
					_bi = row * COLS + nc
			else:
				var nr: int = clampi(row + dir.y, 0, ROWS - 1)
				_bi = nr * COLS + col
			return
		var c: Vector2 = slot_rect(_ei).get_center()
		var best: int = -1
		var best_s: float = 1000000.0
		for i in range(PS.EQUIP_KEYS.size()):
			if i == _ei:
				continue
			var d: Vector2 = slot_rect(i).get_center() - c
			var along: float = d.x * float(dir.x) + d.y * float(dir.y)
			if along <= 1.0:
				continue
			var perp: float = absf(d.x * float(dir.y) - d.y * float(dir.x))
			var s: float = along + perp * 2.0
			if s < best_s:
				best_s = s
				best = i
		if best >= 0:
			_ei = best
		elif dir.x > 0:
			_zone = "bag"
			_bi = clampi(_ei - 5, 0, 3) * COLS

	func _confirm() -> void:
		RS.sfx("ui_ok")   # 효과음
		var gear: Dictionary = _gear()
		if _zone == "bag":
			if _bi >= _bag.size():
				return
			var id: String = String(_bag[_bi])
			var why: String = PS.can_use(_char(), id)
			if why != "":
				_say(why)
				return
			var key: String = PS.target_key_in(gear, id)
			if key == "":
				_say("양손 무기를 든 상태에서는 방패를 쓸 수 없습니다")
				return
			var displaced: int = 0
			if String(gear.get(key, "")) != "":
				displaced += 1
			if key == "weapon" and PS.is_two_handed(id) and String(gear.get("shield", "")) != "":
				displaced += 1
			if displaced - 1 > _bag_max - _bag.size():
				_say("가방이 가득 찼습니다")
				return
			var removed: Array = PS.equip_in(gear, id, key)
			if removed.is_empty():
				_bag.remove_at(_bi)
			else:
				_bag[_bi] = removed[0]
				for k in range(1, removed.size()):
					_bag.append(removed[k])
			_bi = clampi(_bi, 0, maxi(_bag.size() - 1, 0))
			if PS.is_two_handed(id):
				_say("착용: %s   (양손 무기 - 방패 칸 사용 불가)" % PS.ITEMS[id]["name"])
			else:
				_say("착용: " + String(PS.ITEMS[id]["name"]))
			_changed()
		else:
			var ekey: String = String(PS.EQUIP_KEYS[_ei])
			var cur: String = String(gear.get(ekey, ""))
			if cur == "":
				return
			if _bag.size() >= _bag_max:
				_say("가방이 가득 찼습니다")
				return
			gear[ekey] = ""
			_bag.append(cur)
			_say("해제: " + String(PS.ITEMS[cur]["name"]))
			_changed()

	func _discard() -> void:
		if _zone != "bag" or _bi >= _bag.size():
			return
		RS.sfx("ui_move", 0.7)   # 효과음
		if _armed != _bi:
			_armed = _bi
			_say("한 번 더 누르면 버립니다")
			return
		var id: String = String(_bag[_bi])
		_bag.remove_at(_bi)
		_armed = -1
		_bi = clampi(_bi, 0, maxi(_bag.size() - 1, 0))
		_say("버림: " + String(PS.ITEMS[id]["name"]))

	# ---------- 그리기
	# 착용했을 때 달라지는 최종 능력치 (현재 장비와 비교)
	func _derived_delta(id: String, key: String) -> Dictionary:
		var gear: Dictionary = _gear()
		var after: Dictionary = gear.duplicate()
		PS.equip_in(after, id, key)
		var a: Dictionary = PS.stats_for(_char(), _level(), gear)
		var b: Dictionary = PS.stats_for(_char(), _level(), after)
		var out := {}
		for k in ["atk", "mag", "def", "mdef", "max_hp", "max_mp"]:
			out[String(k)] = int(b[String(k)]) - int(a[String(k)])
		return out

	func paint(c: Control) -> void:
		var ch: String = _char()
		var kit: Dictionary = PS.CHARS[ch]
		var gear: Dictionary = _gear()
		var st: Dictionary = PS.stats_for(ch, _level(), gear)
		var vs: Vector2 = c.get_viewport_rect().size
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
		var panel := Rect2(ORIGIN, PANEL_SIZE)
		c.draw_rect(panel, Color(0.05, 0.04, 0.1, 0.98))
		c.draw_rect(panel, Color(0.45, 0.38, 0.7), false, 2.0)
		c.draw_string(font, ORIGIN + Vector2(0, 40), "인벤토리", HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 26, Color(0.85, 0.8, 1.0))
		var who := "%s  (%s)   Lv %d" % [String(kit["name"]), String(kit["job"]), _level()]
		if _chars.size() > 1:
			who = "◀ Q   " + who + "   E ▶"
		c.draw_string(font, ORIGIN + Vector2(24, 40), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.95, 0.7))

		# 가운데 캐릭터 실루엣
		var cx: float = ORIGIN.x + 210.0
		var top: float = ORIGIN.y + 96.0
		var body: Color = kit["color"]
		c.draw_circle(Vector2(cx, top + 190.0), 150.0, Color(body.r, body.g, body.b, 0.06))
		var dark := Color(0.13, 0.11, 0.22)
		var edge := Color(body.r, body.g, body.b, 0.8)
		c.draw_circle(Vector2(cx, top + 44.0), 26.0, dark)
		c.draw_arc(Vector2(cx, top + 44.0), 26.0, 0.0, TAU, 28, edge, 2.0)
		var shapes := [Rect2(cx - 34.0, top + 76.0, 68.0, 120.0), Rect2(cx - 54.0, top + 80.0, 18.0, 100.0),
			Rect2(cx + 36.0, top + 80.0, 18.0, 100.0), Rect2(cx - 32.0, top + 198.0, 28.0, 130.0),
			Rect2(cx + 4.0, top + 198.0, 28.0, 130.0)]
		for r in shapes:
			c.draw_rect(r, dark)
			c.draw_rect(r, edge, false, 2.0)
		var wid: String = String(gear.get("weapon", ""))
		if wid != "":
			if not RS.draw_item_icon(c, wid, Vector2(cx + 70.0, top + 150.0), 2):
				_icon(c, Vector2(cx + 70.0, top + 150.0), "weapon", PS.rarity_color(wid), PS.is_two_handed(wid), 30.0, _wt(wid))
		var sid: String = String(gear.get("shield", ""))
		if sid != "":
			if not RS.draw_item_icon(c, sid, Vector2(cx - 70.0, top + 140.0), 2):
				_icon(c, Vector2(cx - 70.0, top + 140.0), "shield", PS.rarity_color(sid), false, 26.0)

		# 장비 칸
		for i in range(PS.EQUIP_KEYS.size()):
			var key: String = String(PS.EQUIP_KEYS[i])
			var r2: Rect2 = slot_rect(i)
			var id: String = String(gear.get(key, ""))
			var blocked: bool = PS.slot_blocked_in(gear, key)
			var hint_slot: String = key
			if key.begins_with("ring"):
				hint_slot = "ring"
			elif key.begins_with("ear"):
				hint_slot = "earring"
			_slot_box(c, r2, id, hint_slot, blocked, _zone == "equip" and _ei == i)
			c.draw_string(font, r2.position + Vector2(0, 82), String(PS.EQUIP_LABELS[key]), HORIZONTAL_ALIGNMENT_CENTER, 64.0, 14, Color(1, 1, 1, 0.65))

		# 능력치
		var sx: float = ORIGIN.x + 440.0
		var sy: float = ORIGIN.y + 100.0
		c.draw_string(font, Vector2(sx, sy), "능력치", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.75, 1.0))
		var lines := [
			["체력 HP", "%d" % int(st["max_hp"]), Color(1.0, 0.6, 0.65)],
			["마나 MP", "%d" % int(st["max_mp"]), Color(0.6, 0.8, 1.0)],
			["힘 STR", "%d" % int(st["str"]), Color(1, 1, 1)],
			["체질 CON", "%d" % int(st["con"]), Color(1, 1, 1)],
			["지능 INT", "%d" % int(st["int"]), Color(1, 1, 1)],
			["정신력 MND", "%d" % int(st["mnd"]), Color(1, 1, 1)],
			["행운 LCK", "%d" % int(st["lck"]), Color(1, 1, 1)],
			["공격력 ATK", "%d" % int(st["atk"]), Color(1.0, 0.8, 0.5)],
			["마법력 MAG", "%d" % int(st["mag"]), Color(0.8, 0.7, 1.0)],
			["방어력 DEF", "%d" % int(st["def"]), Color(0.6, 0.9, 1.0)],
			["마법방어 MDEF", "%d" % int(st["mdef"]), Color(0.7, 0.8, 1.0)],
			["치명타", "%d%%" % int(round(float(st["crit"]) * 100.0)), Color(1.0, 0.9, 0.5)],
		]
		for i in range(lines.size()):
			var ly: float = sy + 28.0 + float(i) * 24.0
			c.draw_string(font, Vector2(sx, ly), String(lines[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))
			c.draw_string(font, Vector2(sx + 130.0, ly), String(lines[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, 56.0, 16, lines[i][2])
		var two: bool = PS.is_two_handed(wid)
		var wl := PackedStringArray()
		for w in kit["weapons"]:
			wl.append(String(PS.WTYPE_LABELS[w]))
		var al := PackedStringArray()
		for a in kit["armors"]:
			al.append(String(PS.ATYPE_LABELS[a]))
		var rid: String = PS.ranged_id_for(ch, gear)
		var iy: float = sy + 28.0 + 12.0 * 24.0 + 14.0
		c.draw_string(font, Vector2(sx, iy + 66.0), "K 원거리  " + String(PS.RANGED[rid]["label"]), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, Color(1.0, 0.95, 0.5))
		c.draw_string(font, Vector2(sx, iy), "무기  " + " / ".join(wl), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, Color(1, 0.85, 0.55))
		c.draw_string(font, Vector2(sx, iy + 22.0), "방어구  " + " / ".join(al), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, Color(0.6, 0.85, 1.0))
		var shield_txt := "방패  " + ("사용 불가 (양손 무기)" if two else ("사용 가능" if bool(kit["shield"]) else "사용 불가 (직업)"))
		c.draw_string(font, Vector2(sx, iy + 44.0), shield_txt, HORIZONTAL_ALIGNMENT_LEFT, 200.0,
			14, Color(1, 0.5, 0.5) if (two or not bool(kit["shield"])) else Color(0.6, 1, 0.65))

		# 가방
		c.draw_string(font, ORIGIN + BAG_POS + Vector2(0, -12), "가방  %d / %d" % [_bag.size(), _bag_max], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.75, 1.0))
		for i in range(_bag_max):
			var r3: Rect2 = bag_rect(i)
			var bid: String = ""
			if i < _bag.size():
				bid = String(_bag[i])
			c.draw_rect(r3, Color(0.09, 0.08, 0.16) if bid != "" else Color(0.07, 0.06, 0.12))
			if bid != "":
				var ok_use: bool = PS.can_use(ch, bid) == ""
				var icol: Color = PS.slot_color(String(PS.ITEMS[bid]["slot"]))
				if not ok_use:
					icol = Color(0.5, 0.35, 0.35)
				c.draw_rect(r3, PS.rarity_color(bid) if ok_use else Color(0.45, 0.3, 0.3), false, 2.0)
				# 도트 아이콘 (못 쓰는 장비는 붉게 어둡게). 그림 파일이 없으면 옛 도형
				if not RS.draw_item_icon(c, bid, r3.get_center(), 2, Color(1, 1, 1) if ok_use else Color(0.6, 0.42, 0.42)):
					_icon(c, r3.get_center(), String(PS.ITEMS[bid]["slot"]), icol, PS.is_two_handed(bid), 16.0, _wt(bid))
			else:
				c.draw_rect(r3, Color(0.2, 0.18, 0.3), false, 1.0)
			if _zone == "bag" and _bi == i:
				c.draw_rect(r3.grow(2.0), Color(1.0, 0.9, 0.4), false, 3.0)
				if _armed == i:
					c.draw_rect(r3, Color(1.0, 0.2, 0.2, 0.3))

		# 설명 칸
		var dbox := Rect2(ORIGIN + Vector2(650, 396), Vector2(400, 188))
		c.draw_rect(dbox, Color(0.08, 0.07, 0.15))
		c.draw_rect(dbox, Color(0.35, 0.3, 0.55), false, 2.0)
		var sel: String = selected_id()
		if sel != "":
			var it: Dictionary = PS.ITEMS[sel]
			var tx: float = dbox.position.x + 14.0
			var ty: float = dbox.position.y + 26.0
			var usable: String = PS.can_use(ch, sel)
			c.draw_string(font, Vector2(tx, ty), String(it["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PS.rarity_color(sel))
			var kind := String(PS.SLOT_LABELS[it["slot"]])
			if it.has("wtype"):
				kind += " · " + String(PS.WTYPE_LABELS[it["wtype"]]) + (" · 양손" if PS.is_two_handed(sel) else " · 한손")
			elif it.has("atype"):
				kind += " · " + String(PS.ATYPE_LABELS[it["atype"]])
			if not RS.draw_item_icon(c, sel, Vector2(dbox.end.x - 40.0, dbox.position.y + 40.0), 3):
				_icon(c, Vector2(dbox.end.x - 40.0, dbox.position.y + 40.0), String(it["slot"]), PS.slot_color(String(it["slot"])),
					PS.is_two_handed(sel), 44.0, _wt(sel))
			c.draw_string(font, Vector2(tx, ty + 22.0), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))
			var wsy: float = 0.0   # 무기면 종류의 성질 한 줄만큼 아래로
			if it.has("wtype"):   # 무기 종류의 성질 (리치·속도·모션)
				wsy = 16.0
				c.draw_string(font, Vector2(tx, ty + 40.0), PS.weapon_style_text(String(it["wtype"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.75, 0.5, 0.85))
			var n := 0
			for k in ITEM_STATS:
				var ks: String = String(k)
				var v: int = PS.item_stat(sel, ks)
				if v == 0:
					continue
				var col: int = n % 2
				var rw: int = int(floor(float(n) / 2.0))
				c.draw_string(font, Vector2(tx + float(col) * 190.0, ty + 48.0 + wsy + float(rw) * 21.0),
					"%s  +%d" % [String(STAT_NAMES[ks]), v], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.95, 1.0))
				n += 1
			if it.has("ranged"):
				c.draw_string(font, Vector2(tx, ty + 48.0 + wsy + 3.0 * 21.0 + 6.0), "착용 시 K 원거리 → " + String(PS.RANGED[it["ranged"]]["label"]),
					HORIZONTAL_ALIGNMENT_LEFT, 372.0, 15, Color(1.0, 0.95, 0.5))
			elif it.has("status"):
				c.draw_string(font, Vector2(tx, ty + 48.0 + wsy + 3.0 * 21.0 + 6.0), "공격 시 가끔 %s" % String(PS.STATUS_LABELS.get(String(it["status"]), "")),
					HORIZONTAL_ALIGNMENT_LEFT, 372.0, 15, Color(0.6, 1.0, 0.6))
			if it.has("monster"):
				var my: float = ty + 48.0 + 3.0 * 21.0 + (24.0 if it.has("ranged") or it.has("status") else 6.0)
				c.draw_string(font, Vector2(tx, my), "고유 전리품 · %s만 떨어뜨림" % String(PS.MONSTER_NAMES.get(String(it["monster"]), "몬스터")),
					HORIZONTAL_ALIGNMENT_LEFT, 372.0, 14, Color(0.5, 0.95, 0.9))
			if it.has("zone_min"):
				var zm: int = int(it["zone_min"])
				var zy: float = ty + 48.0 + 3.0 * 21.0 + (24.0 if it.has("ranged") or it.has("status") else 6.0)
				c.draw_string(font, Vector2(tx, zy), ("전설 · " if zm >= 8 else "") + "%d구역부터 나오는 후반 전리품" % zm,
					HORIZONTAL_ALIGNMENT_LEFT, 372.0, 14, PS.rarity_color(sel))
			var by: float = dbox.end.y - 14.0
			if usable != "":
				c.draw_string(font, Vector2(tx, by), usable, HORIZONTAL_ALIGNMENT_LEFT, 372.0, 14, Color(1, 0.5, 0.5))
			elif _zone == "bag":
				var key2: String = PS.target_key_in(gear, sel)
				if key2 == "":
					c.draw_string(font, Vector2(tx, by), "양손 무기 착용 중에는 방패를 쓸 수 없습니다", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.5, 0.5))
				else:
					var d: Dictionary = _derived_delta(sel, key2)
					var names := {"atk": "공격력", "mag": "마법력", "def": "방어력", "mdef": "마법방어", "max_hp": "체력", "max_mp": "마나"}
					var sx2: float = tx
					var shown := 0
					for k in ["atk", "mag", "def", "mdef", "max_hp", "max_mp"]:
						var dv: int = int(d[String(k)])
						if dv == 0:
							continue
						var txt := "%s %s%d" % [String(names[k]), "▲+" if dv > 0 else "▼", dv]
						c.draw_string(font, Vector2(tx + float(shown % 3) * 126.0, by - 20.0 + float(int(floor(float(shown) / 3.0))) * 20.0),
							txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.5, 1.0, 0.55) if dv > 0 else Color(1.0, 0.45, 0.45))
						shown += 1
					c.draw_string(font, Vector2(sx2 + 250.0, by + 0.0), "Enter / A : 착용", HORIZONTAL_ALIGNMENT_RIGHT, 122.0, 13, Color(1, 1, 1, 0.45))
			else:
				c.draw_string(font, Vector2(tx, by), "Enter / A : 해제", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.5))
		else:
			var hint := "비어 있음"
			if _zone == "equip" and PS.slot_blocked_in(gear, String(PS.EQUIP_KEYS[_ei])):
				hint = "양손 무기를 들고 있어 방패 칸을 쓸 수 없습니다"
			c.draw_string(font, dbox.position + Vector2(14, 34), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.45))
		if Time.get_ticks_msec() < _msg_until:
			c.draw_string(font, ORIGIN + Vector2(0, 598), _msg, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 18, Color(1.0, 0.92, 0.55))
		c.draw_string(font, ORIGIN + Vector2(0, 614), "방향키 이동    Enter / J / A  착용·해제    X / Del  버리기(두 번)    T / Y  정렬    Q E / LB RB  캐릭터 전환    I / Esc / B  닫기    마우스 클릭도 가능",
			HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 13, Color(1, 1, 1, 0.5))

	func _slot_box(c: Control, r: Rect2, id: String, slot: String, blocked: bool, selected: bool) -> void:
		c.draw_rect(r, Color(0.09, 0.08, 0.16))
		if id != "":
			c.draw_rect(r, PS.rarity_color(id), false, 3.0)
			if not RS.draw_item_icon(c, id, r.get_center(), 2):
				_icon(c, r.get_center(), slot, PS.slot_color(slot), PS.is_two_handed(id), 24.0, _wt(id))
		else:
			c.draw_rect(r, Color(0.35, 0.3, 0.55), false, 2.0)
			_icon(c, r.get_center(), slot, Color(1, 1, 1, 0.13), false, 22.0)
		if blocked:
			c.draw_rect(r, Color(0, 0, 0, 0.62))
			c.draw_line(r.position + Vector2(10, 10), r.end - Vector2(10, 10), Color(1, 0.35, 0.35), 4.0)
			c.draw_line(r.position + Vector2(r.size.x - 10.0, 10.0), r.position + Vector2(10.0, r.size.y - 10.0), Color(1, 0.35, 0.35), 4.0)
		if selected:
			c.draw_rect(r.grow(3.0), Color(1.0, 0.9, 0.4), false, 3.0)

	func _wt(id: String) -> String:
		if id == "":
			return ""
		return String(PS.ITEMS[id].get("wtype", ""))

	# 무기 종류마다 다른 모양: 검 / 대검 / 도끼 / 둔기 / 단검(아래로 든 칼날) / 지팡이 / 완드
	func _weapon_icon(c: Control, ctr: Vector2, col: Color, two: bool, h: float, wtype: String) -> void:
		var wood := Color(0.6, 0.45, 0.27)
		var steel := col
		var base: Vector2 = ctr + Vector2(-h * 0.85, h * 0.95)
		var tip: Vector2 = ctr + Vector2(h * 0.55, -h * 0.65)
		match wtype:
			"axe":
				c.draw_line(base, tip, wood, 4.0)
				var heads: Array = [1.0]
				if two:
					heads.append(-1.0)
				for sgn in heads:
					var m: float = float(sgn)
					c.draw_colored_polygon(PackedVector2Array([
						tip + Vector2(-0.15 * h * m, -0.5 * h), tip + Vector2(0.6 * h * m, -0.85 * h),
						tip + Vector2(0.85 * h * m, 0.1 * h), tip + Vector2(0.1 * h * m, 0.3 * h)]), steel)
			"mace":
				c.draw_line(base, tip, wood, 4.0)
				if two:
					c.draw_rect(Rect2(tip + Vector2(-h * 0.55, -h * 0.5), Vector2(h * 1.1, h * 0.8)), steel)
					c.draw_rect(Rect2(tip + Vector2(-h * 0.55, -h * 0.5), Vector2(h * 1.1, h * 0.8)), Color(0, 0, 0, 0.35), false, 2.0)
				else:
					c.draw_circle(tip, h * 0.45, steel)
					for i in range(8):
						var ang: float = float(i) * TAU / 8.0
						c.draw_line(tip + Vector2(cos(ang), sin(ang)) * h * 0.45, tip + Vector2(cos(ang), sin(ang)) * h * 0.75, steel, 2.0)
			"dagger":
				# 칼날이 아래를 향하게 거꾸로 쥔 단검
				c.draw_line(ctr + Vector2(0, -h * 0.95), ctr + Vector2(0, -h * 0.45), wood, 4.0)
				c.draw_line(ctr + Vector2(-h * 0.5, -h * 0.45), ctr + Vector2(h * 0.5, -h * 0.45), Color(0.85, 0.7, 0.4), 4.0)
				c.draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-h * 0.2, -h * 0.4), ctr + Vector2(h * 0.2, -h * 0.4), ctr + Vector2(0, h * 1.0)]), steel)
			"staff":
				c.draw_line(ctr + Vector2(-h * 0.8, h * 1.05), ctr + Vector2(h * 0.55, -h * 0.55), wood, 4.0)
				c.draw_circle(ctr + Vector2(h * 0.65, -h * 0.7), h * 0.55, Color(steel.r, steel.g, steel.b, 0.28))
				c.draw_circle(ctr + Vector2(h * 0.65, -h * 0.7), h * 0.34, steel)
				c.draw_circle(ctr + Vector2(h * 0.6, -h * 0.76), h * 0.12, Color(1, 1, 1, 0.85))
			"wand":
				var wt: Vector2 = ctr + Vector2(h * 0.45, -h * 0.5)
				c.draw_line(ctr + Vector2(-h * 0.65, h * 0.75), wt, wood, 3.0)
				c.draw_line(wt + Vector2(-h * 0.35, 0), wt + Vector2(h * 0.35, 0), steel, 2.0)
				c.draw_line(wt + Vector2(0, -h * 0.35), wt + Vector2(0, h * 0.35), steel, 2.0)
				c.draw_circle(wt, h * 0.16, Color(1, 1, 1, 0.9))
			_:
				# 검(한손) / 대검(양손): 대검은 더 굵고 긴 칼날과 넓은 가드
				var w: float = 8.0 if two else 4.0
				c.draw_line(ctr + Vector2(-h * 0.7, h * 0.7), ctr + Vector2(h * 1.0, -h * 1.1), steel, w)
				var g1: Vector2 = ctr + Vector2(-h * 0.9, h * 0.1) if not two else ctr + Vector2(-h * 1.1, -h * 0.1)
				var g2: Vector2 = ctr + Vector2(-h * 0.1, h * 0.9) if not two else ctr + Vector2(h * 0.1, h * 1.1)
				c.draw_line(g1, g2, Color(0.85, 0.7, 0.4), 4.0)
				c.draw_circle(ctr + Vector2(-h * 1.0, h * 1.0), 3.0, wood)

	func _icon(c: Control, ctr: Vector2, slot: String, col: Color, two: bool, s: float, wtype: String = "") -> void:
		var h: float = s * 0.5
		match slot:
			"weapon":
				_weapon_icon(c, ctr, col, two, h, wtype)
			"shield":
				c.draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-h * 0.8, -h * 0.9), ctr + Vector2(h * 0.8, -h * 0.9), ctr + Vector2(h * 0.8, h * 0.1),
					ctr + Vector2(0, h * 1.0), ctr + Vector2(-h * 0.8, h * 0.1)]), col)
				c.draw_line(ctr + Vector2(0, -h * 0.8), ctr + Vector2(0, h * 0.8), Color(0, 0, 0, 0.3), 2.0)
			"helmet":
				c.draw_circle(ctr + Vector2(0, -h * 0.1), h * 0.85, col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.85, -h * 0.1), Vector2(h * 1.7, h * 0.8)), col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.5, -h * 0.05), Vector2(h * 1.0, h * 0.25)), Color(0, 0, 0, 0.45))
			"armor":
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.6, -h * 0.8), Vector2(h * 1.2, h * 1.7)), col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 1.05, -h * 0.8), Vector2(h * 0.45, h * 0.9)), col)
				c.draw_rect(Rect2(ctr + Vector2(h * 0.6, -h * 0.8), Vector2(h * 0.45, h * 0.9)), col)
				c.draw_line(ctr + Vector2(0, -h * 0.8), ctr + Vector2(0, h * 0.9), Color(0, 0, 0, 0.3), 2.0)
			"pants":
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.7, -h * 0.9), Vector2(h * 1.4, h * 0.6)), col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.7, -h * 0.4), Vector2(h * 0.6, h * 1.4)), col)
				c.draw_rect(Rect2(ctr + Vector2(h * 0.1, -h * 0.4), Vector2(h * 0.6, h * 1.4)), col)
			"gloves":
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.6, -h * 0.1), Vector2(h * 1.2, h * 1.0)), col)
				for i in range(4):
					c.draw_rect(Rect2(ctr + Vector2(-h * 0.6 + float(i) * h * 0.32, -h * 0.9), Vector2(h * 0.25, h * 0.9)), col)
			"boots":
				c.draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-h * 0.5, -h * 0.9), ctr + Vector2(h * 0.2, -h * 0.9), ctr + Vector2(h * 0.2, h * 0.2),
					ctr + Vector2(h * 0.9, h * 0.5), ctr + Vector2(h * 0.9, h * 0.9), ctr + Vector2(-h * 0.5, h * 0.9)]), col)
			"ring":
				c.draw_arc(ctr + Vector2(0, h * 0.15), h * 0.7, 0.0, TAU, 24, col, 4.0)
				c.draw_circle(ctr + Vector2(0, -h * 0.6), h * 0.28, Color(1, 1, 1, col.a))
			"earring":
				c.draw_arc(ctr + Vector2(0, -h * 0.4), h * 0.38, 0.0, TAU, 20, col, 3.0)
				c.draw_circle(ctr + Vector2(0, h * 0.5), h * 0.34, col)


class InvCanvas extends Control:
	var menu = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 도트 아이콘이 번지지 않게

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if menu != null and menu._active:
			menu.paint(self)


class MapView extends CanvasLayer:
	var _canvas = null
	var _active: bool = false
	var _opened_at: int = 0

	func _init() -> void:
		layer = 32
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_canvas = MapCanvas.new()
		add_child(_canvas)

	func open(st: Dictionary) -> void:
		_canvas.st = st
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _process(_delta: float) -> void:
		if _active:
			_canvas.queue_redraw()

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		var close := false
		if event is InputEventKey and event.pressed and not event.echo:
			close = event.keycode in [KEY_M, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_SPACE, KEY_TAB]
		elif event is InputEventJoypadButton and event.pressed:
			close = event.button_index in [JOY_BUTTON_START, JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_A]
		if close and Time.get_ticks_msec() - _opened_at > 200:
			get_viewport().set_input_as_handled()
			_active = false
			visible = false
			get_tree().paused = false
		elif event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()


class MapCanvas extends Control:
	var st: Dictionary = {}

	func _draw() -> void:
		if st.is_empty():
			return
		var font: Font = st["font"]
		var rooms: Dictionary = st["rooms"]
		var vs := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.06, 0.93))
		var minp := Vector2(999, 999)
		var maxp := Vector2(-999, -999)
		for id in rooms.keys():
			var p: Vector2 = MapPainter.pos_of(rooms[id])
			minp = Vector2(minf(minp.x, p.x), minf(minp.y, p.y))
			maxp = Vector2(maxf(maxp.x, p.x), maxf(maxp.y, p.y))
		var cw := 84.0
		var ch := 38.0
		var total := Vector2((maxp.x - minp.x + 1.0) * cw, (maxp.y - minp.y + 1.0) * ch)
		var origin := Vector2((vs.x - total.x) * 0.5, 76.0 + maxf((vs.y - 190.0 - total.y) * 0.5, 0.0))

		draw_string(font, Vector2(0, 40), "MAP", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 26, Color(0.85, 0.8, 1.0))
		draw_string(font, Vector2(0, 62), "M / Esc / Enter  닫기", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 14, Color(1, 1, 1, 0.5))

		MapPainter.paint(self, st, origin, minp, cw, ch, Rect2(minp, maxp - minp + Vector2.ONE), false)

		# 탐색 현황
		var pr: Dictionary = MapPainter.progress(st)
		var line := "탐색한 방  %d / %d      상자와 조각  %d / %d      숨은 상자  %d / %d      보스  %d / %d" % [
			int(pr["rooms"]), int(pr["rooms_total"]), int(pr["items"]), int(pr["items_total"]), int(pr["hidden"]), int(pr["hidden_total"]),
			int(pr["bosses"]), int(pr["bosses_total"])]
		draw_string(font, Vector2(0, vs.y - 92.0), line, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 16, Color(0.85, 0.85, 1.0, 0.85))
		# 수집률 (오른쪽 위)
		draw_string(font, Vector2(0, 40), "수집률  %d%%" % int(pr["percent"]), HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 40.0, 22, Color(1.0, 0.85, 0.45))

		# 범례 (두 줄)
		var white := Color(1, 1, 1, 0.85)
		var ly := vs.y - 66.0
		var lx := vs.x * 0.5 - 300.0
		draw_rect(Rect2(lx, ly, 18, 18), Color(0.9, 0.15, 0.15))
		draw_string(font, Vector2(lx + 24, ly + 15), "세이브", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_rect(Rect2(lx + 100, ly, 18, 18), Color(0.95, 0.85, 0.15))
		draw_string(font, Vector2(lx + 124, ly + 15), "워프", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_rect(Rect2(lx + 190, ly, 18, 18), Color(0.65, 0.2, 0.55))
		draw_string(font, Vector2(lx + 214, ly + 15), "보스", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_rect(Rect2(lx + 280, ly, 18, 18), Color(0.1, 0.1, 0.1), true)
		draw_rect(Rect2(lx + 280, ly, 18, 18), Color(1, 1, 1), false, 2.0)
		draw_circle(Vector2(lx + 289, ly + 9), 4.0, Color(1, 1, 1))
		draw_string(font, Vector2(lx + 304, ly + 15), "현재 위치", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_line(Vector2(lx + 400, ly + 9), Vector2(lx + 426, ly + 9), Color(0.4, 0.95, 0.5), 3.0)
		draw_string(font, Vector2(lx + 432, ly + 15), "문", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_circle(Vector2(lx + 489, ly + 9), 5.0, MapPainter.ITEM_COLOR)
		draw_string(font, Vector2(lx + 500, ly + 15), "남은 상자", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)

		var ly2 := vs.y - 38.0
		MapPainter.diamond(self, Vector2(lx + 9, ly2 + 9), 7.0, MapPainter.SECRET_COLOR)
		draw_string(font, Vector2(lx + 24, ly2 + 15), "비밀 발견", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		var gx := lx + 130.0
		draw_string(font, Vector2(gx, ly2 + 15), "능력이 필요한 길:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		gx += 140.0
		for ab in ["dash", "double_jump", "seal_break", "key", "wall_climb", "slide"]:
			MapPainter.gate_icon(self, font, Rect2(gx, ly2 + 1, 16, 16), String(ab), false)
			var label: String = String(MapPainter.GATE_NAMES[ab])
			draw_string(font, Vector2(gx + 21, ly2 + 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
			gx += 30.0 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0


# 큰 지도(M)와 미니맵이 같이 쓰는 그리기 함수들
class MapPainter:
	const ITEM_COLOR := Color(1.0, 0.82, 0.3)
	const SECRET_COLOR := Color(0.85, 0.45, 1.0)
	const GATE_COLORS := {
		"dash": Color(0.62, 0.32, 0.95),
		"double_jump": Color(0.3, 0.8, 1.0),
		"seal_break": Color(1.0, 0.45, 0.2),
		"key": Color(0.95, 0.8, 0.25),
		"wall_climb": Color(0.45, 0.9, 0.4),
		"slide": Color(0.95, 0.55, 0.75),
	}
	const GATE_LETTERS := {"dash": "D", "double_jump": "J", "seal_break": "M", "key": "K", "wall_climb": "W", "slide": "S"}
	const GATE_NAMES := {"dash": "대시", "double_jump": "이단 점프", "seal_break": "봉인", "key": "열쇠", "wall_climb": "벽 타기", "slide": "슬라이드"}

	static func pos_of(d: Dictionary) -> Vector2:
		var p: Array = d["pos"]
		return Vector2(float(p[0]), float(p[1]))

	# 가 본 방, 또는 가 본 방과 이어진 방(어두운 칸으로 보인다)
	static func known(st: Dictionary, id: String) -> bool:
		var visited: Dictionary = st["visited"]
		if visited.has(id):
			return true
		var rooms: Dictionary = st["rooms"]
		var d: Dictionary = rooms[id]
		for side in d["exits"].keys():
			if visited.has(String(d["exits"][side])):
				return true
		for dg in d.get("doors", {}).keys():
			if visited.has(String(d["doors"][dg]["to"])):
				return true
		return false

	static func info_of(st: Dictionary, id: String) -> Dictionary:
		var all: Dictionary = st["info"]
		var info: Dictionary = all.get(id, {})
		return info

	static func items_left(st: Dictionary, id: String) -> int:
		var collected: Dictionary = st["collected"]
		var n := 0
		for k in info_of(st, id).get("items", []):
			if not collected.has(String(k)):
				n += 1
		return n

	# 숨은 상자를 열었거나 부서지는 벽을 부순 방
	static func found_secret(st: Dictionary, id: String) -> bool:
		var collected: Dictionary = st["collected"]
		var broken: Dictionary = st["broken"]
		var info: Dictionary = info_of(st, id)
		for k in info.get("hidden", []):
			if collected.has(String(k)):
				return true
		for k in info.get("breaks", []):
			if broken.has(String(k)):
				return true
		return false

	static func progress(st: Dictionary) -> Dictionary:
		var rooms: Dictionary = st["rooms"]
		var visited: Dictionary = st["visited"]
		var collected: Dictionary = st["collected"]
		var cleared: Dictionary = st.get("cleared", {})
		var out := {"rooms": 0, "rooms_total": rooms.size(), "items": 0, "items_total": 0, "hidden": 0, "hidden_total": 0, "bosses": 0, "bosses_total": 0, "percent": 0}
		for rid in rooms.keys():
			var id: String = String(rid)
			if visited.has(id):
				out["rooms"] += 1
			if String(rooms[id].get("boss", "")) != "":
				out["bosses_total"] += 1
				if cleared.has(id):
					out["bosses"] += 1
			var info: Dictionary = info_of(st, id)
			for k in info.get("items", []):
				out["items_total"] += 1
				if collected.has(String(k)):
					out["items"] += 1
			for k in info.get("hidden", []):
				out["hidden_total"] += 1
				if collected.has(String(k)):
					out["hidden"] += 1
		# 수집률(%): 방, 상자와 조각, 숨은 상자, 보스를 하나씩 같은 무게로
		var got: int = int(out["rooms"]) + int(out["items"]) + int(out["hidden"]) + int(out["bosses"])
		var total_n: int = int(out["rooms_total"]) + int(out["items_total"]) + int(out["hidden_total"]) + int(out["bosses_total"])
		out["percent"] = int(floor(100.0 * float(got) / float(maxi(total_n, 1))))
		return out

	static func diamond(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)

	static func gate_icon(ci: CanvasItem, font: Font, r: Rect2, ab: String, small: bool) -> void:
		var col: Color = GATE_COLORS.get(ab, Color(0.8, 0.8, 0.8))
		ci.draw_rect(r, col)
		ci.draw_rect(r, Color(0.02, 0.02, 0.06), false, 1.0)
		if not small:
			ci.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y - 3.0), String(GATE_LETTERS.get(ab, "?")),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(r.size.y) - 3, Color(0.02, 0.02, 0.06))

	# 방 칸과 연결선, 아이콘을 그린다. view(방 좌표) 안의 방만 그린다
	static func paint(ci: CanvasItem, st: Dictionary, origin: Vector2, base: Vector2, cw: float, ch: float, view: Rect2, small: bool) -> void:
		var rooms: Dictionary = st["rooms"]
		var visited: Dictionary = st["visited"]
		var cleared: Dictionary = st["cleared"]
		var abilities: Dictionary = st["abilities"]
		var current: String = String(st["current"])
		var font: Font = st["font"]
		var cell := Vector2(cw, ch)

		# 연결선 (문은 초록색 선, 양옆 통로는 밝은 막대)
		for rid in rooms.keys():
			var id: String = String(rid)
			var d: Dictionary = rooms[id]
			var pv: Vector2 = pos_of(d)
			if not view.has_point(pv) or not known(st, id):
				continue
			var c0: Vector2 = origin + (pv - base) * cell + cell * 0.5
			for side in d["exits"].keys():
				var to_id := String(d["exits"][side])
				if side != "right" or not rooms.has(to_id) or not view.has_point(pos_of(rooms[to_id])):
					continue
				if visited.has(id) or visited.has(to_id):
					var bw: float = cw * 0.2
					var bh: float = maxf(ch * 0.16, 2.0)
					ci.draw_rect(Rect2(c0.x + cw * 0.5 - bw * 0.5, c0.y - bh * 0.5, bw, bh), Color(0.75, 0.8, 1.0))
			for dg in d.get("doors", {}).keys():
				var to_id2 := String(d["doors"][dg]["to"])
				if not rooms.has(to_id2) or not (visited.has(id) or visited.has(to_id2)):
					continue
				var q: Vector2 = pos_of(rooms[to_id2])
				if q.y <= pv.y or not view.has_point(q):
					continue
				var c1: Vector2 = origin + (q - base) * cell + cell * 0.5
				ci.draw_line(c0 + Vector2(0, ch * 0.3), c1 - Vector2(0, ch * 0.3), Color(0.4, 0.95, 0.5), 2.0 if small else 3.0)

		# 방 칸
		for rid in rooms.keys():
			var id: String = String(rid)
			var d2: Dictionary = rooms[id]
			var pv2: Vector2 = pos_of(d2)
			if not view.has_point(pv2) or not known(st, id):
				continue
			var mx: float = cw * 0.05
			var my: float = ch * 0.08
			var r := Rect2(origin + (pv2 - base) * cell + Vector2(mx, my), cell - Vector2(mx, my) * 2.0)
			if not visited.has(id):
				ci.draw_rect(r, Color(0.12, 0.12, 0.2))
				ci.draw_rect(r, Color(0.3, 0.3, 0.5), false, 1.0)
				continue
			if String(d2.get("kind", "")) == "hub":
				ci.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color(0.9, 0.15, 0.15))
				ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5)), Color(0.95, 0.85, 0.15))
			elif String(d2.get("boss", "")) != "":
				var done: bool = cleared.get(id, false)
				ci.draw_rect(r, Color(0.35, 0.2, 0.45) if done else Color(0.65, 0.2, 0.55))
				if not small:
					ci.draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + 5.0), "BOSS", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(1, 1, 1, 0.85))
			else:
				ci.draw_rect(r, Color(0.2, 0.3, 0.85))
			ci.draw_rect(r, Color(0.04, 0.04, 0.12), false, 1.0 if small else 2.0)

			# 아직 없는 능력이 필요한 길 (오른쪽 위)
			var info: Dictionary = info_of(st, id)
			var gs: float = 6.0 if small else 13.0
			var gi := 0
			for ab in info.get("gates", []):
				if bool(abilities.get(String(ab), false)):
					continue
				gate_icon(ci, font, Rect2(r.end.x - (gs + 2.0) * float(gi + 1), r.position.y + 2.0, gs, gs), String(ab), small)
				gi += 1
			# 남은 상자 (오른쪽 아래), 찾은 비밀 (왼쪽 아래)
			if items_left(st, id) > 0:
				ci.draw_circle(Vector2(r.end.x - (3.5 if small else 8.0), r.end.y - (3.5 if small else 8.0)), 2.0 if small else 4.5, ITEM_COLOR)
			if found_secret(st, id):
				diamond(ci, Vector2(r.position.x + (4.0 if small else 9.0), r.end.y - (4.0 if small else 9.0)), 2.5 if small else 5.5, SECRET_COLOR)

			if id == current:
				var blink := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
				ci.draw_rect(r.grow(2.0), Color(1, 1, 1, blink), false, 2.0 if small else 3.0)
				var frac: Vector2 = st.get("frac", Vector2(0.5, 0.5))
				var dot: Vector2 = r.position + r.size * frac
				ci.draw_circle(dot, 3.0 if small else 5.0, Color(0.02, 0.02, 0.06))
				ci.draw_circle(dot, 2.0 if small else 3.5, Color(1, 1, 1))


# 미니맵: 화면 오른쪽 위에 지금 방 둘레 5 x 5 칸을 보여 준다
class MiniMap extends Control:
	const W := 184.0
	const H := 96.0
	const COLS := 5.0
	const ROWS := 5.0
	var game = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if game == null or game.room == null:
			return
		var st: Dictionary = game._map_state()
		var rooms: Dictionary = st["rooms"]
		var cur: String = String(st["current"])
		if not rooms.has(cur):
			return
		var vs := get_viewport_rect().size
		var box := Rect2(vs.x - W - 18.0, 84.0, W, H)
		draw_rect(box.grow(3.0), Color(0.02, 0.02, 0.06, 0.72))
		var cp: Vector2 = MapPainter.pos_of(rooms[cur])
		var base: Vector2 = cp - Vector2(floorf(COLS * 0.5), floorf(ROWS * 0.5))
		MapPainter.paint(self, st, box.position, base, W / COLS, H / ROWS, Rect2(base, Vector2(COLS, ROWS)), true)
		draw_rect(box.grow(3.0), Color(0.55, 0.5, 0.8, 0.8), false, 1.5)
		var font: Font = st["font"]
		draw_string(font, Vector2(box.position.x, box.end.y + 17.0), "M  지도", HORIZONTAL_ALIGNMENT_RIGHT, W, 12, Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- 서브웨폰 액자 (HUD, 캐릭터 이름 아래)
# 고딕풍 사각 액자 안에 지금 캐릭터의 서브웨폰 도트 아이콘(assets/items/sub_<번호>.png), 액자 밑에 하트 개수.
# 하트 아이콘은 assets/items/heart.png (없으면 코드로 그린 크리스탈 하트). 바뀔 때만 다시 그린다
class SubFrame extends Control:
	const PS := preload("res://scripts/player.gd")
	const BIG := 48.0          # 1번 플레이어 액자 한 변
	const SMALL := 30.0        # 2~4번 플레이어 액자 한 변
	const IRON := Color(0.30, 0.27, 0.34)
	const IRON_DARK := Color(0.12, 0.10, 0.15)
	const GOLD := Color(0.80, 0.63, 0.32)
	const GOLD_LIGHT := Color(1.0, 0.86, 0.5)
	const INSIDE := Color(0.06, 0.04, 0.09, 0.92)
	var game = null
	var slot: int = 1
	var small: bool = false
	var _key: String = ""
	static var _tex_cache: Dictionary = {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 도트가 번지지 않게
		var s: float = SMALL if small else BIG
		size = Vector2(s, s + (14.0 if small else 20.0))

	func _process(_delta: float) -> void:
		var k: String = "%s|%d" % [_sub_id(), PS.HEARTS]
		if k != _key:
			_key = k
			queue_redraw()

	func _sub_id() -> String:
		if game == null or slot < 1 or slot > game.players.size():
			return ""
		var p = game.players[slot - 1]
		if p == null:
			return ""
		return PS.sub_of(String(p.char_id))

	static func _tex(path: String) -> Texture2D:
		if _tex_cache.has(path):
			return _tex_cache[path]
		var t: Texture2D = null
		if ResourceLoader.exists(path):
			t = load(path) as Texture2D
		_tex_cache[path] = t
		return t

	func _draw() -> void:
		var s: float = SMALL if small else BIG
		var box := Rect2(Vector2.ZERO, Vector2(s, s))
		# 액자: 그림자 / 쇠 테두리 / 금 안쪽 테 / 네 귀퉁이 장식 / 위쪽 뾰족 장식
		draw_rect(box.grow(2.0), Color(0, 0, 0, 0.55))
		draw_rect(box, IRON)
		draw_rect(box.grow(-2.0), IRON_DARK)
		draw_rect(box.grow(-3.0), GOLD, false, 1.0)
		draw_rect(box.grow(-4.0), INSIDE)
		var st: float = 4.0 if small else 6.0
		for c in [Vector2(0, 0), Vector2(s - st, 0), Vector2(0, s - st), Vector2(s - st, s - st)]:
			draw_rect(Rect2(c, Vector2(st, st)), GOLD)
			draw_rect(Rect2(c + Vector2(1, 1), Vector2(st - 2.0, st - 2.0)), IRON_DARK)
			draw_rect(Rect2(c + Vector2(st * 0.5 - 1.0, st * 0.5 - 1.0), Vector2(2, 2)), GOLD_LIGHT)
		var mid: float = s * 0.5
		var sp: float = 3.0 if small else 5.0
		draw_colored_polygon(PackedVector2Array([Vector2(mid - sp, 1), Vector2(mid, -sp - 1.0), Vector2(mid + sp, 1)]), GOLD)
		draw_colored_polygon(PackedVector2Array([Vector2(mid - sp, s - 1.0), Vector2(mid, s + sp + 1.0), Vector2(mid + sp, s - 1.0)]), GOLD)

		# 서브웨폰 아이콘 (하트가 모자라면 어둡게)
		var sid: String = _sub_id()
		var ctr := Vector2(mid, mid)
		if sid == "":
			draw_rect(Rect2(ctr - Vector2(4, 1), Vector2(8, 2)), Color(1, 1, 1, 0.25))
		else:
			var cost: int = int(PS.SUBWEAPONS.get(sid, {}).get("hearts", 1))
			var tint: Color = Color(1, 1, 1) if PS.HEARTS >= cost else Color(0.45, 0.42, 0.5)
			var icon: Texture2D = _tex("res://assets/items/sub_%s.png" % sid)
			if icon != null:
				var isz: float = 20.0 if small else 40.0
				draw_texture_rect(icon, Rect2(ctr - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false, tint)
			else:
				_fallback_icon(sid, ctr, 0.75 if small else 1.4, tint)

		# 액자 밑 하트 개수
		var hy: float = s + (3.0 if small else 4.0)
		var hs: float = 10.0 if small else 14.0
		var font: Font = ThemeDB.fallback_font
		var fsz: int = 11 if small else 15
		var txt: String = "%d" % PS.HEARTS
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var x0: float = mid - (hs + 3.0 + tw) * 0.5
		var heart: Texture2D = _tex("res://assets/items/heart.png")
		if heart != null:
			draw_texture_rect(heart, Rect2(Vector2(x0, hy), Vector2(hs, hs)), false)
		else:
			_crystal_heart(Vector2(x0 + hs * 0.5, hy + hs * 0.5), hs)
		var base := Vector2(x0 + hs + 3.0, hy + hs * 0.5 + float(fsz) * 0.36)
		draw_string_outline(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 4, Color(0, 0, 0, 0.9))
		draw_string(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1.0, 0.85, 0.85))

	# 그림 파일이 없을 때의 크리스탈 하트 (각진 면 + 빛)
	func _crystal_heart(c: Vector2, sz: float) -> void:
		var h: float = sz * 0.5
		var pts := PackedVector2Array([
			c + Vector2(0, -h * 0.45), c + Vector2(h * 0.45, -h), c + Vector2(h, -h * 0.55), c + Vector2(h, -h * 0.1),
			c + Vector2(0, h), c + Vector2(-h, -h * 0.1), c + Vector2(-h, -h * 0.55), c + Vector2(-h * 0.45, -h)])
		draw_colored_polygon(pts, Color(0.85, 0.12, 0.28))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 0.45), c + Vector2(h, -h * 0.1), c + Vector2(0, h)]), Color(0.6, 0.06, 0.2))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.45, -h), c + Vector2(-h, -h * 0.55), c + Vector2(-h * 0.5, -h * 0.2)]), Color(1.0, 0.6, 0.7))
		draw_rect(Rect2(c + Vector2(-h * 0.55, -h * 0.65), Vector2(maxf(1.0, h * 0.25), maxf(1.0, h * 0.25))), Color(1, 1, 1, 0.9))

	# 그림 파일이 없을 때의 서브웨폰 도형 (바닥에 떨어진 서브웨폰과 같은 모양)
	func _fallback_icon(sid: String, c: Vector2, k: float, tint: Color) -> void:
		match sid:
			"dagger":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3) * k, c + Vector2(14, 0) * k, c + Vector2(-4, 3) * k]), Color(0.9, 0.92, 0.95) * tint)
				draw_line(c + Vector2(-5, -7) * k, c + Vector2(-5, 7) * k, Color(0.85, 0.7, 0.4) * tint, 3.0 * k)
				draw_line(c + Vector2(-5, 0) * k, c + Vector2(-13, 0) * k, Color(0.5, 0.35, 0.25) * tint, 3.0 * k)
			"axe":
				draw_line(c + Vector2(-2, 12) * k, c + Vector2(-2, -12) * k, Color(0.6, 0.45, 0.28) * tint, 4.0 * k)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -12) * k, c + Vector2(12, -15) * k, c + Vector2(13, 2) * k, c + Vector2(-1, -2) * k]), Color(0.8, 0.82, 0.88) * tint)
			"holy_water":
				draw_circle(c + Vector2(0, 3) * k, 8.0 * k, Color(0.75, 0.85, 1.0, 0.9) * tint)
				draw_circle(c + Vector2(0, 4) * k, 5.5 * k, Color(0.45, 0.65, 1.0) * tint)
				draw_rect(Rect2(c + Vector2(-2.5, -10) * k, Vector2(5, 6) * k), Color(0.8, 0.88, 1.0) * tint)
				draw_rect(Rect2(c + Vector2(-3, -13) * k, Vector2(6, 3) * k), Color(0.55, 0.38, 0.22) * tint)
			"cross":
				draw_rect(Rect2(c + Vector2(-3, -12) * k, Vector2(6, 24) * k), Color(1.0, 0.85, 0.4) * tint)
				draw_rect(Rect2(c + Vector2(-12, -3) * k, Vector2(24, 6) * k), Color(1.0, 0.85, 0.4) * tint)
				draw_rect(Rect2(c + Vector2(-1, -10) * k, Vector2(2, 20) * k), Color(1, 1, 0.85) * tint)


# ---------------------------------------------------------------- 워프 메뉴
class WarpMenu extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 효과음 (RS.sfx)
	signal chosen(id: String)
	var entries: Array = []
	var index: int = 0
	var _active: bool = false
	var _opened_at: int = 0
	var _panel: ColorRect
	var _title: Label
	var _rows: Array = []
	var _hint: Label
	var _font: Font

	func _init() -> void:
		layer = 31
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_font = font
		_panel = ColorRect.new()
		_panel.color = Color(0.03, 0.02, 0.08, 0.94)
		_panel.position = Vector2(340, 90)
		_panel.size = Vector2(470, 480)
		add_child(_panel)

		_title = Label.new()
		_title.text = "WARP  -  이동할 워프 룸을 고르세요"
		_title.position = Vector2(24, 16)
		_title.add_theme_font_override("font", font)
		_title.add_theme_font_size_override("font_size", 20)
		_title.modulate = Color(0.8, 0.7, 1.0)
		_panel.add_child(_title)

		for i in range(12):   # 워프 룸 8곳 + 보스 재도전, 재도전 메뉴는 연속 도전 + 보스 10명
			var l := Label.new()
			l.position = Vector2(36, 60 + i * 32)
			l.add_theme_font_override("font", font)
			l.add_theme_font_size_override("font_size", 20)
			_panel.add_child(l)
			_rows.append(l)

		_hint = Label.new()
		_hint.text = "↑↓ 선택     Enter / Space / A 이동     Esc / B 취소"
		_hint.position = Vector2(24, 448)
		_hint.add_theme_font_override("font", font)
		_hint.add_theme_font_size_override("font_size", 14)
		_hint.modulate = Color(1, 1, 1, 0.55)
		_panel.add_child(_hint)

	# 다른 용도(보스 재도전)로 쓸 때 제목과 너비를 바꾼다
	func set_title(text: String, width: float) -> void:
		_title.text = text
		_panel.size.x = width
		_panel.position.x = (1152.0 - width) * 0.5

	func open(new_entries: Array, current_id: String) -> void:
		entries = new_entries
		index = 0
		for i in range(entries.size()):
			if String(entries[i]["id"]) == current_id:
				index = i
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		_refresh(current_id)
		get_tree().paused = true

	var _current: String = ""

	func _refresh(current_id: String = "") -> void:
		if current_id != "":
			_current = current_id
		for i in range(_rows.size()):
			var l: Label = _rows[i]
			if i < entries.size():
				var here := String(entries[i]["id"]) == _current
				l.text = ("> " if i == index else "   ") + String(entries[i]["label"]) + ("   (현재 위치)" if here else "")
				l.modulate = Color(1.0, 0.95, 0.6) if i == index else Color(0.75, 0.75, 0.85)
				l.visible = true
			else:
				l.visible = false

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var up := false
		var down := false
		var ok := false
		var cancel := false
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_UP, KEY_W:
					up = true
				KEY_DOWN, KEY_S:
					down = true
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_X, KEY_BACKSPACE:
					cancel = true
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					up = true
				JOY_BUTTON_DPAD_DOWN:
					down = true
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_BACK:
					cancel = true
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 and event.axis == JOY_AXIS_LEFT_Y:
			if event.axis_value < 0.0:
				up = true
			else:
				down = true
		else:
			return
		get_viewport().set_input_as_handled()
		if entries.is_empty():
			if ok or cancel:
				_close("")
			return
		if up:
			RS.sfx("ui_move")   # 효과음
			index = (index - 1 + entries.size()) % entries.size()
			_refresh()
		elif down:
			RS.sfx("ui_move")   # 효과음
			index = (index + 1) % entries.size()
			_refresh()
		elif ok:
			_close(String(entries[index]["id"]))
		elif cancel:
			_close("")

	func _close(id: String) -> void:
		_active = false
		visible = false
		get_tree().paused = false
		chosen.emit(id)


# ---------------------------------------------------------------- 타이틀 화면
# 밤하늘(pixelfx 구름과 달) + 성 그림자 + 횃불 두 개. 메뉴: 이어하기 / 새 게임 / 설정 / 종료
# 조작: W/S·방향키·패드 십자/스틱 이동, Enter/Space/J/패드 A 결정, Esc/K/패드 B 뒤로, 설정에서는 좌우로 값 바꾸기
class TitleScreen extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 이펙트 시트, 효과음
	signal chosen(action: String)                   # "continue", "new", "quit"
	signal option_changed(key: String, value: int)  # "bgm" / "sfx" (0~10), "full" (0/1)
	signal settings_requested                       # 설정은 공용 설정 메뉴(OptionsMenu)에서 연다
	const MENU_Y := 318.0
	const ROW_H := 52.0
	const SEL_COLOR := Color(1.0, 0.84, 0.45)
	const ROW_COLOR := Color(0.82, 0.8, 0.9)
	var _font: Font
	var _mode: String = "main"   # main, settings, confirm
	var _sel: int = 0
	var _has_save: bool = false
	var _summary: String = ""
	var _opt: Dictionary = {"bgm": 10, "sfx": 10, "full": 0}
	var _rows: Array = []   # [할 일, 글자]
	var _labels: Array = []
	var _menu: Control
	var _prompt: Label
	var _title_label: Label
	var _windows: Array = []
	var _active: bool = false
	var _opened_at: int = 0
	var _stick_latch: Dictionary = {}
	var _t: float = 0.0

	func _init() -> void:
		layer = 45
		process_mode = Node.PROCESS_MODE_ALWAYS   # 게임을 멈춰 둔 채로 동작한다

	func build(font: Font, has_save: bool, summary: String, bgm: int, sfx: int, full: bool) -> void:
		_font = font
		_has_save = has_save
		_summary = summary
		_opt = {"bgm": bgm, "sfx": sfx, "full": 1 if full else 0}

		var bg := ColorRect.new()
		bg.color = Color(0.035, 0.03, 0.07)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		# 밤하늘 (시트가 없으면 어두운 배경만)
		var sky: AnimatedSprite2D = RS.fx_make("title_sky", false, 2.0)
		if sky != null:
			sky.position = Vector2(576, 648)
			add_child(sky)
			sky.play()
		_add_castle()
		var n: int = 0
		for x in [330.0, 822.0]:
			var torch: AnimatedSprite2D = RS.fx_make("title_torch")
			if torch != null:
				torch.position = Vector2(x, 500)
				add_child(torch)
				torch.frame = n * 17   # 두 횃불이 똑같이 흔들리지 않게
				torch.play()
			n += 1

		_title_label = _make_label("그림자 성", Vector2(0, 88), 76, Color(0.86, 0.8, 1.0))
		_make_label("SHADOW CASTLE", Vector2(0, 186), 22, Color(0.75, 0.68, 0.95, 0.85))
		_prompt = _make_label("", Vector2(0, 262), 18, Color(1.0, 0.6, 0.55))
		_menu = Control.new()
		_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_menu)
		var hint := _make_label("W/S · ↑/↓  고르기      Enter · J · A  결정      Esc · B  뒤로", Vector2(0, 612), 15, Color(1, 1, 1, 0.5))
		hint.add_theme_constant_override("outline_size", 4)

		_set_mode("main", 0)
		_active = true
		_opened_at = Time.get_ticks_msec()
		get_tree().paused = true

	# 성 그림자: 가운데 높은 탑과 양옆 탑들, 창문 몇 개에 불빛
	func _add_castle() -> void:
		var pts := PackedVector2Array([
			Vector2(0, 648), Vector2(0, 540), Vector2(40, 540), Vector2(40, 500), Vector2(56, 500), Vector2(56, 512), Vector2(72, 512), Vector2(72, 500), Vector2(88, 500), Vector2(88, 540),
			Vector2(150, 540), Vector2(150, 440), Vector2(170, 400), Vector2(190, 440), Vector2(190, 540),
			Vector2(270, 540), Vector2(270, 470), Vector2(290, 470), Vector2(290, 480), Vector2(306, 480), Vector2(306, 470), Vector2(326, 470), Vector2(326, 540),
			Vector2(410, 540), Vector2(410, 390), Vector2(436, 330), Vector2(462, 390), Vector2(462, 540),
			Vector2(500, 540), Vector2(500, 300), Vector2(530, 300), Vector2(552, 250), Vector2(576, 205), Vector2(600, 250), Vector2(622, 300), Vector2(652, 300), Vector2(652, 540),
			Vector2(690, 540), Vector2(690, 390), Vector2(716, 330), Vector2(742, 390), Vector2(742, 540),
			Vector2(826, 540), Vector2(826, 470), Vector2(846, 470), Vector2(846, 480), Vector2(862, 480), Vector2(862, 470), Vector2(882, 470), Vector2(882, 540),
			Vector2(962, 540), Vector2(962, 440), Vector2(982, 400), Vector2(1002, 440), Vector2(1002, 540),
			Vector2(1064, 540), Vector2(1064, 500), Vector2(1080, 500), Vector2(1080, 512), Vector2(1096, 512), Vector2(1096, 500), Vector2(1112, 500), Vector2(1112, 540),
			Vector2(1152, 540), Vector2(1152, 648),
		])
		var poly := Polygon2D.new()
		poly.polygon = pts
		poly.color = Color(0.016, 0.012, 0.03)
		add_child(poly)
		for w in [Vector2(167, 452), Vector2(433, 400), Vector2(713, 420), Vector2(979, 456), Vector2(560, 330), Vector2(586, 330), Vector2(573, 268), Vector2(230, 560), Vector2(920, 575)]:
			var win := ColorRect.new()
			win.color = Color(1.0, 0.72, 0.3, 0.8)
			win.position = w
			win.size = Vector2(6, 10)
			win.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(win)
			_windows.append(win)

	func _make_label(text: String, pos: Vector2, size: int, color: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.position = pos
		l.size = Vector2(1152, float(size) + 16.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 8)
		l.modulate = color
		add_child(l)
		return l

	func _set_mode(mode: String, sel: int) -> void:
		_mode = mode
		_rows.clear()
		match mode:
			"main":
				if _has_save:
					_rows.append(["continue", "이어하기"])
				_rows.append(["new", "새 게임"])
				_rows.append(["settings", "설정"])
				_rows.append(["quit", "종료"])
				_prompt.text = ""
			"settings":
				_rows.append(["bgm", ""])
				_rows.append(["sfx", ""])
				_rows.append(["full", ""])
				_rows.append(["back", "돌아가기"])
				_prompt.text = ""
			"confirm":
				_rows.append(["no", "아니오"])
				_rows.append(["yes", "예, 지우고 새로 시작"])
				_prompt.text = "저장된 진행 상황이 지워집니다. 새로 시작할까요?"
		_sel = clampi(sel, 0, _rows.size() - 1)
		for l in _labels:
			l.queue_free()
		_labels.clear()
		for i in range(_rows.size()):
			var lb := Label.new()
			lb.position = Vector2(0, MENU_Y + float(i) * ROW_H)
			lb.size = Vector2(1152, 40)
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lb.add_theme_font_override("font", _font)
			lb.add_theme_font_size_override("font_size", 28)
			lb.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
			lb.add_theme_constant_override("outline_size", 8)
			_menu.add_child(lb)
			_labels.append(lb)
		# 이어하기 아래에 세이브 요약 (레벨, 구역, 시간, 조각)
		if mode == "main" and _has_save and _summary != "":
			var info := Label.new()
			info.text = _summary
			info.position = Vector2(0, MENU_Y + 34.0)
			info.size = Vector2(1152, 20)
			info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			info.add_theme_font_override("font", _font)
			info.add_theme_font_size_override("font_size", 13)
			info.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
			info.add_theme_constant_override("outline_size", 5)
			info.modulate = Color(1, 1, 1, 0.55)
			_menu.add_child(info)
			_labels.append(info)
			for i in range(1, _rows.size()):
				var row_lb: Label = _labels[i]
				row_lb.position.y += 14.0   # 요약 줄 자리만큼 아래로
		_refresh()

	func _row_text(i: int) -> String:
		var key: String = String(_rows[i][0])
		match key:
			"bgm":
				return "배경 음악   %s" % _bar(int(_opt["bgm"]))
			"sfx":
				return "효과음   %s" % _bar(int(_opt["sfx"]))
			"full":
				return "전체 화면   %s" % ("< 켬 >" if int(_opt["full"]) == 1 else "< 끔 >")
		return String(_rows[i][1])

	func _bar(v: int) -> String:
		return "< %s%s >  %d" % ["■".repeat(v), "□".repeat(10 - v), v]

	func _refresh() -> void:
		for i in range(_rows.size()):
			var lb: Label = _labels[i]
			var txt: String = _row_text(i)
			if i == _sel:
				lb.text = "▶  " + txt + "  ◀"
				lb.modulate = SEL_COLOR
			else:
				lb.text = txt
				lb.modulate = ROW_COLOR

	func _process(delta: float) -> void:
		_t += delta
		if _title_label != null:
			_title_label.modulate.a = 0.82 + 0.18 * sin(_t * 1.6)
		for i in range(_windows.size()):
			var win: ColorRect = _windows[i]
			win.color.a = 0.6 + 0.25 * sin(_t * (2.0 + float(i) * 0.7) + float(i))

	func _input(event: InputEvent) -> void:
		if not _active or Time.get_ticks_msec() - _opened_at < 400:
			return
		var cmd: String = _command(event)
		if cmd == "":
			return
		get_viewport().set_input_as_handled()
		match cmd:
			"up":
				_move(-1)
			"down":
				_move(1)
			"left":
				_adjust(-1)
			"right":
				_adjust(1)
			"ok":
				_confirm()
			"back":
				_back()

	func _command(event: InputEvent) -> String:
		if event is InputEventKey:
			if not event.pressed:
				return ""
			match event.keycode:
				KEY_W, KEY_UP:
					return "up"
				KEY_S, KEY_DOWN:
					return "down"
				KEY_A, KEY_LEFT:
					return "left"
				KEY_D, KEY_RIGHT:
					return "right"
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
					return "" if event.echo else "ok"
				KEY_ESCAPE, KEY_BACKSPACE, KEY_K:
					return "" if event.echo else "back"
		elif event is InputEventJoypadButton:
			if not event.pressed:
				return ""
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					return "up"
				JOY_BUTTON_DPAD_DOWN:
					return "down"
				JOY_BUTTON_DPAD_LEFT:
					return "left"
				JOY_BUTTON_DPAD_RIGHT:
					return "right"
				JOY_BUTTON_A, JOY_BUTTON_START:
					return "ok"
				JOY_BUTTON_B:
					return "back"
		elif event is InputEventJoypadMotion:
			if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
				return ""
			var key: String = "%d:%d" % [event.device, event.axis]
			var v: float = event.axis_value
			if absf(v) < 0.35:
				_stick_latch.erase(key)
				return ""
			if absf(v) < 0.6 or _stick_latch.has(key):
				return ""
			_stick_latch[key] = true
			if event.axis == JOY_AXIS_LEFT_Y:
				return "down" if v > 0.0 else "up"
			return "right" if v > 0.0 else "left"
		return ""

	func _move(d: int) -> void:
		_sel = wrapi(_sel + d, 0, _rows.size())
		RS.sfx("ui_move")
		_refresh()

	func _adjust(d: int) -> void:
		if _mode != "settings":
			return
		var key: String = String(_rows[_sel][0])
		match key:
			"bgm", "sfx":
				var v: int = clampi(int(_opt[key]) + d, 0, 10)
				if v == int(_opt[key]):
					return
				_opt[key] = v
				option_changed.emit(key, v)
			"full":
				_opt["full"] = 1 - int(_opt["full"])
				option_changed.emit("full", int(_opt["full"]))
			_:
				return
		RS.sfx("ui_move")   # 효과음 크기를 바꾸면 바뀐 크기로 들린다
		_refresh()

	func _confirm() -> void:
		var key: String = String(_rows[_sel][0])
		match _mode:
			"main":
				match key:
					"continue":
						_finish("continue")
					"new":
						if _has_save:
							RS.sfx("ui_ok")
							_set_mode("confirm", 0)
						else:
							_finish("new")
					"settings":
						RS.sfx("ui_ok")
						_active = false   # 설정 메뉴가 닫히면 resume() 으로 다시 받는다
						settings_requested.emit()
					"quit":
						_finish("quit")
			"settings":
				if key == "back":
					_back()
				elif key == "full":
					_adjust(1)
			"confirm":
				if key == "yes":
					_finish("new")
				else:
					_back()

	func _back() -> void:
		if _mode == "main":
			return
		var from: String = _mode
		RS.sfx("ui_move")
		_set_mode("main", 0)
		# 돌아온 자리에 커서를 둔다
		for i in range(_rows.size()):
			if String(_rows[i][0]) == ("settings" if from == "settings" else "new"):
				_sel = i
		_refresh()

	# 설정 메뉴를 닫고 타이틀로 돌아왔을 때
	func resume() -> void:
		_active = true
		_opened_at = Time.get_ticks_msec() - 250   # 닫은 키가 바로 메뉴를 고르지 않게 잠깐만 쉰다
		_refresh()

	# 화면을 어둡게 닫고 고른 것을 알린다
	func _finish(action: String) -> void:
		_active = false
		RS.sfx("ui_ok")
		var cover := ColorRect.new()
		cover.color = Color(0, 0, 0, 0)
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(cover)
		var tw := create_tween()
		tw.tween_property(cover, "color:a", 1.0, 0.5)
		await tw.finished
		get_tree().paused = false
		chosen.emit(action)


# ---------------------------------------------------------------- 설정 / 일시정지 메뉴
# 타이틀의 "설정"과 게임 중 Esc(패드 1번 Back)에서 함께 쓰는 메뉴
#   일시정지: 계속하기 / 설정 / 타이틀로 / 게임 종료
#   설정: 배경 음악, 효과음, 전체 화면, 창 크기, 1P·2P 키 설정 (user://settings.cfg 에 저장)
#   키 설정: 동작을 고르고 Enter 를 누른 뒤 새 키를 누른다. 같은 플레이어의 다른 동작과 겹치면 서로 바꾼다
class OptionsMenu extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	const PS := preload("res://scripts/player.gd")
	signal option_changed(key: String, value: int)   # "bgm"/"sfx" 0~10, "full" 0/1, "win" 창 크기 번호
	signal keys_changed                              # 키를 바꿨다 (저장)
	signal pause_action(action: String)              # "title", "quit"
	signal closed
	const PANEL_W := 640.0
	const PANEL_H := 560.0
	const SEL_COLOR := Color(1.0, 0.84, 0.45)
	const ROW_COLOR := Color(0.82, 0.8, 0.9)
	const WIN_NAMES := ["1152 x 648", "1280 x 720", "1600 x 900", "1920 x 1080"]
	const ACT_NAMES := {
		"left": "왼쪽", "right": "오른쪽", "up": "위", "down": "아래",
		"jump": "점프", "attack": "공격", "skill": "원거리 (MP)", "sub": "서브웨폰",
		"dodge": "회피", "item": "물약 마시기", "item_next": "물약 고르기",
		"interact": "상호작용 / 저장", "switch": "캐릭터 전환",
	}
	# 메뉴·시스템에 쓰는 키는 동작 키로 고를 수 없다
	const RESERVED := [KEY_ESCAPE, KEY_M, KEY_TAB, KEY_I, KEY_BRACKETLEFT, KEY_F9, KEY_F4, KEY_BACKSPACE]
	var _font: Font
	var _root: Control
	var _panel: ColorRect
	var _title: Label
	var _msg: Label
	var _hint: Label
	var _rows: Array = []      # [할 일, 이름]
	var _names: Array = []
	var _vals: Array = []
	var _page: String = "settings"   # pause, settings, keys, confirm
	var _sel: int = 0
	var _in_game: bool = false
	var _key_pid: int = 1
	var _waiting: bool = false   # 새 키를 기다리는 중
	var _confirm_what: String = ""
	var _opt: Dictionary = {"bgm": 10, "sfx": 10, "full": 0, "win": 0}
	var _paused_by_me: bool = false
	var _opened_at: int = 0
	var _stick_latch: Dictionary = {}
	var _msg_until: int = 0

	func _init() -> void:
		layer = 60   # 타이틀(45)·다른 메뉴보다 위
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_font = font
		_root = Control.new()
		_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_root)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.6)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(dim)
		_panel = ColorRect.new()
		_panel.color = Color(0.06, 0.05, 0.1, 0.96)
		_panel.size = Vector2(PANEL_W, PANEL_H)
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_panel)
		var edge := ReferenceRect.new()
		edge.border_color = Color(0.6, 0.5, 0.85, 0.8)
		edge.border_width = 2.0
		edge.editor_only = false
		edge.set_anchors_preset(Control.PRESET_FULL_RECT)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(edge)
		_title = _label(_panel, Vector2(0, 18), Vector2(PANEL_W, 40), 28, HORIZONTAL_ALIGNMENT_CENTER)
		_title.modulate = Color(0.86, 0.8, 1.0)
		_msg = _label(_panel, Vector2(0, PANEL_H - 70), Vector2(PANEL_W, 24), 16, HORIZONTAL_ALIGNMENT_CENTER)
		_msg.modulate = Color(1.0, 0.65, 0.55)
		_hint = _label(_panel, Vector2(0, PANEL_H - 38), Vector2(PANEL_W, 22), 14, HORIZONTAL_ALIGNMENT_CENTER)
		_hint.modulate = Color(1, 1, 1, 0.5)

	func _label(parent: Control, pos: Vector2, sz: Vector2, font_size: int, align: int) -> Label:
		var l := Label.new()
		l.position = pos
		l.size = sz
		l.horizontal_alignment = align as HorizontalAlignment
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(l)
		return l

	# in_game = 게임 중 일시정지로 열기 (아니면 타이틀에서 설정으로 바로)
	func open(in_game: bool, bgm: int, sfx: int, full: bool, win: int) -> void:
		_in_game = in_game
		_opt = {"bgm": bgm, "sfx": sfx, "full": 1 if full else 0, "win": win}
		_waiting = false
		_paused_by_me = not get_tree().paused
		get_tree().paused = true
		var vs: Vector2 = get_viewport().get_visible_rect().size
		_panel.position = ((vs - Vector2(PANEL_W, PANEL_H)) * 0.5).floor()
		visible = true
		_opened_at = Time.get_ticks_msec()
		RS.sfx("ui_ok")
		_set_page("pause" if in_game else "settings", 0)

	func _close() -> void:
		visible = false
		_waiting = false
		if _paused_by_me:
			get_tree().paused = false
		RS.sfx("ui_move")
		closed.emit()

	func _set_page(page: String, sel: int) -> void:
		_page = page
		_rows.clear()
		match page:
			"pause":
				_title.text = "일시정지"
				_rows.append(["resume", "계속하기"])
				_rows.append(["settings", "설정"])
				_rows.append(["title", "타이틀로"])
				_rows.append(["quit", "게임 종료"])
			"settings":
				_title.text = "설정"
				_rows.append(["bgm", "배경 음악"])
				_rows.append(["sfx", "효과음"])
				_rows.append(["full", "전체 화면"])
				_rows.append(["win", "창 크기"])
				_rows.append(["keys1", "1P 키 설정"])
				_rows.append(["keys2", "2P 키 설정"])
				_rows.append(["back", "돌아가기"])
			"keys":
				_title.text = "%dP 키 설정" % _key_pid
				for act in PS.KEY_ACTIONS:
					_rows.append(["k:" + String(act), String(ACT_NAMES.get(act, act))])
				_rows.append(["reset", "기본 키로 되돌리기"])
				_rows.append(["back", "돌아가기"])
			"confirm":
				_title.text = "타이틀로 갈까요?" if _confirm_what == "title" else "게임을 끝낼까요?"
				_rows.append(["no", "아니오"])
				_rows.append(["yes", "예"])
		_sel = clampi(sel, 0, _rows.size() - 1)
		for l in _names:
			l.queue_free()
		for l in _vals:
			l.queue_free()
		_names.clear()
		_vals.clear()
		var row_h: float = 29.0 if page == "keys" else 44.0
		var font_size: int = 18 if page == "keys" else 24
		var top: float = 76.0
		for i in range(_rows.size()):
			var y: float = top + float(i) * row_h
			var nl := _label(_panel, Vector2(70, y), Vector2(PANEL_W - 140, row_h), font_size, HORIZONTAL_ALIGNMENT_LEFT)
			var vl := _label(_panel, Vector2(70, y), Vector2(PANEL_W - 140, row_h), font_size, HORIZONTAL_ALIGNMENT_RIGHT)
			_names.append(nl)
			_vals.append(vl)
		match page:
			"keys":
				_hint.text = "W/S · ↑/↓ 고르기    Enter · J · A 키 바꾸기    Esc · B 뒤로"
			"settings":
				_hint.text = "W/S · ↑/↓ 고르기    A/D · ←/→ 바꾸기    Enter 결정    Esc · B 뒤로"
			_:
				_hint.text = "W/S · ↑/↓ 고르기    Enter · J · A 결정    Esc · B 뒤로"
		if page == "confirm":
			_show_msg("저장하지 않은 진행은 사라집니다. 마지막 저장 지점부터 이어집니다.", 60000)
		else:
			_msg.text = ""
		_refresh()

	func _value(i: int) -> String:
		var key: String = String(_rows[i][0])
		match key:
			"bgm", "sfx":
				var v: int = int(_opt[key])
				return "< %s%s >  %2d" % ["■".repeat(v), "□".repeat(10 - v), v]
			"full":
				return "< 켬 >" if int(_opt["full"]) == 1 else "< 끔 >"
			"win":
				var w: String = "< %s >" % WIN_NAMES[clampi(int(_opt["win"]), 0, WIN_NAMES.size() - 1)]
				return w + ("  (전체 화면 중)" if int(_opt["full"]) == 1 else "")
		if key.begins_with("k:"):
			if _waiting and _rows[_sel][0] == key:
				return "[ 새 키를 누르세요 ]"
			return key_name(PS.key_for(_key_pid, key.substr(2)))
		return ""

	static func key_name(code: int) -> String:
		if code <= 0:
			return "-"
		var logical: int = DisplayServer.keyboard_get_keycode_from_physical(code as Key)
		var s: String = OS.get_keycode_string((logical if logical != 0 else code) as Key)
		return s if s != "" else "?"

	func _refresh() -> void:
		for i in range(_rows.size()):
			var nl: Label = _names[i]
			var vl: Label = _vals[i]
			var sel: bool = i == _sel
			nl.text = ("▶ " if sel else "   ") + String(_rows[i][1])
			vl.text = _value(i)
			var c: Color = SEL_COLOR if sel else ROW_COLOR
			nl.modulate = c
			vl.modulate = c

	func _show_msg(text: String, ms: int = 2500) -> void:
		_msg.text = text
		_msg_until = Time.get_ticks_msec() + ms

	func _process(_delta: float) -> void:
		if visible and _msg.text != "" and Time.get_ticks_msec() > _msg_until:
			_msg.text = ""

	func _input(event: InputEvent) -> void:
		if not visible:
			return
		if _waiting:
			if event is InputEventKey and event.pressed and not event.echo:
				get_viewport().set_input_as_handled()
				_capture_key(event as InputEventKey)
			elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				_waiting = false
				_refresh()
			return
		if Time.get_ticks_msec() - _opened_at < 150:
			if event is InputEventKey or event is InputEventJoypadButton:
				get_viewport().set_input_as_handled()
			return
		var cmd: String = _command(event)
		if cmd == "":
			if event is InputEventKey or event is InputEventJoypadButton:
				get_viewport().set_input_as_handled()   # 메뉴가 열린 동안 다른 키는 게임으로 가지 않게
			return
		get_viewport().set_input_as_handled()
		match cmd:
			"up":
				_move(-1)
			"down":
				_move(1)
			"left":
				_adjust(-1)
			"right":
				_adjust(1)
			"ok":
				_confirm()
			"back":
				_back()

	func _command(event: InputEvent) -> String:
		if event is InputEventKey:
			if not event.pressed:
				return ""
			match event.keycode:
				KEY_W, KEY_UP:
					return "up"
				KEY_S, KEY_DOWN:
					return "down"
				KEY_A, KEY_LEFT:
					return "left"
				KEY_D, KEY_RIGHT:
					return "right"
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
					return "" if event.echo else "ok"
				KEY_ESCAPE, KEY_BACKSPACE, KEY_K:
					return "" if event.echo else "back"
		elif event is InputEventJoypadButton:
			if not event.pressed:
				return ""
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					return "up"
				JOY_BUTTON_DPAD_DOWN:
					return "down"
				JOY_BUTTON_DPAD_LEFT:
					return "left"
				JOY_BUTTON_DPAD_RIGHT:
					return "right"
				JOY_BUTTON_A:
					return "ok"
				JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
					return "back"
		elif event is InputEventJoypadMotion:
			if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
				return ""
			var key: String = "%d:%d" % [event.device, event.axis]
			var v: float = event.axis_value
			if absf(v) < 0.35:
				_stick_latch.erase(key)
				return ""
			if absf(v) < 0.6 or _stick_latch.has(key):
				return ""
			_stick_latch[key] = true
			if event.axis == JOY_AXIS_LEFT_Y:
				return "down" if v > 0.0 else "up"
			return "right" if v > 0.0 else "left"
		return ""

	func _move(d: int) -> void:
		_sel = wrapi(_sel + d, 0, _rows.size())
		RS.sfx("ui_move")
		_refresh()

	func _adjust(d: int) -> void:
		if _page != "settings":
			return
		var key: String = String(_rows[_sel][0])
		match key:
			"bgm", "sfx":
				var v: int = clampi(int(_opt[key]) + d, 0, 10)
				if v == int(_opt[key]):
					return
				_opt[key] = v
				option_changed.emit(key, v)
			"full":
				_opt["full"] = 1 - int(_opt["full"])
				option_changed.emit("full", int(_opt["full"]))
			"win":
				_opt["win"] = wrapi(int(_opt["win"]) + d, 0, WIN_NAMES.size())
				option_changed.emit("win", int(_opt["win"]))
			_:
				return
		RS.sfx("ui_move")   # 효과음 크기를 바꾸면 바뀐 크기로 들린다
		_refresh()

	func _confirm() -> void:
		var key: String = String(_rows[_sel][0])
		match _page:
			"pause":
				match key:
					"resume":
						_close()
					"settings":
						RS.sfx("ui_ok")
						_set_page("settings", 0)
					"title", "quit":
						RS.sfx("ui_ok")
						_confirm_what = key
						_set_page("confirm", 0)
			"settings":
				match key:
					"full", "win":
						_adjust(1)
					"keys1", "keys2":
						RS.sfx("ui_ok")
						_key_pid = 1 if key == "keys1" else 2
						_set_page("keys", 0)
					"back":
						_back()
			"keys":
				if key == "back":
					_back()
				elif key == "reset":
					for act in PS.KEY_ACTIONS:
						PS.set_key(_key_pid, String(act), int(PS.KEYS[_key_pid][act]))
					if PS.KEY_BINDS.has(_key_pid):
						PS.KEY_BINDS.erase(_key_pid)
					keys_changed.emit()
					RS.sfx("ui_ok")
					_show_msg("%dP 키를 기본값으로 되돌렸습니다." % _key_pid)
					_refresh()
				elif key.begins_with("k:"):
					RS.sfx("ui_ok")
					_waiting = true
					_show_msg("바꿀 키를 누르세요. (Esc 취소)", 60000)
					_refresh()
			"confirm":
				if key == "yes":
					visible = false
					RS.sfx("ui_ok")
					pause_action.emit(_confirm_what)
				else:
					_back()

	func _back() -> void:
		RS.sfx("ui_move")
		match _page:
			"keys":
				_set_page("settings", 4 if _key_pid == 1 else 5)
			"settings":
				if _in_game:
					_set_page("pause", 1)
				else:
					_close()
			"confirm":
				_set_page("pause", 2 if _confirm_what == "title" else 3)
			_:
				_close()

	# 키 설정: 새 키를 받는다
	func _capture_key(ev: InputEventKey) -> void:
		var code: int = int(ev.physical_keycode)
		if code == 0:
			code = int(ev.keycode)
		var act: String = String(_rows[_sel][0]).substr(2)
		if code == KEY_ESCAPE:
			_waiting = false
			_show_msg("취소했습니다.")
			_refresh()
			return
		if code in RESERVED:
			_show_msg("%s 키는 메뉴용이라 쓸 수 없습니다. 다른 키를 누르세요." % key_name(code), 60000)
			return
		var other: int = 2 if _key_pid == 1 else 1
		for a in PS.KEY_ACTIONS:
			if PS.key_for(other, String(a)) == code:
				_show_msg("%dP의 '%s' 키입니다. 다른 키를 누르세요." % [other, String(ACT_NAMES.get(a, a))], 60000)
				return
		var old: int = PS.key_for(_key_pid, act)
		# 같은 플레이어의 다른 동작이 쓰던 키면 서로 바꾼다
		for a in PS.KEY_ACTIONS:
			if String(a) != act and PS.key_for(_key_pid, String(a)) == code:
				PS.set_key(_key_pid, String(a), old)
				_show_msg("'%s'와 키를 서로 바꿨습니다." % String(ACT_NAMES.get(a, a)))
				break
		PS.set_key(_key_pid, act, code)
		_waiting = false
		if _msg.text.begins_with("바꿀 키") or _msg.text.ends_with("누르세요."):
			_show_msg("%s → %s" % [String(ACT_NAMES.get(act, act)), key_name(code)])
		RS.sfx("ui_ok")
		keys_changed.emit()
		_refresh()


# ---------------------------------------------------------------- 엔딩 화면 (크레딧)
# 밤하늘 위로 크레딧이 올라가고, 끝나면 THE END. 진 엔딩이면 불꽃놀이가 자주, 노멀 엔딩이면 가끔 터진다 (pixelfx)
# Enter/Space/J/패드 A 를 누르고 있으면 빨리, Esc/패드 B 는 건너뛰기. 마지막 화면에서 결정 키를 누르면 타이틀로
class EndScreen extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	const SCROLL_SPEED := 46.0   # 크레딧이 올라가는 속도 (픽셀/초)
	var _font: Font
	var _roll: Control
	var _roll_h: float = 0.0
	var _final: Control
	var _skip_hint: Label
	var _fx: Node2D
	var _phase: int = 0   # 0 = 크레딧, 1 = THE END
	var _true_end: bool = false
	var _fw_timer: float = 0.0
	var _final_at: int = 0

	func _init() -> void:
		layer = 40
		process_mode = Node.PROCESS_MODE_ALWAYS

	func build(font: Font, true_end: bool, lines: Array, sub_text: String) -> void:
		_font = font
		_true_end = true_end
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.015, 0.04)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var sky: AnimatedSprite2D = RS.fx_make("title_sky", false, 2.0)
		if sky != null:
			sky.position = Vector2(576, 648)
			sky.modulate = Color(1, 1, 1, 0.45)
			add_child(sky)
			sky.play()
		_fx = Node2D.new()
		add_child(_fx)

		_roll = Control.new()
		_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roll.position = Vector2(0, 660)
		add_child(_roll)
		var y: float = 0.0
		for l in lines:
			var kind: String = String(l[0])
			var size: int = 22
			var col := Color(0.92, 0.9, 1.0)
			var h: float = 36.0
			match kind:
				"title":
					size = 62
					col = Color(0.86, 0.8, 1.0)
					h = 88.0
				"sub":
					size = 24
					col = Color(0.75, 0.68, 0.95)
					h = 46.0
				"h":
					size = 17
					col = Color(1.0, 0.82, 0.45)
					h = 32.0
				"gap":
					h = 44.0
			if kind != "gap":
				var lb: Label = _label(String(l[1]), size, col)
				lb.position = Vector2(0, y)
				_roll.add_child(lb)
			y += h
		_roll_h = y

		_final = Control.new()
		_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_final.visible = false
		_final.modulate = Color(1, 1, 1, 0)
		add_child(_final)
		var t: Label = _label("THE END", 72, Color(0.95, 0.9, 1.0))
		t.position = Vector2(0, 220)
		_final.add_child(t)
		var s: Label = _label(sub_text, 22, Color(1.0, 0.85, 0.55) if true_end else Color(0.8, 0.75, 1.0))
		s.position = Vector2(0, 330)
		_final.add_child(s)
		var hnt: Label = _label("Enter / Space / A : 타이틀로", 16, Color(1, 1, 1, 0.5))
		hnt.position = Vector2(0, 540)
		_final.add_child(hnt)

		_skip_hint = _label("Enter 누르고 있기: 빨리     Esc / B: 건너뛰기", 14, Color(1, 1, 1, 0.35))
		_skip_hint.position = Vector2(0, 618)
		add_child(_skip_hint)

	func _label(text: String, size: int, color: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.size = Vector2(1152, float(size) + 16.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 6)
		l.modulate = color
		return l

	func _process(delta: float) -> void:
		if _phase == 0:
			var spd: float = SCROLL_SPEED * (5.0 if _fast_held() else 1.0)
			_roll.position.y -= spd * delta
			if _roll.position.y + _roll_h < 0.0:
				_show_final()
			return
		_fw_timer -= delta
		if _fw_timer <= 0.0:
			_fw_timer = randf_range(0.5, 1.1) if _true_end else randf_range(1.6, 2.8)
			var spr: AnimatedSprite2D = RS.fx_spawn_at(_fx, "end_firework", Vector2(randf_range(170.0, 982.0), randf_range(170.0, 330.0)))
			if spr != null:
				spr.z_index = 0   # 글자 뒤에서 터지게

	func _fast_held() -> bool:
		if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J):
			return true
		for d in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(d, JOY_BUTTON_A):
				return true
		return false

	func _show_final() -> void:
		if _phase == 1:
			return
		_phase = 1
		_final_at = Time.get_ticks_msec()
		_roll.visible = false
		_skip_hint.visible = false
		_final.visible = true
		var tw := create_tween()
		tw.tween_property(_final, "modulate:a", 1.0, 1.5)
		RS.sfx("level_up", 0.8, -4.0)

	func _input(event: InputEvent) -> void:
		var ok := false
		var skip := false
		if event is InputEventKey and event.pressed and not event.echo:
			ok = event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]
			skip = event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]
		elif event is InputEventJoypadButton and event.pressed:
			ok = event.button_index == JOY_BUTTON_A or event.button_index == JOY_BUTTON_START
			skip = event.button_index == JOY_BUTTON_B
		if not ok and not skip:
			return
		get_viewport().set_input_as_handled()
		if _phase == 0:
			if skip:
				_show_final()
			return
		if ok and Time.get_ticks_msec() - _final_at > 1500:
			RS.sfx("ui_ok")
			get_tree().paused = false
			get_tree().reload_current_scene()   # 다시 불러오면 타이틀 화면부터


# ---------------------------------------------------------------- 줍는 물건 (아이템, 능력 오브, 상자, 그림자 조각)
class Pickup extends Node2D:
	signal collected(pickup, who)
	var kind: String = "item"   # item, ability, chest, shard, heart, big_heart, gold, sub, potion, maxup
	var id: String = ""
	var key: String = ""
	var color: Color = Color(1, 1, 1)
	var value: int = 0          # gold: 골드 양
	var falls: bool = false     # 떨어지는 중 (바닥에 닿으면 false)
	var dropped: bool = false   # 떨어진 물건: 튀어 올랐다가 바닥에 내려앉는다 (위치 = 바닥)
	var life: float = -1.0      # 0 보다 크면 그 시간이 지나면 사라진다 (마지막 3초는 깜빡임)
	var vel: Vector2 = Vector2.ZERO
	var _t: float = 0.0
	var _fx = null              # pixelfx 하트/동전 시트
	var _near: bool = false     # sub: 플레이어가 닿아 있음 (줍기 안내 화살표)

	func _ready() -> void:
		if kind == "sub":
			add_to_group("sub_pickups")   # 서브웨폰은 닿아도 자동으로 줍지 않는다 (main 이 상호작용 키로 줍는다)
		var fx_id := ""
		var size_mul := 0.5
		match kind:
			"heart":
				fx_id = "heart"
			"big_heart":
				fx_id = "heart"   # 작은 하트와 같은 크리스탈 하트 (같은 크기, 하트 5개)
			"gold":
				fx_id = "coin"
			"potion":
				fx_id = String(PlayerScript.CONSUMABLES.get(id, {}).get("icon", ""))
			"maxup":
				fx_id = String(PlayerScript.MAX_UP.get(id, {}).get("icon", ""))
				size_mul = 0.75
		if fx_id != "":
			_fx = RoomScript.fx_make(fx_id, false, size_mul)
			if _fx != null:
				if kind == "maxup":
					_fx.position = Vector2(0, 14)   # 놓인 자리(상자 위치)에서 바닥에 맞춘다
				add_child(_fx)
				_fx.play()
				_fx.frame = randi() % 20
				if kind == "gold" and value >= 30:
					_fx.self_modulate = Color(1.0, 0.85, 1.0)   # 큰 금액은 살짝 다른 빛

	func _physics_process(delta: float) -> void:
		_t += delta
		if life > 0.0:
			life -= delta
			if life <= 0.0:
				queue_free()
				return
			visible = life > 3.0 or int(life * 10.0) % 2 == 0
		if falls:
			vel.y = minf(vel.y + 1100.0 * delta, 700.0)
			var step: Vector2 = vel * delta
			var q := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1 | 8)
			var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var n: Vector2 = hit["normal"]
				if n.y < -0.5 and vel.y > 0.0:
					global_position = hit["position"]
					falls = false   # 바닥에 내려앉음
					vel = Vector2.ZERO
				else:
					vel.x = -vel.x * 0.4   # 벽에 부딪히면 튕긴다
			else:
				global_position += step
				if global_position.y > 6000.0:
					queue_free()   # 구덩이로 떨어짐
					return
		if _fx == null:
			queue_redraw()
		if kind == "sub":
			_near = false
			for p in get_tree().get_nodes_in_group("players"):
				if touches(p):
					_near = true
					break
			return
		for p in get_tree().get_nodes_in_group("players"):
			if touches(p):
				collected.emit(self, p)
				queue_free()
				return

	# 플레이어 몸이 닿았나. 떨어진 물건은 위치가 바닥이라 판정을 조금 위로 올린다
	func touches(p) -> bool:
		if p.is_down:
			return false
		var c: Vector2 = global_position + (Vector2(0, -14) if dropped else Vector2.ZERO)
		var box := Rect2(c - Vector2(16, 16), Vector2(32, 32))
		return box.intersects(p.hurt_rect())

	func _draw() -> void:
		var bob := sin(_t * 4.0) * 3.0
		if dropped:
			bob = -16.0 + bob * 0.5   # 바닥 위에 떠 있게
		if kind == "sub" and _near:
			# 줍기 안내: 위에서 까딱이는 금색 화살표와 밝은 테두리
			var ay: float = bob - 34.0 + sin(_t * 8.0) * 2.0
			draw_colored_polygon(PackedVector2Array([Vector2(-6, ay - 5), Vector2(6, ay - 5), Vector2(0, ay + 3)]), Color(1.0, 0.88, 0.45))
			draw_arc(Vector2(0, bob), 22.0, 0.0, TAU, 28, Color(1.0, 0.9, 0.55, 0.8), 2.0)
		match kind:
			"heart", "big_heart":
				var k: float = 1.7 if kind == "big_heart" else 1.0
				draw_circle(Vector2(-3.5 * k, bob - 2.0 * k), 4.5 * k, Color(0.9, 0.2, 0.3))
				draw_circle(Vector2(3.5 * k, bob - 2.0 * k), 4.5 * k, Color(0.9, 0.2, 0.3))
				draw_colored_polygon(PackedVector2Array([Vector2(-8.0 * k, bob), Vector2(8.0 * k, bob), Vector2(0, bob + 9.0 * k)]), Color(0.9, 0.2, 0.3))
				draw_circle(Vector2(-4.0 * k, bob - 3.0 * k), 1.5 * k, Color(1, 0.8, 0.8))
			"gold":
				draw_circle(Vector2(0, bob), 7.0, Color(0.95, 0.75, 0.2))
				draw_circle(Vector2(0, bob), 4.5, Color(1.0, 0.88, 0.4))
			"sub":
				draw_circle(Vector2(0, bob), 20.0, Color(1.0, 0.85, 0.4, 0.2 + 0.08 * sin(_t * 5.0)))
				if not RoomScript.draw_item_icon(self, "sub_" + id, Vector2(0, bob), 2):
					_sub_icon(Vector2(0, bob))
			"ability":
				draw_circle(Vector2(0, bob), 24.0, Color(1.0, 0.85, 0.3, 0.18))
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, bob - 14), Vector2(11, bob), Vector2(0, bob + 14), Vector2(-11, bob)]),
					Color(1.0, 0.85, 0.3))
				draw_circle(Vector2(0, bob), 4.0, Color(1, 1, 1))
			"shard":
				draw_circle(Vector2(0, bob), 26.0, Color(0.7, 0.4, 1.0, 0.2))
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, bob - 16), Vector2(9, bob - 2), Vector2(5, bob + 14), Vector2(-5, bob + 14), Vector2(-9, bob - 2)]),
					Color(0.75, 0.45, 1.0))
				draw_circle(Vector2(0, bob), 3.5, Color(1, 1, 1))
			"potion":
				if _fx == null:   # 이펙트 시트가 없을 때만 도형으로
					draw_circle(Vector2(0, bob - 6.0), 7.0, Color(0.85, 0.2, 0.3))
					draw_rect(Rect2(-2.5, bob - 17.0, 5, 6), Color(0.8, 0.85, 0.9))
					draw_rect(Rect2(-3, bob - 20.0, 6, 3), Color(0.55, 0.38, 0.22))
			"maxup":
				if _fx == null:
					var mc: Color = Color(0.95, 0.25, 0.35) if id == "hp_up" else Color(0.6, 0.35, 1.0)
					draw_circle(Vector2(0, bob), 22.0, Color(mc.r, mc.g, mc.b, 0.18))
					draw_colored_polygon(PackedVector2Array([
						Vector2(0, bob - 12), Vector2(10, bob - 3), Vector2(0, bob + 12), Vector2(-10, bob - 3)]), mc)
					draw_circle(Vector2(-3, bob - 4), 2.5, Color(1, 1, 1))
			"chest":
				draw_rect(Rect2(-14, -6, 28, 16), Color(0.5, 0.32, 0.18))
				draw_rect(Rect2(-14, -12, 28, 7), Color(0.38, 0.24, 0.13))
				draw_rect(Rect2(-3, -8, 6, 8), Color(0.95, 0.8, 0.3))
			_:
				if kind == "item" and RoomScript.item_icon(id) != null:
					# 떨어진 장비: 등급 색 빛무리 위에 도트 아이콘
					var rc: Color = PlayerScript.rarity_color(id)
					draw_circle(Vector2(0, bob), 20.0, Color(rc.r, rc.g, rc.b, 0.16 + 0.06 * sin(_t * 5.0)))
					RoomScript.draw_item_icon(self, id, Vector2(0, bob), 2)
					return
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, bob - 9), Vector2(8, bob), Vector2(0, bob + 9), Vector2(-8, bob)]), color)
				draw_circle(Vector2(0, bob), 2.5, Color(1, 1, 1))

	# 서브웨폰 아이콘 (단검 / 도끼 / 성수 / 십자가)
	func _sub_icon(c: Vector2) -> void:
		match id:
			"dagger":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3), c + Vector2(14, 0), c + Vector2(-4, 3)]), Color(0.9, 0.92, 0.95))
				draw_line(c + Vector2(-5, -7), c + Vector2(-5, 7), Color(0.85, 0.7, 0.4), 3.0)
				draw_line(c + Vector2(-5, 0), c + Vector2(-13, 0), Color(0.5, 0.35, 0.25), 3.0)
			"axe":
				draw_line(c + Vector2(-2, 12), c + Vector2(-2, -12), Color(0.6, 0.45, 0.28), 4.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -12), c + Vector2(12, -15), c + Vector2(13, 2), c + Vector2(-1, -2)]), Color(0.8, 0.82, 0.88))
			"holy_water":
				draw_circle(c + Vector2(0, 3), 8.0, Color(0.75, 0.85, 1.0, 0.9))
				draw_circle(c + Vector2(0, 4), 5.5, Color(0.45, 0.65, 1.0))
				draw_rect(Rect2(c + Vector2(-2.5, -10), Vector2(5, 6)), Color(0.8, 0.88, 1.0))
				draw_rect(Rect2(c + Vector2(-3, -13), Vector2(6, 3)), Color(0.55, 0.38, 0.22))
			"cross":
				draw_rect(Rect2(c + Vector2(-3, -12), Vector2(6, 24)), Color(1.0, 0.85, 0.4))
				draw_rect(Rect2(c + Vector2(-12, -3), Vector2(24, 6)), Color(1.0, 0.85, 0.4))
				draw_rect(Rect2(c + Vector2(-1, -10), Vector2(2, 20)), Color(1, 1, 0.85))

# ---------------------------------------------------------------- 상점 창 (사기 / 팔기)
# ←→ 사기/팔기 탭, ↑↓ 고르기, Enter/A 사기(팔기는 한 번 더 눌러 확인), Q/E 또는 LB/RB 비교할 캐릭터, Esc/B 닫기
class ShopMenu extends CanvasLayer:
	const PS := preload("res://scripts/player.gd")
	const RS := preload("res://scripts/room.gd")   # 효과음 (RS.sfx)
	const SCORE_CAP_BASE := 16.0      # 1구역 휴식처에서 파는 장비의 최고 점수
	const SCORE_CAP_PER_ZONE := 8.0   # 구역이 하나 깊어질 때마다 늘어나는 점수
	const SELL_RATE := 0.25           # 되팔 때 받는 값 (사는 값의 비율)
	const PRICE_CURVE := 0.25         # 값 = 20 + 점수x8 + 점수²x이 값 (2026-12-13 밸런스: 0.5 -> 0.25, 후반 장비가 너무 비쌌음)
	const ORIGIN := Vector2(126, 54)
	const PANEL_SIZE := Vector2(900, 540)
	const ROWS := 11
	const ROW_H := 34.0
	const SHOW_STATS := ["atk", "mag", "def", "mdef", "max_hp", "max_mp", "str", "con", "int", "mnd", "lck"]
	const STAT_NAMES := {"atk": "공격력", "mag": "마법력", "def": "방어력", "mdef": "마법 방어", "max_hp": "체력", "max_mp": "마나",
		"str": "힘", "con": "체질", "int": "지능", "mnd": "정신력", "lck": "행운"}
	signal closed

	var font: Font
	var _canvas: Control
	var _active: bool = false
	var _opened_at: int = 0
	var _main = null
	var _stock: Array = []
	var _chars: Array = []
	var _ci: int = 0
	var _levels: Dictionary = {}
	var _actives: Array = []
	var _bag: Array = []
	var _bag_max: int = 48
	var _tab: String = "buy"
	var _index: int = 0
	var _scroll: int = 0
	var _armed: int = -1
	var _msg: String = ""
	var _msg_color: Color = Color(1, 1, 1)
	var _msg_until: int = 0
	var _stick_next: int = 0

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(f: Font) -> void:
		font = f
		_canvas = InvCanvas.new()   # 그리기는 인벤토리와 같은 캔버스를 쓴다 (menu.paint 호출)
		_canvas.menu = self
		add_child(_canvas)

	# 값 (골드). 점수가 높을수록 비싸진다
	static func price_of(id: String) -> int:
		if id.begins_with("use:"):
			return int(PS.CONSUMABLES[id.substr(4)]["price"])
		var s: float = PS.item_score(id)
		var p: float = 20.0 + s * 8.0 + s * s * PRICE_CURVE
		return maxi(int(round(p / 10.0)) * 10, 10)

	# 구역 한정 상품인가 (ITEMS 의 shop_zone)
	static func is_local(id: String) -> bool:
		return not id.begins_with("use:") and int(PS.ITEMS[id].get("shop_zone", 0)) > 0

	static func sell_price_of(id: String) -> int:
		return maxi(int(round(float(price_of(id)) * SELL_RATE / 5.0)) * 5, 5)

	func open(main, stock: Array, chars: Array, start_char: String, levels: Dictionary, actives: Array, bag: Array, bag_max: int) -> void:
		_main = main
		_stock = stock
		_chars = chars
		_ci = maxi(chars.find(start_char), 0)
		_levels = levels
		_actives = actives
		_bag = bag
		_bag_max = bag_max
		_tab = "buy"
		_index = 0
		_scroll = 0
		_armed = -1
		_msg = ""
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _close() -> void:
		_active = false
		visible = false
		get_tree().paused = false
		closed.emit()

	func _process(_delta: float) -> void:
		if _active:
			_canvas.queue_redraw()

	func _list() -> Array:
		return _stock if _tab == "buy" else _bag

	func _char() -> String:
		return String(_chars[_ci])

	func _say(text: String, col: Color = Color(1.0, 0.95, 0.7)) -> void:
		_msg = text
		_msg_color = col
		_msg_until = Time.get_ticks_msec() + 2600

	func _gold() -> int:
		return int(_main.gold) if _main != null else 0

	# ---------- 입력
	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var dir := Vector2i.ZERO
		var ok := false
		var cancel := false
		var step := 0
		if event is InputEventKey and event.pressed:
			if event.echo and event.keycode not in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
				get_viewport().set_input_as_handled()
				return
			match event.keycode:
				KEY_UP, KEY_W:
					dir = Vector2i(0, -1)
				KEY_DOWN, KEY_S:
					dir = Vector2i(0, 1)
				KEY_LEFT, KEY_A:
					dir = Vector2i(-1, 0)
				KEY_RIGHT, KEY_D:
					dir = Vector2i(1, 0)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_BACKSPACE, KEY_X, KEY_TAB, KEY_I:
					cancel = true
				KEY_Q, KEY_PAGEUP:
					step = -1
				KEY_E, KEY_PAGEDOWN:
					step = 1
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					dir = Vector2i(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					dir = Vector2i(0, 1)
				JOY_BUTTON_DPAD_LEFT:
					dir = Vector2i(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					dir = Vector2i(1, 0)
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
					cancel = true
				JOY_BUTTON_LEFT_SHOULDER:
					step = -1
				JOY_BUTTON_RIGHT_SHOULDER:
					step = 1
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 \
				and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
			if Time.get_ticks_msec() >= _stick_next:
				_stick_next = Time.get_ticks_msec() + 180
				if event.axis == JOY_AXIS_LEFT_X:
					dir = Vector2i(1 if event.axis_value > 0.0 else -1, 0)
				else:
					dir = Vector2i(0, 1 if event.axis_value > 0.0 else -1)
		else:
			if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
				get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		if cancel:
			RS.sfx("ui_move")   # 효과음
			_close()
		elif step != 0:
			if _chars.size() > 1:
				RS.sfx("ui_move")   # 효과음
				_ci = (_ci + step + _chars.size()) % _chars.size()
				_say("비교: %s  (%s)" % [String(PS.CHARS[_char()]["name"]), String(PS.CHARS[_char()]["job"])])
		elif dir.x != 0:
			RS.sfx("ui_move")   # 효과음
			_tab = "sell" if _tab == "buy" else "buy"
			_index = 0
			_scroll = 0
			_armed = -1
		elif dir.y != 0:
			var n: int = _list().size()
			if n > 0:
				RS.sfx("ui_move")   # 효과음
				_index = (_index + dir.y + n) % n
				_armed = -1
				_fix_scroll()
		elif ok:
			if _tab == "buy":
				_buy()
			else:
				_sell()

	func _fix_scroll() -> void:
		if _index < _scroll:
			_scroll = _index
		elif _index >= _scroll + ROWS:
			_scroll = _index - ROWS + 1
		_scroll = clampi(_scroll, 0, maxi(_list().size() - ROWS, 0))

	func _buy() -> void:
		if _index >= _stock.size():
			return
		var id: String = String(_stock[_index])
		var price: int = price_of(id)
		if _gold() < price:
			RS.sfx("ui_move", 0.6)   # 효과음 (낮은 소리 = 안 됨)
			_say("골드가 부족합니다  (%d G 필요)" % price, Color(1.0, 0.5, 0.45))
			return
		if id.begins_with("use:"):
			var cid: String = id.substr(4)
			if not PS.pouch_add(cid):
				RS.sfx("ui_move", 0.6)
				_say("더 들 수 없습니다  (최대 %d개)" % int(PS.CONSUMABLES[cid]["max"]), Color(1.0, 0.5, 0.45))
				return
			_main.add_gold(-price)
			RS.sfx("pickup")   # 효과음
			_say("%s 구입  (-%d G)   가진 개수 %d" % [String(PS.CONSUMABLES[cid]["name"]), price, PS.pouch_count(cid)])
			return
		if _bag.size() >= _bag_max:
			RS.sfx("ui_move", 0.6)
			_say("가방이 가득 찼습니다. 팔기 탭에서 정리하세요", Color(1.0, 0.5, 0.45))
			return
		_main.add_gold(-price)
		_bag.append(id)
		RS.sfx("pickup")   # 효과음
		_say("%s 구입  (-%d G)   인벤토리(I)에서 장착하세요" % [String(PS.ITEMS[id]["name"]), price])

	func _sell() -> void:
		if _index >= _bag.size():
			return
		var id: String = String(_bag[_index])
		var val: int = sell_price_of(id)
		if _armed != _index:
			_armed = _index
			RS.sfx("ui_move")
			_say("한 번 더 누르면 %s 을(를) %d G에 팝니다" % [String(PS.ITEMS[id]["name"]), val], Color(1.0, 0.8, 0.4))
			return
		_armed = -1
		_bag.remove_at(_index)
		_main.add_gold(val)
		RS.sfx("chest", 1.3)   # 효과음 (동전 소리 대신 밝은 상자 소리)
		_say("%s 판매  (+%d G)" % [String(PS.ITEMS[id]["name"]), val])
		if _index >= _bag.size():
			_index = maxi(_bag.size() - 1, 0)
		_fix_scroll()

	# ---------- 그리기
	func _use_color(cid: String) -> Color:
		match cid:
			"potion":
				return Color(0.95, 0.3, 0.35)
			"hi_potion":
				return Color(1.0, 0.45, 0.85)
			"ether":
				return Color(0.4, 0.7, 1.0)
			"antidote":
				return Color(0.45, 0.85, 0.45)
			"elixir":
				return Color(1.0, 0.8, 0.3)
		return Color(1, 1, 1)

	func _item_kind(id: String) -> String:
		var it: Dictionary = PS.ITEMS[id]
		var s: String = String(PS.SLOT_LABELS.get(String(it["slot"]), String(it["slot"])))
		if it.has("wtype"):
			s += " / " + String(PS.WTYPE_LABELS.get(String(it["wtype"]), ""))
		elif it.has("atype"):
			s += " / " + String(PS.ATYPE_LABELS.get(String(it["atype"]), ""))
		if PS.is_two_handed(id):
			s += " (양손)"
		return s

	func paint(c: Control) -> void:
		var vs: Vector2 = c.get_viewport_rect().size
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
		var panel := Rect2(ORIGIN, PANEL_SIZE)
		c.draw_rect(panel, Color(0.06, 0.04, 0.05, 0.98))
		c.draw_rect(panel, Color(0.75, 0.55, 0.3), false, 2.0)
		c.draw_string(font, ORIGIN + Vector2(24, 38), "상점  -  떠돌이 상인", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.85, 0.55))
		c.draw_string(font, ORIGIN + Vector2(0, 38), "%d G" % _gold(), HORIZONTAL_ALIGNMENT_RIGHT, PANEL_SIZE.x - 28.0, 24, Color(1.0, 0.85, 0.3))
		c.draw_circle(ORIGIN + Vector2(PANEL_SIZE.x - 40.0 - float(str(_gold()).length() + 2) * 13.0, 30), 9.0, Color(1.0, 0.8, 0.25))   # 동전 표시

		# 탭
		var tabs := [["buy", "사기"], ["sell", "팔기"]]
		for i in range(2):
			var r := Rect2(ORIGIN + Vector2(24 + i * 130, 56), Vector2(120, 34))
			var on: bool = _tab == String(tabs[i][0])
			c.draw_rect(r, Color(0.35, 0.22, 0.12) if on else Color(0.14, 0.1, 0.09))
			c.draw_rect(r, Color(1.0, 0.8, 0.45) if on else Color(0.4, 0.32, 0.25), false, 2.0)
			c.draw_string(font, r.position + Vector2(0, 24), String(tabs[i][1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18,
				Color(1, 0.95, 0.8) if on else Color(0.7, 0.65, 0.6))
		c.draw_string(font, ORIGIN + Vector2(300, 80), "◀ ▶ 탭 바꾸기", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.45))

		# 목록
		var list: Array = _list()
		var lx: float = ORIGIN.x + 24.0
		var ly: float = ORIGIN.y + 104.0
		var lw: float = 470.0
		if list.is_empty():
			var empty_text: String = "팔 물건이 없습니다 (가방이 비어 있음)" if _tab == "sell" else "지금 팔 물건이 없습니다"
			c.draw_string(font, Vector2(lx + 12, ly + 26), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.7, 0.75))
		for row in range(ROWS):
			var i: int = _scroll + row
			if i >= list.size():
				break
			var id: String = String(list[i])
			var r := Rect2(Vector2(lx, ly + float(row) * ROW_H), Vector2(lw, ROW_H - 4.0))
			var sel: bool = i == _index
			c.draw_rect(r, Color(0.3, 0.2, 0.12, 0.95) if sel else Color(0.1, 0.08, 0.08, 0.9))
			if sel:
				c.draw_rect(r, Color(1.0, 0.8, 0.45), false, 2.0)
			var is_use: bool = id.begins_with("use:")
			if is_use:
				var cu: String = id.substr(4)
				if not RS.draw_item_icon(c, "use_" + cu, r.position + Vector2(14, 15), 1):
					c.draw_circle(r.position + Vector2(14, 15), 6.0, _use_color(cu))   # 물약 색 동그라미 (그림이 없을 때)
				var have: String = "  (%d/%d)" % [PS.pouch_count(cu), int(PS.CONSUMABLES[cu]["max"])]
				c.draw_string(font, r.position + Vector2(28, 21), String(PS.CONSUMABLES[cu]["name"]) + have, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, Color(0.95, 0.92, 0.85))
			else:
				if not RS.draw_item_icon(c, id, r.position + Vector2(14, 15), 1):
					c.draw_rect(Rect2(r.position + Vector2(8, 9), Vector2(12, 12)), PS.rarity_color(id))
				var usable: bool = PS.can_use(_char(), id) == ""
				var name_col: Color = Color(0.95, 0.92, 0.85) if usable else Color(0.55, 0.52, 0.5)
				var nm: String = String(PS.ITEMS[id]["name"])
				if is_local(id):
					nm = "★ " + nm   # 이 구역 한정
				c.draw_string(font, r.position + Vector2(28, 21), nm, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, name_col)
			var val: int = price_of(id) if _tab == "buy" else sell_price_of(id)
			var val_col: Color = Color(1.0, 0.85, 0.35)
			if _tab == "buy" and val > _gold():
				val_col = Color(0.85, 0.4, 0.35)
			c.draw_string(font, r.position + Vector2(0, 21), "%d G" % val, HORIZONTAL_ALIGNMENT_RIGHT, lw - 12.0, 16, val_col)
		if _scroll > 0:
			c.draw_string(font, Vector2(lx + lw * 0.5 - 6.0, ly - 4.0), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))
		if _scroll + ROWS < list.size():
			c.draw_string(font, Vector2(lx + lw * 0.5 - 6.0, ly + float(ROWS) * ROW_H + 10.0), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))

		# 오른쪽: 고른 아이템 설명과 장착 비교
		var dx: float = ORIGIN.x + 520.0
		var dy: float = ORIGIN.y + 104.0
		c.draw_rect(Rect2(Vector2(dx, dy), Vector2(356, 374)), Color(0.09, 0.07, 0.08, 0.9))
		var ch: String = _char()
		var kit: Dictionary = PS.CHARS[ch]
		var who: String = "%s (%s)" % [String(kit["name"]), String(kit["job"])]
		if _chars.size() > 1:
			who = "◀ Q   " + who + "   E ▶"
		c.draw_string(font, Vector2(dx + 14, dy + 24), "비교: " + who, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(0.8, 0.85, 1.0))
		if _index < list.size() and String(list[_index]).begins_with("use:"):
			# 소모품 설명
			var cu2: String = String(list[_index]).substr(4)
			var cd: Dictionary = PS.CONSUMABLES[cu2]
			RS.draw_item_icon(c, "use_" + cu2, Vector2(dx + 316, dy + 66), 3)
			c.draw_string(font, Vector2(dx + 14, dy + 54), String(cd["name"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 20, _use_color(cu2))
			c.draw_string(font, Vector2(dx + 14, dy + 76), "소모품 (파티 공용 주머니)", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.75, 0.72, 0.68))
			c.draw_string(font, Vector2(dx + 14, dy + 108), String(cd["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(0.9, 0.9, 0.95))
			c.draw_string(font, Vector2(dx + 14, dy + 134), "가진 개수  %d / %d" % [PS.pouch_count(cu2), int(cd["max"])], HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(0.8, 0.85, 1.0))
			var how: String = "쓰러질 때 저절로 쓰입니다" if cu2 == "elixir" else "R 마시기 / F 고르기  (패드 LT / L3)"
			c.draw_string(font, Vector2(dx + 14, dy + 160), how, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1, 1, 1, 0.55))
		elif _index < list.size():
			var id2: String = String(list[_index])
			var it: Dictionary = PS.ITEMS[id2]
			RS.draw_item_icon(c, id2, Vector2(dx + 316, dy + 66), 3)
			c.draw_string(font, Vector2(dx + 14, dy + 54), String(it["name"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 20, PS.rarity_color(id2))
			c.draw_string(font, Vector2(dx + 14, dy + 76), _item_kind(id2), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.75, 0.72, 0.68))
			if is_local(id2):
				c.draw_string(font, Vector2(dx + 14, dy + 96), "★ %d구역 휴식처에서만 파는 한정 상품" % int(PS.ITEMS[id2]["shop_zone"]), HORIZONTAL_ALIGNMENT_LEFT, 300.0, 13, Color(1.0, 0.82, 0.4))
			var why: String = PS.can_use(ch, id2)
			var gear: Dictionary = PS.gear_of(ch)
			var key: String = PS.target_key_in(gear, id2)
			var y: float = dy + (122.0 if is_local(id2) else 104.0)
			if why != "":
				c.draw_string(font, Vector2(dx + 14, y), why, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1.0, 0.5, 0.45))
				y += 24.0
			elif key == "":
				c.draw_string(font, Vector2(dx + 14, y), "양손 무기를 들고 있어 방패를 쓸 수 없습니다", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1.0, 0.5, 0.45))
				y += 24.0
			else:
				var cur: String = String(gear.get(key, ""))
				var cur_name: String = "없음" if cur == "" else String(PS.ITEMS[cur]["name"])
				c.draw_string(font, Vector2(dx + 14, y), "지금 장착: " + cur_name, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.75, 0.75, 0.8))
				y += 26.0
				var lv: int = int(_levels.get(ch, 1))
				var before: Dictionary = PS.stats_for(ch, lv, gear)
				var g2: Dictionary = gear.duplicate()
				PS.equip_in(g2, id2, key)
				var after: Dictionary = PS.stats_for(ch, lv, g2)
				var shown := 0
				for k in SHOW_STATS:
					var ks: String = String(k)
					var a: int = int(after.get(ks, 0))
					var b: int = int(before.get(ks, 0))
					if a == b:
						continue
					var col: Color = Color(0.5, 1.0, 0.55) if a > b else Color(1.0, 0.5, 0.45)
					var line: String = "%s   %d  →  %d   (%s%d)" % [String(STAT_NAMES[ks]), b, a, "+" if a > b else "", a - b]
					c.draw_string(font, Vector2(dx + 14, y), line, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, col)
					y += 22.0
					shown += 1
				if shown == 0:
					c.draw_string(font, Vector2(dx + 14, y), "능력치 변화 없음", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.7, 0.7, 0.75))
					y += 22.0
			if it.has("ranged"):
				c.draw_string(font, Vector2(dx + 14, y + 6.0), "원거리 공격(K)이 바뀝니다", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.8, 0.7, 1.0))
			elif it.has("status"):
				c.draw_string(font, Vector2(dx + 14, y + 6.0), "공격 시 가끔 %s" % String(PS.STATUS_LABELS.get(String(it["status"]), "")), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.6, 1.0, 0.6))

		# 가방 칸 수 / 메시지 / 조작 안내
		c.draw_string(font, ORIGIN + Vector2(24, PANEL_SIZE.y - 46.0), "가방  %d / %d" % [_bag.size(), _bag_max], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.75, 0.8))
		if _msg != "" and Time.get_ticks_msec() < _msg_until:
			c.draw_string(font, ORIGIN + Vector2(0, PANEL_SIZE.y - 46.0), _msg, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 16, _msg_color)
		var hint: String = "↑↓ 고르기   ◀▶ 사기/팔기   Enter / A  %s   Q/E (LB/RB) 비교 캐릭터   Esc / B 닫기" % ("사기" if _tab == "buy" else "팔기(두 번)")
		c.draw_string(font, ORIGIN + Vector2(0, PANEL_SIZE.y - 18.0), hint, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 14, Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- 휴식처의 떠돌이 상인 (그리기만, 충돌 없음)
# 위치(position)는 발밑 바닥. 위로 그린다
class Merchant extends Node2D:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var wood := Color(0.32, 0.2, 0.12)
		var wood_hi := Color(0.45, 0.3, 0.17)
		var cloth := Color(0.42, 0.12, 0.14)
		var cloak := Color(0.16, 0.12, 0.2)
		# 노점 탁자 (오른쪽)
		draw_rect(Rect2(10, -34, 56, 6), wood_hi)
		draw_rect(Rect2(14, -28, 6, 28), wood)
		draw_rect(Rect2(56, -28, 6, 28), wood)
		draw_rect(Rect2(10, -28, 56, 10), Color(0.26, 0.17, 0.1))
		# 탁자 위 물건: 동전 더미, 물약 병, 작은 상자
		for i in range(4):
			draw_circle(Vector2(24 + i * 4, -37 - i * 2), 4.0, Color(1.0, 0.8, 0.25))
		draw_rect(Rect2(40, -46, 8, 12), Color(0.3, 0.6, 0.9, 0.85))
		draw_rect(Rect2(42, -50, 4, 4), Color(0.6, 0.45, 0.3))
		draw_rect(Rect2(52, -44, 12, 10), Color(0.5, 0.32, 0.18))
		# 천막 기둥과 차양
		draw_rect(Rect2(-36, -120, 5, 120), wood)
		draw_rect(Rect2(64, -120, 5, 120), wood)
		var sway := sin(_t * 1.5) * 1.5
		var awn := PackedVector2Array([Vector2(-44, -124), Vector2(76, -124), Vector2(72, -104 + sway), Vector2(-40, -104 + sway)])
		draw_colored_polygon(awn, cloth)
		for i in range(6):
			var x0: float = -40.0 + float(i) * 19.0
			draw_colored_polygon(PackedVector2Array([Vector2(x0, -104 + sway), Vector2(x0 + 19, -104 + sway), Vector2(x0 + 9.5, -96 + sway)]),
				cloth if i % 2 == 0 else Color(0.75, 0.6, 0.35))
		# 두건 쓴 상인 (왼쪽)
		var bob := sin(_t * 2.0) * 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(-26, 0), Vector2(6, 0), Vector2(0, -50 + bob), Vector2(-20, -50 + bob)]), cloak)
		draw_circle(Vector2(-10, -58 + bob), 13.0, cloak)
		draw_colored_polygon(PackedVector2Array([Vector2(-22, -60 + bob), Vector2(-10, -78 + bob), Vector2(2, -60 + bob)]), cloak)
		draw_circle(Vector2(-10, -56 + bob), 8.0, Color(0.05, 0.04, 0.06))
		# 빛나는 눈
		var blink: float = 0.0 if fposmod(_t, 4.0) < 0.12 else 1.0
		draw_circle(Vector2(-13, -57 + bob), 1.6 * blink, Color(1.0, 0.85, 0.4))
		draw_circle(Vector2(-7, -57 + bob), 1.6 * blink, Color(1.0, 0.85, 0.4))
		# 손에 든 등불 (흔들림)
		var lx: float = -30.0 + sin(_t * 2.2) * 2.0
		draw_line(Vector2(-22, -38 + bob), Vector2(lx, -30), Color(0.3, 0.25, 0.2), 2.0)
		draw_circle(Vector2(lx, -24), 14.0 + sin(_t * 6.0), Color(1.0, 0.7, 0.3, 0.16))
		draw_rect(Rect2(lx - 4, -30, 8, 10), Color(1.0, 0.75, 0.35))
		# 간판
		var f: Font = ThemeDB.fallback_font
		draw_string(f, Vector2(-44, -132), "SHOP", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, Color(1.0, 0.82, 0.45, 0.95))
		draw_string(f, Vector2(-44, -150), "E : Shop", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 13, Color(1, 1, 1, 0.55))
