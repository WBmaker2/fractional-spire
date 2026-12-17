# tests/test_content_db.gd — CardDB·EnemyDB·TowerDB 로더와 콘텐츠 데이터 검증 (Phase 1 Step 1.5)
# 실행: Godot --headless --path . -s res://tests/test_content_db.gd
extends SceneTree

var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)

func _init() -> void:
	_test_real_cards()
	_test_real_enemies()
	_test_real_tower()
	_test_card_validation()
	_test_enemy_validation()
	_test_missing_files()
	print("passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_real_cards() -> void:
	var db := CardDB.load_from_file()
	check(db.load_ok, "cards.json 로드 성공")
	check(db.warnings.is_empty(), "실제 cards.json에 경고 없음 (%s)" % str(db.warnings))
	check(db.card_ids().size() == 21, "카드 항목 21개(시작 5 + 보상 16)")
	check(db.starter_ids().size() == 10, "시작 덱 10장")
	check(db.reward_ids().size() == 16, "보상 풀 16종")
	check(db.reward_ids().size() == _unique_count(db.reward_ids()), "보상 풀 id 중복 없음")

	var counts: Dictionary = {}
	for id in db.starter_ids():
		counts[id] = int(counts.get(id, 0)) + 1
	check(int(counts.get("s_half", 0)) == 3 and int(counts.get("s_quarter", 0)) == 3, "시작 덱: 반원 3 + 4분원 3")
	check(int(counts.get("s_third", 0)) == 2 and int(counts.get("s_sixth", 0)) == 1 and int(counts.get("s_focus", 0)) == 1, "시작 덱: 3분원 2 + 6분원 1 + 집중의 룬 1")
	check(counts.size() == 5, "시작 덱은 5종으로 구성")

	# 도감: 이름이 같은 추가 카드는 codex_id로 합쳐 16종
	var groups := db.codex_groups()
	check(groups.size() == 16, "도감 카드 16종(codex_id 묶음)")
	var half_group: Dictionary = {}
	for g in groups:
		if str(g.get("codex_id", "")) == "half":
			half_group = g
	check(not half_group.is_empty() and (half_group.get("ids", []) as Array).size() == 2, "반원 수호진은 시작·보상 추가 카드가 한 도감 항목")

	# 카드 값·비용·효과
	var s_sixth := db.get_card("s_sixth")
	check(str(s_sixth.get("kind", "")) == "shield" and int(s_sixth.get("num", 0)) == 1 and int(s_sixth.get("den", 0)) == 6 and int(s_sixth.get("cost", -1)) == 0, "s_sixth: 1/6, 비용 0")
	var s_focus := db.get_card("s_focus")
	check(str(s_focus.get("kind", "")) == "draw" and int(s_focus.get("draw", 0)) == 1 and int(s_focus.get("cost", -1)) == 0, "s_focus: 드로우 1, 비용 0")
	var fq := db.get_card("r_five_quarters")
	check(str(fq.get("name", "")) == "1과 1/4 수호진" and int(fq.get("num", 0)) == 5 and int(fq.get("den", 0)) == 4 and int(fq.get("cost", 0)) == 3, "r_five_quarters: 5/4, 비용 3")
	check(str(fq.get("desc", "")) == "방패 +1과 1/4", "r_five_quarters 설명은 대분수 표기")
	check(str(fq.get("rarity", "")) == "uncommon", "r_five_quarters 희귀도 uncommon")
	var dbl := db.get_card("r_double")
	check(str(dbl.get("kind", "")) == "aura" and int(dbl.get("next_shield_multiplier", 0)) == 2 and int(dbl.get("cost", 0)) == 1, "r_double: 오라 ×2, 비용 1")
	var tri := db.get_card("r_triple")
	check(str(tri.get("kind", "")) == "aura" and int(tri.get("next_shield_multiplier", 0)) == 3 and int(tri.get("cost", 0)) == 2, "r_triple: 오라 ×3, 비용 2")
	# v1.1 분모 8 가문·쌍둥이 룬
	var eighth := db.get_card("r_eighth")
	check(str(eighth.get("kind", "")) == "shield" and int(eighth.get("num", 0)) == 1 and int(eighth.get("den", 0)) == 8 and int(eighth.get("cost", -1)) == 0, "r_eighth: 1/8, 비용 0")
	var three8 := db.get_card("r_three_eighths")
	check(int(three8.get("num", 0)) == 3 and int(three8.get("den", 0)) == 8 and int(three8.get("cost", 0)) == 2 and str(three8.get("rarity", "")) == "uncommon", "r_three_eighths: 3/8, 비용 2, 고급")
	var five8 := db.get_card("r_five_eighths")
	check(int(five8.get("num", 0)) == 5 and int(five8.get("den", 0)) == 8 and int(five8.get("cost", 0)) == 2 and str(five8.get("rarity", "")) == "uncommon", "r_five_eighths: 5/8, 비용 2, 고급")
	var twin := db.get_card("r_twin_runes")
	check(str(twin.get("kind", "")) == "draw" and int(twin.get("draw", 0)) == 2 and int(twin.get("cost", 0)) == 1 and str(twin.get("rarity", "")) == "uncommon", "r_twin_runes: 드로우 2, 비용 1, 고급")

	# 보상 풀 희귀도 분포와 가중치
	var rarity_counts: Dictionary = {}
	for id in db.reward_ids():
		var c := db.get_card(id)
		var r: String = str(c.get("rarity", ""))
		rarity_counts[r] = int(rarity_counts.get(r, 0)) + 1
	check(int(rarity_counts.get("common", 0)) == 8, "보상 풀 일반 8종")
	check(int(rarity_counts.get("uncommon", 0)) == 7, "보상 풀 고급 7종")
	check(int(rarity_counts.get("rare", 0)) == 1, "보상 풀 희귀 1종")
	var w1 := db.weights_for("floor1")
	check(int(w1.get("common", 0)) == 62 and int(w1.get("uncommon", 0)) == 30 and int(w1.get("rare", 0)) == 8, "1층 가중치 62/30/8")
	var w2 := db.weights_for("floor2")
	check(int(w2.get("common", 0)) == 45 and int(w2.get("uncommon", 0)) == 40 and int(w2.get("rare", 0)) == 15, "2층 가중치 45/40/15")
	check(db.weights_for("unknown").get("common", 0) == 62, "없는 층 키는 1층 가중치로 대체")

func _test_real_enemies() -> void:
	var db := EnemyDB.load_from_file()
	check(db.load_ok, "enemies.json 로드 성공")
	check(db.warnings.is_empty(), "실제 enemies.json에 경고 없음 (%s)" % str(db.warnings))
	check(db.enemy_ids().size() == 3, "적 3종")
	var slime := db.get_enemy("slime")
	check(int(slime.get("balance_max", 0)) == 2 and int(slime.get("floor", 0)) == 1, "슬라임: 1층, 균형 2")
	var slime_cycle := EnemyDB.cycle_for_balance(slime, 2)
	check((slime_cycle.get("intents", []) as Array).size() == 2, "슬라임 의도 사이클 2개")
	check(_is_frac(EnemyDB.intent_at(slime, 2, 0), 1, 2), "슬라임 0번 의도 1/2")
	check(_is_frac(EnemyDB.intent_at(slime, 2, 1), 3, 4), "슬라임 1번 의도 3/4")
	check(_is_frac(EnemyDB.intent_at(slime, 2, 2), 1, 2), "슬라임 의도는 0번으로 순환")
	check(_is_frac(EnemyDB.intent_at(slime, 1, 1), 3, 4), "균형이 줄어도 같은 사이클 유지")

	var golem := db.get_enemy("golem")
	check(int(golem.get("balance_max", 0)) == 3 and int(golem.get("floor", 0)) == 2, "골렘: 2층, 균형 3")
	check(_is_frac(EnemyDB.intent_at(golem, 3, 0), 5, 6), "골렘 0번 의도 5/6")
	check(_is_frac(EnemyDB.intent_at(golem, 3, 1), 3, 4), "골렘 1번 의도 3/4")
	check(_is_frac(EnemyDB.intent_at(golem, 3, 2), 5, 4), "골렘 2번 의도 5/4(대분수 1과 1/4)")

	var warden := db.get_enemy("warden")
	check(int(warden.get("balance_max", 0)) == 4 and int(warden.get("floor", 0)) == 3, "탑지기: 3층, 균형 4")
	var warden_cycles: Array = warden.get("cycles", [])
	check(warden_cycles.size() == 2, "보스 사이클 2개(1페·각성 2페)")
	check(EnemyDB.cycle_index_for_balance(warden, 4) == 0 and EnemyDB.cycle_index_for_balance(warden, 3) == 0, "균형 4·3 → 1페 사이클")
	check(EnemyDB.cycle_index_for_balance(warden, 2) == 1 and EnemyDB.cycle_index_for_balance(warden, 1) == 1, "균형 2·1 → 각성 2페 사이클")
	check(EnemyDB.cycle_index_for_balance(warden, 5) == 0, "균형이 최대보다 커도 첫 사이클")
	check(not EnemyDB.is_awakened_cycle(warden, 3) and EnemyDB.is_awakened_cycle(warden, 2), "균형 2에서 각성 사이클")
	check(_is_frac(EnemyDB.intent_at(warden, 4, 0), 1, 1) and _is_frac(EnemyDB.intent_at(warden, 4, 1), 5, 6) and _is_frac(EnemyDB.intent_at(warden, 4, 2), 3, 4), "보스 1페 의도 1 → 5/6 → 3/4")
	check(_is_frac(EnemyDB.intent_at(warden, 2, 0), 5, 4) and _is_frac(EnemyDB.intent_at(warden, 2, 1), 7, 6) and _is_frac(EnemyDB.intent_at(warden, 2, 2), 4, 3), "보스 2페 의도 5/4 → 7/6 → 4/3")
	check(str(warden.get("awaken_line", "")).contains("각성"), "보스 awaken_line 포함")

	# 의도 표시 문자열: 5/4 → "공격 1과 1/4"
	check(EnemyDB.intent_display({"num": 5, "den": 4}) == "공격 1과 1/4", "의도 표시 5/4 → 공격 1과 1/4")
	check(EnemyDB.intent_display({"num": 7, "den": 6}) == "공격 1과 1/6", "의도 표시 7/6 → 공격 1과 1/6")
	check(EnemyDB.intent_display({"num": 4, "den": 3}) == "공격 1과 1/3", "의도 표시 4/3 → 공격 1과 1/3")
	check(EnemyDB.intent_display({"num": 1, "den": 1}) == "공격 1", "의도 표시 1/1 → 공격 1")
	check(EnemyDB.intent_display({"num": 5, "den": 6}) == "공격 5/6", "의도 표시 5/6 → 공격 5/6")

	# 층별 적 조회
	check(str(db.get_enemy_for_floor(1).get("id", "")) == "slime", "1층 적 = 슬라임")
	check(str(db.get_enemy_for_floor(2).get("id", "")) == "golem", "2층 적 = 골렘")
	check(str(db.get_enemy_for_floor(3).get("id", "")) == "warden", "3층 적 = 탑지기")
	check(db.get_enemy_for_floor(4).is_empty(), "4층 적 없음")
	check(db.get_enemy("nobody").is_empty(), "없는 적 id는 빈 Dictionary")

func _test_real_tower() -> void:
	var tower := TowerDB.load_from_file()
	check(tower.load_ok, "tower.json 로드 성공")
	check(tower.warnings.is_empty(), "실제 tower.json에 경고 없음 (%s)" % str(tower.warnings))
	check(tower.floor_count() == 3, "층 3개")
	check(tower.default_seed() == 20261217, "기본 시드 20261217")
	check(tower.starting_hearts() == 5 and tower.max_hearts() == 5, "하트 5 / 최대 5")
	check(tower.energy_per_turn() == 3 and tower.draw_per_turn() == 6 and tower.hand_limit() == 10, "마력 3 · 드로우 6 · 손패 10")
	check(tower.heal_after_floor() == 1 and tower.reward_count() == 3, "층 치유 1 · 보상 3장")
	check(is_equal_approx(tower.hint_idle_seconds(), 10.0), "힌트 idle 10초")
	var stars := tower.stars()
	check(int(stars.get("clear", 0)) == 1 and int(stars.get("hearts_4", 0)) == 2 and int(stars.get("hearts_5", 0)) == 3, "별 기준 1/2/3")
	var f1 := tower.floor_def(1)
	check(str(f1.get("enemy", "")) == "slime" and bool(f1.get("reward", false)), "1층 = 슬라임, 보상 있음")
	var f2 := tower.floor_def(2)
	check(str(f2.get("enemy", "")) == "golem" and str(f2.get("reward_weights_key", "")) == "floor2", "2층 = 골렘, 2층 가중치 키")
	var f3 := tower.floor_def(3)
	check(str(f3.get("enemy", "")) == "warden" and not bool(f3.get("reward", true)), "3층 = 탑지기, 보상 없음(결과)")
	var hand := tower.first_hand(1)
	check(hand == ["s_half", "s_half", "s_quarter", "s_third", "s_sixth", "s_focus"], "1층 첫 손패 고정 6장")
	check(hand.size() == tower.draw_per_turn(), "고정 첫 손패 장수 = 턴 시작 드로우 장수")
	var cards := CardDB.load_from_file()
	var all_exist := true
	for id in hand:
		if not cards.has_card(id):
			all_exist = false
	for f in tower.floors:
		if not cards.has_card("r_half") or not EnemyDB.load_from_file().has_enemy(str(f.get("enemy", ""))):
			all_exist = false
	check(all_exist, "tower.json의 적·첫 손패 id가 cards/enemies 데이터에 존재")

func _test_card_validation() -> void:
	var raw: Dictionary = {
		"cards": [
			{"id": "ok_shield", "name": "테스트", "kind": "shield", "num": 2, "den": 4, "cost": 1},
			{"id": "bad_kind", "name": "x", "kind": "attack", "num": 1, "den": 2, "cost": 1},
			{"id": "bad_den0", "kind": "shield", "num": 1, "den": 0, "cost": 1},
			{"id": "bad_den_neg", "kind": "shield", "num": 1, "den": -3, "cost": 1},
			{"id": "bad_num0", "kind": "shield", "num": 0, "den": 3, "cost": 1},
			{"id": "bad_cost", "kind": "shield", "num": 1, "den": 2, "cost": -1},
			{"id": "bad_cost_frac", "kind": "shield", "num": 1, "den": 2, "cost": 1.5},
			{"id": "ok_draw", "kind": "draw", "cost": 0},
			{"id": "ok_aura", "kind": "aura", "cost": 1, "next_shield_multiplier": 5},
			{"id": "aura_low", "kind": "aura", "cost": 1, "next_shield_multiplier": 1},
			{"id": "ok_shield", "kind": "shield", "num": 1, "den": 3, "cost": 0},
			{"name": "id 없음", "kind": "shield", "num": 1, "den": 2},
			{"id": "odd_rarity", "kind": "shield", "num": 3, "den": 6, "cost": 2, "rarity": "mythic"},
			{"id": "no_cost", "kind": "shield", "num": 1, "den": 4},
		],
		"starter_deck": ["ok_shield", "ok_shield", "missing"],
		"reward_pool": ["ok_draw", "ok_draw", "missing", "ok_aura"],
	}
	var db := CardDB.from_dict(raw)
	check(db.load_ok, "검증: 유효 카드가 있으면 load_ok")
	check(db.card_ids() == ["aura_low", "no_cost", "odd_rarity", "ok_aura", "ok_draw", "ok_shield"], "검증: 잘못된 카드는 건너뛰고 남은 id만 (%s)" % str(db.card_ids()))
	for bad_id in ["bad_kind", "bad_den0", "bad_den_neg", "bad_num0", "bad_cost", "bad_cost_frac", "no_id"]:
		check(not db.cards.has(bad_id), "검증: %s 건너뜀" % bad_id)
	check(db.warnings.size() >= 10, "검증: 건너뜀·보완 경고 기록 (%d개)" % db.warnings.size())

	var ok_shield := db.get_card("ok_shield")
	check(int(ok_shield.get("num", 0)) == 1 and int(ok_shield.get("den", 0)) == 2, "검증: 2/4는 1/2로 약분")
	check(str(ok_shield.get("rarity", "")) == "common" and str(ok_shield.get("codex_id", "")) == "ok_shield", "검증: 빠진 희귀도·codex_id 기본값")
	check(str(ok_shield.get("desc", "")) == "방패 +1/2", "검증: 빠진 설명 자동 생성(방패 +1/2)")
	var ok_draw := db.get_card("ok_draw")
	check(int(ok_draw.get("draw", 0)) == 1 and str(ok_draw.get("desc", "")) == "카드 1장을 뽑아요", "검증: draw 기본 1과 설명")
	var ok_aura := db.get_card("ok_aura")
	check(int(ok_aura.get("next_shield_multiplier", 0)) == 5 and str(ok_aura.get("desc", "")) == "이번 턴 다음 수호 카드를 5회 발동", "검증: 오라 배수 5와 설명")
	check(int(db.get_card("aura_low").get("next_shield_multiplier", 0)) == 2, "검증: 오라 배수 1은 2로 보완")
	check(int(db.get_card("odd_rarity").get("num", 0)) == 1 and int(db.get_card("odd_rarity").get("den", 0)) == 2 and str(db.get_card("odd_rarity").get("rarity", "")) == "common", "검증: 3/6 약분 + 알 수 없는 희귀도 보완")
	check(int(db.get_card("no_cost").get("cost", -1)) == 1, "검증: 빠진 cost 기본 1")
	check(db.starter_ids() == ["ok_shield", "ok_shield"], "검증: 시작 덱은 중복 허용, 없는 id 제외")
	check(db.reward_ids() == ["ok_draw", "ok_aura"], "검증: 보상 풀 중복·없는 id 제외")
	check(db.rarity_weights.has("floor1") and db.rarity_weights.has("floor2"), "검증: 가중치가 없으면 기본 가중치")

	var bad_shape := CardDB.from_dict({"cards": "nope"})
	check(not bad_shape.load_ok and bad_shape.card_ids().is_empty(), "검증: cards가 배열이 아니면 빈 DB")

func _test_enemy_validation() -> void:
	var raw: Dictionary = {
		"enemies": [
			{"id": "boss", "name": "보스", "floor": 3, "balance_max": 4, "cycles": [
				{"from_balance": 2, "is_awakened": true, "intents": [[5, 4], [7, 10], [1, 0]]},
				{"from_balance": 4, "intents": [[1, 1], [5, 6], [1, 0]]},
				{"from_balance": 3, "intents": [[2, 0], "nope"]},
			]},
			{"id": "bad_bal", "balance_max": 0, "cycles": [{"from_balance": 1, "intents": [[1, 2]]}]},
			{"id": "no_cycles", "balance_max": 2, "cycles": []},
			{"id": "boss", "balance_max": 2, "cycles": [{"from_balance": 2, "intents": [[1, 2]]}]},
			{"id": "plain", "balance_max": 2, "floor": -5, "cycles": [{"intents": [[6, 8]]}]},
			{"id": "bad_fracs", "balance_max": 2, "cycles": [{"intents": [[1, 0], [-1, 2], [1, -2], "x"]}]},
		]
	}
	var db := EnemyDB.from_dict(raw)
	check(db.load_ok, "검증: 유효 적이 있으면 load_ok")
	check(db.enemy_ids() == ["boss", "plain"], "검증: 잘못된 적·중복 id 제외 (%s)" % str(db.enemy_ids()))
	check(db.warnings.size() >= 8, "검증: 적 경고 기록 (%d개)" % db.warnings.size())
	var boss := db.get_enemy("boss")
	var cycles: Array = boss.get("cycles", [])
	check(cycles.size() == 2, "검증: 사이클 정렬 후 2개(의도 없는 사이클 제외)")
	check(int((cycles[0] as Dictionary).get("from_balance", 0)) == 4 and int((cycles[1] as Dictionary).get("from_balance", 0)) == 2, "검증: from_balance 내림차순 정렬")
	check((((cycles[0] as Dictionary).get("intents", []) as Array)).size() == 2, "검증: 잘못된 의도 [1,0] 제외")
	check(_is_frac(EnemyDB.intent_at(boss, 4, 1), 5, 6) and _is_frac(EnemyDB.intent_at(boss, 4, 0), 1, 1), "검증: 보스 1페 의도 조회")
	check(EnemyDB.cycle_index_for_balance(boss, 4) == 0 and EnemyDB.cycle_index_for_balance(boss, 2) == 1, "검증: 균형에 따른 사이클 전환")
	check(_is_frac(EnemyDB.intent_at(boss, 2, 1), 7, 10), "검증: 각성 사이클 의도 7/10")
	var plain := db.get_enemy("plain")
	check(int(plain.get("floor", 0)) == 1, "검증: floor -5는 1로 보완")
	check(_is_frac(EnemyDB.intent_at(plain, 2, 0), 3, 4), "검증: 6/8은 3/4로 약분, from_balance 기본값 balance_max")
	check(not db.enemies.has("bad_fracs"), "검증: 의도가 전부 잘못된 적은 제외")

func _test_missing_files() -> void:
	var missing := "res://data/__does_not_exist__.json"
	var cards := CardDB.load_from_file(missing)
	check(not cards.load_ok and cards.card_ids().is_empty() and not cards.warnings.is_empty(), "없는 카드 파일 → 빈 DB + 경고")
	check(cards.get_card("s_half").is_empty() and cards.weights_for("floor1").get("common", 0) == 62, "빈 DB 조회 기본값")
	var enemies := EnemyDB.load_from_file(missing)
	check(not enemies.load_ok and enemies.enemy_ids().is_empty() and not enemies.warnings.is_empty(), "없는 적 파일 → 빈 DB + 경고")
	check(EnemyDB.cycle_index_for_balance({}, 2) == -1 and EnemyDB.intent_at({}, 2, 0).is_empty(), "빈 적 조회는 빈 값")
	var tower := TowerDB.load_from_file(missing)
	check(not tower.load_ok and tower.floor_count() == 0, "없는 탑 파일 → 빈 DB")
	check(tower.default_seed() == 20261217 and tower.starting_hearts() == 5, "빈 탑 DB는 기본 설정값 사용")

func _unique_count(items: Array) -> int:
	var seen: Dictionary = {}
	for item in items:
		seen[item] = true
	return seen.size()

func _is_frac(value: Dictionary, num: int, den: int) -> bool:
	return int(value.get("num", -999)) == num and int(value.get("den", -999)) == den
