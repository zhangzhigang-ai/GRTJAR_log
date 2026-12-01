# 变更日志 · 2026-11-28

## 兼容性修复
- `scripts/rank.py`: 将 f-string 内嵌同类型引号写法改为字符串拼接，兼容 Python 3.11（原写法需 3.12+）。已在 3.11 环境通过 py_compile 与全链路冒烟测试。

## 运营部署（本地环境）
- 安装路径：`/root/.codebuddy/skills/stock-event-radar/`
- 报告输出目录：`/workspace/stock-radar/`
- 定时任务（工作日）：05:30 盘前全链路 / 12:10 午间刷新 / 20:00 晚间复盘自校准
- python3.11 + requests 就绪；surge 已装；lark-cli 未装（飞书连接器未授权），云盘归档与站点发布暂用 `--no-archive` 跳过，本地 HTML 正常产出。

## 说明
- 本日无新的市场复盘观测（周末休市），下一次复盘将在下一个工作日 20:00 自动执行。
- 概率与涨幅为模型估计，不构成投资建议。
