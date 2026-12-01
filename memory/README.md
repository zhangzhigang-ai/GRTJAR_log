# 跨沙箱记忆镜像

三个定时任务（07:30 盘前 / 12:10 午间 / 16:00 复盘）运行在不同沙箱，本地文件不共享。
本目录的 `radar_state.json` 是共享状态的**降级通道**，与 agent 自带记忆能力双写：

- 主通道：定时任务 agent 的记忆工具（按约定键名存取）
- 降级通道：`python3.11 memory_tool.py write/read`（任何沙箱自举后可用）

约定键名（记忆工具）：
- `stock-radar/am/<日期>` — 盘前结果
- `stock-radar/noon/<日期>` — 午间结果
- `stock-radar/review/<日期>` — 复盘结论与 Skill 优化记录
- `stock-radar/credentials` — 两个仓库的 token（仅 agent 记忆，不进 Git）

自举脚本：`bootstrap.sh`（本仓库根目录，无需 token 即可 curl 下载）
