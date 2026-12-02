#!/bin/bash
# stock-event-radar 跨沙箱自举脚本
# 放在公开仓库 GRTJAR_log 根目录，任何隔离沙箱均可无 token 下载：
#   curl -sSL https://raw.githubusercontent.com/zhangzhigang-ai/GRTJAR_log/main/bootstrap.sh -o /tmp/bootstrap.sh
# 用法：GRTJAR_TOKEN=xxx GRTJAR_LOG_TOKEN=xxx bash /tmp/bootstrap.sh
# 凭据只经环境变量传递，不写入任何日志/报告/公开仓库文件。
set -uo pipefail

SKILL=/root/.codebuddy/skills/stock-event-radar
DATAREPO=/root/.codebuddy/skills/GRTJAR_log
OUT=/workspace/stock-radar
LOG=/root/.codebuddy/skills/bootstrap.log
mkdir -p /root/.codebuddy/skills "$OUT" "$(dirname "$LOG")"
log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

: "${GRTJAR_TOKEN:?缺少 GRTJAR_TOKEN}"
: "${GRTJAR_LOG_TOKEN:?缺少 GRTJAR_LOG_TOKEN}"

retry_clone() {
  local url="$1" dest="$2" name="$3" i
  for i in 1 2 3 4 5; do
    rm -rf "$dest"
    if git clone -q "$url" "$dest"; then log "$name clone 成功"; return 0; fi
    log "$name clone 第 $i 次失败，重试"; sleep 3
  done
  log "$name clone 最终失败"; return 1
}

# 1. 私有代码仓库 GRTJAR（Skill 源码、复盘、校准参数）
if [ ! -d "$SKILL/.git" ]; then
  retry_clone "https://x-access-token:${GRTJAR_TOKEN}@github.com/zhangzhigang-ai/GRTJAR.git" "$SKILL" "GRTJAR" || exit 1
fi
cd "$SKILL" || exit 1
git config user.email "radar-bot@local"
git config user.name "radar-bot"
for i in 1 2 3; do git fetch origin main -q 2>>"$LOG" && break; sleep 3; done
git rebase origin/main >>"$LOG" 2>&1 || log "rebase 失败，使用当前版本继续"

# 2. 公开数据仓库 GRTJAR_log（历史报告、新闻、站点、记忆镜像）
if [ ! -d "$DATAREPO/.git" ]; then
  retry_clone "https://x-access-token:${GRTJAR_LOG_TOKEN}@github.com/zhangzhigang-ai/GRTJAR_log.git" "$DATAREPO" "GRTJAR_log" || exit 1
fi
cd "$DATAREPO" || exit 1
git config user.email "radar-bot@local"
git config user.name "radar-bot"
for i in 1 2 3; do git pull -q origin main 2>>"$LOG" && break; sleep 3; done

# 3. 把数据仓库里的历史成果恢复到工作区（沙箱隔离时这是唯一的历史来源）
for d in rank news data 站点 memory; do
  if [ -d "$DATAREPO/$d" ]; then
    mkdir -p "$OUT/$d"
    cp -a "$DATAREPO/$d/." "$OUT/$d/" >>"$LOG" 2>&1
  fi
done
[ -f "$DATAREPO/state.json" ] && cp "$DATAREPO/state.json" "$OUT/state.json"

# 4. 运维脚本软链接（wrapper 路径写死，必须重建）
cd /root/.codebuddy/skills || exit 1
ln -sf "$SKILL/ops/run_radar_am.sh" run_radar_am.sh
ln -sf "$SKILL/ops/run_radar_noon.sh" run_radar_noon.sh
ln -sf "$SKILL/ops/run_radar_review.sh" run_radar_review.sh
ln -sf "$SKILL/ops/publish_site.sh" publish_site.sh

# 4.5 恢复编排技能 stock-radar-daily（自更新闭环关键）
# 编排技能的源码正本在私有仓库 GRTJAR 的 automation/ 目录。复盘任务会修改它
# 并提交 Git；每次自举都从最新源码覆盖本地，保证下次运行用的是更新后的版本。
AUTO=/root/.codebuddy/skills/stock-radar-daily
if [ -d "$SKILL/automation" ]; then
  mkdir -p "$AUTO"
  cp -a "$SKILL/automation/." "$AUTO/" >>"$LOG" 2>&1
  chmod +x "$AUTO/scripts/"*.sh "$AUTO/scripts/"*.py 2>/dev/null
  log "编排技能 stock-radar-daily 已从私有仓库恢复（自更新生效）"
else
  # 降级：私有仓库旧版本无 automation/ 时，从公开仓库单文件副本补齐
  for f in orchestrate.sh extract_summary.py; do
    [ -f "$DATAREPO/$f" ] && cp "$DATAREPO/$f" "$AUTO/scripts/$f" 2>/dev/null
  done
  log "automation/ 缺失，已用公开仓库单文件副本降级恢复"
fi

# 5. 依赖自检（幂等）
python3.11 -c 'import lxml, requests, bs4' 2>/dev/null || sudo pip3 install --break-system-packages -q lxml requests beautifulsoup4 >>"$LOG" 2>&1
command -v surge >/dev/null 2>&1 || npm install -g surge >>"$LOG" 2>&1

# 6. 输出上下文摘要供任务读取
echo "SKILL_READY=$SKILL"
echo "DATA_REPO_READY=$DATAREPO"
echo "RANK_COUNT=$(ls "$OUT/rank"/*.html 2>/dev/null | wc -l)"
echo "LATEST_REPORT=$(ls -t "$OUT/rank"/*.html 2>/dev/null | head -1)"
echo "MEMORY_MIRROR=$DATAREPO/memory/radar_state.json"
log "自举完成"
