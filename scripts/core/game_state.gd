extends Node

signal stats_changed
signal quest_updated
signal notice_requested(text: String)
signal realm_ascended(new_realm_name: String, realm_index: int)
signal loot_acquired(item: Dictionary)

const SAVE_PATH: String = "user://save_slot_1.json"
const DATA_PATH: String = "res://data/game_data.json"

const QUALITY_ORDER: Array[String] = ["performance", "balanced", "ultra"]
const QUALITY_LABELS: Dictionary = {
	"performance": "流畅",
	"balanced": "均衡",
	"ultra": "极致",
}

const CAMERA_PRESETS: Array[Dictionary] = [
	{"name": "原神越肩", "deg": "18°", "pitch": -0.32, "dist": 7.6, "height": 2.15, "fov": 54.0},
	{"name": "仙侠标准", "deg": "32°", "pitch": -0.54, "dist": 11.4, "height": 2.35, "fov": 50.0},
	{"name": "高空俯瞰", "deg": "50°", "pitch": -0.84, "dist": 17.5, "height": 2.40, "fov": 48.0},
]

const GEAR_POOL: Array[Dictionary] = [
	{"name": "青锋木剑", "slot": "weapon", "rarity": "common", "atk": 6, "hp": 0, "def": 0},
	{"name": "玄铁流云剑", "slot": "weapon", "rarity": "fine", "atk": 18, "hp": 25, "def": 0},
	{"name": "碧玉灵霄剑", "slot": "weapon", "rarity": "spirit", "atk": 38, "hp": 60, "def": 4},
	{"name": "太初问心剑", "slot": "weapon", "rarity": "immortal", "atk": 72, "hp": 110, "def": 10},
	{"name": "鸿蒙诛仙剑", "slot": "weapon", "rarity": "divine", "atk": 130, "hp": 220, "def": 18},
	{"name": "素白道袍", "slot": "robe", "rarity": "common", "atk": 0, "hp": 35, "def": 4},
	{"name": "青竹云纹裳", "slot": "robe", "rarity": "fine", "atk": 4, "hp": 95, "def": 12},
	{"name": "流光鹤羽袍", "slot": "robe", "rarity": "spirit", "atk": 10, "hp": 190, "def": 24},
	{"name": "星河霓裳衣", "slot": "robe", "rarity": "immortal", "atk": 20, "hp": 360, "def": 42},
	{"name": "玉清道冠", "slot": "crown", "rarity": "fine", "atk": 6, "hp": 70, "def": 8},
	{"name": "紫金定星冠", "slot": "crown", "rarity": "spirit", "atk": 14, "hp": 145, "def": 16},
	{"name": "太乙神玉佩", "slot": "jade", "rarity": "immortal", "atk": 24, "hp": 260, "def": 20},
]

const RARITY_COLORS: Dictionary = {
	"common": Color("#d6d6d2"),
	"fine": Color("#55c69d"),
	"spirit": Color("#4fa9ff"),
	"immortal": Color("#d38cff"),
	"divine": Color("#ffbe45"),
}

const RARITY_LABELS: Dictionary = {
	"common": "凡品",
	"fine": "精品",
	"spirit": "灵器",
	"immortal": "仙器",
	"divine": "鸿蒙神器",
}

var game_data: Dictionary = {}
var realms: Array[Dictionary] = []
var chapters: Array[Dictionary] = []
var npcs: Array[Dictionary] = []
var quests: Array[Dictionary] = []
var arts: Dictionary = {}

# Player RPG progression
var realm_index: int = 0
var level: int = 1
var xp: int = 0
var xp_needed: int = 100
var hp: int = 160
var max_hp: int = 160
var spirit: float = 100.0
var max_spirit: float = 100.0
var attack_power: int = 24
var defense: int = 8
var crit_rate: float = 0.12
var spirit_stones: int = 120
var pills: int = 1
var kills: int = 0
var boss_defeated: bool = false
var active_quest_index: int = 0
var quest_kills: int = 0
var quest_talked_npcs: Array[String] = []
var inventory: Array[Dictionary] = []
var equipped: Dictionary = {}
var quality_preset: String = "balanced"
var camera_preset_index: int = 0
var selected_chapter: int = 1

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_register_input_actions()
	_load_game_data()
	_init_starter_gear()
	recalculate_stats(true)

func _register_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_back", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("jump", [KEY_SPACE])
	_ensure_key_action("dodge", [KEY_SHIFT])
	_ensure_key_action("fly_toggle", [KEY_C])
	_ensure_key_action("fly_down", [KEY_CTRL])
	_ensure_key_action("orbit_left", [KEY_Q])
	_ensure_key_action("orbit_right", [KEY_E])
	_ensure_key_action("attack", [KEY_J], true)
	_ensure_key_action("skill_1", [KEY_1])
	_ensure_key_action("skill_2", [KEY_2])
	_ensure_key_action("skill_3", [KEY_3])
	_ensure_key_action("interact", [KEY_F])
	_ensure_key_action("camera_preset", [KEY_V])
	_ensure_key_action("toggle_panel", [KEY_TAB])
	_ensure_key_action("summon_boss", [KEY_B])
	_ensure_key_action("breakthrough", [KEY_R])
	_ensure_key_action("cycle_quality", [KEY_F9])

