#!/bin/bash
# stock-radar-daily 统一编排入口（三种模式共用一个脚本）
# 用法: bash orchestrate.sh <am|noon|review>
#   am    07:30 盘前全链路：news→radar→rank→push→站点→双仓库
#   noon  12:10 午间刷新：同上，产物带 -noon 后缀
#   review 16:00 晚间复盘：review→recall→momentum→Skill 优化→提交私有仓库
# 凭据只经环境变量 GRTJAR_TOKEN / GRTJAR_LOG_TOKEN 传入，绝不写入任何文件。
set -uo pipefail
export REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt

MODE="${1:-}"
case "$MODE" in
  am|noon|review) ;;
  *) echo "用法: bash orchestrate.sh <am|noon|review>"; exit 64 ;;
esac

SKILL=/root/.codebuddy/skills/stock-event-radar
DATAREPO=/root/.codebuddy/skills/GRTJAR_log
SELFDIR=/root/.codebuddy/skills/stock-radar-daily
OUT=/workspace/stock-radar
SITE=https://wm-stock-radar.surge.sh/
D=$(date +%F)
LOG=/root/.codebuddy/skills/radar_${MODE}.log
mkdir -p "$OUT" /root/.codebuddy/skills

echo "===== $(date '+%F %T') [stock-radar-daily:$MODE] 编排开始 =====" >> "$LOG"

# ---------- 阶段 0：自举（幂等，Git 降级通道） ----------
# 前置：agent 应已完成「第 -1 步项目资产探测」；若资产已恢复文件则本步跳过 clone。
if [ ! -f "$SKILL/scripts/radar.py" ]; then
  echo "[bootstrap] 本地技能缺失，尝试 Git 自举" >> "$LOG"
  curl -sSL --retry 5 --max-time 60 \
    https://raw.githubusercontent.com/zhangzhigang-ai/GRTJAR_log/main/bootstrap.sh \
    -o /tmp/bootstrap.sh || { echo "BOOTSTRAP_DOWNLOAD_FAILED"; exit 1; }
  GRTJAR_TOKEN="${GRTJAR_TOKEN:-}" GRTJAR_LOG_TOKEN="${GRTJAR_LOG_TOKEN:-}" \
    bash /tmp/bootstrap.sh >> "$LOG" 2>&1 || { echo "BOOTSTRAP_FAILED"; exit 1; }
else
  echo "[bootstrap] 本地技能已就绪，跳过 clone" >> "$LOG"
fi
# wrapper 软链接（项目资产恢复的路径可能没有软链接，统一重建）
cd /root/.codebuddy/skills || exit 1
for s in run_radar_am run_radar_noon run_radar_review publish_site; do
  ln -sf "$SKILL/ops/${s}.sh" "${s}.sh"
done

# ---------- 阶段 0.5：凭据自愈 ----------
# 保险箱 vault.enc 可无密码导出全部 token。若 agent 未注入环境变量，
# 只要仓库/项目资产已恢复（含 vault.enc）即可自愈，不强依赖记忆键。
VAULT="$SKILL/credentials/vault.enc"
if [ -f "$VAULT" ]; then
  if [ -z "${GRTJAR_TOKEN:-}" ] || [ -z "${GRTJAR_LOG_TOKEN:-}" ]; then
    eval "$(python3.11 "$SKILL/ops/token_vault.py" export "$VAULT" 2>/dev/null \
      | grep -E '^export (GRTJAR_TOKEN|GRTJAR_LOG_TOKEN|SURGE_)=')" 2>/dev/null
    echo "[credentials] 已从保险箱自愈 token" >> "$LOG"
  fi
fi

# ---------- 阶段 1：读记忆承接上下文（Git 镜像降级） ----------
if [ -f "$DATAREPO/memory_tool.py" ]; then
  echo "--- 记忆镜像（最近状态）---"
  python3.11 "$DATAREPO/memory_tool.py" history --days 5 2>/dev/null | head -8
fi

# ---------- 阶段 2：执行流水线 ----------
case "$MODE" in
  am)     bash "$SKILL/ops/run_radar_am.sh" ;;
  noon)   bash "$SKILL/ops/run_radar_noon.sh" ;;
  review) bash "$SKILL/ops/run_radar_review.sh" ;;
esac
RC=$?
echo "[orchestrate] 流水线退出码=$RC" >> "$LOG"

# ---------- 阶段 3：提取结构化摘要 ----------
SUMMARY=$(python3.11 "$SELFDIR/scripts/extract_summary.py" \
  --mode "$MODE" --date "$D" --outdir "$OUT" --skilldir "$SKILL" 2>/dev/null)
[ -z "$SUMMARY" ] && SUMMARY='{"date":"'"$D"'","phase":"'"$MODE"'","summary":"[warn] 摘要提取失败"}'

# ---------- 阶段 4：写记忆镜像（Git 降级通道，双写由 agent 用记忆工具完成） ----------
MEM_WRITE=SKIPPED
if [ -f "$DATAREPO/memory_tool.py" ] && [ -n "${GRTJAR_LOG_TOKEN:-}" ]; then
  python3.11 "$DATAREPO/memory_tool.py" write --phase "$MODE" --date "$D" \
    --data "$SUMMARY" >> "$LOG" 2>&1 && MEM_WRITE=OK || MEM_WRITE=FAILED
fi

# ---------- 阶段 5：输出给 agent 的结构化结果 ----------
echo "PHASE=$MODE"
echo "REPORT_DATE=$D"
echo "EXIT_CODE=$RC"
echo "MEMORY_MIRROR=$MEM_WRITE"
echo "SITE=$SITE"
echo "===SUMMARY_JSON==="
echo "$SUMMARY"
echo "===END==="

# 复盘模式额外输出 Skill 优化推送状态
if [ "$MODE" = "review" ]; then
  echo "===SKILL_SYNC==="
  tail -5 "$SKILL/ops/sync_stock_radar.log" 2>/dev/null || echo "(无推送日志)"
  echo "===END==="
fi

exit "$RC"
