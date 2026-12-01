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

## 凭据约定（供三个定时任务自举）

提示词会在 agent 记忆中读取 `stock-radar/credentials`，应包含：
```
GRTJAR_TOKEN=<私有代码仓库 GRTJAR 的 token>
GRTJAR_LOG_TOKEN=<公开数据仓库 GRTJAR_log 的 token>
```
首次使用时由主会话把这两个 token 写入 agent 记忆。 NEVER 把 token 写入本仓库任何文件、日志或报告。
自举时通过环境变量传入：`GRTJAR_TOKEN=xxx GRTJAR_LOG_TOKEN=yyy bash /tmp/bootstrap.sh`

## 数据流

```
07:30 盘前  → 记忆 am/<日期> + Git 镜像 + 网站 + GRTJAR_log
12:10 午间  ← 读 am/<日期>  → 写 noon/<日期> + 网站 + 镜像
16:00 复盘  ← 读 am/noon → 写 review/<日期> + 提交 GRTJAR(私有) + 镜像
次日 07:30 ← 读 review/<最近日期> 校准闸门
```
