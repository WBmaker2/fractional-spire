# scripts/battle_rules.gd — 전투 규칙 순수 함수 (Phase 2 Steps 2.1·2.3, Phase 3 보상 뽑기)
# 모든 비교·합계·차이는 Frac 정적 함수(정수 연산)만 사용한다. 부동소수 금지.
class_name BattleRules
extends RefCounted

const RARITY_ORDER: Array[String] = ["common", "uncommon", "rare"]

# --- 방어 판정 ---------------------------------------------------------------

## 방패와 공격 의도를 비교해 판정한다.
## 반환: {"result": "perfect"|"over"|"under", "diff": Frac, "absorb": Frac}
##  - perfect: 방패 == 공격, diff 0, absorb 0 (균형 -1)
##  - over: 방패 > 공격, diff = absorb = 방패 - 공격 (다음 공격에 합산)
##  - under: 방패 < 공격, diff = 공격 - 방패, absorb 0 (하트 -1)
static func resolve_defense(shield: Dictionary, intent: Dictionary) -> Dictionary:
	var s := _frac(shield)
	var it := _frac(intent)
	var c: int = Frac.cmp_f(s, it)
	var zero := Frac.zero()
	if c == 0:
		return {"result": "perfect", "diff": zero, "absorb": Frac.zero()}
	if c > 0:
		var d: Dictionary = Frac.sub_f(s, it)
		return {"result": "over", "diff": d, "absorb": d.duplicate()}
	return {"result": "under", "diff": Frac.sub_f(it, s), "absorb": zero}

# --- 카드 사용 시뮬레이션 -----------------------------------------------------

## state: {"shield": Frac, "multiplier": int, "energy": int, "draw_pending": int}
## card: CardDB 카드 Dictionary. 원본 state를 바꾸지 않고 새 state를 돌려준다.
## 오류: {"error": "no_energy"|"invalid_card"}
static func apply_card(state: Dictionary, card: Dictionary) -> Dictionary:
	if card.is_empty():
		return {"error": "invalid_card"}
	var kind: String = str(card.get("kind", ""))
	if kind != "shield" and kind != "draw" and kind != "aura":
		return {"error": "invalid_card"}
	var cost: int = int(card.get("cost", 0))
	if cost < 0:
		return {"error": "invalid_card"}
	var energy: int = int(state.get("energy", 0))
	if energy < cost:
		return {"error": "no_energy"}
	var s: Dictionary = state.duplicate(true)
	s["energy"] = energy - cost
	if not s.has("shield"):
		s["shield"] = Frac.zero()
	if not s.has("multiplier"):
		s["multiplier"] = 1
	if not s.has("draw_pending"):
		s["draw_pending"] = 0
	match kind:
		"shield":
			var mult: int = int(s.get("multiplier", 1))
			if mult < 1:
				mult = 1
			var addv: Dictionary = Frac.mul(int(card.get("num", 0)), int(card.get("den", 1)), mult)
			s["shield"] = Frac.add_f(_frac(s.get("shield", Frac.zero())), addv)
			s["multiplier"] = 1  # 배수는 다음 수호 카드 1장에만 적용되고 소모됨
		"aura":
			var m: int = int(card.get("next_shield_multiplier", 2))
			if m < 2:
				m = 2
			s["multiplier"] = m  # 겹쳐 내면 나중에 낸 배수가 덮어씀
		"draw":
			s["draw_pending"] = int(s.get("draw_pending", 0)) + int(card.get("draw", 1))
	return s

# --- 적 의도 -----------------------------------------------------------------

## 다음 공격 의도 = 기본 의도 + 흡수분
static func next_intent(base: Dictionary, absorbed: Dictionary) -> Dictionary:
	return Frac.add_f(_frac(base), _frac(absorbed))

# --- 별 ----------------------------------------------------------------------

