# tests/test_dialogue.gd — Dialogue Manager .dialogue 리소스 로드·큐 확인 (Phase 5 Step 5.2)
# 실행: Godot --headless --path . -s res://tests/test_dialogue.gd
extends SceneTree

const DIALOGUE_PATH := "res://dialogues/spire.dialogue"
const CUES: Array[String] = ["floor1_start", "floor2_start", "floor3_start", "first_over", "boss_awaken", "victory", "defeat"]

var passed := 0
var failed := 0
var _finished := false

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	check(ResourceLoader.exists(DIALOGUE_PATH), "spire.dialogue 리소스 존재")
	var res: Resource = load(DIALOGUE_PATH) as Resource if ResourceLoader.exists(DIALOGUE_PATH) else null
	check(res != null, "spire.dialogue 로드")
	if res == null:
		_finish()
		return
	check(res.has_method("get_next_dialogue_line"), "DialogueResource 메서드 사용 가능")
	for cue in CUES:
		var line: Variant = await res.call("get_next_dialogue_line", cue)
		check(line != null, "큐 '%s' 줄 반환" % cue)
		if line != null:
			var text: String = str(line.get("text"))
			var speaker: String = str(line.get("character"))
			check(not text.strip_edges().is_empty(), "큐 '%s' 대사 텍스트 있음 (%s)" % [cue, text])
			check(speaker == "소담", "큐 '%s' 화자 = 소담 (got '%s')" % [cue, speaker])
	_finish()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)
