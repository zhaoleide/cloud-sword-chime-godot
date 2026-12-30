extends Node

signal stats_changed
signal quest_updated
signal notice_requested(text: String)
signal realm_ascended(new_realm_name: String, realm_index: int)
signal loot_acquired(item: Dictionary)
signal chapter_changed(mode: String, chapter_num: int, stage_id: String)
signal chapter_cleared(chapter_info: Dictionary, reward_summary: Dictionary)
signal treasure_changed(treasure_id: String)
signal difficulty_changed(diff_id: String)
signal consumables_changed
signal weapon_visual_changed(rarity: String)
signal quality_changed(preset: String)

const SAVE_PATH: String = "user://save_slot_1.json"
const MAX_SAVE_SLOTS: int = 3
const DATA_PATH: String = "res://data/game_data.json"
var active_save_slot: int = 1

const QUALITY_ORDER: Array[String] = ["performance", "balanced", "ultra"]
const QUALITY_LABELS: Dictionary = {
	"performance": "流畅",
	"balanced": "均衡",
	"ultra": "极致",
}

const DIFFICULTY_ORDER: Array[String] = ["story", "normal", "hard", "nightmare", "divine_hell"]
const RARITY_ORDER: Array[String] = ["common", "spirit", "treasure", "epic", "immortal", "divine"]
const SLOT_KEYS: Array[String] = ["weapon", "robe", "crown", "jade"]
const SLOT_LABELS: Dictionary = {
	"weapon": "兵器",
	"robe": "道袍",
	"crown": "道冠",
	"jade": "玉佩",
}

const GEAR_NAME_TEMPLATES: Dictionary = {
	"weapon": ["青锋剑", "玄铁流云剑", "碧玉灵霄剑", "紫霞问心剑", "太初诛魔剑", "鸿蒙斩天剑"],
	"robe": ["素白道袍", "青竹云纹裳", "流光鹤羽袍", "玄罡宝衣", "星河霓裳衣", "太虚造化袍"],
	"crown": ["木簪发冠", "玉清道冠", "紫金定星冠", "凌霄金冕", "太乙莲华冠", "鸿蒙帝冠"],
	"jade": ["平安玉符", "翠微灵佩", "青莲护心佩", "玄黄镇魂玉", "太乙神玉佩", "混沌造化印"],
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
	"common": Color("#9ca4a2"),
	"fine": Color("#55c69d"),
	"spirit": Color("#2e9668"),
	"treasure": Color("#3878c8"),
	"epic": Color("#8b5cf6"),
	"immortal": Color("#d99b26"),
	"divine": Color("#d93829"),
}

const RARITY_LABELS: Dictionary = {
	"common": "凡品",
	"fine": "精品",
	"spirit": "灵器",
	"treasure": "宝器",
	"epic": "真宝",
	"immortal": "仙器",
	"divine": "鸿蒙神器",
}

const CONSUMABLE_ORDER: Array[String] = ["heal_pill", "spirit_pill", "ward_talisman", "breakthrough_pill"]

const CONSUMABLE_SPECS: Dictionary = {
	"heal_pill": {
		"id": "heal_pill",
		"name": "回春灵丹",
		"short_name": "回春丹",
		"hotkey": "5/H",
		"desc": "瞬间回复 45% 最大气血（冷却 6 秒）",
		"stones": 45,
		"iron": 4,
		"color": "#4ce8a8",
		"cd": 6.0,
		"is_combat": true,
	},
	"spirit_pill": {
		"id": "spirit_pill",
		"name": "聚灵凝元丹",
		"short_name": "聚灵丹",
		"hotkey": "6",
		"desc": "回复 65 灵力并缩减仙术冷却 30%（冷却 8 秒）",
		"stones": 55,
		"iron": 5,
		"color": "#5ef2e1",
		"cd": 8.0,
		"is_combat": true,
	},
	"ward_talisman": {
		"id": "ward_talisman",
		"name": "玄罡金刚符",
		"short_name": "金刚符",
		"hotkey": "7",
		"desc": "10 秒内减伤 45% 且全攻击 +20%（冷却 14 秒）",
		"stones": 75,
		"iron": 8,
		"color": "#ffd464",
		"cd": 14.0,
		"is_combat": true,
	},
	"breakthrough_pill": {
		"id": "breakthrough_pill",
		"name": "破境金丹",
		"short_name": "破境丹",
		"hotkey": "R",
		"desc": "渡劫破境免灵石消耗（消耗 1 枚破境丹）",
		"stones": 160,
		"iron": 18,
		"color": "#ff9e42",
		"cd": 0.0,
		"is_combat": false,
	},
}

const WEAPON_VISUAL_PALETTES: Dictionary = {
	"common": {"blade": Color("#9fd8d6"), "glow": Color("#64c4be"), "emi": 0.25, "aura": false, "label": "凡品"},
	"fine": {"blade": Color("#6ef2be"), "glow": Color("#4be0a4"), "emi": 0.55, "aura": false, "label": "精品"},
	"spirit": {"blade": Color("#4df7cb"), "glow": Color("#32e8b8"), "emi": 0.90, "aura": true, "label": "灵器"},
	"treasure": {"blade": Color("#6ec4ff"), "glow": Color("#3d9eff"), "emi": 1.20, "aura": true, "label": "宝器"},
	"epic": {"blade": Color("#c99cff"), "glow": Color("#9c62ff"), "emi": 1.50, "aura": true, "label": "真宝"},
	"immortal": {"blade": Color("#ffe07a"), "glow": Color("#f5b832"), "emi": 1.85, "aura": true, "label": "仙器"},
	"divine": {"blade": Color("#ff9678"), "glow": Color("#ff4733"), "emi": 2.25, "aura": true, "label": "鸿蒙神器"},
}

var game_data: Dictionary = {}
var realms: Array[Dictionary] = []
var chapters: Array[Dictionary] = []
var npcs: Array[Dictionary] = []
var quests: Array[Dictionary] = []
var arts: Dictionary = {}
var treasures: Dictionary = {}
var difficulties: Dictionary = {}
var rarities: Dictionary = {}