## ★ 1 = 보스 격파, ★★ 2 = 남은 하트 4 이상, ★★★ 3 = 남은 하트 5(무피해)
static func stars_for(cleared: bool, hearts_left: int) -> int:
	if not cleared:
		return 0
	if hearts_left >= 5:
		return 3
	if hearts_left >= 4:
		return 2
	return 1

# --- 공식·도감 문자열 ---------------------------------------------------------

## plays: [{"base": Frac, "multiplier": int(선택), "value": Frac(선택)}...] (실제 낸 순서)
## 예: 1/2, 1/3 → "1/2 + 1/3 = 5/6"; 지팡이 ×2를 받은 1/2, 1/4 → "1/2 × 2 + 1/4 = 1과 1/4"
static func build_formula(plays: Array) -> String:
	if plays.is_empty():
		return "0"
	var parts: PackedStringArray = PackedStringArray()
	var total := Frac.zero()
	for raw in plays:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var play: Dictionary = raw
		var base := _frac(play.get("base", play.get("value", Frac.zero())))
		var mult: int = int(play.get("multiplier", 1))
		if mult < 1:
			mult = 1
		var value := _frac(play.get("value", Frac.mul_f(base, mult)))
		total = Frac.add_f(total, value)
		if mult > 1:
			parts.append("%s × %d" % [Frac.text_f(base), mult])
		else:
			parts.append(Frac.text_f(base))
	if parts.is_empty():
		return "0"
	return "%s = %s" % [" + ".join(parts), Frac.text_f(total)]

## 분수 합 도감 키: 실제 더한 값 순서 + 합(가분수). 예 "1/2+1/3=5/6", "1/2+1/2+1/4=5/4"
static func build_sum_key(plays: Array) -> String:
	if plays.is_empty():
		return ""
	var parts: PackedStringArray = PackedStringArray()
	var total := Frac.zero()
	for raw in plays:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var play: Dictionary = raw
		var base := _frac(play.get("base", play.get("value", Frac.zero())))
		var mult: int = int(play.get("multiplier", 1))
		if mult < 1:
			mult = 1
		var value := _frac(play.get("value", Frac.mul_f(base, mult)))
		total = Frac.add_f(total, value)
		parts.append(_key_text(value))
	if parts.is_empty():
		return ""
	return "%s=%s" % ["+".join(parts), _key_text(total)]

## 통분 과정 보조 줄 — 예: 1/2 + 1/3 = 3/6 + 2/6 = 5/6
## 분모가 모두 같거나 항목이 1개 이하면 빈 문자열. plays는 build_formula와 같은 형식.
static func conversion_line(plays: Array) -> String:
	if plays.size() < 2:
		return ""
	var labels: PackedStringArray = PackedStringArray()
	var values: Array[Dictionary] = []
	var lcm: int = 1
	var first_den: int = -1
	var all_same := true
	for raw in plays:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var play: Dictionary = raw
		var base := _frac(play.get("base", play.get("value", Frac.zero())))
		var mult: int = maxi(1, int(play.get("multiplier", 1)))
		var value := _frac(play.get("value", Frac.mul_f(base, mult)))
		if mult > 1:
			labels.append("%s × %d" % [Frac.text_f(base), mult])
		else:
			labels.append(Frac.text_f(base))
		values.append(value)
		var d: int = maxi(1, int(value.get("den", 1)))
		if first_den < 0:
			first_den = d
		elif d != first_den:
			all_same = false
		lcm = lcm / Frac.gcd(lcm, d) * d
	if labels.size() < 2 or all_same or lcm <= 1:
		return ""
	var conv: PackedStringArray = PackedStringArray()
	var total := Frac.zero()
	for value in values:
		var d: int = maxi(1, int(value.get("den", 1)))
		var n: int = int(value.get("num", 0)) * (lcm / d)
		conv.append("%d/%d" % [n, lcm])
		total = Frac.add_f(total, value)
	var total_lcm: int = int(total.get("num", 0)) * (lcm / maxi(1, int(total.get("den", 1))))
	return "%s = %s = %d/%d" % [" + ".join(labels), " + ".join(conv), total_lcm, lcm]

