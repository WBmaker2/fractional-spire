extends Node
# BalanceMetrics — 기기 로컬 전용 익명 학습·밸런스 통계 (서버 전송 없음)
# 실제 학생 데이터를 모아 밸런스를 조정할 때 쓰는 원자료. 개인정보·이름·계정 없음.
# 파일: user://fractional_spire_metrics.json · 설정 화면에서 요약 확인·JSON 내보내기 가능.

const METRICS_PATH := "user://fractional_spire_metrics.json"
const EXPORT_PATH := "user://fractional_spire_metrics_export.json"
const VERSION := 1
const DIFFICULTIES: Array[String] = ["mastery", "standard", "challenge"]

var metrics_path: String = METRICS_PATH
var data: Dictionary = {}

func _ready() -> void:
	load_metrics()

func _default_diffs() -> Dictionary:
	return {"mastery": 0, "standard": 0, "challenge": 0}

func _default_floors() -> Dictionary:
	return {
		"cleared": _default_diffs(),
		"failed": _default_diffs(),
		"by_floor": {
			"1": {"clears": 0, "fails": 0, "turns_sum": 0},
			"2": {"clears": 0, "fails": 0, "turns_sum": 0},
			"3": {"clears": 0, "fails": 0, "turns_sum": 0},
		},
	}

func _default_data() -> Dictionary:
	return {
		"version": VERSION,
		"source": "local-device",
		"runs": {"started": 0, "by_difficulty": _default_diffs(), "daily": 0},
		"floors": _default_floors(),
		"judgments": {"perfect": 0, "over": 0, "under": 0},
		"hints": {"used": 0, "by_difficulty": _default_diffs()},
		"phase2": {"first_try_success": 0, "first_try_total": 0},
		"intents": {},
		"cards_played": {},
		"rewards": {
			"offers_total": 0,
			"offered": {},
			"picked": {},
			"picked_by_floor": {"1": {}, "2": {}},
		},
	}

func _ensure_dict(parent: Dictionary, key: String) -> Dictionary:
	if typeof(parent.get(key, null)) != TYPE_DICTIONARY:
		parent[key] = {}
	return parent[key]

func _ensure_diff_dict(parent: Dictionary, key: String) -> void:
	var d: Dictionary = _ensure_dict(parent, key)
	for diff in DIFFICULTIES:
		if typeof(d.get(diff, null)) != TYPE_INT and typeof(d.get(diff, null)) != TYPE_FLOAT:
			d[diff] = 0
		else:
			d[diff] = maxi(0, int(d[diff]))

func _ensure_shape() -> void:
	if typeof(data.get("version", null)) != TYPE_INT and typeof(data.get("version", null)) != TYPE_FLOAT:
		data["version"] = VERSION
	data["version"] = VERSION
	if typeof(data.get("source", null)) != TYPE_STRING:
		data["source"] = "local-device"
	var runs: Dictionary = _ensure_dict(data, "runs")
	if typeof(runs.get("started", null)) != TYPE_INT and typeof(runs.get("started", null)) != TYPE_FLOAT:
		runs["started"] = 0
	runs["started"] = maxi(0, int(runs.get("started", 0)))
	if typeof(runs.get("daily", 0)) != TYPE_INT and typeof(runs.get("daily", 0)) != TYPE_FLOAT:
		runs["daily"] = 0
	runs["daily"] = maxi(0, int(runs.get("daily", 0)))
	_ensure_diff_dict(runs, "by_difficulty")
	var floors: Dictionary = _ensure_dict(data, "floors")
	_ensure_diff_dict(floors, "cleared")
	_ensure_diff_dict(floors, "failed")
	var by_floor: Dictionary = _ensure_dict(floors, "by_floor")
	for f in ["1", "2", "3"]:
		if typeof(by_floor.get(f, null)) != TYPE_DICTIONARY:
			by_floor[f] = {"clears": 0, "fails": 0, "turns_sum": 0}
		var bf: Dictionary = by_floor[f]
		for k in ["clears", "fails", "turns_sum"]:
			bf[k] = maxi(0, int(bf.get(k, 0))) if (typeof(bf.get(k, 0)) == TYPE_INT or typeof(bf.get(k, 0)) == TYPE_FLOAT) else 0
	var j: Dictionary = _ensure_dict(data, "judgments")
	for k in ["perfect", "over", "under"]:
		j[k] = maxi(0, int(j.get(k, 0))) if (typeof(j.get(k, 0)) == TYPE_INT or typeof(j.get(k, 0)) == TYPE_FLOAT) else 0
	var hints: Dictionary = _ensure_dict(data, "hints")
	hints["used"] = maxi(0, int(hints.get("used", 0))) if (typeof(hints.get("used", 0)) == TYPE_INT or typeof(hints.get("used", 0)) == TYPE_FLOAT) else 0
	_ensure_diff_dict(hints, "by_difficulty")
	var p2: Dictionary = _ensure_dict(data, "phase2")
	for k in ["first_try_success", "first_try_total"]:
		p2[k] = maxi(0, int(p2.get(k, 0))) if (typeof(p2.get(k, 0)) == TYPE_INT or typeof(p2.get(k, 0)) == TYPE_FLOAT) else 0
	if int(p2["first_try_success"]) > int(p2["first_try_total"]):
		p2["first_try_success"] = int(p2["first_try_total"])
	_ensure_dict(data, "intents")
	_ensure_dict(data, "cards_played")
	var rewards: Dictionary = _ensure_dict(data, "rewards")
	for k in ["offers_total"]:
		rewards[k] = maxi(0, int(rewards.get(k, 0))) if (typeof(rewards.get(k, 0)) == TYPE_INT or typeof(rewards.get(k, 0)) == TYPE_FLOAT) else 0
	_ensure_dict(rewards, "offered")
	_ensure_dict(rewards, "picked")
	var pbf: Dictionary = _ensure_dict(rewards, "picked_by_floor")
	for f in ["1", "2"]:
		if typeof(pbf.get(f, null)) != TYPE_DICTIONARY:
			pbf[f] = {}

