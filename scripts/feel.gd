extends Node
# Feel — 게임 필 래퍼 (Phase 4 Steps 4.1·4.4)
# Spark·GodotxLabelUp·Juice·PulseLiteUI API는 이 파일 안에서만 직접 호출한다.
# 다른 스크립트는 Feel.*만 호출한다. 움직임 줄이기(SettingsData.reduced_motion)이면
# 파티클·흔들림·히트스톱·플로팅 텍스트를 끄고 소리와 HUD 텍스트만 남긴다.
# 선행 프로젝트 fraction-gems/scripts/feel.gd 패턴을 재사용했다.

const FONT_PATH := "res://assets/fonts/NotoSansKR-Regular.ttf"
const SFX_SHIELD := "res://sounds/shield_cast.wav"
const SFX_DRAW := "res://sounds/card_draw.wav"
const SFX_PERFECT := "res://sounds/perfect.wav"
const SFX_OVER := "res://sounds/over.wav"
const SFX_FAIL := "res://sounds/fail.wav"
const SFX_AWAKEN := "res://sounds/awaken.wav"
const SFX_HIT := "res://sounds/hit.wav"

const COL_MINT := Color("7ef0c0")
const COL_GOLD := Color("ffcf5c")
const COL_ROSE := Color("ff7a9c")
const COL_DANGER := Color("ff6b6b")
const COL_CREAM := Color("fff4d6")

var _style_shield: GodotxLabelUpStyle
var _style_perfect: GodotxLabelUpStyle
var _style_over: GodotxLabelUpStyle
var _style_fail: GodotxLabelUpStyle
var _style_info: GodotxLabelUpStyle

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if has_node("/root/PulseLiteUI"):
		var pulse := get_node("/root/PulseLiteUI")
		if "bus" in pulse:
			pulse.set("bus", &"SFX")
	_build_styles()

func _make_style(font_size: int, color: Color, outline: int, duration: float = 0.95, distance: float = 58.0) -> GodotxLabelUpStyle:
	var s := GodotxLabelUpStyle.new()
	var res: Resource = load(FONT_PATH)
	if res is Font:
		s.font = res as Font
	s.font_size = font_size
	s.font_color = color
	s.outline_size = outline
	s.outline_color = Color(0.06, 0.05, 0.14, 0.95)
	s.duration = duration
	s.distance = distance
	s.appear_animation = GodotxLabelUpEnums.AppearAnimation.SCALE_IN
	s.exit_animation = GodotxLabelUpEnums.ExitAnimation.FADE_OUT
	return s

func _build_styles() -> void:
	_style_shield = _make_style(26, COL_MINT, 4, 0.9, 52.0)
	_style_perfect = _make_style(38, COL_GOLD, 5, 1.25, 78.0)
	_style_over = _make_style(26, COL_ROSE, 4, 0.95, 56.0)
	_style_fail = _make_style(27, COL_DANGER.lightened(0.15), 4, 1.0, 58.0)
	_style_info = _make_style(22, COL_CREAM, 3, 0.9, 46.0)

func effects_on() -> bool:
	return not SettingsData.reduced_motion

# --- PulseLite UI / Audio ---

func wire_buttons(root: Node) -> void:
	if root != null and has_node("/root/PulseLiteUI"):
		PulseLiteUI.wire_buttons(root)

func sfx(event: StringName, volume_offset_db: float = 0.0) -> void:
	if has_node("/root/PulseLiteUI"):
		PulseLiteUI.play(event, volume_offset_db)

func play_sound(path: String, pitch: float = 1.0, volume: float = 0.8) -> void:
	if has_node("/root/Audio"):
		Audio.play(path, true, pitch, volume)

func blip(pitch: float = 1.12, volume: float = 0.4) -> void:
	play_sound("res://sounds/dialogue_blip.ogg", pitch, volume)

