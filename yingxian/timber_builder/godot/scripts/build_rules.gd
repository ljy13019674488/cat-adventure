class_name BuildRules
extends RefCounted

const KINDS = ["柱架", "联枋", "铺作", "屋盖", "暗层", "塔刹"]
const BASE = [4.4, 19.8, 30.6, 40.4, 49.6]
const TOP = [14.2, 23.1, 33.8, 43.5, 52.9]
const EAVE = [15.7, 26.1, 36.7, 46.4, 55.9]
const DARK = [17.9, 28.8, 38.6, 47.8]
const SIDE = [9.553, 9.148, 8.800, 8.439, 8.004]
const INNER = [6.05, 5.8, 5.55, 5.3, 5.05]
const OUTER_ROOF = [15.6, 14.6, 13.8, 13.0, 12.3]
const TOTAL = 193
const SAVE_VERSION = 1
var placed: Dictionary = {}
var history: Array = []

static func key(level: int, kind: int, sector: int) -> String:
	return "%d:%d:%d" % [level, kind, sector]

static func kinds(level: int) -> int:
	return 4 if level == 4 else 5

static func outer(level: int) -> float:
	return SIDE[level] / (2.0 * tan(PI / 8.0))

static func height(level: int, kind: int) -> float:
	if kind == 5: return 61.7
	return [BASE[level], TOP[level] - 0.55, TOP[level], EAVE[level], DARK[mini(level, 3)]][kind]

static func pivot(level: int, kind: int, sector: int) -> Vector3:
	if kind == 5: return Vector3(0, 61.7, 0)
	var radius = (outer(level) + INNER[level]) * 0.5
	return Vector3(0, height(level, kind), radius).rotated(Vector3.UP, sector * PI / 4.0)

func has_part(level: int, kind: int, sector: int) -> bool:
	return placed.has(key(level, kind, posmod(sector, 8)))

func count_kind(level: int, kind: int) -> int:
	var n = 0
	for s in range(1 if kind == 5 else 8):
		if has_part(level, kind, s): n += 1
	return n

func current_level() -> int:
	for l in range(5):
		for k in range(kinds(l)):
			if count_kind(l, k) < 8: return l
	return 5

func manual_count(level: int = -1, kind: int = -1) -> int:
	var n = 0
	for id in placed:
		var p = placed[id]
		if p.manual and (level < 0 or p.level == level) and (kind < 0 or p.kind == kind): n += 1
	return n

func support_reason(level: int, kind: int, sector: int) -> String:
	if level != current_level(): return "先完成下方这一层的连接。"
	if kind == 5: return "" if level == 5 else "五层屋盖闭合后，才能安放塔刹。"
	if kind == 0: return ""
	if kind == 1:
		if not has_part(level, 0, sector) or not has_part(level, 0, sector + 1):
			return "联枋两端都需要柱架：先立好本面与相邻一面的柱。"
	if kind == 2:
		if not has_part(level, 1, sector) or not has_part(level, 1, sector - 1):
			return "铺作要落在已连接的柱头：先接好这里两侧的联枋。"
	if kind == 3:
		if not has_part(level, 2, sector) or not has_part(level, 2, sector + 1):
			return "出檐不能悬空：先接好本面与相邻转角的铺作。"
	if kind == 4:
		if count_kind(level, 3) < 8: return "先闭合这一圈屋盖，再观察并拼接层间的暗层框架。"
	return ""

func check(level: int, kind: int, sector: int, angle: float, distance: float) -> String:
	if level < 0 or level > 5 or sector < 0 or sector > 7: return "接口无效。"
	if (level == 5 and (kind != 5 or sector != 0)) or (level < 5 and (kind < 0 or kind >= kinds(level))): return "接口无效。"
	if has_part(level, kind, sector): return "这里已经装好了，换一个空接口。"
	if distance > 2.4: return "靠近发光接口再松手。"
	if kind != 5 and absf(wrapf(angle - sector * PI / 4.0, -PI, PI)) > 0.10:
		return "榫向还没对齐。按 Q / E 每次转 45°，再拖入接口。"
	return support_reason(level, kind, sector)

func place(level: int, kind: int, sector: int, angle: float, distance: float, manual: bool = true) -> String:
	var reason = check(level, kind, sector, angle, distance)
	if not reason.is_empty(): return reason
	var id = key(level, kind, sector)
	placed[id] = {"level":level, "kind":kind, "sector":sector, "manual":manual}
	history.append([id])
	return ""

func repeat_kind(level: int, kind: int) -> Array:
	var added: Array = []
	if manual_count(level, kind) < 2: return added
	for s in range(8):
		if has_part(level, kind, s) or not support_reason(level, kind, s).is_empty(): continue
		var id = key(level, kind, s)
		placed[id] = {"level":level,"kind":kind,"sector":s,"manual":false}
		added.append(id)
	if not added.is_empty(): history.append(added)
	return added

func undo() -> Array:
	if history.is_empty(): return []
	var ids: Array = history.pop_back()
	for id in ids: placed.erase(id)
	return ids

func snapshot() -> Dictionary:
	return {"version":SAVE_VERSION,"placed":placed,"history":history}

func restore(data: Dictionary) -> bool:
	if data.get("version") != SAVE_VERSION: return false
	var trial = BuildRules.new()
	var stored = data.get("placed", {})
	var steps = data.get("history", [])
	if not stored is Dictionary or not steps is Array: return false
	for step in steps:
		if not step is Array or step.is_empty(): return false
		var valid: Array = []
		for id in step:
			if not stored.has(id) or not stored[id] is Dictionary: return false
			var p: Dictionary = stored[id]
			for field in ["level","kind","sector","manual"]:
				if not p.has(field): return false
			var l = int(p.level); var k = int(p.kind); var s = int(p.sector)
			if key(l,k,s) != id or not trial.check(l,k,s,s*PI/4.0,0).is_empty(): return false
			trial.placed[id] = {"level":l,"kind":k,"sector":s,"manual":bool(p.manual)}
			valid.append(id)
		trial.history.append(valid)
	if trial.placed.size() != stored.size(): return false
	placed = trial.placed; history = trial.history
	return true
