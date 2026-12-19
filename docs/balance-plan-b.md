# B 方案：核心塔带队

## 规则

- 重做战役的塔价、等级成长、专精、波次收入和英雄经验，第二、三章的开局与战役血量单独定标。神箭狙击负责单体、首领和精英，连弩负责多目标；主线 W5、W10 首领保底神锤，不靠频繁召唤升五。
- W11、W12 给升五一段清场优势。W13、W14 分别有五名重甲、飞行先锋，沿用部分控抗；不增加怪物总数。重甲与飞行先锋的额外速度为 `1.80× / 2.20×`，血量系数为 `1.50× / 1.89×`。晚到的敌人让破甲、控场和后段对空有用，不靠抬高全局血量堵住强塔。
- 月神仍用五道真伤清群，单目标 `1.45×`、双目标 `1.40×`，保留四目标以上 `1.15×`。月神和凋零都不吃自身光环；队友、英雄及来自其他塔的光环不变。友方来源不再用低上限倒扣已存在的高层破甲。
- 战役中，赏金只在本局首杀奖励一把神锤，击杀总返押金 `1.25×`，逃脱亏掉押金；普通掉落另计。经验魔灵不产锤、不直接延时，英雄满级后至多叠两层，共 `+3%` 全塔伤害。
- 无尽模式不开放赏金大王和经验魔灵，不充能。直入、战役续战和旧档恢复规则一致；已取得的奖励与溢流层数保留。
- 无尽结果仍显示到达波数，称号按最后清场波次结算，与存档口径一致。

## 引擎对照

以下对照使用正式 `Arena` 规则和隔离存档。战役对照开启自动战斗，按策略实际付钱、用锤、合成或召唤，不手动放技能。结果仅代表记录中的阵容、养成和种子。

| 测试 | 结果 |
| --- | --- |
| W10 付费分叉，五种子共 60 局 | 原种子 316 项、留出种子 212 项零失败。密集五级组 W11、W12 都在原倒计时内清场；W13、W14 各至少 15% 小怪过四分之一圈，连弩 `5/5`、狙击 `4/5`。原、留出两组分别通过。 |
| 三塔后续投资 | 只升五或把同一笔 `490G` 分投寒冰、后段塔，随后停投均为 `0/10` 通关；分投组后段塔实际出手。升五后继续补阵，连弩与狙击的混搭各 `5/5`。 |
| 六神话成型后停投 / 补阵 | 同种子配对共 60 局、194 项零失败。均真实合体；停投 `0/30`、补阵 `30/30`，停投局在成型后有 5–12 个安稳波，最晚 W22 出现强制叠波、主线首领加时或消耗庇护。 |
| 月神单塔搭召唤 | 不召、仅赏金、仅魔灵、双召、错峰，各三局合计 `0/15`。前期召唤冲级另跑 15 局，45 项零失败。 |
| 三章常规混搭 | 不召唤时，第一、二章零养成与第三章中养成分别 `5/5`，无卡波；第三章零养成 `0/5`，到达 W30–39。第一章神箭、重炮、剧毒三种核心的混搭各 `3/3`。完整矩阵 103 项零失败。 |
| 战役召唤 | 五种章节养成组合，各测七种召唤策略、每策略五种子：175 局、2,330 项零失败。不召组全部通关。每种各召一次或两次，赏金分别净赚 `83–106G` 或 `218–279G`，不计神锤与魂晶。反复召唤在能稳杀的阵容里仍有收益，但冲级组双召和不召都在 W5 升五。 |
| 无尽召唤（禁用前的历史对照） | 第三章满养从 W41 开始，四种子、七策略共 28 局，400 项零失败。高频仅赏金、双召、错峰共 12 局中 11 局的赏金净收益为负；仅魔灵可提早到 W52 满级，但满级增伤仍封顶。另跑八局有、无冰堡对照。现在 `--audit-optional-endless` 验证反复尝试召唤均被拒绝。 |
| 常规与结算 | `run_all.ps1` 11/11；破甲 220 项、机制 333 项零异常；续战读档纳入首领规则测试 784 项。修正无尽称号后重跑相关六项，全通过；覆盖到达但未清 W65 仍是 S、清完 W65 才是 SS。 |