func load_metrics(path: String = "") -> bool:
	var target: String = metrics_path if path.is_empty() else path
	data = _default_data()
	if not FileAccess.file_exists(target):
		return false
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(target))
	if typeof(raw) != TYPE_DICTIONARY:
		return false
	var parsed: Dictionary = raw
	if int(parsed.get("version", 0)) != VERSION:
		return false
	data = parsed
	_ensure_shape()
	return true

func save_metrics(path: String = "") -> bool:
	var target: String = metrics_path if path.is_empty() else path
	_ensure_shape()
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t") + "\n")
	f.close()
	return true

func reset_metrics(save_now: bool = true) -> void:
	data = _default_data()
	if save_now:
		save_metrics()

func _diff(value: String) -> String:
	return value if DIFFICULTIES.has(value) else "standard"

func record_run_started(difficulty: String, daily_mode: bool) -> void:
	var d: String = _diff(difficulty)
	data["runs"]["started"] = int(data["runs"]["started"]) + 1
	data["runs"]["by_difficulty"][d] = int(data["runs"]["by_difficulty"][d]) + 1
	if daily_mode:
		data["runs"]["daily"] = int(data["runs"]["daily"]) + 1
	save_metrics()

func record_hint(difficulty: String) -> void:
	var d: String = _diff(difficulty)
	data["hints"]["used"] = int(data["hints"]["used"]) + 1
	data["hints"]["by_difficulty"][d] = int(data["hints"]["by_difficulty"][d]) + 1
	save_metrics()

func record_intent(intent_key: String, result: String) -> void:
	if intent_key.is_empty():
		return
	if result != "perfect" and result != "over" and result != "under":
		return
	var entry: Dictionary = _ensure_dict(_ensure_dict(data, "intents"), intent_key)
	for k in ["perfect", "over", "under"]:
		entry[k] = int(entry.get(k, 0))
	entry[result] = int(entry[result]) + 1
	data["judgments"][result] = int(data["judgments"][result]) + 1
	save_metrics()

func record_phase2(success: bool) -> void:
	data["phase2"]["first_try_total"] = int(data["phase2"]["first_try_total"]) + 1
	if success:
		data["phase2"]["first_try_success"] = int(data["phase2"]["first_try_success"]) + 1
	save_metrics()

func record_card_played(card_id: String) -> void:
	if card_id.is_empty():
		return
	var played: Dictionary = _ensure_dict(data, "cards_played")
	played[card_id] = int(played.get(card_id, 0)) + 1
	save_metrics()

func record_floor_result(floor_num: int, difficulty: String, cleared: bool, turns: int, hints_used: int) -> void:
	var d: String = _diff(difficulty)
	var key: String = "cleared" if cleared else "failed"
	data["floors"][key][d] = int(data["floors"][key][d]) + 1
	var fkey: String = str(clampi(floor_num, 1, 3))
	var bf: Dictionary = data["floors"]["by_floor"][fkey]
	if cleared:
		bf["clears"] = int(bf.get("clears", 0)) + 1
	else:
		bf["fails"] = int(bf.get("fails", 0)) + 1
	bf["turns_sum"] = int(bf.get("turns_sum", 0)) + maxi(0, turns)
	save_metrics()