## 오답 비교 보조 줄 — 예: 공격 3/4 vs 방패 1/2 — 3/4 = 9/12, 1/2 = 6/12 → 1/4 부족
## 같으면 빈 문자열. can_convert=false면 통분 표기 없이 차이만 설명한다.
static func explain_gap(shield: Dictionary, intent: Dictionary, can_convert: bool = true) -> String:
	var s := _frac(shield)
	var it := _frac(intent)
	var c: int = Frac.cmp_f(s, it)
	if c == 0:
		return ""
	var diff := Frac.sub_f(it, s) if c < 0 else Frac.sub_f(s, it)
	var word: String = "부족" if c < 0 else "초과"
	var intro: String = "공격 %s vs 방패 %s" % [Frac.text_f(it), Frac.text_f(s)] if c < 0 else "방패 %s vs 공격 %s" % [Frac.text_f(s), Frac.text_f(it)]
	if int(s.get("num", 0)) == 0 or int(it.get("num", 0)) == 0:
		return "%s — %s %s" % [intro, Frac.text_f(diff), word]
	if can_convert and int(it.get("den", 1)) != int(s.get("den", 1)):
		var iden: int = maxi(1, int(it.get("den", 1)))
		var sden: int = maxi(1, int(s.get("den", 1)))
		var lcm: int = iden / Frac.gcd(iden, sden) * sden
		if lcm > 1:
			var parts: PackedStringArray = PackedStringArray()
			# 이미 분모가 공통분모인 쪽은 반복하지 않고, 변환이 필요한 쪽만 보여 준다
			if c < 0:
				if iden != lcm:
					parts.append("%s = %d/%d" % [Frac.text_f(it), int(it.get("num", 0)) * (lcm / iden), lcm])
				if sden != lcm:
					parts.append("%s = %d/%d" % [Frac.text_f(s), int(s.get("num", 0)) * (lcm / sden), lcm])
			else:
				if sden != lcm:
					parts.append("%s = %d/%d" % [Frac.text_f(s), int(s.get("num", 0)) * (lcm / sden), lcm])
				if iden != lcm:
					parts.append("%s = %d/%d" % [Frac.text_f(it), int(it.get("num", 0)) * (lcm / iden), lcm])
			if not parts.is_empty():
				return "%s — %s → %s %s" % [intro, ", ".join(parts), Frac.text_f(diff), word]
	return "%s — %s %s" % [intro, Frac.text_f(diff), word]

## 최소 부족량: max(need - have, 0)
static func shortfall(have: Dictionary, need: Dictionary) -> Dictionary:
	var d: Dictionary = Frac.sub_f(_frac(need), _frac(have))
	if int(d.get("num", 0)) < 0:
		return Frac.zero()
	return d

## --- 보상 3장 뽑기 (시드 고정 RNG) -------------------------------------------