# Mode & chapter progression
var current_mode: String = "town"
var active_chapter_num: int = 1
var active_stage_id: String = "terrace"
var active_secret_realm_id: String = ""
var active_secret_tier: int = 1
var unlocked_chapter: int = 1
var cleared_chapters: Array[String] = []
var difficulty_id: String = "normal"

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
var iron: int = 30
var pills: int = 1
var consumables: Dictionary = {"heal_pill": 3, "spirit_pill": 2, "ward_talisman": 2}
var dao_points: int = 2
var essence: int = 2
var kills: int = 0
var boss_defeated: bool = false
var active_quest_index: int = 0
var quest_kills: int = 0
var quest_talked_npcs: Array[String] = []
var props_broken: int = 0
var chests_opened: int = 0
var total_enhancements: int = 0
var secret_realms_completed: int = 0
var all_quests_completed: bool = false
var inventory: Array[Dictionary] = []
var equipped: Dictionary = {}
var slot_enhancements: Dictionary = {"weapon": 0, "robe": 0, "crown": 0, "jade": 0}
var art_levels: Dictionary = {"taibai_sword": 1}
var unlocked_treasures: Dictionary = {"sword_box": 1}
var equipped_treasure_id: String = "sword_box"
var quality_preset: String = "balanced"
var camera_preset_index: int = 0
var selected_chapter: int = 1
var bgm_muted: bool = false
var sfx_muted: bool = false
var camera_sensitivity: float = 1.0
var _item_uid_seq: int = 1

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
	_ensure_key_action("heavy_slash", [KEY_K])
	_ensure_key_action("parry", [KEY_X, KEY_L])
	_ensure_key_action("skill_1", [KEY_1])
	_ensure_key_action("skill_2", [KEY_2])
	_ensure_key_action("skill_3", [KEY_3])
	_ensure_key_action("treasure_skill", [KEY_4, KEY_G])
	_ensure_key_action("use_heal_pill", [KEY_5, KEY_H])
	_ensure_key_action("use_spirit_pill", [KEY_6])
	_ensure_key_action("use_ward_talisman", [KEY_7])
	_ensure_key_action("lock_on", [KEY_Z])
	_ensure_key_action("interact", [KEY_F])
	_ensure_key_action("camera_preset", [KEY_V])
	_ensure_key_action("toggle_panel", [KEY_TAB])
	_ensure_key_action("toggle_chapters", [KEY_M])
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
	treasures.clear()
	difficulties.clear()
	rarities.clear()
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
	var raw_treasures: Variant = game_data.get("treasures", {})
	if typeof(raw_treasures) == TYPE_DICTIONARY:
		treasures = raw_treasures as Dictionary
	var raw_diffs: Variant = game_data.get("difficulties", {})
	if typeof(raw_diffs) == TYPE_DICTIONARY:
		difficulties = raw_diffs as Dictionary
	var raw_rars: Variant = game_data.get("rarities", {})
	if typeof(raw_rars) == TYPE_DICTIONARY:
		rarities = raw_rars as Dictionary

func _next_item_uid() -> String:
	_item_uid_seq += 1
	return "eq_%d_%d" % [_item_uid_seq, _rng.randi_range(1000, 9999)]

func get_slot_path(slot: int = -1) -> String:
	var eff: int = active_save_slot if slot < 1 else slot
	eff = clampi(eff, 1, MAX_SAVE_SLOTS)
	return "user://save_slot_%d.json" % eff

func select_save_slot(slot: int) -> int:
	active_save_slot = clampi(slot, 1, MAX_SAVE_SLOTS)
	return active_save_slot

func has_save_file(path: String = "") -> bool:
	var target: String = get_slot_path() if path.is_empty() else path
	return FileAccess.file_exists(target)

func has_any_save_file() -> bool:
	for s: int in range(1, MAX_SAVE_SLOTS + 1):
		if FileAccess.file_exists(get_slot_path(s)):
			return true
	return false

func get_save_slot_summary(slot: int) -> Dictionary:
	var eff: int = clampi(slot, 1, MAX_SAVE_SLOTS)
	var p: String = get_slot_path(eff)
	if not FileAccess.file_exists(p):
		return {
			"slot": eff,
			"exists": false,
			"realm_name": "",
			"level": 0,
			"unlocked_chapter": 1,
			"cleared_count": 0,
			"combat_power": 0,
			"saved_at": "",
		}
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"slot": eff, "exists": false, "realm_name": "", "level": 0, "unlocked_chapter": 1, "cleared_count": 0, "combat_power": 0, "saved_at": ""}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"slot": eff, "exists": false, "realm_name": "", "level": 0, "unlocked_chapter": 1, "cleared_count": 0, "combat_power": 0, "saved_at": ""}
	var d: Dictionary = parsed as Dictionary
	var r_idx: int = clampi(int(d.get("realm_index", 0)), 0, maxi(0, realms.size() - 1))
	var r_name: String = str(realms[r_idx].get("name", "凡胎境")) if not realms.is_empty() else "凡胎境"
	var clr: Variant = d.get("cleared_chapters", [])
	var clr_cnt: int = (clr as Array).size() if typeof(clr) == TYPE_ARRAY else 0
	return {
		"slot": eff,
		"exists": true,
		"realm_name": r_name,
		"level": maxi(1, int(d.get("level", 1))),
		"unlocked_chapter": clampi(int(d.get("unlocked_chapter", 1)), 1, 12),
		"cleared_count": clr_cnt,
		"combat_power": int(d.get("combat_power", 0)),
		"saved_at": str(d.get("saved_at", "")),
	}

func delete_save_slot(slot: int) -> bool:
	var p: String = get_slot_path(slot)
	if not FileAccess.file_exists(p):
		return false
	var err: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	return err == OK

func _init_starter_gear() -> void:
	if equipped.is_empty():
		var starter_sword: Dictionary = GEAR_POOL[0].duplicate(true)
		starter_sword["uid"] = _next_item_uid()
		starter_sword["locked"] = false
		var starter_robe: Dictionary = GEAR_POOL[5].duplicate(true)
		starter_robe["uid"] = _next_item_uid()
		starter_robe["locked"] = false
		inventory = [starter_sword, starter_robe]
		equipped = {
			"weapon": starter_sword,
			"robe": starter_robe,
		}

func reset_progress() -> void:
	current_mode = "town"
	active_chapter_num = 1
	active_stage_id = "terrace"
	active_secret_realm_id = ""
	active_secret_tier = 1
	unlocked_chapter = 1
	cleared_chapters.clear()
	difficulty_id = "normal"
	realm_index = 0
	level = 1
	xp = 0
	spirit_stones = 120
	iron = 30
	pills = 1
	consumables = {"heal_pill": 3, "spirit_pill": 2, "ward_talisman": 2}
	dao_points = 2
	essence = 2
	kills = 0
	boss_defeated = false
	active_quest_index = 0
	quest_kills = 0
	quest_talked_npcs.clear()
	props_broken = 0
	chests_opened = 0
	total_enhancements = 0
	secret_realms_completed = 0
	all_quests_completed = false
	slot_enhancements = {"weapon": 0, "robe": 0, "crown": 0, "jade": 0}
	art_levels = {"taibai_sword": 1}
	unlocked_treasures = {"sword_box": 1}
	equipped_treasure_id = "sword_box"
	selected_chapter = 1
	equipped.clear()
	inventory.clear()
	_init_starter_gear()
	recalculate_stats(true)
	quest_updated.emit()
	treasure_changed.emit(equipped_treasure_id)
	difficulty_changed.emit(difficulty_id)
	consumables_changed.emit()
	weapon_visual_changed.emit(get_equipped_weapon_rarity())
	chapter_changed.emit(current_mode, active_chapter_num, active_stage_id)

func get_consumable_count(cid: String) -> int:
	if cid == "breakthrough_pill":
		return pills
	return maxi(0, int(consumables.get(cid, 0)))