func _ensure_key_action(action_name: String, keys: Array[int], include_left_click: bool = false) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_erase_events(action_name)
	for k: int in keys:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action_name, ev)
	if include_left_click:
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event(action_name, mb)

func _load_game_data() -> void:
	realms.clear()
	chapters.clear()
	npcs.clear()
	quests.clear()
	arts.clear()
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("Missing game_data.json at " + DATA_PATH)
		return
	var file: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	game_data = parsed as Dictionary
	var raw_realms: Array = game_data.get("realms", [])
	for r: Variant in raw_realms:
		if typeof(r) == TYPE_DICTIONARY:
			realms.append(r as Dictionary)
	var raw_chapters: Array = game_data.get("chapters", [])
	for ch: Variant in raw_chapters:
		if typeof(ch) == TYPE_DICTIONARY:
			chapters.append(ch as Dictionary)
	var raw_npcs: Array = game_data.get("npcs", [])
	for n: Variant in raw_npcs:
		if typeof(n) == TYPE_DICTIONARY:
			npcs.append(n as Dictionary)
	var raw_quests: Array = game_data.get("quests", [])
	for q: Variant in raw_quests:
		if typeof(q) == TYPE_DICTIONARY:
			quests.append(q as Dictionary)
	var raw_arts: Variant = game_data.get("arts", {})
	if typeof(raw_arts) == TYPE_DICTIONARY:
		arts = raw_arts as Dictionary

func _init_starter_gear() -> void:
	if equipped.is_empty():
		var starter_sword: Dictionary = GEAR_POOL[0].duplicate(true)
		var starter_robe: Dictionary = GEAR_POOL[5].duplicate(true)
		inventory = [starter_sword, starter_robe]
		equipped = {
			"weapon": starter_sword,
			"robe": starter_robe,
		}

func get_current_realm() -> Dictionary:
	if realms.is_empty():
		return {"index": 0, "name": "凡胎境", "formTier": 0, "formName": "素衣剑客", "color": "#2B7A78", "levelCap": 5, "hpBonus": 0, "atkBonus": 0, "defBonus": 0, "pillCost": 0}
	var idx: int = clampi(realm_index, 0, realms.size() - 1)
	return realms[idx]

func get_next_realm() -> Dictionary:
	if realms.is_empty() or realm_index >= realms.size() - 1:
		return {}
	return realms[realm_index + 1]

func get_combat_power() -> int:
	return attack_power * 6 + int(max_hp * 0.45) + defense * 8 + realm_index * 180

func recalculate_stats(fill_hp: bool = false) -> void:
	var r: Dictionary = get_current_realm()
	var hp_bonus: int = int(r.get("hpBonus", 0))
	var atk_bonus: int = int(r.get("atkBonus", 0))
	var def_bonus: int = int(r.get("defBonus", 0))
	var g_hp: int = 0
	var g_atk: int = 0
	var g_def: int = 0
	for slot_key: Variant in equipped.keys():
		var item: Variant = equipped[slot_key]
		if typeof(item) == TYPE_DICTIONARY:
			var idict: Dictionary = item as Dictionary
			g_hp += int(idict.get("hp", 0))
			g_atk += int(idict.get("atk", 0))
			g_def += int(idict.get("def", 0))
	max_hp = 140 + (level - 1) * 28 + hp_bonus + g_hp
	attack_power = 20 + (level - 1) * 5 + atk_bonus + g_atk
	defense = 6 + (level - 1) * 2 + def_bonus + g_def
	max_spirit = 100.0 + float(realm_index * 20)
	xp_needed = 85 + (level - 1) * 55
	crit_rate = clampf(0.10 + float(realm_index) * 0.03, 0.10, 0.45)
	if fill_hp:
		hp = max_hp
		spirit = max_spirit
	else:
		hp = clampi(hp, 1, max_hp)
		spirit = clampf(spirit, 0.0, max_spirit)
	stats_changed.emit()

func add_xp(amount: int) -> void:
	xp += maxi(0, amount)
	var leveled: bool = false
	while xp >= xp_needed and level < 100:
		xp -= xp_needed
		level += 1
		leveled = true
		recalculate_stats(true)
	if leveled:
		notice_requested.emit("修为精进 · 升至 Lv.%d（战力 %d）" % [level, get_combat_power()])
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_chime(1.25)
	stats_changed.emit()