## card_pool: 카드 Dictionary 배열(각 "id", "rarity"), weights: {"common":62,...}
## 희귀도 가중 랜덤으로 count장을 중복 없이 뽑아 id 배열을 돌려준다.
## 같은 rng 시드 → 같은 결과. 해당 희귀도 카드가 떨어지면 남은 카드에서 대체.
static func draw_reward_cards(card_pool: Array, weights: Dictionary, rng: RandomNumberGenerator, count: int = 3) -> Array[String]:
	var remaining: Array[Dictionary] = []
	for raw in card_pool:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = raw
		var cid: String = str(c.get("id", ""))
		if cid.is_empty():
			continue
		remaining.append({"id": cid, "rarity": str(c.get("rarity", "common"))})
	var picked: Array[String] = []
	while picked.size() < count and not remaining.is_empty():
		var chosen_rarity := ""
		var total_weight := 0.0
		for rarity in RARITY_ORDER:
			if _has_rarity(remaining, rarity) and float(weights.get(rarity, 0.0)) > 0.0:
				total_weight += float(weights.get(rarity, 0.0))
		if total_weight > 0.0:
			var roll: float = rng.randf() * total_weight
			for rarity in RARITY_ORDER:
				if not _has_rarity(remaining, rarity):
					continue
				var w: float = float(weights.get(rarity, 0.0))
				if w <= 0.0:
					continue
				roll -= w
				if roll <= 0.0:
					chosen_rarity = rarity
					break
			if chosen_rarity.is_empty():
				for rarity in RARITY_ORDER:
					if _has_rarity(remaining, rarity) and float(weights.get(rarity, 0.0)) > 0.0:
						chosen_rarity = rarity
						break
		var candidates: Array[int] = []
		for i in remaining.size():
			if chosen_rarity.is_empty() or str(remaining[i].get("rarity", "")) == chosen_rarity:
				candidates.append(i)
		if candidates.is_empty():
			for i in remaining.size():
				candidates.append(i)
		var pick_pos: int = candidates[rng.randi_range(0, candidates.size() - 1)]
		picked.append(str(remaining[pick_pos].get("id", "")))
		remaining.remove_at(pick_pos)
	return picked

# --- 정확 조합 힌트 탐색 (완전 탐색) -----------------------------------------

## hand: 카드 Dictionary 배열(각 kind, cost, num/den 또는 next_shield_multiplier)
## energy_left: 남은 마력, need: 남은 필요량 Frac (보통 공격 - 현재 방패, > 0)
## 반환: {"status": "exact"|"min_over"|"none", "cards": [수호 카드 손패 인덱스...],
##        "aura": 오라 손패 인덱스 또는 -1, "total": Frac, "excess": Frac}
## - 오라는 최대 1장 포함하며, 고른 수호 카드 중 가장 큰 값 1장에 배수를 적용한다.
## - exact: 비용이 작은 것 → 카드 수(오라 포함)가 적은 것 → 오라 없는 것 우선
## - min_over: 초과가 가장 작은 것 → 비용 → 카드 수 우선
static func find_exact_subsets(hand: Array, energy_left: int, need: Dictionary) -> Dictionary:
	var need_f := _frac(need)
	var zero := Frac.zero()
	if int(need_f["num"]) <= 0:
		return {"status": "exact", "cards": [], "aura": -1, "total": Frac.zero(), "excess": Frac.zero()}
	var shield_idx: Array[int] = []
	var aura_idx: Array[int] = []
	for i in hand.size():
		var raw: Variant = hand[i]
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var card: Dictionary = raw
		var kind: String = str(card.get("kind", ""))
		if kind == "shield":
			shield_idx.append(i)
		elif kind == "aura":
			aura_idx.append(i)
	var n := shield_idx.size()
	if n == 0:
		return {"status": "none", "cards": [], "aura": -1, "total": Frac.zero(), "excess": Frac.zero()}

	var best_exact: Dictionary = {}
	var best_over: Dictionary = {}
	var total_masks := 1 << n
	for mask in range(1, total_masks):
		var subset_cards: Array[int] = []
		var cost_sum := 0
		var sum := Frac.zero()
		var max_val := Frac.zero()
		for b in range(n):
			if (mask >> b) & 1:
				var idx: int = shield_idx[b]
				var card: Dictionary = hand[idx]
				subset_cards.append(idx)
				cost_sum += int(card.get("cost", 0))
				var val := Frac.simplify(int(card.get("num", 0)), int(card.get("den", 1)))
				sum = Frac.add_f(sum, val)
				if Frac.cmp_f(val, max_val) > 0:
					max_val = val
		if cost_sum > energy_left:
			continue
		_consider(need_f, best_exact, best_over, subset_cards, -1, sum, cost_sum, subset_cards.size())
		for ai in aura_idx:
			var acard: Dictionary = hand[ai]
			var e_total: int = cost_sum + int(acard.get("cost", 0))
			if e_total > energy_left:
				continue
			var mult: int = int(acard.get("next_shield_multiplier", 2))
			if mult < 2:
				mult = 2
			var total: Dictionary = Frac.add_f(sum, Frac.mul_f(max_val, mult - 1))
			var count: int = subset_cards.size() + 1
			_consider(need_f, best_exact, best_over, subset_cards, ai, total, e_total, count)

	if not best_exact.is_empty():
		return {
			"status": "exact",
			"cards": (best_exact["cards"] as Array).duplicate(),
			"aura": int(best_exact["aura"]),
			"total": (best_exact["total"] as Dictionary).duplicate(),
			"excess": Frac.zero(),
		}
	if not best_over.is_empty():
		return {
			"status": "min_over",
			"cards": (best_over["cards"] as Array).duplicate(),
			"aura": int(best_over["aura"]),
			"total": (best_over["total"] as Dictionary).duplicate(),
			"excess": (best_over["excess"] as Dictionary).duplicate(),
		}
	return {"status": "none", "cards": [], "aura": -1, "total": Frac.zero(), "excess": Frac.zero()}