func craft_consumable(cid: String) -> Dictionary:
	if not CONSUMABLE_SPECS.has(cid):
		return {"ok": false, "reason": "未知丹方"}
	var spec: Dictionary = CONSUMABLE_SPECS[cid] as Dictionary
	var stone_cost: int = int(spec.get("stones", 0))
	var iron_cost: int = int(spec.get("iron", 0))
	if spirit_stones < stone_cost or iron < iron_cost:
		notice_requested.emit("材料不足（需灵石 %d、玄铁 %d）" % [stone_cost, iron_cost])
		return {"ok": false, "reason": "材料不足"}
	spirit_stones -= stone_cost
	iron -= iron_cost
	if cid == "breakthrough_pill":
		pills += 1
	else:
		consumables[cid] = maxi(0, int(consumables.get(cid, 0))) + 1
	var c_name: String = str(spec.get("name", cid))
	notice_requested.emit("开炉炼成「%s」×1！（当前 %d）" % [c_name, get_consumable_count(cid)])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_pill_use()
	consumables_changed.emit()
	stats_changed.emit()
	return {"ok": true, "id": cid, "count": get_consumable_count(cid)}

func consume_item(cid: String) -> bool:
	var cur: int = maxi(0, int(consumables.get(cid, 0)))
	if cur <= 0:
		return false
	consumables[cid] = cur - 1
	consumables_changed.emit()
	stats_changed.emit()
	return true

func get_equipped_weapon_rarity() -> String:
	if equipped.has("weapon") and typeof(equipped["weapon"]) == TYPE_DICTIONARY:
		var r: String = str((equipped["weapon"] as Dictionary).get("rarity", "common"))
		if WEAPON_VISUAL_PALETTES.has(r):
			return r
	return "common"

func get_weapon_visual_palette(rarity: String = "") -> Dictionary:
	var key: String = rarity if (not rarity.is_empty() and WEAPON_VISUAL_PALETTES.has(rarity)) else get_equipped_weapon_rarity()
	return WEAPON_VISUAL_PALETTES.get(key, WEAPON_VISUAL_PALETTES["common"]) as Dictionary

func get_current_realm() -> Dictionary:
	if realms.is_empty():
		return {"index": 0, "name": "凡胎境", "formTier": 0, "formName": "素衣剑客", "color": "#2B7A78", "levelCap": 5, "hpBonus": 0, "atkBonus": 0, "defBonus": 0, "pillCost": 0}
	var idx: int = clampi(realm_index, 0, realms.size() - 1)
	return realms[idx]

func get_next_realm() -> Dictionary:
	if realms.is_empty() or realm_index >= realms.size() - 1:
		return {}
	return realms[realm_index + 1]

func get_chapter(chapter_num: int) -> Dictionary:
	for ch: Dictionary in chapters:
		if int(ch.get("chapterNum", 0)) == chapter_num:
			return ch
	if not chapters.is_empty():
		return chapters[0]
	return {}

func get_chapter_by_stage(stage_id: String) -> Dictionary:
	for ch: Dictionary in chapters:
		if str(ch.get("stageId", "")) == stage_id:
			return ch
	return {}

func is_chapter_unlocked(chapter_num: int) -> bool:
	return chapter_num >= 1 and chapter_num <= unlocked_chapter

func is_chapter_cleared(stage_id: String) -> bool:
	return cleared_chapters.has(stage_id)

func set_difficulty(diff_id: String) -> Dictionary:
	if not difficulties.has(diff_id):
		return get_difficulty()
	difficulty_id = diff_id
	var diff: Dictionary = get_difficulty()
	difficulty_changed.emit(difficulty_id)
	stats_changed.emit()
	notice_requested.emit("难度切换 · %s" % str(diff.get("name", diff_id)))
	return diff

func get_difficulty() -> Dictionary:
	if difficulties.has(difficulty_id):
		return difficulties[difficulty_id] as Dictionary
	if difficulties.has("normal"):
		return difficulties["normal"] as Dictionary
	return {
		"id": "normal",
		"name": "问道·标准",
		"short": "标准",
		"enemyHpMult": 1.0,
		"enemyDmgMult": 1.0,
		"enemySpdMult": 1.0,
		"xpMult": 1.15,
		"dropRateMult": 1.15,
		"rarityBonus": 0.08,
		"extraRegen": 0.5,
	}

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
	# Permanent slot enhancement bonuses
	var e_w: int = int(slot_enhancements.get("weapon", 0))
	var e_r: int = int(slot_enhancements.get("robe", 0))
	var e_c: int = int(slot_enhancements.get("crown", 0))
	var e_j: int = int(slot_enhancements.get("jade", 0))
	var enh_atk: int = e_w * 12 + e_c * 5 + e_j * 7
	var enh_hp: int = e_r * 65 + e_c * 35 + e_j * 45
	var enh_def: int = e_r * 6 + e_c * 4 + e_j * 5

	var base_hp: float = float(140 + (level - 1) * 28 + hp_bonus + g_hp + enh_hp)
	var base_atk: float = float(20 + (level - 1) * 5 + atk_bonus + g_atk + enh_atk)
	var base_def: float = float(6 + (level - 1) * 2 + def_bonus + g_def + enh_def)

	# Treasure passive bonuses + collection bonus (+2% ATK per unlocked treasure)
	var atk_pct: float = float(unlocked_treasures.size()) * 0.02
	var hp_pct: float = 0.0
	var crit_bonus: float = 0.0
	var eq_t: Dictionary = get_equipped_treasure()
	if not eq_t.is_empty():
		var stars: float = float(maxi(1, int(unlocked_treasures.get(equipped_treasure_id, 1))))
		atk_pct += float(eq_t.get("atkBonusPct", 0.0)) * stars
		hp_pct += float(eq_t.get("hpBonusPct", 0.0)) * stars
		crit_bonus += float(eq_t.get("critBonus", 0.0)) * stars

	# Divine Arts passive bonus (array bolsters defense/HP, sword/fire/thunder bolster ATK)
	var total_art_lvs: int = 0
	for a_id: Variant in art_levels.keys():
		total_art_lvs += maxi(0, int(art_levels[a_id]))
	atk_pct += float(maxi(0, total_art_lvs - 1)) * 0.02
	hp_pct += get_school_bonus("array") * 0.45

	max_hp = int(round(base_hp * (1.0 + hp_pct)))
	attack_power = int(round(base_atk * (1.0 + atk_pct)))
	defense = int(round(base_def * (1.0 + get_school_bonus("array") * 0.35)))
	max_spirit = 100.0 + float(realm_index * 20) + float(maxi(0, total_art_lvs - 1)) * 4.0
	xp_needed = 85 + (level - 1) * 55
	crit_rate = clampf(0.10 + float(realm_index) * 0.03 + crit_bonus, 0.10, 0.65)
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
	var prev_level: int = level
	while xp >= xp_needed and level < 100:
		xp -= xp_needed
		level += 1
		leveled = true
		if (level - prev_level) > 0 and level % 2 == 0:
			dao_points += 1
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
	var min_dmg: int = maxi(1, int(round(float(raw_dmg) * 0.30)))
	var final_dmg: int = maxi(min_dmg, raw_dmg - int(defense * 0.45))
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

