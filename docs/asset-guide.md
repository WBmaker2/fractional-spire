# 에셋 가이드 — 분수 마법 카드 배틀: 균형의 탑

> 이 게임에서 쓰는 에셋 스토어 에셋의 **역할·설치·사용법·라이선스**를 한곳에 정리한 문서입니다.
> 스토어 정보는 2026-12-15 카탈로그 스냅샷 기준([카탈로그 README](../../../godot/godot-asset-store/README.md)). 정확한 함수 인자는 **설치 후 각 애드온의 README/스크립트에서 한 번 더 확인**합니다.
> 작성일: 2026-12-17

---

## 0. 공통 설치 절차 (모든 플러그인 공통)

1. 스토어 페이지에서 **Download** → zip 저장 → 풀기.
2. zip 안의 `addons/<플러그인>/` 폴더를 내 프로젝트 `res://addons/`에 복사한다.
   - 결과가 `res://addons/saltmire_spark/plugin.cfg` 구조여야 한다. `addons/addons/...`가 되면 한 겹 빼기.
3. Godot: `Project → Project Settings → Plugins` 탭에서 해당 플러그인 **On**.
4. `Project → Project Settings → Globals(Autoload)` 탭에서 오토로드 이름이 등록됐는지 확인한다.
5. 코드에서 호출 → **F5 실행**으로 눈으로 확인한다. **한 번에 하나씩.**
6. 크레딧 기록: `CREDITS.md`와 크레딧 화면에 에셋 이름·제작자·라이선스·URL을 적는다.

> **환경 주의:** GL Compatibility(웹)다. C# 전용, GDExtension, Forward+ 전용(Lit, 3D 컴포지터)은 쓰지 않는다.
> **선행 프로젝트 재사용:** 분수 젬 마스터(`/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/`)에서 이미 쓴 에셋은 같은 방식으로 다시 설치하고, `scripts/feel.gd`·`user_settings.gd`·`scene_transition.gd`·`shaders/universal_transition.gdshader`·`ui_kit.gd`·`pulse_ring.gd`·`audio.gd`·`credits_panel.gd`·`tools/build_web.py`를 복사·개조해 시작하면 빠르다.

---

## 1. 에셋 한눈에 보기