func record_reward(floor_num: int, offer: Array, picked_id: String) -> void:
	if picked_id.is_empty():
		return
	var rewards: Dictionary = data["rewards"]
	rewards["offers_total"] = int(rewards["offers_total"]) + 1
	for raw in offer:
		var id: String = str(raw)
		if id.is_empty():
			continue
		rewards["offered"][id] = int(rewards["offered"].get(id, 0)) + 1
	rewards["picked"][picked_id] = int(rewards["picked"].get(picked_id, 0)) + 1
	var fkey: String = str(clampi(floor_num, 1, 2))
	var by_floor: Dictionary = rewards["picked_by_floor"][fkey]
	by_floor[picked_id] = int(by_floor.get(picked_id, 0)) + 1
	save_metrics()

func summary_text() -> String:
	_ensure_shape()
	var started: int = int(data["runs"]["started"])
	if started <= 0:
		return "아직 기록이 없어요. 게임을 플레이하면 이 기기에 학습 기록이 쌓여요."
	var cleared: int = 0
	var failed: int = 0
	for d in DIFFICULTIES:
		cleared += int(data["floors"]["cleared"][d])
		failed += int(data["floors"]["failed"][d])
	var j: Dictionary = data["judgments"]
	var p2: Dictionary = data["phase2"]
	var p2_text: String = "—"
	if int(p2["first_try_total"]) > 0:
		p2_text = "%d/%d" % [int(p2["first_try_success"]), int(p2["first_try_total"])]
	return "이 기기 기록: 런 %d · 클리어 %d · 실패 %d\n완벽 %d · 과잉 %d · 실패 %d · 힌트 %d · 2페 첫 시도 %s" % [started, cleared, failed, int(j["perfect"]), int(j["over"]), int(j["under"]), int(data["hints"]["used"]), p2_text]

func report_bbcode() -> String:
	_ensure_shape()
	var out: String = "[color=#ffcf5c][b]이 기기 학습 기록[/b][/color]\n"
	out += "[color=#9aa0c0]서버로 보내지 않고 이 브라우저(기기)에만 저장됩니다.[/color]\n\n"
	out += summary_text() + "\n\n"
	out += "[b]난이도별 런[/b] — 수련 %d · 표준 %d · 도전 %d (오늘의 탑 %d)\n" % [int(data["runs"]["by_difficulty"]["mastery"]), int(data["runs"]["by_difficulty"]["standard"]), int(data["runs"]["by_difficulty"]["challenge"]), int(data["runs"]["daily"])]
	out += "[b]층 결과[/b] — 1층 %d클리어/%d실패 · 2층 %d/%d · 3층 %d/%d\n" % [
		int(data["floors"]["by_floor"]["1"]["clears"]), int(data["floors"]["by_floor"]["1"]["fails"]),
		int(data["floors"]["by_floor"]["2"]["clears"]), int(data["floors"]["by_floor"]["2"]["fails"]),
		int(data["floors"]["by_floor"]["3"]["clears"]), int(data["floors"]["by_floor"]["3"]["fails"]),
	]
	var p2: Dictionary = data["phase2"]
	out += "[b]보스 2페 첫 시도 정확 방어[/b] — %d / %d\n" % [int(p2["first_try_success"]), int(p2["first_try_total"])]
	out += "\n[color=#9aa0c0]이 요약과 함께 'JSON 내보내기'로 기록 파일을 저장해 선생님께 건네면, 실제 학생 데이터를 모아 밸런스를 조정할 수 있어요.[/color]"
	return out

func export_json_text() -> String:
	_ensure_shape()
	return JSON.stringify(data, "\t") + "\n"

func export_to_file(path: String = "") -> String:
	var target: String = EXPORT_PATH if path.is_empty() else path
	var f := FileAccess.open(target, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(export_json_text())
	f.close()
	return target

## 웹이면 JSON 파일을 브라우저 다운로드로, 데스크톱이면 user://에 저장한다.
func download_export() -> String:
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var js: Object = Engine.get_singleton("JavaScriptBridge")
		if js != null and js.has_method("eval"):
			var payload: String = JSON.stringify(export_json_text())
			var code: String = "(()=>{try{var a=document.createElement('a');a.href=URL.createObjectURL(new Blob([%s],{type:'application/json'}));a.download='fractional_spire_metrics.json';document.body.appendChild(a);a.click();a.remove();return true;}catch(e){return false;}})()" % payload
			var ok: Variant = js.call("eval", code)
			if bool(ok):
				return "download"
	var saved: String = export_to_file()
	return saved