## 이번 손패·마력으로 만들 수 있는 최대 방패 합계 (오라 최대 1장, 가장 큰 수호 카드에 적용)
## 반환: {"total": Frac, "cards": [수호 카드 손패 인덱스...], "aura": 오라 손패 인덱스 또는 -1, "energy": 비용}
static func max_shield(hand: Array, energy_left: int) -> Dictionary:
	var best := {"total": Frac.zero(), "cards": [], "aura": -1, "energy": 0}
	var shield_idx: Array[int] = []
	var aura_idx: Array[int] = []
	for i in hand.size():
		var raw: Variant = hand[i]
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var card: Dictionary = raw
		var kind: String = str(card.get("kind", ""))
		if kind == "shield":
			shield_idx.append(i)
		elif kind == "aura":
			aura_idx.append(i)
	var n := shield_idx.size()
	if n == 0:
		return best
	var total_masks := 1 << n
	for mask in range(1, total_masks):
		var subset_cards: Array[int] = []
		var cost_sum := 0
		var sum := Frac.zero()
		var max_val := Frac.zero()
		for b in range(n):
			if (mask >> b) & 1:
				var idx: int = shield_idx[b]
				var card: Dictionary = hand[idx]
				subset_cards.append(idx)
				cost_sum += int(card.get("cost", 0))
				var val := Frac.simplify(int(card.get("num", 0)), int(card.get("den", 1)))
				sum = Frac.add_f(sum, val)
				if Frac.cmp_f(val, max_val) > 0:
					max_val = val
		if cost_sum > energy_left:
			continue
		_consider_max_shield(best, subset_cards, -1, sum, cost_sum)
		for ai in aura_idx:
			var acard: Dictionary = hand[ai]
			var e_total: int = cost_sum + int(acard.get("cost", 0))
			if e_total > energy_left:
				continue
			var mult: int = maxi(2, int(acard.get("next_shield_multiplier", 2)))
			var total: Dictionary = Frac.add_f(sum, Frac.mul_f(max_val, mult - 1))
			_consider_max_shield(best, subset_cards, ai, total, e_total)
	return best

static func _consider_max_shield(best: Dictionary, cards: Array[int], aura: int, total: Dictionary, energy: int) -> void:
	var cmp: int = Frac.cmp_f(total, best["total"])
	if cmp < 0:
		return
	if cmp == 0:
		if int(best.get("energy", 0)) > 0 and energy > int(best["energy"]):
			return
		if energy == int(best["energy"]) and (best["cards"] as Array).size() > 0 and cards.size() >= (best["cards"] as Array).size():
			return
	best["total"] = total.duplicate()
	best["cards"] = cards.duplicate()
	best["aura"] = aura
	best["energy"] = energy