| 구분 | 에셋 | 역할 | 라이선스 | Godot | 크기 | AI 고지 |
| --- | --- | --- | --- | --- | ---: | :---: |
| **코어(신규)** | [Deckbuilder Kit](https://store.godotengine.org/asset/bennytheheal/deckbuilder-kit/) (+ 포함 Inventory Kit) | 덱빌딩 전투 뼈대(에너지·더미·의도·보상·전투 화면) | MIT | 4.7+ | 2.28 MB | 예 |
| **손패 연출(선택, 신규)** | [Card Paths](https://store.godotengine.org/asset/doodle/card-paths/) | Balatro풍 곡선 손패 드래그·스냅·선택 | MIT | 4.6+ | 3.9 KB | — |
| 손패 대안(선택) | [SimpleCards](https://store.godotengine.org/asset/twdoor/simplecards/) | 드래그·뒤집기·손패/더미/슬롯 카드 UI 시스템 | MIT | 4.7.2+ | 87 KB | — |
| 손패 대안(선택) | [Interactive Card Fan](https://store.godotengine.org/asset/meowjoy/interactive-card-fan/) | 부채꼴 카드 손패 컴포넌트(마우스·터치·패드) | MIT | 4.0(4.6+) | 30 KB | — |
| 재사용(필) | [Saltmire Spark](https://store.godotengine.org/asset/saltmire/saltmire-spark/) | 한 줄 2D 파티클 버스트 | MIT | 4.6+ | 소형 | 예 |
| 재사용(필) | [GodotX Label Up](https://store.godotengine.org/asset/paulo/godotx-label-up/) | 방패 합계·판정·데미지 플로팅 텍스트 | MIT | 4.5+ | 18 KB | 예 |
| 재사용(필) | [Saltmire Juice](https://store.godotengine.org/asset/saltmire/saltmire-juice/) | 화면 흔들림·히트스톱·플래시·스케일 팝 | MIT | 4.6+ | 소형 | 예 |
| 재사용(선택) | [Saltmire Trail](https://store.godotengine.org/asset/saltmire/saltmire-trail/) | 카드·에너지 구슬 잔상 | MIT | 4.6+ | 소형 | 예 |
| 재사용(필) | [PulseLite UI Sounds](https://store.godotengine.org/asset/bigshadex/pulselite-ui-sounds-free-button-menu-sfx-autoload/) | 버튼·토글·보상 UI 사운드 14종 | 스크립트 MIT + 소리 **CC BY 4.0** | 4.7+ | 584 KB | 예 |
| 재사용(필) | [Universal Transition Shader](https://store.godotengine.org/asset/cashew-olddew/universal-transition-shader/) | 타이틀·층 전환 2D 와이프 셰이더 | CC0 | 4.4+ | 2 KB | — |
| 재사용(필) | [Settings Menu Lite](https://store.godotengine.org/asset/exiforever/settings-menu-lite/) | 볼륨·화면 설정 + `user://settings.cfg` | MIT | 4.2+ | 26 KB | 예 |
| **신규(권장)** | [Dialogue Manager](https://store.godotengine.org/asset/nathanhoad/dialogue-manager/) | 층 시작·각성·승패 대사(소담) | MIT | 4.6+ | 260 KB | — |
| 신규(권장) | [Typewriter Dialogue Blips](https://store.godotengine.org/asset/yetiancai/typewriter-dialogue-blips/) | 타자기 대화 블립(OGG, CC0) | MIT | 4.3+ | 18 KB | 예 |
| 재사용(선택) | [@icons — Custom node icons](https://store.godotengine.org/asset/voxy/at-icons/) | 700+ SVG 아이콘 | MIT | 4.6+ | 4.9 MB | — |
| 신규(선택) | [Fancy StyleBoxes](https://store.godotengine.org/asset/mellowdye/fancy-styleboxes/) | 텍스처 없는 라운드 패널·테두리 | MIT | 4.4+ | 37 KB | — |
| 신규(선택) | [gdfxr](https://store.godotengine.org/asset/timothyqiu/gdfxr/) | sfxr식 레트로 효과음 생성 | MIT | 4.2+ | 소형 | — |
| 신규(선택) | [ChiptunePlayer](https://store.godotengine.org/asset/kx-studios/chiptune-player/) | 파일 없는 8비트 BGM·효과음 합성 | MIT | 4.0–4.x | 41 KB | 예 |
| 웹(선택) | [Greenlight – Export Toolkit for Godot](https://store.godotengine.org/asset/impact-cores/greenlight-web-export-toolkit/) | 웹 프리셋 점검(스레드 끔·index.html·zip) | MIT | 4.5.1+ | 78 KB | 예 |
| 웹(선택) | [Web Export Optimizer](https://store.godotengine.org/asset/imori-studio/web-export-optimizer/) | 내보내기 용량 분석·미사용 자산 표시 | MIT | 4.7+ | 38 KB | 예 |
| 웹(선택) | [Web Export Doctor](https://store.godotengine.org/asset/milos-njezic/web-export-doctor/) | itch.io 200/500 MB 제한 검사 | MIT | 4.7+ | 94 KB | 예 |
| 웹(선택) | [Minimize Web Build](https://store.godotengine.org/asset/aturbidflow/minimize-web-build/) | 웹 빌드 PCK 압축 | MIT | 4.3+ | 15 MB | — |

> **v1 필수 최소 세트:** Deckbuilder Kit(+Inventory Kit) · Saltmire Spark · GodotX Label Up · Saltmire Juice · PulseLite UI Sounds · Universal Transition Shader · Settings Menu Lite. 나머지는 Phase 4~5에서 하나씩 추가.
> **쓰지 않는 것:** 카드 팩 `Mechanized Magic: 2D Vector Cards Pack`(135MB, 스팀펑크풍, 통째로 넣지 않음 — 카드 프레임이 꼭 필요하면 필요한 PNG 몇 장만 추출), `Card Games Graphics Pack`(트럼프 카드, 커스텀 라이선스), `Godot State Charts`(v1 전투 흐름은 `battle.gd` 상태 변수로 충분 — 선택), `Lit`·3D 컴포지터·C#·GDExtension.

---

## 2. 신규 코어 에셋 상세

### 2.1 Deckbuilder Kit (+ Inventory Kit) — 이 게임의 기반
- **무엇:** *Slay the Spire*풍 로그라이크 카드 전투를 Godot 4에서 바로 돌아가게 해 주는 순수 GDScript 키트. 턴당 에너지, 뽑기/버리기/소진 더미, 10장 손패 제한, 키워드(Exhaust·Ethereal·Retain·Innate), 카드 업그레이드, **리소스로 조합하는 카드 효과 + 내 코드를 시그널로 부르는 커스텀 효과**, 필드로 설정하는 상태이상, 적 의도(고정 사이클 또는 중복 없는 무작위), 유물, 물약, "3장 중 1장" 카드 보상, 덱 저장, 완성된 전투 화면(드래그·클릭 두 번·조준 화살표·키보드/게임패드·E 턴 종료).
- **포함 의존성:** `addons/inventory_kit`이 함께 들어 있고, **Project Settings → Plugins에서 Deckbuilder Kit과 Inventory Kit 둘 다 On**으로 해야 한다.
- **다운로드 구성(2026-12-15 스토어 설명 기준):** 자리표시자 아이콘(스크립트가 그린 색 도형, MIT)과 데모 런 "The Crystal Mine"(전투·야영지·정예·상인·보스, 카드 30종·적 6종·유물 5종) 포함. **데모 씬과 45개 자동 테스트는 GitHub 저장소**(`github.com/BennyTheHeal/godot-deckbuilder-kit`, `godot-inventory-kit`)에 있다고 안내되어 있으니, Phase 1에서 저장소도 함께 받아 데모·테스트·문서를 읽는다. 공식 페이지에 웹 데모도 있다.
- **이 게임에서:** 두 가지 경로 중 하나(자세한 것은 [technical-design.md](technical-design.md) §6).
  - **A(권장):** 카드/더미/에너지/턴/보상/전투 화면 뼈대는 키트를 쓰고, **방패·공격 숫자만 분수 규칙으로 교체** — 카드의 커스텀 효과 시그널이 `BattleRules.apply_card`를 호출하고, 판정·흡수·균형은 우리 코드가 관리. 카드 앞면은 `card_view.gd`(분수 카드 코드 벡터)로 교체.
  - **B(대안):** 키트의 숫자 모델이 int에 강하게 묶여 확장이 어려우면 전투 UI를 자체 구현하고 Card Paths 등을 사용. 키트의 구조·데모·테스트는 참고 자료로 활용.
- **라이선스:** MIT(코드). 제작자 Benny가 AI 도구를 활용해 제작했다고 명시(**AI 고지**). 자리표시자 아이콘 아트는 MIT, 카드 일러스트 별도 무료 아트(공식 페이지, AI 이미지 도구 사용)는 **쓰지 않는다**(직접 코드 벡터로 그림).
- **Phase 1 첫걸음:** 설치 → 두 플러그인 On → Autoload/전역 클래스 확인 → 다운로드 폴더와 GitHub 데모/테스트 실행 → `docs/deckbuilder-anatomy.md`에 카드 리소스·효과·의도·보상·전투 화면 구조와 개조 지점 기록.

### 2.2 Card Paths — 손패 손맛 (선택)
- **무엇:** Balatro풍 카드 드래그·드롭·선택을 곡선 경로로 부드럽게 해 주는 3.9KB 애드온(그림자·기본 손맛 포함).
- **사용법:** `CardPath` 노드를 만들고 곡선 점을 카드가 흐를 자리에 배치 → 카드를 자식으로 추가하면 곡선을 따라 균등 배치 → 드래그 후 놓으면 가장 가까운 점에 스냅 → 드래그 없이 클릭하면 선택/해제.
- **이 게임에서:** Deckbuilder Kit 손패 UI를 쓰면 **보상 화면 3장 부채꼴·카드 도감 배열**에만 사용. 자체 손패를 만들면(B 경로) 손패 핵심 UI로 사용.
- **라이선스:** MIT. 소형이라 웹 부담 없음.

### 2.3 SimpleCards · Interactive Card Fan — 손패 대안(선택, 하나만)
- **SimpleCards** (MIT, 4.7.2+, 87KB): UI 노드 기반 카드 시스템. 드래그·선택·뒤집기·이동 애니메이션, Godot UI 노드로 만드는 커스텀 카드 앞면, 리소스 기반 카드 데이터, 손패·더미·슬롯, 줄/호/그리드/스택 배치, 덱 리소스.
- **Interactive Card Fan** (MIT, 4.0/4.6+, 30KB): 부드러운 부채꼴 손패 컴포넌트. 호버 플로트·이웃 회피, 더블클릭·위로 스와이프·조이스틱으로 카드 사용, 롱프레스 드래그 재정렬, 패드 지원, 순수 GDScript.
- 둘 중 **하나만** 고른다. Deckbuilder Kit 경로 A에서는 사용하지 않는다.

---

## 3. 신규(권장) — Dialogue Manager + Typewriter Dialogue Blips

### 3.1 Dialogue Manager (MIT, 4.6+, 260KB)
- **무엇:** Godot 에디터에서 편집하는 분기 대화 애드온. 스크립트처럼 대화를 쓰고, 번역 지원, 문법 검사·상세 오류, GDScript/C# 지원, **상태 비저장 런타임**, `DialogueLabel`(타이핑·일시정지·속도 조절), `DialogueResponsesMenu`(응답 선택), 대화 디버거를 제공. 스토어 추천 63개로 대화 부문 1위.
- **이 게임에서(분수 젬 마스터에서는 대안 말풍선으로 건너뛴 에셋 — 이번엔 실제로 사용):** 층 시작 소담 안내, 보스 각성 대사, 승리·패배 한 줄, 첫 과잉 방어 설명. `res://dialogues/*.dialogue` 파일.
- **사용 순서(설치 후):** 애드온 설치 → Plugins On → `DialogueManager` 오토로드·DialogueResource 확인 → `DialogueLabel` 노드에 대화 파일 연결 → 대화 시작·종료 신호를 `battle.gd`/`sodam.gd`에 연결.
- **대안(막히면):** 선행 프로젝트처럼 `Label` + 타자기 Tween + `sounds/dialogue_blip.ogg`로 말풍선 표시(이미 검증된 방법). Dialogue Manager 사용이 30분 이상 막히면 대안으로 전환하고 이유를 기록.

### 3.2 Typewriter Dialogue Blips (MIT, 4.3+, 18KB, AI 고지)
- 타자기 대화 상자에서 스피커마다 다른 짧은 블립 소리(CC0 OGG 3개)를 재생하는 최소 예제(씬 1개 + GDScript 1개, Compatibility, 플러그인 불필요). 블립 OGG를 복사해 소담 대사 타이핑 사운드로 사용.

---

## 4. 재사용 에셋 — 분수 젬 마스터에서 검증한 사용법

### 4.1 Saltmire Spark (MIT, 4.6+, AI 고지)
- 오토로드 `Spark`. `Spark.at(노드, "explode")` / `Spark.burst(좌표)` (프리셋: spark, hit, explode, pickup, dust, confetti; dict로 색·개수·속도 덮어쓰기). 텍스처 없는 코드 파티클.
- 이 게임: 수호 카드 사용 시 마법진 `pickup`, 완벽 방어 시 적 위치 `explode`/`confetti`, 보상 카드 선택 `pickup`.

### 4.2 GodotX Label Up (MIT, 4.5+, 18KB, AI 고지)
- 오토로드 `GodotxLabelUp`. `show(월드좌표, 문구, 스타일)` / `show_xy(x, y, 문구, 스타일)`. 내장 스타일 XP·Gold·Damage·Critical·Heal·Fire·Ice·Poison 등, 13방향 이동.
- 이 게임: 방패 합계 갱신 `방패 1과 1/4`, 판정 `완벽 방어!`, `1/12 부족!`, `1/4 초과 → 흡수`, 보상 `+카드`, 하트 `-1`.

### 4.3 Saltmire Juice (MIT, 4.6+, AI 고지)
- 오토로드 `Juice`. 트라우마 기반 화면 흔들림·히트스톱·스프라이트 플래시·스케일 팝. **정확한 함수 이름은 설치 후 `addons/saltmire_juice/`에서 확인해 `feel.gd`에 래핑.**
- 이 게임: 완벽 방어(짧고 묵직), 보스 각성(강한 흔들림 1회), 방어 실패(작게), 일반 카드 사용(플래시만). `움직임 줄이기`면 전부 끔.

### 4.4 PulseLite UI Sounds (스크립트 MIT / 소리 CC BY 4.0, 4.7+, 584KB, AI 고지)
- 오토로드 `PulseLiteUI`. `PulseLiteUI.wire_buttons(self)`로 버튼 자동 연결, `PulseLiteUI.play("coin_pickup")` 등 14개 이벤트(button_click, button_hover, toggle_on/off, menu_confirm, menu_back, error, notification, panel_open/close, transition, coin_pickup, reward, level_up).
- 이 게임: 카드 사용 `button_click`, 보상 선택 `coin_pickup`, 전투 승리 `reward`, 보스 격파 `level_up`, 오류(마력 부족) `error`.
- **CC BY 4.0 크레딧 문구(필수):** `PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free), CC BY 4.0`

### 4.5 Universal Transition Shader (CC0, 4.4+, 2KB) · Settings Menu Lite (MIT, 4.2+, 26KB, AI 고지) · @icons (MIT, 4.6+) · Fancy StyleBoxes (MIT, 4.4+) · Saltmire Trail (MIT, 선택)
- 모두 분수 젬 마스터에서 쓴 방식 그대로: `scene_transition.gd`(ColorRect + 최상위 CanvasLayer + progress Tween), `SettingsManager`(볼륨·전체화면·VSync) + `user_settings.gd`(움직임 줄이기·글자 크기·음소거), @icons SVG(하트·별·잠금·전구 등), Fancy StyleBoxes(패널 장식), Trail(에너지 구슬·날아가는 카드에만 소량).

### 4.6 오디오 선택 — gdfxr (MIT, 4.2+) · ChiptunePlayer (MIT, 4.0–4.x, 41KB, AI 고지)
- gdfxr: 하단 패널에서 sfxr식 효과음 생성(카드 뽑기·방패·완벽 방어·실패음).
- ChiptunePlayer: 오디오 파일 없이 8비트 BGM 합성(웹 사전 베이크). 또는 선행 프로젝트처럼 `audio.gd`에서 직접 합성한 BGM 루프 1개 + OGG 블립. **WAV 음악 번들(수백 MB) 금지.**

---

## 5. 웹 내보내기 (Phase 6)

| 도구 | 역할 | 사용 메모 |
| --- | --- | --- |
| **`tools/build_web.py`** (선행 프로젝트 복사·개조) | 런타임만 클린 복사, Noto Sans KR 글자 서브셋, `lang="ko"`, 크기 리포트 | 기본 경로. 분수 젬 마스터에서 index.pck 1.13MB 달성 |
| **Greenlight – Export Toolkit for Godot** (MIT, 4.5.1+) | 웹 프리셋 점검(스레드 끔·index.html·zip·브라우저 테스트) | 선택. 한 번 눌러 점검 |
| **Web Export Optimizer** (MIT, 4.7+) | 내보내기 용량 범주별 분석·미사용 자산·미압축 텍스처 표시 | 선택. 용량 점검 |
| **Web Export Doctor** (MIT, 4.7+) | itch.io 200/500MB 제한 검사 | 선택. 보고만 함 |
| **Minimize Web Build** (MIT, 4.3+) | 웹 빌드 PCK 압축 | 선택. build_web.py로 부족할 때만 |

---

## 6. 라이선스·크레딧 정리 (크레딧 화면·`CREDITS.md`에 넣을 문구)

```
분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)
- Deckbuilder Kit / Inventory Kit by Benny — MIT License (AI tools used in creation)
- Card Paths by Doodle — MIT License
- Saltmire Spark / Juice / Trail by saltmire — MIT License
- GodotX Label Up by Paulo Coutinho — MIT License
- PulseLite UI SFX by Bigshadex (https://bigshadex.itch.io/pulselite-ui-sfx-free) — CC BY 4.0 (scripts MIT)
- Universal Transition Shader by Cashew OldDew — CC0 1.0
- Settings Menu Lite by eXiForever — MIT License
- Dialogue Manager by Nathan Hoad — MIT License
- Typewriter Dialogue Blips by yetiancai — MIT License (blip sounds CC0)
- Fancy StyleBoxes by MellowDye — MIT License
- @icons by Voxy — MIT License
- gdfxr by Haoyu Qiu — MIT License
- ChiptunePlayer by Kx Studios — MIT License
- Greenlight / Web Export Optimizer / Web Export Doctor / Minimize Web Build — MIT License
- Noto Sans KR by Google — SIL Open Font License 1.1 (웹 빌드에서 서브셋)
- Godot Engine © Juan Linietsky, Ariel Manzur and contributors — MIT License
```

- **AI 사용 고지 에셋:** Deckbuilder Kit, Saltmire 3종, GodotX Label Up, PulseLite, Settings Menu Lite, Typewriter Dialogue Blips, ChiptunePlayer, Greenlight·Web Export Optimizer·Web Export Doctor. `CREDITS.md`에 기록.
- **CC BY 4.0:** PulseLite 소리 — 출처 표시 필수(위 문구).
- **CC0 / MIT:** 자유 사용·수정·상업 이용 가능, 라이선스·저작권 표시 유지.