## 웹 브라우저 음성 합성(ko-KR)으로 힌트·판정을 읽어 준다. 설정 tts_enabled일 때만, 데스크톱에서는 무동작.
func speak(text: String) -> void:
	if text.is_empty() or not SettingsData.tts_enabled:
		return
	if not OS.has_feature("web"):
		return
	var clean: String = text.replace("\n", " ").replace("힌트:", "").strip_edges()
	if clean.is_empty():
		return
	if not Engine.has_singleton("JavaScriptBridge"):
		return
	var js: Object = Engine.get_singleton("JavaScriptBridge")
	if js == null or not js.has_method("eval"):
		return
	var payload: String = JSON.stringify(clean)
	var code: String = "(()=>{try{if(!('speechSynthesis' in window))return false;window.speechSynthesis.cancel();var u=new SpeechSynthesisUtterance(%s);u.lang='ko-KR';u.rate=0.95;window.speechSynthesis.speak(u);return true;}catch(e){return false;}})()" % payload
	js.call("eval", code)

# --- Spark / Juice / LabelUp (모두 Feel 안에서만) ---

func burst(pos: Vector2, preset_or_cfg: Variant = "spark", overrides: Dictionary = {}) -> void:
	if not effects_on():
		return
	if typeof(preset_or_cfg) == TYPE_DICTIONARY:
		Spark.burst(pos, (preset_or_cfg as Dictionary).duplicate())
		return
	var preset: String = str(preset_or_cfg)
	if overrides.is_empty():
		Spark.burst(pos, preset)
	else:
		var cfg: Dictionary = Spark.base.duplicate()
		var preset_value: Variant = Spark.presets.get(preset, {})
		if typeof(preset_value) == TYPE_DICTIONARY:
			cfg.merge(preset_value as Dictionary, true)
		cfg.merge(overrides, true)
		Spark.burst(pos, cfg)

func confetti_at(pos: Vector2, spread_x: float = 0.0) -> void:
	if not effects_on():
		return
	Spark.burst(pos + Vector2(-spread_x, 0.0), "confetti")
	if spread_x > 0.0:
		Spark.burst(pos + Vector2(spread_x, 0.0), "confetti")

func shake(camera: Camera2D, amount: float) -> void:
	if not effects_on() or camera == null:
		return
	Juice.shake(camera, amount)

func hitstop(duration: float = 0.07) -> void:
	if not effects_on():
		return
	Juice.hitstop(duration)

func flash(node: CanvasItem, color: Color = Color(4, 4, 4, 1)) -> void:
	if not effects_on() or node == null:
		return
	Juice.flash(node, color)

func pop(node: Node, scale_mult: float = 1.25) -> void:
	if not effects_on() or node == null:
		return
	Juice.pop(node, scale_mult)

func _pop(pos: Vector2, text: String, style: GodotxLabelUpStyle) -> void:
	if not effects_on() or style == null:
		return
	GodotxLabelUp.show(pos, text, style)

## 떠 있는 플로팅 텍스트를 모두 지운다 (결과·보상 오버레이가 열릴 때 겹침 방지)
func clear_pops() -> void:
	if has_node("/root/GodotxLabelUp"):
		GodotxLabelUp.clear_all()

func pop_text(pos: Vector2, text: String, kind: String = "info") -> void:
	var style: GodotxLabelUpStyle = _style_info
	match kind:
		"shield": style = _style_shield
		"perfect": style = _style_perfect
		"over": style = _style_over
		"fail": style = _style_fail
	_pop(pos, text, style)

# --- 카드 사용 ---

func card_shield_cast(pos: Vector2, text: String, big: bool = false) -> void:
	sfx(&"button_click", -8.0)
	play_sound(SFX_SHIELD, 1.0 if not big else 1.15, 0.72)
	burst(pos, "pickup", {"color": COL_MINT, "color2": Color(0.5, 0.95, 0.75, 0.0), "amount": 16})
	pop_text(pos, text, "shield")

func card_aura_cast(pos: Vector2, mult: int) -> void:
	sfx(&"button_click", -8.0)
	play_sound(SFX_SHIELD, 0.85 + 0.08 * float(mult), 0.65)
	burst(pos, "pickup", {"color": COL_GOLD, "color2": Color(1.0, 0.8, 0.3, 0.0), "amount": 14})
	pop_text(pos, "다음 수호 ×%d" % mult, "over")

func card_draw(pos: Vector2, count: int = 1) -> void:
	sfx(&"button_click", -10.0)
	play_sound(SFX_DRAW, 1.0, 0.6)
	burst(pos, "spark", {"color": COL_CREAM, "amount": 8})

