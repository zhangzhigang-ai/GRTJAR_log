#!/usr/bin/env python3.11
"""从流水线产物提取结构化摘要，供写记忆与正式回复使用。

用法:
  extract_summary.py --mode am|noon|review --date YYYY-MM-DD \
      --outdir /workspace/stock-radar [--skilldir /root/.codebuddy/skills/stock-event-radar]

输出: stdout 一个 JSON（ensure_ascii=False），字段随模式不同：
  am/noon: date, phase, report, site, top_large, top_small, universe, scored,
           short_lived_excluded, bearish_excluded, calibration, summary, news_counts
  review : date, phase, report, site, calibration, summary

任何单项产物缺失都只降级为 [warn] 文案，不抛异常，保证编排链路不中断。
"""
import argparse
import json
import os


def find_one(paths):
    for p in paths:
        if p and os.path.isfile(p):
            return p
    return None


def top_list(items, n=5):
    out = []
    for x in (items or [])[:n]:
        out.append({
            "code": x.get("code", ""),
            "name": x.get("name", ""),
            "ev": x.get("ev"),
            "p_up": x.get("p_up"),
        })
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", required=True, choices=["am", "noon", "review"])
    ap.add_argument("--date", required=True)
    ap.add_argument("--outdir", default="/workspace/stock-radar")
    ap.add_argument("--skilldir", default="/root/.codebuddy/skills/stock-event-radar")
    a = ap.parse_args()
    d, out = a.date, a.outdir
    suffix = "-noon" if a.mode == "noon" else ""
    result = {"date": d, "phase": a.mode, "site": "https://wm-stock-radar.surge.sh/"}

    if a.mode in ("am", "noon"):
        rank_path = os.path.join(out, "rank", f"{d}{suffix}.json")
        data_path = os.path.join(out, "data", f"{d}{suffix}.json")
        result["report"] = os.path.join(out, "rank", f"{d}{suffix}.html")
        if os.path.isfile(rank_path):
            with open(rank_path, encoding="utf-8") as f:
                r = json.load(f)
            result["top_large"] = top_list(r.get("top_large"))
            result["top_small"] = top_list(r.get("top_small"))
            result["universe"] = r.get("universe")
            result["scored"] = r.get("scored")
            result["short_lived_excluded"] = len(r.get("short_lived_excluded") or [])
            result["bearish_excluded"] = len(r.get("bearish_excluded") or [])
            rp = (r.get("model") or {}).get("review_policy") or {}
            result["calibration"] = {
                k: rp.get(k) for k in
                ("enabled", "prob_cap", "e_up_mult", "e_down_mult", "reason")
            }
            tl = "、".join(f"{x['name']}({x.get('ev')})" for x in result["top_large"][:3])
            ts = "、".join(f"{x['name']}({x.get('ev')})" for x in result["top_small"][:3])
            result["summary"] = (
                f"候选池{result['universe']}只/可评分{result['scored']}只；"
                f"大盘TOP {tl}；小盘TOP {ts}"
            )
        else:
            result["summary"] = "[warn] rank JSON 未生成"
            result["top_large"] = result["top_small"] = []
        if os.path.isfile(data_path):
            with open(data_path, encoding="utf-8") as f:
                result["news_counts"] = (json.load(f) or {}).get("counts")
    else:
        pol = find_one([
            os.path.join(out, "references", "review_policy.json"),
            os.path.join(a.skilldir, "references", "review_policy.json"),
        ])
        if pol:
            with open(pol, encoding="utf-8") as f:
                p = json.load(f)
            result["calibration"] = {
                k: p.get(k) for k in
                ("enabled", "prob_cap", "e_up_mult", "e_down_mult", "reason",
                 "hit_rate", "brier", "n_obs", "prediction_dates")
            }
        lessons = find_one([
            os.path.join(out, "references", "review_lessons.md"),
            os.path.join(out, "review", f"review_{d}.md"),
            os.path.join(a.skilldir, "references", "review_lessons.md"),
        ])
        result["report"] = os.path.join(out, "review", f"review_{d}.md")
        if lessons:
            with open(lessons, encoding="utf-8") as f:
                txt = f.read()
            lines = [l.strip() for l in txt.splitlines()
                     if l.strip() and not l.lstrip().startswith("#")]
            result["summary"] = " ".join(lines)[:220]
        else:
            result["summary"] = "[warn] 复盘结论文件未找到"

    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
