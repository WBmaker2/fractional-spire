# tests/replay_record.gd — QA용: 기본 시드 한 판의 키 입력 순서를 기록 (테스트 목록에는 넣지 않음)
# 실행: Godot --headless --path . -s res://tests/replay_record.gd -- [seed]
extends SceneTree

const SIM_SCRIPT := preload("res://tests/sim_run.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value: int = int(args[0]) if args.size() > 0 else 20261217
	var sim = SIM_SCRIPT.new()
	sim.setup("exact")
	sim.record_actions = true
	sim.start_run(seed_value)
	var outcome: String = sim.run_to_end()
	var summary := {
		"seed": seed_value,
		"outcome": outcome,
		"floors_cleared": sim.floors_cleared,
		"turns": sim.total_turns,
		"hearts": sim.hearts,
		"perfect": sim.perfect_total,
		"over": sim.over_total,
		"under": sim.under_total,
		"actions": sim.action_log,
	}
	print("REPLAY_JSON=" + JSON.stringify(summary))
	sim.free()
	quit(0 if outcome == "victory" else 1)