func record_prop_broken() -> Dictionary:
	props_broken += 1
	var stone_gain: int = 12 + active_chapter_num * 6
	var iron_gain: int = 2 + int(active_chapter_num / 2)
	spirit_stones += stone_gain
	iron += iron_gain
	var heal_amt: int = maxi(10, int(max_hp * 0.10))
	hp = mini(max_hp, hp + heal_amt)
	notice_requested.emit("击碎灵瓮！灵石 +%d · 玄铁 +%d · 回春 +%d" % [stone_gain, iron_gain, heal_amt])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_chime(1.1)
	quest_updated.emit()
	stats_changed.emit()
	return {"stones": stone_gain, "iron": iron_gain, "heal": heal_amt}

func record_chest_opened(stage_level: int = 1) -> Dictionary:
	chests_opened += 1
	var eff_lv: int = maxi(1, stage_level)
	var stone_gain: int = 45 + eff_lv * 12
	var iron_gain: int = 8 + eff_lv * 2
	spirit_stones += stone_gain
	iron += iron_gain
	var gear: Dictionary = roll_scaled_equipment(eff_lv, "treasure", true)
	inventory.append(gear)
	var bonus_cid: String = "heal_pill" if (chests_opened % 2 == 1) else "spirit_pill"
	consumables[bonus_cid] = maxi(0, int(consumables.get(bonus_cid, 0))) + 1
	var bonus_nm: String = str((CONSUMABLE_SPECS[bonus_cid] as Dictionary).get("short_name", "灵丹"))
	loot_acquired.emit(gear)
	notice_requested.emit("开启古宝箱！获「%s」· %s +1 · 灵石 +%d · 玄铁 +%d" % [str(gear.get("name", "法器")), bonus_nm, stone_gain, iron_gain])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_chime(1.42)
	consumables_changed.emit()
	quest_updated.emit()
	stats_changed.emit()
	return {"stones": stone_gain, "iron": iron_gain, "gear": gear, "consumable": bonus_cid}

func get_enhance_cost(slot_key: String) -> Dictionary:
	var lv: int = int(slot_enhancements.get(slot_key, 0))
	return {
		"stones": 60 + lv * 55,
		"iron": 10 + lv * 8,
		"level": lv,
	}

func enhance_slot(slot_key: String) -> Dictionary:
	if not SLOT_KEYS.has(slot_key):
		return {"ok": false, "reason": "无效装备槽位"}
	var cost: Dictionary = get_enhance_cost(slot_key)
	var s_cost: int = int(cost["stones"])
	var i_cost: int = int(cost["iron"])
	if spirit_stones < s_cost or iron < i_cost:
		var msg: String = "强化需灵石 %d、玄铁 %d（当前 %d / %d）" % [s_cost, i_cost, spirit_stones, iron]
		notice_requested.emit(msg)
		return {"ok": false, "reason": msg}
	spirit_stones -= s_cost
	iron -= i_cost
	var new_lv: int = int(slot_enhancements.get(slot_key, 0)) + 1
	slot_enhancements[slot_key] = new_lv
	total_enhancements += 1
	recalculate_stats(false)
	var s_label: String = str(SLOT_LABELS.get(slot_key, slot_key))
	notice_requested.emit("炼器成功！「%s」槽位永久强化至 +%d" % [s_label, new_lv])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_chime(1.32)
	quest_updated.emit()
	return {"ok": true, "slot": slot_key, "level": new_lv}

func get_item_score(item: Dictionary) -> int:
	return int(item.get("atk", 0)) * 5 + int(item.get("hp", 0)) + int(item.get("def", 0)) * 4

func equip_item_by_uid(uid: String) -> bool:
	if uid.is_empty():
		return false
	for item: Dictionary in inventory:
		if str(item.get("uid", "")) == uid:
			var slot: String = str(item.get("slot", ""))
			if slot.is_empty():
				return false
			if equipped.has(slot) and typeof(equipped[slot]) == TYPE_DICTIONARY:
				var prev: Dictionary = equipped[slot] as Dictionary
				var prev_uid: String = str(prev.get("uid", ""))
				if not prev_uid.is_empty():
					var found_prev: bool = false
					for inv_it: Dictionary in inventory:
						if str(inv_it.get("uid", "")) == prev_uid:
							found_prev = true
							break
					if not found_prev:
						inventory.append(prev)
			equipped[slot] = item
			recalculate_stats(false)
			if slot == "weapon":
				weapon_visual_changed.emit(get_equipped_weapon_rarity())
			var r_lbl: String = str(RARITY_LABELS.get(str(item.get("rarity", "common")), "凡品"))
			notice_requested.emit("已装备 [%s] %s · 战力 %d" % [r_lbl, str(item.get("name", "")), get_combat_power()])
			return true
	return false

func toggle_item_lock(uid: String) -> bool:
	if uid.is_empty():
		return false
	var new_locked: bool = false
	var changed: bool = false
	for item: Dictionary in inventory:
		if str(item.get("uid", "")) == uid:
			new_locked = not bool(item.get("locked", false))
			item["locked"] = new_locked
			changed = true
			break
	for k: Variant in equipped.keys():
		var eq_it: Variant = equipped[k]
		if typeof(eq_it) == TYPE_DICTIONARY and str((eq_it as Dictionary).get("uid", "")) == uid:
			(eq_it as Dictionary)["locked"] = new_locked
			changed = true
	if changed:
		stats_changed.emit()
	return new_locked

func salvage_unused_gear() -> Dictionary:
	var kept: Array[Dictionary] = []
	var salvaged_count: int = 0
	var stones_gained: int = 0
	var iron_gained: int = 0
	var eq_uids: Dictionary = {}
	var eq_names: Dictionary = {}
	for k: Variant in equipped.keys():
		var eq_it: Variant = equipped[k]
		if typeof(eq_it) == TYPE_DICTIONARY:
			var ed: Dictionary = eq_it as Dictionary
			var euid: String = str(ed.get("uid", ""))
			if not euid.is_empty():
				eq_uids[euid] = true
			var nm: String = str(ed.get("name", ""))
			eq_names[str(k) + "|" + nm] = ed
	for item: Dictionary in inventory:
		var slot: String = str(item.get("slot", ""))
		var nm: String = str(item.get("name", ""))
		var uid: String = str(item.get("uid", ""))
		var is_eq: bool = false
		if not uid.is_empty() and eq_uids.has(uid):
			is_eq = true
		elif equipped.has(slot) and typeof(equipped[slot]) == TYPE_DICTIONARY:
			var eq_d: Dictionary = equipped[slot] as Dictionary
			if eq_d == item or (str(eq_d.get("name", "")) == nm and int(eq_d.get("atk", 0)) == int(item.get("atk", 0)) and int(eq_d.get("hp", 0)) == int(item.get("hp", 0)) and eq_names.has(slot + "|" + nm)):
				is_eq = true
				eq_names.erase(slot + "|" + nm)
		if is_eq or bool(item.get("locked", false)):
			kept.append(item)
		else:
			var rar: String = str(item.get("rarity", "common"))
			var rmeta: Dictionary = rarities.get(rar, {}) as Dictionary
			stones_gained += int(rmeta.get("salvageStones", 12))
			iron_gained += int(rmeta.get("salvageIron", 4))
			salvaged_count += 1
	inventory = kept
	spirit_stones += stones_gained
	iron += iron_gained
	if salvaged_count > 0:
		notice_requested.emit("熔炼 %d 件未锁冗余法器！获灵石 +%d、玄铁 +%d" % [salvaged_count, stones_gained, iron_gained])
		stats_changed.emit()
	return {"count": salvaged_count, "stones": stones_gained, "iron": iron_gained}

