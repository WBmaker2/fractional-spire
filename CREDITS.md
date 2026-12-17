# 크레딧 및 라이선스 — 분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)

게임 안 `크레딧` 화면과 같은 내용입니다. 각 애드온 폴더의 라이선스 원문도 함께 보관합니다.

## 사용 에셋

- **Saltmire Spark** by saltmire — MIT License (AI tools used in creation)
  - https://store.godotengine.org/asset/saltmire/saltmire-spark/ · `addons/saltmire_spark/LICENSE.txt`
- **Saltmire Juice** by saltmire — MIT License (AI tools used in creation)
  - https://store.godotengine.org/asset/saltmire/saltmire-juice/ · `addons/saltmire_juice/LICENSE.txt`
- **GodotX Label Up** by Paulo Coutinho — MIT License (AI tools used in creation)
  - https://store.godotengine.org/asset/paulo/godotx-label-up/ · `addons/godotx_label_up/`
- **PulseLite UI SFX** by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free) — **CC BY 4.0** (scripts MIT, AI tools used in creation)
  - https://store.godotengine.org/asset/bigshadex/pulselite-ui-sounds-free-button-menu-sfx-autoload/
  - 원문: `addons/pulselite_ui/LICENSE_SCRIPTS.txt`, `addons/pulselite_ui/LICENSE_SOUNDS.txt`
- **Universal Transition Shader** by Cashew OldDew — CC0 1.0
  - https://store.godotengine.org/asset/cashew-olddew/universal-transition-shader/ · `shaders/universal_transition.gdshader`
- **Settings Menu Lite** by eXiForever — MIT License (AI tools used in creation) (`SettingsManager`)
  - https://store.godotengine.org/asset/exiforever/settings-menu-lite/ · `addons/settings_menu/LICENSE.txt`
- **Dialogue Manager** by Nathan Hoad — MIT License (v4.2.0, 런타임 `get_next_dialogue_line` 사용)
  - https://github.com/nathanhoad/godot_dialogue_manager · `addons/dialogue_manager/LICENSE`
- **Typewriter Dialogue Blips** by yetiancai — MIT License (blip sounds CC0, AI tools used in creation)
  - https://store.godotengine.org/asset/yetiancai/typewriter-dialogue-blips/ · `sounds/dialogue_blip.ogg`
- **@icons** by Voxy — MIT License (UI 아이콘 SVG 일부: book, info, cog, star)
  - https://store.godotengine.org/asset/voxy/at-icons/ · `art/icons/`
- **Noto Sans KR** by Google — SIL Open Font License 1.1
  - https://fonts.google.com/noto/specimen/Noto+Sans+KR · `assets/fonts/NotoSansKR-OFL.txt`
- **Godot Engine** © Juan Linietsky, Ariel Manzur and contributors — MIT License

## 참고 구현 (게임·웹 빌드에 미포함)

- **Deckbuilder Kit / Inventory Kit** by Benny — MIT License (AI tools used in creation)
  - https://github.com/BennyTheHeal/godot-deckbuilder-kit · `addons/deckbuilder_kit/`, `addons/inventory_kit/`
  - 구조 해부·참고용으로만 두고 게임 코드와 웹 빌드에는 사용하지 않습니다(`docs/deckbuilder-anatomy.md` §9 경로 B).

## 직접 만든 요소

- 분수 카드·적 3종(슬라임·골렘·탑지기)·소담·방패 마법진·균형의 탑 배경: 이 프로젝트의 코드 벡터/드로잉
- 효과음 7종(`sounds/card_draw.wav`, `shield_cast.wav`, `perfect.wav`, `over.wav`, `fail.wav`, `awaken.wav`, `hit.wav`): 직접 합성
- 배경 음악 `sounds/spire_theme.mp3`: 선행 프로젝트에서 절차 합성한 오리지널 루프를 재사용
- 카드·적·층 데이터와 대사: `data/cards.json`, `data/enemies.json`, `data/tower.json`, `data/updates.json`, `dialogues/spire.dialogue`, 게임 코드와 테스트

## 고지 사항

- **AI 활용 고지:** Saltmire Spark·Juice, GodotX Label Up, PulseLite UI SFX, Settings Menu Lite, Typewriter Dialogue Blips, Deckbuilder Kit은 제작자가 AI 보조 활용을 고지한 에셋입니다. (수작업 검토·테스트 완료)
- **CC BY 4.0:** PulseLite UI SFX의 소리는 CC BY 4.0이므로 위 출처 표시(`PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free), CC BY 4.0`)를 유지합니다.
- **MIT / CC0:** 자유롭게 사용·수정·배포할 수 있으며 저작권·라이선스 표시를 유지합니다.
- **SIL OFL 1.1:** Noto Sans KR은 OFL에 따라 사용하며 원문은 `assets/fonts/NotoSansKR-OFL.txt`에 있습니다.
- 검토만 하고 채택하지 않은 에셋(Card Paths, Fancy StyleBoxes, gdfxr, ChiptunePlayer, Greenlight, Web Export Optimizer, Web Export Doctor, Minimize Web Build 등)은 빌드에 포함하지 않았습니다.

## 개발 도구 (빌드에 포함되지 않음)

- **Godot AI** MCP plugin (v4.6.1) — 개발 중 에디터 자동화·검증용. `tools/build_web.py`가 웹 빌드 복사본에서 제외합니다.
- **fonttools**(`pyftsubset`, uvx로 실행) — 웹 빌드 글꼴 서브셋용. 빌드 결과물에 포함되지 않습니다.
