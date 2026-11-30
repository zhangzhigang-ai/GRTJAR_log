# GRTJAR_log · 盘前简报数据仓库

本仓库存放 stock-event-radar 每日生成的**网页成果**与**抓取的网站数据**（public 可读）。

| 目录 | 内容 |
|---|---|
| `rank/` | 每日榜单 HTML/JSON/MD（盘前与午间） |
| `news/` | 新闻抓取结果 |
| `data/` | 公告筛选结果 |
| `站点/` | 汇总站点 index.html（对应线上 https://wm-stock-radar.surge.sh/） |
| `state.json` | 运行状态 |

由 `ops/sync_data_repo.sh` 在每日盘前/午间流水线末尾自动同步。
代码与 skill 在私有仓库 `GRTJAR`。概率与涨幅为模型估计，不构成投资建议。