func upgrade_art(art_id: String) -> Dictionary:
	if not arts.has(art_id):
		return {"ok": false, "reason": "未知神通"}
	var cur_lv: int = int(art_levels.get(art_id, 0))
	if cur_lv >= 5:
		return {"ok": false, "reason": "该神通已臻圆满（Lv.5）"}
	if dao_points < 1:
		notice_requested.emit("悟道点不足（升级或通关章节可获悟道点）")
		return {"ok": false, "reason": "悟道点不足"}
	dao_points -= 1
	var new_lv: int = cur_lv + 1
	art_levels[art_id] = new_lv
	recalculate_stats(false)
	var a_name: String = str((arts[art_id] as Dictionary).get("name", art_id))
	notice_requested.emit("参悟成功！「%s」晋升 Lv.%d/5" % [a_name, new_lv])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_chime(1.36)
	return {"ok": true, "art_id": art_id, "level": new_lv}

func get_school_bonus(school: String) -> float:
	var total: int = 0
	for a_id: Variant in art_levels.keys():
		var sid: String = str(a_id)
		if arts.has(sid):
			var a_meta: Dictionary = arts[sid] as Dictionary
			if str(a_meta.get("school", "")) == school:
				total += maxi(0, int(art_levels[sid]))
	return float(total) * 0.045

func unlock_treasure(treasure_id: String) -> bool:
	if not treasures.has(treasure_id):
		return false
	if unlocked_treasures.has(treasure_id):
		return false
	unlocked_treasures[treasure_id] = 1
	recalculate_stats(false)
	treasure_changed.emit(equipped_treasure_id)
	var t_name: String = str((treasures[treasure_id] as Dictionary).get("name", treasure_id))
	notice_requested.emit("解锁本命法宝 · 「%s」！" % t_name)
	return true

func upgrade_treasure(treasure_id: String) -> Dictionary:
	if not treasures.has(treasure_id):
		return {"ok": false, "reason": "未知法宝"}
	if not unlocked_treasures.has(treasure_id):
		return {"ok": false, "reason": "尚未解锁此法宝"}
	var cur_star: int = int(unlocked_treasures[treasure_id])
	if cur_star >= 5:
		return {"ok": false, "reason": "已升至满星（5★）"}
	var e_cost: int = cur_star * 2
	var s_cost: int = cur_star * 350
	if essence >= e_cost:
		essence -= e_cost
	elif spirit_stones >= s_cost:
		spirit_stones -= s_cost
	else:
		var msg: String = "升星需 %d 器灵精华或 %d 灵石" % [e_cost, s_cost]
		notice_requested.emit(msg)
		return {"ok": false, "reason": msg}
	var new_star: int = cur_star + 1
	unlocked_treasures[treasure_id] = new_star
	recalculate_stats(false)
	treasure_changed.emit(equipped_treasure_id)
	var t_name: String = str((treasures[treasure_id] as Dictionary).get("name", treasure_id))
	notice_requested.emit("「%s」晋升 %d★！" % [t_name, new_star])
	return {"ok": true, "treasure_id": treasure_id, "stars": new_star}

func equip_treasure(treasure_id: String) -> bool:
	if not unlocked_treasures.has(treasure_id) or not treasures.has(treasure_id):
		return false
	equipped_treasure_id = treasure_id
	recalculate_stats(false)
	treasure_changed.emit(equipped_treasure_id)
	var t_name: String = str((treasures[treasure_id] as Dictionary).get("name", treasure_id))
	notice_requested.emit("已祭出主战法宝 · 「%s」" % t_name)
	return true

func get_equipped_treasure() -> Dictionary:
	if treasures.has(equipped_treasure_id):
		return treasures[equipped_treasure_id] as Dictionary
	if treasures.has("sword_box"):
		return treasures["sword_box"] as Dictionary
	return {"id": "sword_box", "name": "青竹蜂云剑匣", "cd": 16.0}

func get_treasure_cd_cut() -> float:
	var eq_t: Dictionary = get_equipped_treasure()
	var stars: float = float(maxi(1, int(unlocked_treasures.get(equipped_treasure_id, 1))))
	return clampf(float(eq_t.get("cdCutBonus", 0.0)) * stars, 0.0, 0.45)

func record_kill(is_boss: bool = false, boss_label: String = "", enemy_level: int = 1, is_elite: bool = false) -> void:
	kills += 1
	quest_kills += 1
	var eff_lv: int = maxi(1, enemy_level)
	var diff: Dictionary = get_difficulty()
	var xp_mult: float = float(diff.get("xpMult", 1.0))
	var stage_cfg: Dictionary = ChapterData.get_stage_config(active_stage_id)
	var soul_mult: float = float(stage_cfg.get("soul_mult", 1.0)) if current_mode != "town" else 1.0
	var sr_xp: float = 1.0
	var sr_stone: float = 1.0
	var sr_drop: float = 1.0
	if current_mode == "secret_realm" and not active_secret_realm_id.is_empty():
		var sr: Dictionary = ChapterData.get_secret_realm(active_secret_realm_id)
		sr_xp = float(sr.get("xp_mult", 1.0))
		sr_stone = float(sr.get("stone_mult", 1.0))
		sr_drop = float(sr.get("drop_mult", 1.0))

	var base_xp: float = float(180 + eff_lv * 16) if is_boss else float(34 + eff_lv * 5)
	var base_stones: float = float(240 + eff_lv * 18) if is_boss else float(28 + eff_lv * 4)
	if is_elite and not is_boss:
		base_xp *= 1.85
		base_stones *= 1.85
	var xp_gain: int = int(round(base_xp * xp_mult * soul_mult * sr_xp))
	var stone_gain: int = int(round(base_stones * soul_mult * sr_stone))
	add_xp(xp_gain)
	add_spirit_stones(stone_gain)
	if is_boss:
		boss_defeated = true
		pills += 1
		var shown_boss: String = boss_label if not boss_label.is_empty() else "太古青龙影"
		notice_requested.emit("斩破%s！获得破境丹 ×1、灵石 +%d" % [shown_boss, stone_gain])
		if DisplayServer.get_name() != "headless":
			XianxiaAudio.play_breakthrough()
	elif is_elite:
		iron += 8
		var c_pool: Array[String] = ["heal_pill", "spirit_pill", "ward_talisman"]
		var drop_cid: String = c_pool[_rng.randi_range(0, c_pool.size() - 1)]
		consumables[drop_cid] = maxi(0, int(consumables.get(drop_cid, 0))) + 1
		var c_short: String = str((CONSUMABLE_SPECS[drop_cid] as Dictionary).get("short_name", "灵丹"))
		consumables_changed.emit()
		var shown_el: String = boss_label if not boss_label.is_empty() else "精英妖邪"
		notice_requested.emit("斩杀精英「%s」！获灵石 +%d、玄铁 +8、%s +1 与灵品法器" % [shown_el, stone_gain, c_short])
	# Gear drop roll
	var drop_chance: float = clampf(0.34 * float(diff.get("dropRateMult", 1.0)) * sr_drop, 0.25, 0.90)
	if is_boss or is_elite or _rng.randf() < drop_chance:
		var drop: Dictionary = roll_scaled_equipment(eff_lv, "spirit" if (is_elite and not is_boss) else "", is_boss or is_elite)
		inventory.append(drop)
		loot_acquired.emit(drop)
	quest_updated.emit()
	stats_changed.emit()

