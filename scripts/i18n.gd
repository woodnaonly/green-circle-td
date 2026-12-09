extends Node

signal lang_changed(new_lang: String)

var lang: String = "zh_cn"
var main_font: FontFile = null

const LANG_ORDER: Array[String] = ["zh_cn", "zh_tw", "en"]

const DICT: Dictionary = {
	"game_title": {"zh_cn": "魔兽争霸 · 绿色循环圈 TD", "zh_tw": "魔獸爭霸 · 綠色循環圈 TD", "en": "Warcraft · Green Circle TD"},
	"version_tag": {"zh_cn": "v14.7.0 手绘木牌绘本界面版", "zh_tw": "v14.7.0 手繪木牌繪本介面版", "en": "v14.7.0 Storybook UI Edition"},
	"shield_next": {"zh_cn": "下一波", "zh_tw": "下一波", "en": "NEXT WAVE"},
	"shield_early_fmt": {"zh_cn": "+%dG (%ds)", "zh_tw": "+%dG (%ds)", "en": "+%dG (%ds)"},
	"shield_spawn_fmt": {"zh_cn": "出怪 (%d)", "zh_tw": "出怪 (%d)", "en": "SPAWN (%d)"},
	"plaque_upgrade": {"zh_cn": "一键升", "zh_tw": "一鍵升", "en": "UPGRADE"},
	"bounty_short": {"zh_cn": "♛赏金", "zh_tw": "♛賞金", "en": "♛BOSS"},
	"bounty_done_short": {"zh_cn": "♛已召", "zh_tw": "♛已召", "en": "♛USED"},
	"auto_wave_short_on": {"zh_cn": "⏩连波", "zh_tw": "⏩連波", "en": "⏩WAVE"},
	"auto_wave_short_off": {"zh_cn": "⏸单波", "zh_tw": "⏸單波", "en": "⏸HOLD"},
	"auto_combat_on": {"zh_cn": "⚔ 自动:开", "zh_tw": "⚔ 自動:開", "en": "⚔ Auto:ON"},
	"auto_combat_off": {"zh_cn": "⚔ 自动:关", "zh_tw": "⚔ 自動:關", "en": "⚔ Auto:OFF"},
	"auto_combat_toast_on": {"zh_cn": "⚔ 已开启：英雄自动索敌平A + 自动释放大招与技能", "zh_tw": "⚔ 已開啟：英雄自動索敵平A + 自動釋放大招與技能", "en": "⚔ Auto-Combat ON: Hero Auto-Chase, Basic Attack & Auto-Skills"},
	"auto_combat_toast_off": {"zh_cn": "⚔ 已切换手动微操（驻守原位平A，手动释放技能）", "zh_tw": "⚔ 已切換手動微操（駐守原位平A，手動釋放技能）", "en": "⚔ Manual Micro Mode (Hold Position & Manual Skills)"},
	"crit_float_fmt": {"zh_cn": "⚡暴击 %d!", "zh_tw": "⚡暴擊 %d!", "en": "⚡CRIT %d!"},
	"zoom_fit_toast": {"zh_cn": "🔍 全景视距 (%d%%) · 支持双指捏合缩放", "zh_tw": "🔍 全景視距 (%d%%) · 支援雙指捏合縮放", "en": "🔍 Full Map (%d%%) · Pinch to Zoom"},
	"zoom_std_toast": {"zh_cn": "🔍 标准视距 (%d%%)", "zh_tw": "🔍 標準視距 (%d%%)", "en": "🔍 Standard Zoom (%d%%)"},
	"zoom_close_toast": {"zh_cn": "🔍 近景微操视距 (%d%%)", "zh_tw": "🔍 近景微操視距 (%d%%)", "en": "🔍 Close-Up Zoom (%d%%)"},
	"lang_btn": {"zh_cn": "◆ 简中", "zh_tw": "◆ 繁中", "en": "◆ EN"},
	"cp_label": {"zh_cn": "统帅战力", "zh_tw": "統帥戰力", "en": "Combat Power"},
	"rec_cp": {"zh_cn": "推荐战力", "zh_tw": "推薦戰力", "en": "Rec. CP"},
	"best_wave": {"zh_cn": "最高波次", "zh_tw": "最高波次", "en": "Best Wave"},
	"start_campaign": {"zh_cn": "⚔ 出征战役", "zh_tw": "⚔ 出征戰役", "en": "⚔ Start Campaign"},
	"resume_battle": {"zh_cn": "▶ 继续战局", "zh_tw": "▶ 繼續戰局", "en": "▶ Resume Run"},
	"direct_endless": {"zh_cn": "❂ 直入无尽", "zh_tw": "❂ 直入無盡", "en": "❂ Direct Endless"},
	"direct_endless_locked": {"zh_cn": "🔒 通关W30解锁无尽", "zh_tw": "🔒 通關W30解鎖無盡", "en": "🔒 Clear W30 for Endless"},
	"goblin_vault": {"zh_cn": "🪙 黄金宝库", "zh_tw": "🪙 黃金寶庫", "en": "🪙 Gold Vault"},
	"gem_workshop": {"zh_cn": "❖ 宝石工坊", "zh_tw": "❖ 寶石工坊", "en": "❖ Gem Forge"},
	"shrine_btn": {"zh_cn": "🏛 统帅神殿", "zh_tw": "🏛 統帥神殿", "en": "🏛 Shrine"},
	"patrol_btn": {"zh_cn": "⏳ 挂机巡逻", "zh_tw": "⏳ 掛機巡邏", "en": "⏳ Idle Patrol"},
	"carnival_btn": {"zh_cn": "✦ 七日签到", "zh_tw": "✦ 七日簽到", "en": "✦ 7-Day Sign"},
	"mutator_btn": {"zh_cn": "☠ 词缀挑战", "zh_tw": "☠ 詞綴挑戰", "en": "☠ Mutators"},
	"ascension_label": {"zh_cn": "苦痛深渊", "zh_tw": "苦痛深淵", "en": "Ascension"},
	"asc_tier_fmt": {"zh_cn": "苦痛 %d 阶 (+%d%%收益)", "zh_tw": "苦痛 %d 階 (+%d%%收益)", "en": "Asc.%d (+%d%% Loot)"},
	"bounty_used_wave": {"zh_cn": "♛ 本波已召", "zh_tw": "♛ 本波已召", "en": "♛ Used/Wave"},
	"bounty_wait_wave": {"zh_cn": "♛ 战时可召", "zh_tw": "♛ 戰時可召", "en": "♛ In-Wave"},
	"vault_score_fmt": {"zh_cn": "🪙 宝库斩获 %dG (拆塔100%%退费)", "zh_tw": "🪙 寶庫斬獲 %dG (拆塔100%%退費)", "en": "🪙 Vault Score %dG (100%% Refund)"},
	"asc_normal": {"zh_cn": "普通难度", "zh_tw": "普通難度", "en": "Normal Mode"},
	"close": {"zh_cn": "关闭", "zh_tw": "關閉", "en": "Close"},
	"confirm": {"zh_cn": "确定", "zh_tw": "確定", "en": "Confirm"},
	"cancel": {"zh_cn": "取消", "zh_tw": "取消", "en": "Cancel"},
	"claim": {"zh_cn": "领取", "zh_tw": "領取", "en": "Claim"},
	"claimed": {"zh_cn": "已领取", "zh_tw": "已領取", "en": "Claimed"},
	"claim_all": {"zh_cn": "✦ 一键全领", "zh_tw": "✦ 一鍵全領", "en": "✦ Claim All"},
	"wave_fmt": {"zh_cn": "第 %d / 30 波", "zh_tw": "第 %d / 30 波", "en": "Wave %d / 30"},
	"wave_endless_fmt": {"zh_cn": "❂ 无尽 W%d", "zh_tw": "❂ 無盡 W%d", "en": "❂ Endless W%d"},
	"vault_timer_fmt": {"zh_cn": "🪙 宝库 %ds", "zh_tw": "🪙 寶庫 %ds", "en": "🪙 Vault %ds"},
	"alive_cap_fmt": {"zh_cn": "☠ 场上 %d / %d", "zh_tw": "☠ 場上 %d / %d", "en": "☠ Alive %d / %d"},
	"next_wave": {"zh_cn": "⚔ 下一波", "zh_tw": "⚔ 下一波", "en": "⚔ Next Wave"},
	"early_wave_fmt": {"zh_cn": "⚔ 提前出波 (+%dG)", "zh_tw": "⚔ 提前出波 (+%dG)", "en": "⚔ Call Wave (+%dG)"},
	"spawning_fmt": {"zh_cn": "⏳ 出怪中 (%d)", "zh_tw": "⏳ 出怪中 (%d)", "en": "⏳ Spawning (%d)"},
	"auto_wave_on": {"zh_cn": "⏩ 连波:开", "zh_tw": "⏩ 連波:開", "en": "⏩ Auto:ON"},
	"auto_wave_off": {"zh_cn": "⏩ 连波:关", "zh_tw": "⏩ 連波:關", "en": "⏩ Auto:OFF"},
	"quick_upgrade": {"zh_cn": "⚡ 一键升", "zh_tw": "⚡ 一鍵升", "en": "⚡ Quick Up"},
	"soul_overdrive": {"zh_cn": "⚡3◈ 圣印超载", "zh_tw": "⚡3◈ 聖印超載", "en": "⚡3◈ Overdrive"},
	"summon_bounty": {"zh_cn": "♛ 赏金首领", "zh_tw": "♛ 賞金首領", "en": "♛ Bounty Boss"},
	"dps_meter": {"zh_cn": "📊 伤害", "zh_tw": "📊 傷害", "en": "📊 DPS"},
	"dps_hero": {"zh_cn": "♛ 统帅英雄", "zh_tw": "♛ 統帥英雄", "en": "♛ Hero"},
	"dps_skills": {"zh_cn": "⚡ 主动技能", "zh_tw": "⚡ 主動技能", "en": "⚡ Skills"},
	"pause_btn": {"zh_cn": "⚙ 菜单", "zh_tw": "⚙ 選單", "en": "⚙ Menu"},
	"skill_blizzard": {"zh_cn": "❄ 暴风雪", "zh_tw": "❄ 暴風雪", "en": "❄ Blizzard"},
	"skill_thunder": {"zh_cn": "⚡ 雷霆一击", "zh_tw": "⚡ 雷霆一擊", "en": "⚡ Thunder"},
	"bullet_time_tip": {"zh_cn": "◎ 拖拽瞄准 · 松手施放", "zh_tw": "◎ 拖拽瞄準 · 鬆手施放", "en": "◎ Drag to Aim · Release to Cast"},
	"holy_ready": {"zh_cn": "🛡 圣光就绪", "zh_tw": "🛡 聖光就緒", "en": "🛡 Grace Ready"},
	"holy_used": {"zh_cn": "🛡 圣光已耗", "zh_tw": "🛡 聖光已耗", "en": "🛡 Grace Used"},
	"holy_triggered": {"zh_cn": "🛡 圣光庇护触发！净化半数敌军并冰封全场 5 秒！", "zh_tw": "🛡 聖光庇護觸發！淨化半數敵軍並冰封全場 5 秒！", "en": "🛡 Holy Redemption! Purged 50% creeps & froze 5s!"},
	"holy_recharged": {"zh_cn": "🛡 圣光庇护已重新充能！", "zh_tw": "🛡 聖光庇護已重新充能！", "en": "🛡 Holy Redemption Recharged!"},
	"build_tower": {"zh_cn": "建造防御塔", "zh_tw": "建造防禦塔", "en": "Build Defense Tower"},
	"tower_inspect_title": {"zh_cn": "防御塔战术详情", "zh_tw": "防禦塔戰術詳情", "en": "Tower Tactical Inspector"},
	"tap_outside_tip": {"zh_cn": "点击卡片直接建造 · 点击空白处关闭", "zh_tw": "點擊卡片直接建造 · 點擊空白處關閉", "en": "Tap card to build · Tap outside to close"},
	"vip_pad_bonus": {"zh_cn": "★黄金高台 (+15%攻速/射程)", "zh_tw": "★黃金高台 (+15%攻速/射程)", "en": "★VIP Highground (+15% SPD/RNG)"},
	"econ_zone_bonus": {"zh_cn": "🪙黄金收益区 (辅助塔+12%赏金)", "zh_tw": "🪙黃金收益區 (輔助塔+12%賞金)", "en": "🪙Golden Zone (Aura +12% Bounty)"},
	"link_preview": {"zh_cn": "⛓可连携", "zh_tw": "⛓可連攜", "en": "⛓Linkable"},
	"role_archer": {"zh_cn": "远程物理 · 高频对空连射", "zh_tw": "遠程物理 · 高頻對空連射", "en": "Ranged Physical · Rapid Anti-Air"},
	"role_frost": {"zh_cn": "冰霜控场 · 减速与冻结", "zh_tw": "冰霜控場 · 減速與凍結", "en": "Cryo Control · Slow & Freeze"},
	"role_poison": {"zh_cn": "持续毒伤 · 破甲与禁疗", "zh_tw": "持續毒傷 · 破甲與禁療", "en": "Venom DoT · Shred & Anti-Heal"},
	"role_cannon": {"zh_cn": "重装火炮 · 范围溅射轰炸", "zh_tw": "重裝火砲 · 範圍濺射轟炸", "en": "Heavy Siege · AoE Splash"},
	"role_lightning": {"zh_cn": "奥术雷霆 · 多目标闪电链", "zh_tw": "奧術雷霆 · 多目標閃電鏈", "en": "Arcane Storm · Chain Lightning"},
	"role_aura": {"zh_cn": "战术辅助 · 周围友塔增幅", "zh_tw": "戰術輔助 · 周圍友塔增幅", "en": "Support Aura · Nearby Tower Buff"},
	"stat_dmg": {"zh_cn": "攻击伤害", "zh_tw": "攻擊傷害", "en": "Damage"},
	"stat_rate": {"zh_cn": "攻击间隔", "zh_tw": "攻擊間隔", "en": "Interval"},
	"stat_range": {"zh_cn": "攻击射程", "zh_tw": "攻擊射程", "en": "Range"},
	"stat_dealt": {"zh_cn": "累计输出", "zh_tw": "累計輸出", "en": "Total DMG"},
	"stat_kills": {"zh_cn": "累计击杀", "zh_tw": "累計擊殺", "en": "Kills"},
	"syn_fuse_fmt": {"zh_cn": "❂ 邻近合体: %s", "zh_tw": "❂ 鄰近合體: %s", "en": "❂ Nearby Fuse: %s"},
	"syn_bond_fmt": {"zh_cn": "✦ 激活羁绊: %s", "zh_tw": "✦ 激活羈絆: %s", "en": "✦ Bond Ready: %s"},
	"recipe_hint_fmt": {"zh_cn": "❂ 神话配方：升至 Lv.5 后可与 275 范围内 Lv.5 [%s] 合体进化", "zh_tw": "❂ 神話配方：升至 Lv.5 後可與 275 範圍內 Lv.5 [%s] 合體進化", "en": "❂ Mythic Recipe: At Lv.5, fuse with nearby Lv.5 [%s]"},
	"max_lv_ready": {"zh_cn": "✓ 已达 Lv.5 满级（可合体神话神塔或在无尽模式突破星级）", "zh_tw": "✓ 已達 Lv.5 滿級（可合體神話神塔或在無盡模式突破星級）", "en": "✓ Max Base Level (Ready for Mythic Fusion or Endless Star Break)"},
	"prio_first": {"zh_cn": "进度最前", "zh_tw": "進度最前", "en": "First"},
	"prio_boss": {"zh_cn": "首领优先", "zh_tw": "首領優先", "en": "Boss First"},
	"prio_strong": {"zh_cn": "血量最高", "zh_tw": "血量最高", "en": "Highest HP"},
	"target_prio_fmt": {"zh_cn": "◎ 索敌策略: %s", "zh_tw": "◎ 索敵策略: %s", "en": "◎ Target: %s"},
	"upgrade_to_fmt": {"zh_cn": "⚡ 升级至 Lv.%d  (%dG)", "zh_tw": "⚡ 升級至 Lv.%d  (%dG)", "en": "⚡ Upgrade to Lv.%d  (%dG)"},
	"upgrade": {"zh_cn": "升级", "zh_tw": "升級", "en": "Upgrade"},
	"hammer_up": {"zh_cn": "⚒ 神铸锤免费直升", "zh_tw": "⚒ 神鑄錘免費直升", "en": "⚒ Free Hammer Upgrade"},
	"star_break": {"zh_cn": "★ 神塔星级突破", "zh_tw": "★ 神塔星級突破", "en": "★ Star Breakthrough"},
	"fuse_mythic": {"zh_cn": "❂ 神话合体", "zh_tw": "❂ 神話合體", "en": "❂ Mythic Fuse"},
	"sell": {"zh_cn": "出售回收", "zh_tw": "出售回收", "en": "Sell Tower"},
	"confirm_sell": {"zh_cn": "⚠ 再次点击确认出售", "zh_tw": "⚠ 再次點擊確認出售", "en": "⚠ Tap Again to Confirm Sell"},
	"ice_sealed_tap": {"zh_cn": "❄点击破冰!", "zh_tw": "❄點擊破冰!", "en": "❄Tap Unfreeze!"},
	"branch_pick_title": {"zh_cn": "选择 Lv.4 专精流派", "zh_tw": "選擇 Lv.4 專精流派", "en": "Choose Lv.4 Specialization"},
	"relic_pick_title": {"zh_cn": "选择统帅圣物 / 深渊赐福", "zh_tw": "選擇統帥聖物 / 深淵賜福", "en": "Choose Commander Relic / Abyss Blessing"},
	"victory_title": {"zh_cn": "🏆 战役凯旋！通关第 30 波", "zh_tw": "🏆 戰役凱旋！通關第 30 波", "en": "🏆 Campaign Victory! Wave 30 Cleared"},
	"defeat_title": {"zh_cn": "☠ 防线崩溃 · 怪物溢出", "zh_tw": "☠ 防線崩潰 · 怪物溢出", "en": "☠ Defense Overrun · Monster Cap Reached"},
	"endless_settle_title": {"zh_cn": "♛ 无尽深渊荣耀结算", "zh_tw": "♛ 無盡深淵榮耀結算", "en": "♛ Endless Abyss Glorious Settlement"},
	"vault_settle_title": {"zh_cn": "🪙 哥布林黄金宝库结算", "zh_tw": "🪙 哥布林黃金寶庫結算", "en": "🪙 Goblin Gold Vault Settlement"},
	"enter_endless": {"zh_cn": "❂ 进入无尽深渊", "zh_tw": "❂ 進入無盡深淵", "en": "❂ Enter Endless Abyss"},
	"back_lobby": {"zh_cn": "🏠 返回大厅", "zh_tw": "🏠 返回大廳", "en": "🏠 Back to Lobby"},
	"retry_battle": {"zh_cn": "↻ 重新挑战", "zh_tw": "↻ 重新挑戰", "en": "↻ Retry"},
	"early_settle": {"zh_cn": "🪙 提前结算", "zh_tw": "🪙 提前結算", "en": "🪙 Settle Now"},
	"resume_game": {"zh_cn": "▶ 继续战斗", "zh_tw": "▶ 繼續戰鬥", "en": "▶ Resume"},
	"save_and_exit": {"zh_cn": "🏠 保存并回大厅", "zh_tw": "🏠 保存並回大廳", "en": "🏠 Save & Exit"},
	"bgm_toggle": {"zh_cn": "♪ 音乐", "zh_tw": "♪ 音樂", "en": "♪ BGM"},
	"sfx_toggle": {"zh_cn": "🔊 音效", "zh_tw": "🔊 音效", "en": "🔊 SFX"},
	"preset_a": {"zh_cn": "套装 A", "zh_tw": "套裝 A", "en": "Preset A"},
	"preset_b": {"zh_cn": "套装 B", "zh_tw": "套裝 B", "en": "Preset B"},
	"auto_equip": {"zh_cn": "⚡ 一键镶嵌", "zh_tw": "⚡ 一鍵鑲嵌", "en": "⚡ Auto Equip"},
	"merge_3": {"zh_cn": "✦ 三合一升品", "zh_tw": "✦ 三合一升品", "en": "✦ 3-in-1 Merge"},
	"reforge_gem": {"zh_cn": "↻ 星尘洗炼 (40★)", "zh_tw": "↻ 星塵洗煉 (40★)", "en": "↻ Reforge (40★)"},
	"open_silver": {"zh_cn": "银箱 ×1", "zh_tw": "銀箱 ×1", "en": "Silver ×1"},
	"open_gold": {"zh_cn": "金箱 ×1", "zh_tw": "金箱 ×1", "en": "Gold ×1"},
	"open_gold_10": {"zh_cn": "金箱十连", "zh_tw": "金箱十連", "en": "Gold ×10"},
	"empty_slot": {"zh_cn": "空槽", "zh_tw": "空槽", "en": "Empty"},
	"locked_slot2": {"zh_cn": "🔒通关第2章", "zh_tw": "🔒通關第2章", "en": "🔒Clear Ch.2"},
	"lock_btn": {"zh_cn": "🔒 锁定", "zh_tw": "🔒 鎖定", "en": "🔒 Lock"},
	"unlock_btn": {"zh_cn": "🔓 解锁", "zh_tw": "🔓 解鎖", "en": "🔓 Unlock"},
	"all_filter": {"zh_cn": "全部", "zh_tw": "全部", "en": "All"},
	"tab_heroes": {"zh_cn": "⚔ 统帅英雄", "zh_tw": "⚔ 統帥英雄", "en": "⚔ Heroes"},
	"tab_talents": {"zh_cn": "❂ 神塔天赋", "zh_tw": "❂ 神塔天賦", "en": "❂ Talents"},
	"tab_codex": {"zh_cn": "❖ 魔物图鉴", "zh_tw": "❖ 魔物圖鑑", "en": "❖ Codex"},
	"tab_ach": {"zh_cn": "🏆 荣耀成就", "zh_tw": "🏆 榮耀成就", "en": "🏆 Achievements"},
	"deploy_hero": {"zh_cn": "✓ 出战中", "zh_tw": "✓ 出戰中", "en": "✓ Deployed"},
	"select_hero": {"zh_cn": "设为统帅", "zh_tw": "設為統帥", "en": "Deploy"},
	"star_up_hero": {"zh_cn": "★ 升星突破", "zh_tw": "★ 升星突破", "en": "★ Star Up"},
	"anom_blood": {"zh_cn": "🩸血月狂潮 (怪速+18% · 赏金+35%)", "zh_tw": "🩸血月狂潮 (怪速+18% · 賞金+35%)", "en": "🩸Blood Moon (+18% Spd · +35% Gold)"},
	"anom_rift": {"zh_cn": "⚡时空裂隙 (技能与神塔攻速+25%)", "zh_tw": "⚡時空裂隙 (技能與神塔攻速+25%)", "en": "⚡Time Rift (+25% Tower & Skill Haste)"},
	"anom_soul": {"zh_cn": "◈灵魂井喷 (击杀灵魂掉率翻倍 · 超载增伤)", "zh_tw": "◈靈魂井噴 (擊殺靈魂掉率翻倍 · 超載增傷)", "en": "◈Soul Surge (2x Soul Gain · Overdrive+)"},
	"rank_c": {"zh_cn": "⚔ 环阵守卫", "zh_tw": "⚔ 環陣守衛", "en": "⚔ Ring Defender"},
	"rank_a": {"zh_cn": "🛡 深渊先锋", "zh_tw": "🛡 深淵先鋒", "en": "🛡 Abyss Vanguard"},
	"rank_s": {"zh_cn": "⚡ 破界统帅", "zh_tw": "⚡ 破界統帥", "en": "⚡ Realm Breaker"},
	"rank_ss": {"zh_cn": "❂ 噬魂领主", "zh_tw": "❂ 噬魂領主", "en": "❂ Soul Devourer"},
	"rank_sss": {"zh_cn": "♛ 永恒神王", "zh_tw": "♛ 永恆神王", "en": "♛ Eternal God-King"},
	"combo_fmt": {"zh_cn": "⚡%d连斩 (+%d%%赏金)", "zh_tw": "⚡%d連斬 (+%d%%賞金)", "en": "⚡%d Combo (+%d%% Gold)"},
	"patrol_desc": {"zh_cn": "离线与在线期间统帅部队持续巡逻环阵，最高累计 12 小时收益", "zh_tw": "離線與在線期間統帥部隊持續巡邏環陣，最高累計 12 小時收益", "en": "Your vanguard patrols the ring up to 12 hours, yielding Souls, Stardust & Gems"}
}