## 힌트 결과가 쓰는 총 마력 (수호 카드 + 오라)
static func combo_energy(hand: Array, result: Dictionary) -> int:
	var total := 0
	var cards_v: Variant = result.get("cards", [])
	if typeof(cards_v) == TYPE_ARRAY:
		for idx in (cards_v as Array):
			var i: int = int(idx)
			if i >= 0 and i < hand.size() and typeof(hand[i]) == TYPE_DICTIONARY:
				total += int((hand[i] as Dictionary).get("cost", 0))
	var aura: int = int(result.get("aura", -1))
	if aura >= 0 and aura < hand.size() and typeof(hand[aura]) == TYPE_DICTIONARY:
		total += int((hand[aura] as Dictionary).get("cost", 0))
	return total

# --- 내부 도우미 --------------------------------------------------------------

static func _frac(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		var d: Dictionary = value
		return Frac.simplify(int(d.get("num", 0)), int(d.get("den", 1)))
	return Frac.zero()

static func _key_text(f: Dictionary) -> String:
	if int(f.get("den", 1)) == 1:
		return str(int(f.get("num", 0)))
	return "%d/%d" % [int(f.get("num", 0)), int(f.get("den", 1))]

static func _has_rarity(remaining: Array[Dictionary], rarity: String) -> bool:
	for card in remaining:
		if str(card.get("rarity", "")) == rarity:
			return true
	return false

static func _consider(need: Dictionary, best_exact: Dictionary, best_over: Dictionary, cards: Array[int], aura: int, total: Dictionary, energy: int, count: int) -> void:
	var c: int = Frac.cmp_f(total, need)
	if c == 0:
		var cand: Dictionary = {"cards": cards, "aura": aura, "total": total, "excess": Frac.zero(), "energy": energy, "count": count}
		if _beats_exact(cand, best_exact):
			best_exact.clear()
			best_exact.merge(cand)
	elif c > 0:
		var cand_over: Dictionary = {"cards": cards, "aura": aura, "total": total, "excess": Frac.sub_f(total, need), "energy": energy, "count": count}
		if _beats_over(cand_over, best_over):
			best_over.clear()
			best_over.merge(cand_over)

static func _beats_exact(cand: Dictionary, best: Dictionary) -> bool:
	if best.is_empty():
		return true
	if int(cand["energy"]) != int(best["energy"]):
		return int(cand["energy"]) < int(best["energy"])
	if int(cand["count"]) != int(best["count"]):
		return int(cand["count"]) < int(best["count"])
	var ca: int = int(cand["aura"])
	var ba: int = int(best["aura"])
	if (ca >= 0) != (ba >= 0):
		return ca < 0
	if ca != ba:
		return ca < ba
	return _lex_less(cand["cards"], best["cards"])

static func _beats_over(cand: Dictionary, best: Dictionary) -> bool:
	if best.is_empty():
		return true
	var ex: int = Frac.cmp_f(cand["excess"], best["excess"])
	if ex != 0:
		return ex < 0
	if int(cand["energy"]) != int(best["energy"]):
		return int(cand["energy"]) < int(best["energy"])
	if int(cand["count"]) != int(best["count"]):
		return int(cand["count"]) < int(best["count"])
	var ca: int = int(cand["aura"])
	var ba: int = int(best["aura"])
	if (ca >= 0) != (ba >= 0):
		return ca < 0
	if ca != ba:
		return ca < ba
	return _lex_less(cand["cards"], best["cards"])

static func _lex_less(a_value: Variant, b_value: Variant) -> bool:
	var a: Array = a_value
	var b: Array = b_value
	var n: int = mini(a.size(), b.size())
	for i in range(n):
		if int(a[i]) != int(b[i]):
			return int(a[i]) < int(b[i])
	return a.size() < b.size()