func add_spirit_stones(amount: int) -> void:
	spirit_stones = maxi(0, spirit_stones + amount)
	stats_changed.emit()

func take_damage(raw_dmg: int) -> int:
	var final_dmg: int = maxi(1, raw_dmg - int(defense * 0.45))
	hp = maxi(0, hp - final_dmg)
	stats_changed.emit()
	return final_dmg

func heal_full() -> void:
	hp = max_hp
	spirit = max_spirit
	stats_changed.emit()

func spend_spirit(cost: float) -> bool:
	if spirit < cost:
		return false
	spirit -= cost
	stats_changed.emit()
	return true

func regen_spirit(delta: float) -> void:
	if spirit < max_spirit:
		spirit = minf(max_spirit, spirit + 16.0 * delta)
		stats_changed.emit()

func record_kill(is_boss: bool = false) -> void:
	kills += 1
	quest_kills += 1
	var xp_gain: int = 180 if is_boss else 34
	var stone_gain: int = 240 if is_boss else 28
	add_xp(xp_gain)
	add_spirit_stones(stone_gain)
	if is_boss:
		boss_defeated = true
		pills += 1
		notice_requested.emit("斩破太古青龙影！获得破境丹 ×1、灵石 +%d" % stone_gain)
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_breakthrough()
	# Gear drop roll
	if is_boss or _rng.randf() < 0.34:
		var drop: Dictionary = roll_equipment_drop(is_boss)
		inventory.append(drop)
		loot_acquired.emit(drop)
	quest_updated.emit()
	stats_changed.emit()

func roll_equipment_drop(guaranteed_high: bool = false) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for item: Dictionary in GEAR_POOL:
		var rar: String = str(item.get("rarity", "common"))
		if guaranteed_high and (rar == "spirit" or rar == "immortal" or rar == "divine"):
			candidates.append(item)
		elif not guaranteed_high:
			if rar != "divine" or realm_index >= 4:
				candidates.append(item)
	if candidates.is_empty():
		return GEAR_POOL[1].duplicate(true)
	var chosen: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)].duplicate(true)
	return chosen

func equip_best_gear() -> int:
	var changed: int = 0
	for item: Dictionary in inventory:
		var slot: String = str(item.get("slot", ""))
		if slot.is_empty():
			continue
		var score_new: int = int(item.get("atk", 0)) * 5 + int(item.get("hp", 0)) + int(item.get("def", 0)) * 4
		var cur_score: int = -1
		if equipped.has(slot) and typeof(equipped[slot]) == TYPE_DICTIONARY:
			var cur: Dictionary = equipped[slot] as Dictionary
			cur_score = int(cur.get("atk", 0)) * 5 + int(cur.get("hp", 0)) + int(cur.get("def", 0)) * 4
		if score_new > cur_score:
			equipped[slot] = item
			changed += 1
	if changed > 0:
		recalculate_stats(false)
		notice_requested.emit("已自动换装 %d 件高品法器 · 战力 %d" % [changed, get_combat_power()])
	return changed

func record_npc_talk(npc_id: String) -> void:
	if not quest_talked_npcs.has(npc_id):
		quest_talked_npcs.append(npc_id)
	quest_updated.emit()

func get_breakthrough_cost() -> int:
	var nxt: Dictionary = get_next_realm()
	if nxt.is_empty():
		return 0
	return 150 + realm_index * 160

func can_breakthrough() -> bool:
	if realm_index >= realms.size() - 1:
		return false
	return spirit_stones >= get_breakthrough_cost() or pills >= 1

func attempt_breakthrough() -> Dictionary:
	if realm_index >= realms.size() - 1:
		return {"ok": false, "reason": "已登临至高大乘神境！"}
	var nxt: Dictionary = get_next_realm()
	var cost: int = get_breakthrough_cost()
	if pills >= 1:
		pills -= 1
	elif spirit_stones >= cost:
		spirit_stones -= cost
	else:
		var msg: String = "需 1 枚破境丹或 %d 灵石方可破境" % cost
		notice_requested.emit(msg)
		return {"ok": false, "reason": msg}
	realm_index += 1
	recalculate_stats(true)
	var new_name: String = str(nxt.get("name", "新境界"))
	var form_name: String = str(nxt.get("formName", ""))
	realm_ascended.emit(new_name, realm_index)
	notice_requested.emit("渡劫破境成功！晋升「%s · %s」" % [new_name, form_name])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_breakthrough()
	return {"ok": true, "realm_index": realm_index, "realm_name": new_name}