func _ready() -> void:
	_setup_bundled_fonts()

func _setup_bundled_fonts() -> void:
	if ResourceLoader.exists("res://assets/fonts/cjk_font.otf"):
		main_font = load("res://assets/fonts/cjk_font.otf") as FontFile
		if main_font != null:
			var fbs: Array[Font] = []
			if ResourceLoader.exists("res://assets/fonts/symbols_font.ttf"):
				var sf: FontFile = load("res://assets/fonts/symbols_font.ttf") as FontFile
				if sf != null:
					fbs.append(sf)
			if ResourceLoader.exists("res://assets/fonts/dejavu_symbols.ttf"):
				var df: FontFile = load("res://assets/fonts/dejavu_symbols.ttf") as FontFile
				if df != null:
					fbs.append(df)
			main_font.fallbacks = fbs
			main_font.allow_system_fallback = false
			if ThemeDB.get_project_theme() != null:
				ThemeDB.get_project_theme().default_font = main_font
			if ThemeDB.get_default_theme() != null:
				ThemeDB.get_default_theme().default_font = main_font

func t(key: String) -> String:
	if DICT.has(key):
		var entry: Dictionary = DICT[key]
		if entry.has(lang):
			return str(entry[lang])
		if entry.has("zh_cn"):
			return str(entry["zh_cn"])
	return key

func tf(key: String, args: Array) -> String:
	return t(key) % args

func pick(entry: Dictionary, field_base: String) -> String:
	var k_lang: String = field_base + "_" + lang
	if entry.has(k_lang):
		return str(entry[k_lang])
	if lang == "zh_tw" and entry.has(field_base + "_tw"):
		return str(entry[field_base + "_tw"])
	if lang == "en" and entry.has(field_base + "_en"):
		return str(entry[field_base + "_en"])
	if entry.has(field_base):
		return str(entry[field_base])
	return ""

func cycle_lang() -> String:
	var idx: int = LANG_ORDER.find(lang)
	idx = (idx + 1) % LANG_ORDER.size()
	set_lang(LANG_ORDER[idx])
	return lang

func set_lang(new_lang: String) -> void:
	if not LANG_ORDER.has(new_lang):
		new_lang = "zh_cn"
	if lang == new_lang:
		return
	lang = new_lang
	lang_changed.emit(lang)