func roll_equipment_drop(guaranteed_high: bool = false) -> Dictionary:
	return roll_scaled_equipment(level, "spirit" if guaranteed_high else "", guaranteed_high)

func roll_scaled_equipment(rec_level: int, min_rarity: String = "", guaranteed_high: bool = false) -> Dictionary:
	var lv: int = clampi(rec_level, 1, 100)
	var diff: Dictionary = get_difficulty()
	var rar_bonus: float = float(diff.get("rarityBonus", 0.0))
	var min_idx: int = RARITY_ORDER.find(min_rarity)
	if guaranteed_high and min_idx < 1:
		min_idx = 1
	if min_idx < 0:
		min_idx = 0
	var roll: float = _rng.randf() + rar_bonus + (0.28 if guaranteed_high else 0.0) + float(lv) * 0.008
	var rar_idx: int = 0
	if roll > 1.35:
		rar_idx = 5
	elif roll > 1.05:
		rar_idx = 4
	elif roll > 0.78:
		rar_idx = 3
	elif roll > 0.50:
		rar_idx = 2
	elif roll > 0.26:
		rar_idx = 1
	rar_idx = clampi(maxi(rar_idx, min_idx), 0, RARITY_ORDER.size() - 1)
	var rar_id: String = RARITY_ORDER[rar_idx]
	var rmeta: Dictionary = rarities.get(rar_id, {}) as Dictionary
	var rar_mult: float = float(rmeta.get("mult", 1.0))

	var slot: String = SLOT_KEYS[_rng.randi_range(0, SLOT_KEYS.size() - 1)]
	var name_list: Array = GEAR_NAME_TEMPLATES.get(slot, ["法器"]) as Array
	var base_name: String = str(name_list[clampi(rar_idx, 0, name_list.size() - 1)])
	var item_name: String = "%s·Lv.%d" % [base_name, lv] if lv > 5 else base_name

	var scale_f: float = (1.0 + float(lv - 1) * 0.14) * rar_mult
	var atk_val: int = 0
	var hp_val: int = 0
	var def_val: int = 0
	match slot:
		"weapon":
			atk_val = int(round(10.0 * scale_f))
			hp_val = int(round(12.0 * scale_f))
			def_val = int(round(1.5 * scale_f))
		"robe":
			atk_val = int(round(2.5 * scale_f))
			hp_val = int(round(52.0 * scale_f))
			def_val = int(round(6.5 * scale_f))
		"crown":
			atk_val = int(round(4.5 * scale_f))
			hp_val = int(round(28.0 * scale_f))
			def_val = int(round(4.0 * scale_f))
		_:
			atk_val = int(round(6.5 * scale_f))
			hp_val = int(round(36.0 * scale_f))
			def_val = int(round(4.5 * scale_f))
	return {
		"uid": _next_item_uid(),
		"locked": false,
		"name": item_name,
		"slot": slot,
		"rarity": rar_id,
		"level": lv,
		"atk": atk_val,
		"hp": hp_val,
		"def": def_val,
	}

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
		weapon_visual_changed.emit(get_equipped_weapon_rarity())
		notice_requested.emit("已自动换装 %d 件高品法器 · 战力 %d" % [changed, get_combat_power()])
	return changed

func record_chapter_clear(stage_id: String) -> Dictionary:
	var ch: Dictionary = get_chapter_by_stage(stage_id)
	var cfg: Dictionary = ChapterData.get_stage_config(stage_id)
	var ch_num: int = int(ch.get("chapterNum", cfg.get("chapter_num", 1)))
	var first_clear: bool = not cleared_chapters.has(stage_id)
	if first_clear:
		cleared_chapters.append(stage_id)
	unlocked_chapter = maxi(unlocked_chapter, mini(maxi(12, chapters.size()), ch_num + 1))

	var base_stones: int = int(ch.get("firstClearStones", 160))
	var base_pills: int = int(ch.get("firstClearPills", 1))
	var base_iron: int = int(cfg.get("first_clear_iron", 24))
	var stone_gain: int = base_stones if first_clear else maxi(50, int(round(float(base_stones) * 0.45)))
	var pill_gain: int = base_pills if first_clear else 1
	var iron_gain: int = base_iron if first_clear else maxi(10, int(round(float(base_iron) * 0.45)))
	var essence_gain: int = clampi(2 + int(ch_num / 3), 2, 6) if first_clear else 1
	var dao_gain: int = 1 if first_clear else 0

	spirit_stones += stone_gain
	pills += pill_gain
	iron += iron_gain
	essence += essence_gain
	dao_points += dao_gain

	var unlocked_t_id: String = ""
	var unlocked_t_name: String = ""
	var t_id: String = str(cfg.get("first_clear_treasure", ""))
	if first_clear and not t_id.is_empty():
		if unlock_treasure(t_id):
			unlocked_t_id = t_id
			unlocked_t_name = str((treasures.get(t_id, {}) as Dictionary).get("name", t_id))

	var drop_gear: Dictionary = {}
	if not first_clear:
		drop_gear = roll_scaled_equipment(int(ch.get("recLevel", level)), "epic" if ch_num >= 4 else "treasure", true)
		inventory.append(drop_gear)
		loot_acquired.emit(drop_gear)

	recalculate_stats(false)
	var reward_summary: Dictionary = {
		"first_clear": first_clear,
		"chapter_num": ch_num,
		"stage_id": stage_id,
		"stones": stone_gain,
		"pills": pill_gain,
		"iron": iron_gain,
		"essence": essence_gain,
		"dao": dao_gain,
		"unlocked_treasure_id": unlocked_t_id,
		"unlocked_treasure_name": unlocked_t_name,
		"gear": drop_gear,
		"next_chapter": ch_num + 1 if ch_num < chapters.size() else 0,
	}
	chapter_cleared.emit(ch, reward_summary)
	quest_updated.emit()
	stats_changed.emit()
	return reward_summary

