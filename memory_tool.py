#!/usr/bin/env python3.11
"""跨沙箱记忆镜像读写工具（Git 降级通道）。

三个定时任务在隔离沙箱中运行，本地文件不共享。本工具把每日结果写入
公开仓库 GRTJAR_log 的 memory/radar_state.json，任何沙箱自举后即可读到
其它任务留下的最新状态。与 agent 自带记忆能力双写，互为备份。

用法：
  python3.11 memory_tool.py read
  python3.11 memory_tool.py write --phase am --date 2026-12-01 \
      --data '{"report": "...", "site": "https://..."}'
  python3.11 memory_tool.py history --days 7
"""
import argparse
import json
import os
import subprocess
import sys
from datetime import datetime

REPO = os.path.dirname(os.path.abspath(__file__))
STATE_PATH = os.path.join(REPO, "memory", "radar_state.json")
HISTORY_DIR = os.path.join(REPO, "memory", "history")
TOKEN = os.environ.get("GRTJAR_LOG_TOKEN", "")


def git(*args, check=False):
    cmd = ["git", "-C", REPO] + list(args)
    return subprocess.run(cmd, capture_output=True, text=True, check=check)


def remote_url():
    return (f"https://x-access-token:{TOKEN}@github.com/"
            "zhangzhigang-ai/GRTJAR_log.git") if TOKEN else "origin"


def push_with_retry(msg):
    import time
    url = remote_url()
    # push 前先同步远端，避免多人/多沙箱并发写入造成 non-fast-forward
    for i in range(6):
        f = git("fetch", url, "main")
        if f.returncode == 0:
            break
        print(f"[warn] fetch 第 {i+1} 次失败: {f.stderr.strip()[:100]}", file=sys.stderr)
        time.sleep(3)
    git("add", "-A")
    if "nothing to commit" in git("commit", "-m", msg).stdout:
        return True
    git("rebase", "FETCH_HEAD")
    for i in range(8):
        r = git("push", url, "main")
        if r.returncode == 0:
            return True
        print(f"[warn] push 第 {i+1} 次失败: {r.stderr.strip()[:120]}", file=sys.stderr)
        time.sleep(4)
    return False


def read_state():
    if not os.path.exists(STATE_PATH):
        return {"_note": "尚无记忆镜像", "phases": {}}
    with open(STATE_PATH, encoding="utf-8") as f:
        return json.load(f)


def cmd_read(args):
    state = read_state()
    print(json.dumps(state, ensure_ascii=False, indent=2))


def cmd_write(args):
    os.makedirs(os.path.dirname(STATE_PATH), exist_ok=True)
    os.makedirs(HISTORY_DIR, exist_ok=True)
    state = read_state()
    state.setdefault("phases", {})
    record = {
        "phase": args.phase,
        "date": args.date,
        "updated_at": datetime.now().isoformat(timespec="seconds"),
        "data": json.loads(args.data),
    }
    state["phases"][args.phase] = record
    state["last_update"] = record["updated_at"]
    with open(STATE_PATH, "w", encoding="utf-8") as f:
        json.dump(state, f, ensure_ascii=False, indent=2)
    hist = os.path.join(HISTORY_DIR, f"{args.date}-{args.phase}.json")
    with open(hist, "w", encoding="utf-8") as f:
        json.dump(record, f, ensure_ascii=False, indent=2)
    ok = push_with_retry(f"memory: {args.phase} {args.date} 跨沙箱状态同步")
    print(f"MEMORY_WRITE={'OK' if ok else 'PUSH_FAILED'}")
    print(f"STATE_PATH={STATE_PATH}")
    return 0 if ok else 2


def cmd_history(args):
    if not os.path.isdir(HISTORY_DIR):
        print("(无历史记录)")
        return
    files = sorted(os.listdir(HISTORY_DIR), reverse=True)[: args.days]
    for fn in files:
        with open(os.path.join(HISTORY_DIR, fn), encoding="utf-8") as f:
            rec = json.load(f)
        brief = json.dumps(rec.get("data", {}), ensure_ascii=False)[:180]
        print(f"{rec['date']} [{rec['phase']}] {brief}")


def main():
    ap = argparse.ArgumentParser(description="跨沙箱记忆镜像读写工具")
    sub = ap.add_subparsers(dest="command", required=True)
    sub.add_parser("read")
    w = sub.add_parser("write")
    w.add_argument("--phase", required=True, choices=["am", "noon", "review"])
    w.add_argument("--date", required=True)
    w.add_argument("--data", required=True)
    h = sub.add_parser("history")
    h.add_argument("--days", type=int, default=7)
    args = ap.parse_args()
    {"read": cmd_read, "write": cmd_write, "history": cmd_history}[args.command](args)


if __name__ == "__main__":
    main()