func card_refused(pos: Vector2) -> void:
	sfx(&"error", -6.0)
	play_sound(SFX_OVER, 0.8, 0.4)

func hint_ping(pos: Vector2) -> void:
	sfx(&"notification", -8.0)
	if effects_on():
		Spark.burst(pos, {"amount": 10, "color": COL_GOLD, "color2": Color(1.0, 0.8, 0.3, 0.0), "speed": 160.0, "lifetime": 0.45, "size": 2.6, "gravity": 60.0, "spread": TAU})

# --- 판정 ---

func perfect_guard(camera: Camera2D, enemy_pos: Vector2, center_pos: Vector2, formula: String) -> void:
	play_sound(SFX_PERFECT, 1.0, 0.85)
	sfx(&"reward", -2.0)
	if not effects_on():
		return
	burst(enemy_pos, "explode", {"amount": 36, "color": COL_GOLD, "color2": Color(1.0, 0.55, 0.2, 0.0), "speed": 420.0})
	confetti_at(enemy_pos + Vector2(0, -20), 160.0)
	confetti_at(center_pos, 190.0)
	shake(camera, 0.58)
	hitstop(0.075)
	pop_text(center_pos + Vector2(0, -36), "완벽 방어!", "perfect")
	if not formula.is_empty():
		pop_text(center_pos + Vector2(0, 30), formula, "info")

func over_defend(camera: Camera2D, pos: Vector2, text: String) -> void:
	play_sound(SFX_OVER, 1.0, 0.7)
	sfx(&"coin_pickup", -6.0)
	if not effects_on():
		return
	burst(pos, {"amount": 14, "color": COL_ROSE, "color2": Color(0.8, 0.2, 0.4, 0.0), "speed": 240.0, "lifetime": 0.5, "size": 3.2, "gravity": 300.0, "spread": TAU})
	shake(camera, 0.16)
	pop_text(pos + Vector2(0, -20), text, "over")

func fail_defend(camera: Camera2D, pos: Vector2, text: String) -> void:
	play_sound(SFX_FAIL, 1.0, 0.75)
	sfx(&"error", -4.0)
	if not effects_on():
		return
	burst(pos, "hit", {"amount": 12, "color": COL_DANGER, "color2": Color(0.6, 0.1, 0.1, 0.0)})
	shake(camera, 0.24)
	pop_text(pos + Vector2(0, -20), text, "fail")

func enemy_awaken(camera: Camera2D, pos: Vector2) -> void:
	play_sound(SFX_AWAKEN, 0.95, 0.9)
	sfx(&"level_up", -3.0)
	if not effects_on():
		return
	burst(pos, "explode", {"amount": 42, "color": COL_ROSE, "color2": Color(1.0, 0.8, 0.3, 0.0), "speed": 440.0, "lifetime": 0.75, "size": 5.0})
	confetti_at(pos, 180.0)
	shake(camera, 0.72)
	hitstop(0.09)
	pop_text(pos + Vector2(0, -110), "탑지기 각성!", "perfect")

func enemy_hit(camera: Camera2D, pos: Vector2) -> void:
	play_sound(SFX_HIT, 1.0, 0.6)
	if not effects_on():
		return
	burst(pos, "hit", {"amount": 10, "color": COL_CREAM, "color2": Color(1.0, 0.85, 0.4, 0.0)})
	shake(camera, 0.12)

func reward_pick(pos: Vector2, text: String = "+카드", show_pop: bool = true) -> void:
	sfx(&"coin_pickup", -2.0)
	play_sound(SFX_PERFECT, 1.3, 0.55)
	if not effects_on():
		return
	burst(pos, "pickup", {"color": COL_GOLD, "amount": 20})
	if show_pop:
		pop_text(pos + Vector2(0, -30), text, "perfect")

func victory(camera: Camera2D, center: Vector2) -> void:
	sfx(&"reward", -2.0)
	sfx(&"level_up", -4.0)
	if not effects_on():
		return
	confetti_at(center, 240.0)
	shake(camera, 0.35)
	pop_text(center + Vector2(0, -140), "탑의 균형 회복!", "perfect")

func defeat(camera: Camera2D) -> void:
	play_sound(SFX_FAIL, 0.75, 0.8)
	if not effects_on():
		return
	shake(camera, 0.3)