func record_secret_realm_complete(realm_id: String, tier: int, kills_in_run: int) -> Dictionary:
	secret_realms_completed += 1
	var sr: Dictionary = ChapterData.get_secret_realm(realm_id)
	var eff_tier: int = clampi(tier, 1, 10)
	var eff_kills: int = maxi(1, kills_in_run)
	var xp_gain: int = int(round(float(120 + eff_kills * 22) * (1.0 + float(eff_tier - 1) * 0.35) * float(sr.get("xp_mult", 1.0))))
	var stone_gain: int = int(round(float(140 + eff_kills * 18) * (1.0 + float(eff_tier - 1) * 0.30) * float(sr.get("stone_mult", 1.0))))
	var iron_gain: int = int(round(float(20 + eff_kills * 4) * (1.0 + float(eff_tier - 1) * 0.25) * float(sr.get("stone_mult", 1.0))))
	var pill_gain: int = int(sr.get("pill_bonus", 0)) + (1 if eff_tier >= 4 else 0)
	var dao_gain: int = int(sr.get("dao_bonus", 0))
	var ess_gain: int = 1 + int(eff_tier / 3)

	spirit_stones += stone_gain
	iron += iron_gain
	pills += pill_gain
	dao_points += dao_gain
	essence += ess_gain
	add_xp(xp_gain)

	var gear_count: int = 2 if float(sr.get("drop_mult", 1.0)) >= 2.0 else 1
	var gear_names: Array[String] = []
	for _i: int in range(gear_count):
		var g: Dictionary = roll_scaled_equipment(maxi(level, eff_tier * 8), "treasure" if eff_tier >= 3 else "spirit", true)
		inventory.append(g)
		loot_acquired.emit(g)
		gear_names.append(str(g.get("name", "法器")))

	quest_updated.emit()
	stats_changed.emit()
	return {
		"realm_id": realm_id,
		"realm_name": str(sr.get("name", realm_id)),
		"tier": eff_tier,
		"kills": kills_in_run,
		"xp": xp_gain,
		"stones": stone_gain,
		"iron": iron_gain,
		"pills": pill_gain,
		"dao": dao_gain,
		"essence": ess_gain,
		"gear_names": gear_names,
	}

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
	quest_updated.emit()
	notice_requested.emit("渡劫破境成功！晋升「%s · %s」" % [new_name, form_name])
	if DisplayServer.get_name() != "headless":
		XianxiaAudio.play_breakthrough()
	return {"ok": true, "realm_index": realm_index, "realm_name": new_name}

func _evaluate_objective(obj: Dictionary) -> Dictionary:
	var o_type: String = str(obj.get("type", ""))
	var target: int = maxi(1, int(obj.get("target", 1)))
	var label: String = str(obj.get("label", ""))
	var cur: int = 0
	match o_type:
		"break_props":
			cur = props_broken
		"open_chests":
			cur = chests_opened
		"clear_stage":
			var sid: String = str(obj.get("stageId", ""))
			cur = 1 if is_chapter_cleared(sid) else 0
		"enhance_any":
			cur = total_enhancements
		"reach_realm":
			var r_req: int = int(obj.get("realmIndex", 1))
			cur = 1 if realm_index >= r_req else 0
		"secret_realm_run":
			cur = secret_realms_completed
		_:
			cur = quest_kills
	var done: bool = cur >= target
	return {
		"label": label,
		"cur": mini(cur, target),
		"target": target,
		"done": done,
	}

func get_active_quest_summary() -> Dictionary:
	if quests.is_empty():
		return {"title": "仙途初启", "progress": "探索云深仙镇并试剑试炼场", "ready": false, "index": 1, "total": 12}
	if all_quests_completed:
		return {
			"index": quests.size(),
			"total": quests.size(),
			"title": "太初封神 · 主线圆满",
			"progress": "已圆满完成全部 12 环主线，可续战神罚炼狱与秘境",
			"ready": false,
			"all_done": true,
		}
	var idx: int = clampi(active_quest_index, 0, quests.size() - 1)
	var q: Dictionary = quests[idx]
	var q_title: String = str(q.get("title", "主线"))
	var raw_objs: Array = q.get("objectives", []) as Array
	var parts: Array[String] = []
	var all_done: bool = true
	for obj_v: Variant in raw_objs:
		if typeof(obj_v) != TYPE_DICTIONARY:
			continue
		var res: Dictionary = _evaluate_objective(obj_v as Dictionary)
		parts.append("%s %d/%d" % [str(res["label"]), int(res["cur"]), int(res["target"])])
		if not bool(res["done"]):
			all_done = false
	var ready: bool = all_done
	# Compatibility path for Q1: talking to an elder + 3 kills also fulfills Q1
	if idx == 0 and not ready:
		if quest_talked_npcs.size() >= 1 and quest_kills >= 3:
			ready = true
			parts = ["请教仙镇长老 1/1", "试锋斩妖 3/3"]
	var prog_txt: String = " · ".join(parts) if not parts.is_empty() else str(q.get("summary", ""))
	return {
		"index": idx + 1,
		"total": quests.size(),
		"title": q_title,
		"progress": prog_txt,
		"ready": ready,
		"target_stage": str(q.get("targetStage", "")),
	}

func claim_quest_reward() -> bool:
	if all_quests_completed or quests.is_empty():
		return false
	var summary: Dictionary = get_active_quest_summary()
	if not bool(summary.get("ready", false)):
		return false
	var idx: int = clampi(active_quest_index, 0, quests.size() - 1)
	var q: Dictionary = quests[idx]
	var rewards: Dictionary = q.get("rewards", {}) as Dictionary
	var s_gain: int = int(rewards.get("stones", 180 + idx * 80))
	var i_gain: int = int(rewards.get("iron", 25))
	var p_gain: int = int(rewards.get("pills", 1))
	var d_gain: int = int(rewards.get("dao", 1))
	var e_gain: int = int(rewards.get("essence", 0))
	spirit_stones += s_gain
	iron += i_gain
	pills += p_gain
	dao_points += d_gain
	essence += e_gain
	var eq_rar: String = str(rewards.get("equipRarity", ""))
	if not eq_rar.is_empty():
		var eq_item: Dictionary = roll_scaled_equipment(int(q.get("recLevel", level)), eq_rar, true)
		inventory.append(eq_item)
		loot_acquired.emit(eq_item)
	add_xp(120 + idx * 60)
	if active_quest_index < quests.size() - 1:
		active_quest_index += 1
	else:
		all_quests_completed = true
	quest_kills = 0
	quest_updated.emit()
	stats_changed.emit()
	notice_requested.emit("主线告捷！获灵石 +%d、玄铁 +%d、破境丹 ×%d、悟道点 +%d" % [s_gain, i_gain, p_gain, d_gain])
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
	if vp != null:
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
	quality_changed.emit(quality_preset)

