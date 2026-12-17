#!/usr/bin/env python3
"""실제 학생 데이터(기기 로컬 내보내기 JSON)를 모아 밸런스 점검 리포트를 만든다.

사용 예:
  python3 tools/balance_report.py metrics/*.json
  python3 tools/balance_report.py --out docs/balance-data-report.md metrics/*.json

- 입력: 설정 → '학습 기록 보기 · 내보내기' → 'JSON 내보내기'로 받은 fractional_spire_metrics.json 파일들
- 서버 없음: 파일은 교사가 기기에서 직접 모아 옵니다. 개인정보·이름은 포함되지 않습니다.
- 주의: source가 "local-device"인 파일은 실제 기기 기록, "simulation"은 시뮬레이션입니다.
  리포트 첫 줄에 입력 출처를 표시합니다. 실제 학생 데이터 없이 수치를 바꾸지 않습니다.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

DIFFS = ["mastery", "standard", "challenge"]
DIFF_KO = {"mastery": "수련", "standard": "표준", "challenge": "도전"}

# 리포트 판단 기준(조정 후보를 찾기 위한 휴리스틱, 자동 변경하지 않음)
THRESHOLDS = {
    "under_rate_flag": 0.35,
    "over_rate_flag": 0.35,
    "pick_rate_low": 0.08,
    "pick_rate_high": 0.55,
    "min_offers_for_pick_flag": 10,
    "phase2_target": 0.50,
}


def deep_merge_int(dst, src):
    if isinstance(dst, dict) and isinstance(src, dict):
        for k, v in src.items():
            if k not in dst:
                dst[k] = {} if isinstance(v, dict) else 0
            if isinstance(v, dict):
                if not isinstance(dst[k], dict):
                    dst[k] = {}
                deep_merge_int(dst[k], v)
            elif isinstance(v, (int, float)):
                dst[k] = int(dst.get(k, 0)) + int(v)
            # strings/bools ignored here
    return dst


def empty_metrics():
    return {
        "runs": {"started": 0, "daily": 0, "by_difficulty": {d: 0 for d in DIFFS}},
        "floors": {
            "cleared": {d: 0 for d in DIFFS},
            "failed": {d: 0 for d in DIFFS},
            "by_floor": {f: {"clears": 0, "fails": 0, "turns_sum": 0} for f in ["1", "2", "3"]},
        },
        "judgments": {"perfect": 0, "over": 0, "under": 0},
        "hints": {"used": 0, "by_difficulty": {d: 0 for d in DIFFS}},
        "phase2": {"first_try_success": 0, "first_try_total": 0},
        "intents": {},
        "cards_played": {},
        "rewards": {"offers_total": 0, "offered": {}, "picked": {}, "picked_by_floor": {"1": {}, "2": {}}},
    }


def load_files(paths):
    files = []
    for raw in paths:
        p = Path(raw)
        if p.is_dir():
            files.extend(sorted(p.glob("*.json")))
        else:
            files.append(p)
    agg = empty_metrics()
    sources = set()
    loaded = []
    for p in files:
        if not p.exists():
            print(f"skip (missing): {p}", file=sys.stderr)
            continue
        try:
            data = json.loads(p.read_text(encoding="utf-8"))
        except Exception as exc:  # noqa: BLE001
            print(f"skip (invalid JSON): {p}: {exc}", file=sys.stderr)
            continue
        if not isinstance(data, dict) or int(data.get("version", 0)) != 1:
            print(f"skip (unsupported version): {p}", file=sys.stderr)
            continue
        sources.add(str(data.get("source", "local-device")))
        deep_merge_int(agg, data)
        loaded.append(p.name)
    return agg, sources, loaded


def pct(num, den):
    return (100.0 * float(num) / float(den)) if den > 0 else 0.0


def build_report(agg, sources, loaded):
    lines = []
    title = "분수 마법 카드 배틀 — 실제 학생 데이터 밸런스 리포트" if "simulation" not in sources else "분수 마법 카드 배틀 — 밸런스 리포트 (시뮬레이션 포함)"
    lines.append(f"# {title}\n")
    lines.append(f"- 입력 파일: {len(loaded)}개" + (f" ({', '.join(loaded[:8])}{' …' if len(loaded) > 8 else ''})" if loaded else ""))
    lines.append(f"- 데이터 출처: {', '.join(sorted(sources)) if sources else '없음'}")
    lines.append("- 개인정보 없음: 기기 로컬에 저장된 익명 집계만 포함됩니다.\n")

    runs = agg["runs"]
    cleared_total = sum(agg["floors"]["cleared"].values())
    failed_total = sum(agg["floors"]["failed"].values())
    lines.append("## 1. 요약\n")
    lines.append(f"- 시작한 런: {runs['started']} (오늘의 탑 {runs['daily']})")
    lines.append("- 난이도별 런: " + " · ".join(f"{DIFF_KO[d]} {runs['by_difficulty'][d]}" for d in DIFFS))
    lines.append(f"- 층 결과: 클리어 {cleared_total} · 실패 {failed_total}")
    for d in DIFFS:
        c = agg["floors"]["cleared"][d]
        f = agg["floors"]["failed"][d]
        if c + f > 0:
            lines.append(f"  - {DIFF_KO[d]}: 클리어 {c} · 실패 {f} (실패율 {pct(f, c + f):.1f}%)")
    for floor_key in ["1", "2", "3"]:
        bf = agg["floors"]["by_floor"][floor_key]
        attempts = bf["clears"] + bf["fails"]
        if attempts > 0:
            avg_turns = bf["turns_sum"] / max(1, attempts)
            lines.append(f"- {floor_key}층: 클리어 {bf['clears']} · 실패 {bf['fails']} · 평균 {avg_turns:.1f}턴")

    j = agg["judgments"]
    j_total = j["perfect"] + j["over"] + j["under"]
    lines.append(f"- 판정: 완벽 방어 {j['perfect']} ({pct(j['perfect'], j_total):.1f}%) · 과잉 방어 {j['over']} ({pct(j['over'], j_total):.1f}%) · 실패 {j['under']} ({pct(j['under'], j_total):.1f}%)")
    hints = agg["hints"]
    lines.append(f"- 힌트 사용: {hints['used']}회" + (f" (런당 {hints['used'] / max(1, runs['started']):.2f}회)" if runs["started"] > 0 else ""))
    p2 = agg["phase2"]
    p2_rate = pct(p2["first_try_success"], p2["first_try_total"])
    lines.append(f"- 보스 2페 첫 시도 정확 방어: {p2['first_try_success']} / {p2['first_try_total']} ({p2_rate:.1f}%)")
    lines.append("")

    flags = []
    lines.append("## 2. 적 의도별 결과\n")
    lines.append("| 의도 | 완벽 | 과잉 | 실패 | 실패율 | 과잉률 | 표본 |")
    lines.append("| --- | ---: | ---: | ---: | ---: | ---: | ---: |")
    intents = agg["intents"]
    for key in sorted(intents.keys(), key=lambda k: (float(intents[k].get("perfect", 0) + intents[k].get("over", 0) + intents[k].get("under", 0)), k)):
        e = intents[key]
        pf = int(e.get("perfect", 0))
        ov = int(e.get("over", 0))
        un = int(e.get("under", 0))
        total = pf + ov + un
        if total <= 0:
            continue
        ur = float(un) / total
        orr = float(ov) / total
        lines.append(f"| {key} | {pf} | {ov} | {un} | {pct(un, total):.1f}% | {pct(ov, total):.1f}% | {total} |")
        if total >= 10 and ur >= THRESHOLDS["under_rate_flag"]:
            flags.append(f"- 의도 `{key}`: 실패율 {pct(un, total):.1f}% (≥ {int(THRESHOLDS['under_rate_flag']*100)}%) — 막기 어려운 의도 후보. 힌트·2층 설명·해당 의도의 카드 조합을 점검하세요.")
        if total >= 10 and orr >= THRESHOLDS["over_rate_flag"]:
            flags.append(f"- 의도 `{key}`: 과잉 방어율 {pct(ov, total):.1f}% (≥ {int(THRESHOLDS['over_rate_flag']*100)}%) — 학생들이 큰 방패를 내는 경향. 흡수 경고/힌트가 보이는지 확인하세요.")
    lines.append("")

    lines.append("## 3. 보상 카드 선택률\n")
    rewards = agg["rewards"]
    lines.append(f"- 보상 선택 이벤트: {rewards['offers_total']}회")
    lines.append("| 카드 id | 제시 | 선택 | 선택률 |")
    lines.append("| --- | ---: | ---: | ---: |")
    offered = rewards["offered"]
    picked = rewards["picked"]
    rows = []
    for cid in sorted(offered.keys(), key=lambda c: -int(offered[c])):
        off = int(offered.get(cid, 0))
        pk = int(picked.get(cid, 0))
        rate = float(pk) / off if off > 0 else 0.0
        rows.append((cid, off, pk, rate))
        lines.append(f"| {cid} | {off} | {pk} | {pct(pk, off):.1f}% |")
    for cid, off, pk, rate in rows:
        if off < THRESHOLDS["min_offers_for_pick_flag"]:
            continue
        if rate < THRESHOLDS["pick_rate_low"]:
            flags.append(f"- 카드 `{cid}`: 제시 {off}회 중 선택률 {rate*100:.1f}% (< {int(THRESHOLDS['pick_rate_low']*100)}%) — 선택률 낮은 카드 후보(효과·설명·비용 점검).")
        if rate > THRESHOLDS["pick_rate_high"]:
            flags.append(f"- 카드 `{cid}`: 제시 {off}회 중 선택률 {rate*100:.1f}% (> {int(THRESHOLDS['pick_rate_high']*100)}%) — 독점 선택 카드 후보(가중치·효과 조정 검토).")
    lines.append("")

    lines.append("## 4. 카드 사용 횟수\n")
    played = agg["cards_played"]
    if played:
        top = sorted(played.items(), key=lambda kv: -int(kv[1]))
        lines.append("- " + " · ".join(f"`{cid}` {int(n)}회" for cid, n in top[:20]))
    else:
        lines.append("- 기록 없음")
    lines.append("")

    lines.append("## 5. 점검 후보와 다음 행동\n")
    if "local-device" not in sources:
        lines.append("> **주의:** 실제 기기(`local-device`) 데이터가 없습니다. 아래 후보는 시뮬레이션 등 다른 출처 기준이므로 실제 학생 데이터로 확인하기 전에는 수치를 바꾸지 마세요.")
        lines.append("")
    if flags:
        for f in flags:
            lines.append(f)
    else:
        lines.append("- 자동 기준을 넘은 항목이 없습니다. 표본이 더 쌓이면 다시 확인하세요.")
    lines.append("")
    lines.append("### 조정 원칙")
    lines.append("- 수치를 바꾸기 전에 `tests/test_balance_sim.gd`·`tests/test_run_flow.gd`(우회 0/300)·`tests/test_improvements.gd`를 먼저 확인합니다.")
    lines.append("- 카드·적·하트 변경은 `docs/balance-sim.md`에 전후 결과를 남기고, 실제 학생 데이터가 모자라면(예: 의도별 표본 10회 미만) 변경을 보류합니다.")
    lines.append("- 실제 학생 표본이 충분한 항목만 `data/cards.json`·`data/tower.json`·힌트/설명을 조정하고 재배포 후 다시 측정합니다.")
    lines.append("")
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description="기기 로컬 학습 기록 JSON으로 밸런스 리포트 생성")
    parser.add_argument("inputs", nargs="+", help="metrics JSON 파일 또는 폴더")
    parser.add_argument("--out", default="", help="마크다운 출력 파일 경로(생략 시 표준출력)")
    args = parser.parse_args()
    agg, sources, loaded = load_files(args.inputs)
    report = build_report(agg, sources, loaded)
    if args.out:
        Path(args.out).write_text(report, encoding="utf-8")
        print(f"wrote {args.out}")
    else:
        print(report)


if __name__ == "__main__":
    main()