神话停投逐塔范围如下。成型后的安稳波数不含合体当波；最后清场与到达波次分开。

| 神话 | 成型 | 首次承压 | 最后清场 | 终局 |
| --- | --- | --- | --- | --- |
| 冰霜巨龙栖木 | W9–10 | W20 | W25–30 | W30–33 败 |
| 瘟疫末日巨炮 | W9–10 | W20 | W25–30 | W30–35 败 |
| 月神裁决圣殿 | W8–10 | W20 | W25–30 | W30–33 败 |
| 雷暴神箭祭坛 | W9–10 | W20 | W30 | W33–35 败 |
| 极寒冰爆要塞 | W9–10 | W20 | W30 | W34–35 败 |
| 凋零巫毒祭坛 | W9–10 | W15–22 | W25–30 | W30–35 败 |

## 网页实玩

内置浏览器第一章新档、无词缀。W10 各召一次赏金和魔灵，清场后实付 `490G` 升五，狙击面板 `657 → 893 DPS`，未扣神锤。原阵容清完 W11、W12，W14 后实付 `620G` 合成月神并继续补阵。后段神箭在 W32 累计 `147.2K` 伤害；W38 一度 `28/34`，最后 W39 `34/34` 溢出，场上七座塔，剩 `14,385G`。月神占伤害 `42%`、寒冰 `25%`。这是一局真实败局，不计入定策混搭的通关数。只修改无尽结算称号后重新导出 HTML，复核四个主要文件与新档大厅能加载。

## 复跑

在仓库根目录打开新 PowerShell，使用与项目匹配的 Godot 4.8。以下使用独立临时存档；运行器也会为其各场景创建单独的临时存档。

```powershell
$g = "C:\DevTools\Godot_v4.8.0-stable\Godot_v4.8-stable_win64_console.exe"
$root = Join-Path $env:TEMP ("td_plan_b_" + [guid]::NewGuid().ToString("N"))
$env:APPDATA = Join-Path $root "appdata"
$env:LOCALAPPDATA = Join-Path $root "local"
[void][IO.Directory]::CreateDirectory($env:APPDATA)
[void][IO.Directory]::CreateDirectory($env:LOCALAPPDATA)
& .\tests\run_all.ps1 -GodotExe $g
& $g --headless --path . res://tests/progression_probe.tscn -- --plan-b
& $g --headless --path . res://tests/progression_probe.tscn -- --plan-b --holdout
& $g --headless --path . res://tests/progression_probe.tscn -- --summons
& $g --headless --path . res://tests/combat_sim.tscn -- --audit-fusion-b --full
& $g --headless --path . res://tests/combat_sim.tscn -- --audit-optional-b --full
& $g --headless --path . res://tests/combat_sim.tscn -- --audit-optional
& $g --headless --path . res://tests/combat_sim.tscn -- --audit-optional-endless --full
& $g --headless --path . res://tests/combat_sim.tscn -- --audit-endless
& $g --headless --path . res://tests/combat_sim.tscn -- --full
& $g --headless --path . res://tests/armor_shred_probe.tscn -- --strict
& $g --headless --path . res://tests/balance_diagnostics.tscn -- --strict
& $g --headless --path . res://tests/balance_sim.tscn -- --strict-drift
```

`tests/balance_plan_b.csv` 的 120 行覆盖三章的有效血量、DPS、每波收入；严格对比三项零漂移。它不代替实战。更新时先用 `--write-candidate` 复核差异，再用 `--write-baseline` 更新 B 表；`tests/balance_baseline.csv` 原样保留。