func get_save_dict() -> Dictionary:
	return {
		"version": 2,
		"realm_index": realm_index,
		"level": level,
		"xp": xp,
		"spirit_stones": spirit_stones,
		"iron": iron,
		"pills": pills,
		"consumables": consumables,
		"dao_points": dao_points,
		"essence": essence,
		"kills": kills,
		"boss_defeated": boss_defeated,
		"active_quest_index": active_quest_index,
		"quest_kills": quest_kills,
		"quest_talked_npcs": quest_talked_npcs,
		"props_broken": props_broken,
		"chests_opened": chests_opened,
		"total_enhancements": total_enhancements,
		"secret_realms_completed": secret_realms_completed,
		"all_quests_completed": all_quests_completed,
		"unlocked_chapter": unlocked_chapter,
		"cleared_chapters": cleared_chapters,
		"difficulty_id": difficulty_id,
		"slot_enhancements": slot_enhancements,
		"art_levels": art_levels,
		"unlocked_treasures": unlocked_treasures,
		"equipped_treasure_id": equipped_treasure_id,
		"inventory": inventory,
		"equipped": equipped,
		"quality_preset": quality_preset,
		"camera_preset_index": camera_preset_index,
		"bgm_muted": bgm_muted,
		"sfx_muted": sfx_muted,
		"camera_sensitivity": camera_sensitivity,
		"save_slot": active_save_slot,
		"combat_power": get_combat_power(),
		"saved_at": Time.get_datetime_string_from_system(false, true),
	}

func save_game(path: String = "") -> bool:
	var target: String = get_slot_path(active_save_slot) if path.is_empty() else path
	var f: FileAccess = FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(get_save_dict(), "\t"))
	f.close()
	return true

func load_game(path: String = "") -> bool:
	var target: String = get_slot_path(active_save_slot) if path.is_empty() else path
	if not FileAccess.file_exists(target):
		return false
	var f: FileAccess = FileAccess.open(target, FileAccess.READ)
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
	iron = maxi(0, int(d.get("iron", 30)))
	pills = maxi(0, int(d.get("pills", 1)))
	consumables = {"heal_pill": 3, "spirit_pill": 2, "ward_talisman": 2}
	var raw_cons: Variant = d.get("consumables", {})
	if typeof(raw_cons) == TYPE_DICTIONARY:
		for ck: Variant in (raw_cons as Dictionary).keys():
			consumables[str(ck)] = maxi(0, int((raw_cons as Dictionary)[ck]))
	dao_points = maxi(0, int(d.get("dao_points", 2)))
	essence = maxi(0, int(d.get("essence", 2)))
	kills = maxi(0, int(d.get("kills", 0)))
	boss_defeated = bool(d.get("boss_defeated", false))
	active_quest_index = clampi(int(d.get("active_quest_index", 0)), 0, maxi(0, quests.size() - 1))
	quest_kills = maxi(0, int(d.get("quest_kills", 0)))
	props_broken = maxi(0, int(d.get("props_broken", 0)))
	chests_opened = maxi(0, int(d.get("chests_opened", 0)))
	total_enhancements = maxi(0, int(d.get("total_enhancements", 0)))
	secret_realms_completed = maxi(0, int(d.get("secret_realms_completed", 0)))
	all_quests_completed = bool(d.get("all_quests_completed", false))
	unlocked_chapter = clampi(int(d.get("unlocked_chapter", 1)), 1, maxi(12, chapters.size()))
	cleared_chapters.clear()
	var raw_cleared: Variant = d.get("cleared_chapters", [])
	if typeof(raw_cleared) == TYPE_ARRAY:
		for sid: Variant in (raw_cleared as Array):
			var s: String = str(sid)
			if not cleared_chapters.has(s):
				cleared_chapters.append(s)
	var diff_val: String = str(d.get("difficulty_id", "normal"))
	difficulty_id = diff_val if difficulties.has(diff_val) else "normal"
	quest_talked_npcs.clear()
	var raw_talked: Variant = d.get("quest_talked_npcs", [])
	if typeof(raw_talked) == TYPE_ARRAY:
		for n_id: Variant in (raw_talked as Array):
			quest_talked_npcs.append(str(n_id))
	var raw_enh: Variant = d.get("slot_enhancements", {})
	if typeof(raw_enh) == TYPE_DICTIONARY:
		slot_enhancements = {"weapon": 0, "robe": 0, "crown": 0, "jade": 0}
		for sk: Variant in (raw_enh as Dictionary).keys():
			slot_enhancements[str(sk)] = maxi(0, int((raw_enh as Dictionary)[sk]))
	var raw_arts: Variant = d.get("art_levels", {})
	if typeof(raw_arts) == TYPE_DICTIONARY and not (raw_arts as Dictionary).is_empty():
		art_levels.clear()
		for ak: Variant in (raw_arts as Dictionary).keys():
			art_levels[str(ak)] = clampi(int((raw_arts as Dictionary)[ak]), 0, 5)
	var raw_ut: Variant = d.get("unlocked_treasures", {})
	if typeof(raw_ut) == TYPE_DICTIONARY and not (raw_ut as Dictionary).is_empty():
		unlocked_treasures.clear()
		for tk: Variant in (raw_ut as Dictionary).keys():
			unlocked_treasures[str(tk)] = clampi(int((raw_ut as Dictionary)[tk]), 1, 5)
	var eq_t: String = str(d.get("equipped_treasure_id", "sword_box"))
	equipped_treasure_id = eq_t if unlocked_treasures.has(eq_t) else "sword_box"
	var raw_inv: Variant = d.get("inventory", [])
	if typeof(raw_inv) == TYPE_ARRAY and not (raw_inv as Array).is_empty():
		inventory.clear()
		for it: Variant in (raw_inv as Array):
			if typeof(it) == TYPE_DICTIONARY:
				var it_d: Dictionary = it as Dictionary
				if not it_d.has("uid") or str(it_d.get("uid", "")).is_empty():
					it_d["uid"] = _next_item_uid()
				if not it_d.has("locked"):
					it_d["locked"] = false
				inventory.append(it_d)
	var raw_eq: Variant = d.get("equipped", {})
	if typeof(raw_eq) == TYPE_DICTIONARY and not (raw_eq as Dictionary).is_empty():
		equipped = raw_eq as Dictionary
		for eq_slot: Variant in equipped.keys():
			if typeof(equipped[eq_slot]) == TYPE_DICTIONARY:
				var eq_d: Dictionary = equipped[eq_slot] as Dictionary
				if not eq_d.has("uid") or str(eq_d.get("uid", "")).is_empty():
					eq_d["uid"] = _next_item_uid()
				if not eq_d.has("locked"):
					eq_d["locked"] = false
	quality_preset = str(d.get("quality_preset", "balanced"))
	camera_preset_index = clampi(int(d.get("camera_preset_index", 0)), 0, CAMERA_PRESETS.size() - 1)
	bgm_muted = bool(d.get("bgm_muted", false))
	sfx_muted = bool(d.get("sfx_muted", false))
	camera_sensitivity = clampf(float(d.get("camera_sensitivity", 1.0)), 0.4, 2.0)
	XianxiaAudio.set_bgm_muted(bgm_muted)
	XianxiaAudio.set_sfx_muted(sfx_muted)
	recalculate_stats(true)
	quest_updated.emit()
	treasure_changed.emit(equipped_treasure_id)
	difficulty_changed.emit(difficulty_id)
	consumables_changed.emit()
	weapon_visual_changed.emit(get_equipped_weapon_rarity())
	return true