func get_active_quest_summary() -> Dictionary:
	if quests.is_empty():
		return {"title": "仙途初启", "progress": "探索云深仙镇并试剑试炼场", "ready": false}
	var idx: int = clampi(active_quest_index, 0, quests.size() - 1)
	var q: Dictionary = quests[idx]
	var q_title: String = str(q.get("title", "主线"))
	if idx == 0:
		var talked: int = mini(1, quest_talked_npcs.size())
		var slayed: int = mini(3, quest_kills)
		var ready: bool = talked >= 1 and slayed >= 3
		return {
			"index": idx + 1,
			"total": quests.size(),
			"title": q_title,
			"progress": "请教仙镇长老 %d/1 · 试锋斩妖 %d/3" % [talked, slayed],
			"ready": ready,
		}
	var need_boss: bool = (idx == 1)
	var ready2: bool = boss_defeated if need_boss else (quest_kills >= 5 + idx * 2)
	var prog2: String = "讨伐太古青龙影 %d/1" % (1 if boss_defeated else 0) if need_boss else "荡平妖众 %d/%d" % [quest_kills, 5 + idx * 2]
	return {
		"index": idx + 1,
		"total": quests.size(),
		"title": q_title,
		"progress": prog2,
		"ready": ready2,
	}

func claim_quest_reward() -> bool:
	var summary: Dictionary = get_active_quest_summary()
	if not bool(summary.get("ready", false)):
		return false
	spirit_stones += 180 + active_quest_index * 80
	pills += 1
	add_xp(120 + active_quest_index * 60)
	if active_quest_index < quests.size() - 1:
		active_quest_index += 1
	quest_kills = 0
	quest_updated.emit()
	notice_requested.emit("主线告捷！赐破境丹 ×1、灵石与修为")
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_chime(1.5)
	return true

func cycle_quality_preset() -> String:
	var idx: int = QUALITY_ORDER.find(quality_preset)
	if idx < 0:
		idx = 1
	quality_preset = QUALITY_ORDER[(idx + 1) % QUALITY_ORDER.size()]
	apply_quality_preset(quality_preset)
	notice_requested.emit("画质切换 · %s" % get_quality_label())
	stats_changed.emit()
	return quality_preset

func get_quality_label() -> String:
	return str(QUALITY_LABELS.get(quality_preset, "均衡"))

func apply_quality_preset(preset: String) -> void:
	quality_preset = preset if QUALITY_LABELS.has(preset) else "balanced"
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	match quality_preset:
		"performance":
			vp.scaling_3d_scale = 0.80
			vp.msaa_3d = Viewport.MSAA_DISABLED
		"balanced":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
		"ultra":
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X

func get_save_dict() -> Dictionary:
	return {
		"version": 1,
		"realm_index": realm_index,
		"level": level,
		"xp": xp,
		"spirit_stones": spirit_stones,
		"pills": pills,
		"kills": kills,
		"boss_defeated": boss_defeated,
		"active_quest_index": active_quest_index,
		"quest_kills": quest_kills,
		"quest_talked_npcs": quest_talked_npcs,
		"inventory": inventory,
		"equipped": equipped,
		"quality_preset": quality_preset,
		"camera_preset_index": camera_preset_index,
	}

func save_game(path: String = SAVE_PATH) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(get_save_dict(), "\t"))
	f.close()
	return true

func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed as Dictionary
	realm_index = clampi(int(d.get("realm_index", 0)), 0, maxi(0, realms.size() - 1))
	level = maxi(1, int(d.get("level", 1)))
	xp = maxi(0, int(d.get("xp", 0)))
	spirit_stones = maxi(0, int(d.get("spirit_stones", 120)))
	pills = maxi(0, int(d.get("pills", 1)))
	kills = maxi(0, int(d.get("kills", 0)))
	boss_defeated = bool(d.get("boss_defeated", false))
	active_quest_index = clampi(int(d.get("active_quest_index", 0)), 0, maxi(0, quests.size() - 1))
	quest_kills = maxi(0, int(d.get("quest_kills", 0)))
	quest_talked_npcs.clear()
	var raw_talked: Variant = d.get("quest_talked_npcs", [])
	if typeof(raw_talked) == TYPE_ARRAY:
		for n_id: Variant in (raw_talked as Array):
			quest_talked_npcs.append(str(n_id))
	var raw_inv: Variant = d.get("inventory", [])
	if typeof(raw_inv) == TYPE_ARRAY and not (raw_inv as Array).is_empty():
		inventory.clear()
		for it: Variant in (raw_inv as Array):
			if typeof(it) == TYPE_DICTIONARY:
				inventory.append(it as Dictionary)
	var raw_eq: Variant = d.get("equipped", {})
	if typeof(raw_eq) == TYPE_DICTIONARY and not (raw_eq as Dictionary).is_empty():
		equipped = raw_eq as Dictionary
	quality_preset = str(d.get("quality_preset", "balanced"))
	camera_preset_index = clampi(int(d.get("camera_preset_index", 0)), 0, CAMERA_PRESETS.size() - 1)
	recalculate_stats(true)
	quest_updated.emit()
	return true
