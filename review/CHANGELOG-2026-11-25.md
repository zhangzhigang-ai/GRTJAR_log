# stock-event-radar 变更记录 · 2026-11-25

## 一、修复

- `scripts/rank.py` 的 `market_regime()` 原使用 `kline("A", "000001")`，实际落到深市平安银行（sz000001），不是上证指数。已改为显式 `sh000001`，并让 `secid()`、`kline_tencent()`、新浪兜底都支持 `sh/sz/bj` 前缀。
- 影响：大盘状态惩罚从此按真实上证指数计算；2026-11-25 上证近 5 日为 −3.1%，此前会被错误地基值覆盖。

## 二、新增

- `scripts/review.py`：每日 15:00 复盘脚本。按盘前/午间分开回填，计算 1 日/3 日/2 周命中率、Brier、EV 偏差、基准超额、分档与事件类型误差画像。
- `SKILL.md` 新增「任务 E：每日 15:00 预测复盘与自校准」及复盘口径、样本闸门、提交规则。
- `references/review_policy.json`：唯一自动影响次日排序的校准闸门，只允许 `prob_cap`、`e_up_mult`、`e_down_mult` 三项。
- `references/review_lessons.md`：最新复盘结论，供下一次推送与人工复核引用。
- `review/YYYY-MM-DD.md/.json`：日报与逐条观测；观测含 entry、actual、benchmark、excess、p_up、ev、features。

## 三、首次复盘结果（2026-11-25）

- 覆盖 7 个预测日（11-17 至 11-25），138 条到期观测。
- 方向命中 19.9%；Brier 0.3068；平均实际 −2.78%；基准 −1.33%；超额 −1.45%。
- 失败最多的事件类型：药品获批 41 条、重大订单/中标 35 条、回购/增持 14 条。
- 结论：不能把“事件是真的”直接等同于“次日会涨”；先修概率与幅度校准，不因 7 天样本重写事件评分。

## 四、校准闸门

当前 `review_policy.json` 已启用：

```json
{
  "enabled": true,
  "prob_cap": 0.70,
  "e_up_mult": 0.95,
  "e_down_mult": 1.0,
  "reason": "Brier 0.3068 > 0.30；概率上限压到 70%，E_up 保守 5%"
}
```

这是保守化，不是把负 EV 改成正 EV；下一交易日的 `rank.py` 会读取该文件。

## 五、限制与待办

- 2 周（10 个交易日）尚无完整到期样本，暂不评估、不宣称胜率。
- 旧版 11-18 JSON 无 `horizons`，只按 3 日档评估。
- 每日复盘继续积累样本；少于 5 个预测日或 30 条到期观测时只记录、不改参数。
- “记得”指 GitHub；目标私有仓库 `zhangzhigang-ai/GRTJAR`，后续每日 15:00 复盘提交到该仓库。
