extends Node

signal lang_changed(new_lang: String)

var lang: String = "zh_cn"
var main_font: FontFile = null

const LANG_ORDER: Array[String] = ["zh_cn", "zh_tw", "en"]

const DICT: Dictionary = {
	"game_title": {"zh_cn": "翡翠回环", "zh_tw": "翡翠回環", "en": "Emerald Loop TD"},
	"version_tag": {"zh_cn": "Emerald Loop TD · v16.1.0", "zh_tw": "Emerald Loop TD · v16.1.0", "en": "Hand-Painted Loop TD · v16.1.0"},
	"shield_next": {"zh_cn": "下一波", "zh_tw": "下一波", "en": "NEXT WAVE"},
	"shield_boss": {"zh_cn":"清空本波", "zh_tw":"清空本波", "en":"CLEAR WAVE"},
	"ward_title": {"zh_cn":"寒印 1魂\n减速50% · 3秒", "zh_tw":"寒印 1魂\n減速50% · 3秒", "en":"Frost · 1 Soul\nSlow 50% · 3s"},
	"ward_ready": {"zh_cn":"开波扣1魂，选中入口的来敌减速。再点可取消", "zh_tw":"開波扣1魂，選中入口的來敵減速。再點可取消", "en":"1 Soul at wave start. Slows arrivals here. Tap again to cancel."},
	"ward_clear": {"zh_cn":"已撤下寒印，未扣魂", "zh_tw":"已撤下寒印，未扣魂", "en":"Frost ward off. No Soul spent."},
	"ward_cast": {"zh_cn":"寒印 −1魂", "zh_tw":"寒印 −1魂", "en":"Frost −1 Soul"},
	"gate_only": {"zh_cn":"林门","zh_tw":"林門","en":"Grove"},
	"gate_west": {"zh_cn":"西门","zh_tw":"西門","en":"West"},
	"gate_east": {"zh_cn":"东门","zh_tw":"東門","en":"East"},
	"gate_mid": {"zh_cn":"中门","zh_tw":"中門","en":"Mid"},
	"gate_boss": {"zh_cn":"王门","zh_tw":"王門","en":"Boss"},
	"scout_fmt": {"zh_cn":"下波 %d · %d只", "zh_tw":"下波 %d · %d隻", "en":"W%d · %d foes"},
	"scout_traits": {"zh_cn":"飞行%d  精英%d", "zh_tw":"飛行%d  精英%d", "en":"Air %d  Elite %d"},
	"shield_early_fmt": {"zh_cn": "+%dG (%ds)", "zh_tw": "+%dG (%ds)", "en": "+%dG (%ds)"},
	"shield_spawn_fmt": {"zh_cn": "出怪 (%d)", "zh_tw": "出怪 (%d)", "en": "SPAWN (%d)"},
	"quick_path": {"zh_cn":"选专精", "zh_tw":"選專精", "en":"CHOOSE"},
	"quick_change": {"zh_cn":"升级目标变更，请确认后再点", "zh_tw":"升級目標變更，請確認後再點", "en":"Upgrade changed. Check the new price and tap again."},
	"plaque_upgrade": {"zh_cn": "一键升", "zh_tw": "一鍵升", "en": "UPGRADE"},
	"bounty_short": {"zh_cn": "♛赏金", "zh_tw": "♛賞金", "en": "♛BOSS"},
	"bounty_done_short": {"zh_cn": "♛已召", "zh_tw": "♛已召", "en": "♛USED"},
	"xp_boss_short": {"zh_cn": "★经验", "zh_tw": "★經驗", "en": "★XP"},
	"xp_boss_done_short": {"zh_cn": "★已召", "zh_tw": "★已召", "en": "★USED"},
	"xp_boss_summon_toast": {"zh_cn": "★ 星辉经验魔灵降临！击倒可获大量英雄经验", "zh_tw": "★ 星輝經驗魔靈降臨！擊倒可獲大量英雄經驗", "en": "★ Arcane XP Sage summoned! Defeat for massive Hero XP"},
	"xp_boss_max_bonus": {"zh_cn": "★满级溢流 +110G +1◈ +3.5%全塔伤", "zh_tw": "★滿級溢流 +110G +1◈ +3.5%全塔傷", "en": "★MAX XP +110G +1◈ +3.5% DMG"},
	"hero_aura_hud_fmt": {"zh_cn": "⚔ 统帅光环 +%d%%伤 +%d%%速", "zh_tw": "⚔ 統帥光環 +%d%%傷 +%d%%速", "en": "⚔ Aura +%d%% DMG +%d%% SPD"},
	"xp_overload_hud_fmt": {"zh_cn": "★ 溢流 ×%d (+%d%%伤)", "zh_tw": "★ 溢流 ×%d (+%d%%傷)", "en": "★ Overload ×%d (+%d%% DMG)"},
	"auto_wave_short_on": {"zh_cn": "⏩连波", "zh_tw": "⏩連波", "en": "⏩WAVE"},
	"auto_wave_short_off": {"zh_cn": "⏸单波", "zh_tw": "⏸單波", "en": "⏸HOLD"},
	"auto_combat_on": {"zh_cn": "⚔ 自动:开", "zh_tw": "⚔ 自動:開", "en": "⚔ Auto:ON"},
	"auto_combat_off": {"zh_cn": "⚔ 自动:关", "zh_tw": "⚔ 自動:關", "en": "⚔ Auto:OFF"},
	"auto_combat_toast_on": {"zh_cn": "⚔ 已开启：英雄自动索敌平A + 自动释放大招与技能", "zh_tw": "⚔ 已開啟：英雄自動索敵平A + 自動釋放大招與技能", "en": "⚔ Auto-Combat ON: Hero Auto-Chase, Basic Attack & Auto-Skills"},
	"auto_combat_toast_off": {"zh_cn": "⚔ 已切换手动微操（驻守原位平A，手动释放技能）", "zh_tw": "⚔ 已切換手動微操（駐守原位平A，手動釋放技能）", "en": "⚔ Manual Micro Mode (Hold Position & Manual Skills)"},
	"crit_float_fmt": {"zh_cn": "⚡暴击 %d!", "zh_tw": "⚡暴擊 %d!", "en": "⚡CRIT %d!"},
	"field_fx_level": {"zh_cn": "场景特效：%s", "zh_tw": "場景特效：%s", "en": "Scenery FX: %s"},
	"field_fx_off": {"zh_cn": "关闭", "zh_tw": "關閉", "en": "Off"},
	"field_fx_light": {"zh_cn": "轻量", "zh_tw": "輕量", "en": "Light"},
	"field_fx_high": {"zh_cn": "完整", "zh_tw": "完整", "en": "Full"},
	"field_fx_hint": {"zh_cn": "调整地形氛围，不改变技能范围和战斗提示。", "zh_tw": "調整地形氛圍，不改變技能範圍和戰鬥提示。", "en": "Changes scenery only. Attacks and warnings stay readable."},
	"zoom_camera_controls": {"zh_cn": "点击切换远近。拖动地图平移，双指或滚轮缩放。", "zh_tw": "點擊切換遠近。拖動地圖平移，雙指或滾輪縮放。", "en": "Cycle zoom. Drag to pan, pinch or scroll to zoom."},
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
	"shrine_btn": {"zh_cn": "♛ 统帅神殿", "zh_tw": "♛ 統帥神殿", "en": "♛ Shrine"},
	"patrol_btn": {"zh_cn": "⏳ 挂机巡逻", "zh_tw": "⏳ 掛機巡邏", "en": "⏳ Idle Patrol"},
	"carnival_btn": {"zh_cn": "✦ 七日签到", "zh_tw": "✦ 七日簽到", "en": "✦ 7-Day Sign"},
	"mutator_btn": {"zh_cn": "☠ 词缀挑战", "zh_tw": "☠ 詞綴挑戰", "en": "☠ Mutators"},
	"vault_short": {"zh_cn": "宝库", "zh_tw": "寶庫", "en": "Vault"},
	"affix_short": {"zh_cn": "词缀", "zh_tw": "詞綴", "en": "Affix"},
	"dock_forge": {"zh_cn": "工坊", "zh_tw": "工坊", "en": "Forge"},
	"dock_shrine": {"zh_cn": "神殿", "zh_tw": "神殿", "en": "Shrine"},
	"dock_patrol": {"zh_cn": "巡逻", "zh_tw": "巡邏", "en": "Patrol"},
	"dock_signin": {"zh_cn": "签到", "zh_tw": "簽到", "en": "7-Day"},
	"lobby_future_realm": {"zh_cn": "新大陆 · 敬请期待", "zh_tw": "新大陸 · 敬請期待", "en": "New Realm Soon"},
	"lobby_locked_tip": {"zh_cn": "通关上一章解锁", "zh_tw": "通關上一章解鎖", "en": "Clear prev. chapter"},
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
	"claim_all": {"zh_cn": "✦ 一键领取全部", "zh_tw": "✦ 一鍵領取全部", "en": "✦ Claim All"},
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
	"pause_btn": {"zh_cn": "⚙ 统帅战术营帐", "zh_tw": "⚙ 統帥戰術營帳", "en": "⚙ Field Tent"},
	"skill_blizzard": {"zh_cn": "❄ 暴风雪", "zh_tw": "❄ 暴風雪", "en": "❄ Blizzard"},
	"skill_thunder": {"zh_cn": "⚡ 雷霆一击", "zh_tw": "⚡ 雷霆一擊", "en": "⚡ Thunder"},
	"skill_empty": {"zh_cn": "无目标", "zh_tw": "無目標", "en": "No target"},
	"skill_ready": {"zh_cn": "就绪", "zh_tw": "就緒", "en": "Ready"},
	"skill_wait_blizzard": {"zh_cn": "等敌人出现后再放暴风雪", "zh_tw": "等敵人出現後再放暴風雪", "en": "Blizzard needs an enemy."},
	"skill_wait_thunder": {"zh_cn": "雷霆一击需要敌人或被冰封的塔", "zh_tw": "雷霆一擊需要敵人或被冰封的塔", "en": "Thunder needs an enemy or a frozen tower."},
	"skill_miss": {"zh_cn": "圈内无目标，技能不进入冷却", "zh_tw": "圈內無目標，技能不進入冷卻", "en": "No target in range · No cooldown"},
	"skill_foes": {"zh_cn": "范围内敌人 ×%d", "zh_tw": "範圍內敵人 ×%d", "en": "Enemies in range ×%d"},
	"skill_seals": {"zh_cn": "冰封塔 ×%d", "zh_tw": "冰封塔 ×%d", "en": "Frozen towers ×%d"},
	"skill_hits": {"zh_cn": "命中 ×%d", "zh_tw": "命中 ×%d", "en": "Hits ×%d"},
	"skill_thaws": {"zh_cn": "破冰 ×%d", "zh_tw": "破冰 ×%d", "en": "Thawed ×%d"},
	"bullet_time_tip": {"zh_cn": "轻点自动选敌 · 拖动瞄准 · 拉回底栏取消", "zh_tw": "輕點自動選敵 · 拖動瞄準 · 拉回底欄取消", "en": "Tap: auto · Drag: aim · Back to dock: cancel"},
	"skill_cancel_hint": {"zh_cn": "松手取消 · 拖回战场继续瞄准", "zh_tw": "鬆手取消 · 拖回戰場繼續瞄準", "en": "Release to cancel · Drag to the map to aim"},
	"skill_canceled": {"zh_cn": "已收招 · 技能保留", "zh_tw": "已收招 · 技能保留", "en": "Cast canceled · No cooldown"},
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
	"prio_weak": {"zh_cn": "残血优先", "zh_tw": "殘血優先", "en": "Lowest HP"},
	"prio_air": {"zh_cn": "对空优先", "zh_tw": "對空優先", "en": "Air First"},
	"prio_wait": {"zh_cn": "等待敌人进入射程", "zh_tw": "等待敵人進入射程", "en": "Waiting for enemies"},
	"prio_ground": {"zh_cn": "只打地面目标", "zh_tw": "只打地面目標", "en": "Ground only"},
	"target_prio_fmt": {"zh_cn": "当前目标：%s", "zh_tw": "當前目標：%s", "en": "Target: %s"},
	"upgrade_to_fmt": {"zh_cn": "⚡ 升级至 Lv.%d  (%dG)", "zh_tw": "⚡ 升級至 Lv.%d  (%dG)", "en": "⚡ Upgrade to Lv.%d  (%dG)"},
	"upgrade": {"zh_cn": "升级", "zh_tw": "升級", "en": "Upgrade"},
	"hammer_up": {"zh_cn": "⚒ 神铸锤免费直升", "zh_tw": "⚒ 神鑄錘免費直升", "en": "⚒ Free Hammer Upgrade"},
	"star_break": {"zh_cn": "★ 神塔星级突破", "zh_tw": "★ 神塔星級突破", "en": "★ Star Breakthrough"},
	"fuse_mythic": {"zh_cn": "❂ 神话合体", "zh_tw": "❂ 神話合體", "en": "❂ Mythic Fuse"},
	"sell": {"zh_cn": "出售回收", "zh_tw": "出售回收", "en": "Sell Tower"},
	"confirm_sell": {"zh_cn": "⚠ 再次点击确认出售", "zh_tw": "⚠ 再次點擊確認出售", "en": "⚠ Tap Again to Confirm Sell"},
	"ice_sealed_tap": {"zh_cn": "❄点击破冰!", "zh_tw": "❄點擊破冰!", "en": "❄Tap Unfreeze!"},
	"branch_pick_title": {"zh_cn": "选择 Lv.4 专精流派", "zh_tw": "選擇 Lv.4 專精流派", "en": "Choose Lv.4 Specialization"},
	"relic_pick_title": {"zh_cn": "✦ 远古圣物奇遇 · 三选一赐福", "zh_tw": "✦ 遠古聖物奇遇 · 三選一賜福", "en": "✦ Relic Encounter · Choose One Tome"},
	"victory_title": {"zh_cn": "♛ 战役凯旋！通关第 30 波", "zh_tw": "♛ 戰役凱旋！通關第 30 波", "en": "♛ Campaign Victory! Wave 30 Cleared"},
	"defeat_title": {"zh_cn": "☠ 防线崩溃 · 魔物溢出", "zh_tw": "☠ 防線崩潰 · 魔物溢出", "en": "☠ Defense Overrun · Monster Cap Reached"},
	"endless_settle_title": {"zh_cn": "♛ 无尽深渊荣耀结算", "zh_tw": "♛ 無盡深淵榮耀結算", "en": "♛ Endless Abyss Glorious Settlement"},
	"vault_settle_title": {"zh_cn": "🪙 哥布林黄金宝库结算", "zh_tw": "🪙 哥布林黃金寶庫結算", "en": "🪙 Goblin Gold Vault Settlement"},
	"enter_endless": {"zh_cn": "❂ 直入无尽深渊", "zh_tw": "❂ 直入無盡深淵", "en": "❂ Enter Endless Abyss"},
	"back_lobby": {"zh_cn": "✦ 返回大厅", "zh_tw": "✦ 返回大廳", "en": "✦ Return to Camp"},
	"back_lobby_win": {"zh_cn": "♛ 凯旋回营", "zh_tw": "♛ 凱旋回營", "en": "♛ Triumph Return"},
	"retry_battle": {"zh_cn": "⚔ 重整旗鼓", "zh_tw": "⚔ 重整旗鼓", "en": "⚔ Rally & Retry"},
	"early_settle": {"zh_cn": "🪙 提前结算", "zh_tw": "🪙 提前結算", "en": "🪙 Settle Now"},
	"resume_game": {"zh_cn": "▶ 继续作战", "zh_tw": "▶ 繼續作戰", "en": "▶ Resume Battle"},
	"retreat_retry": {"zh_cn": "撤回大厅 · 从第%d波重试", "zh_tw": "撤回大廳 · 從第%d波重試", "en": "Retreat · Retry W%d"},
	"vault_abandon": {"zh_cn": "放弃金库 · 不保存", "zh_tw": "放棄金庫 · 不儲存", "en": "Leave Vault · No Save"},
	"save_and_exit": {"zh_cn": "✦ 保存并撤回大厅", "zh_tw": "✦ 保存並撤回大廳", "en": "✦ Save & Retreat"},
	"bgm_toggle": {"zh_cn": "♪ 背景音乐", "zh_tw": "♪ 背景音樂", "en": "♪ Music"},
	"sfx_toggle": {"zh_cn": "⚡ 战斗音效", "zh_tw": "⚡ 戰鬥音效", "en": "⚡ Sound FX"},
	"preset_a": {"zh_cn": "预设 A", "zh_tw": "預設 A", "en": "Preset A"},
	"preset_b": {"zh_cn": "预设 B", "zh_tw": "預設 B", "en": "Preset B"},
	"auto_equip": {"zh_cn": "⚡ 一键镶嵌", "zh_tw": "⚡ 一鍵鑲嵌", "en": "⚡ Auto Equip"},
	"merge_3": {"zh_cn": "✦ 三合一升阶", "zh_tw": "✦ 三合一升階", "en": "✦ 3-in-1 Merge"},
	"reforge_gem": {"zh_cn": "★40 星尘洗练", "zh_tw": "★40 星塵洗煉", "en": "★40 Reforge"},
	"open_silver": {"zh_cn": "银箱 ×1", "zh_tw": "銀箱 ×1", "en": "Silver ×1"},
	"open_gold": {"zh_cn": "金箱 ×1", "zh_tw": "金箱 ×1", "en": "Gold ×1"},
	"open_gold_10": {"zh_cn": "十连金箱", "zh_tw": "十連金箱", "en": "Gold ×10"},
	"empty_slot": {"zh_cn": "空槽", "zh_tw": "空槽", "en": "Empty"},
	"locked_slot2": {"zh_cn": "🔒通关第2章", "zh_tw": "🔒通關第2章", "en": "🔒Clear Ch.2"},
	"lock_btn": {"zh_cn": "🔒 锁定", "zh_tw": "🔒 鎖定", "en": "🔒 Lock"},
	"unlock_btn": {"zh_cn": "✦ 解锁", "zh_tw": "✦ 解鎖", "en": "✦ Unlock"},
	"all_filter": {"zh_cn": "全部", "zh_tw": "全部", "en": "All"},
	"tab_heroes": {"zh_cn": "⚔ 英雄殿堂", "zh_tw": "⚔ 英雄殿堂", "en": "⚔ Hero Hall"},
	"tab_talents": {"zh_cn": "⚒ 战争科技", "zh_tw": "⚒ 戰爭科技", "en": "⚒ War Tech"},
	"tab_codex": {"zh_cn": "♛ 魔物图鉴", "zh_tw": "♛ 魔物圖鑑", "en": "♛ Bestiary"},
	"tab_ach": {"zh_cn": "★ 荣耀勋章", "zh_tw": "★ 榮耀勳章", "en": "★ Hall of Honor"},
	"deploy_hero": {"zh_cn": "✓ 出战中", "zh_tw": "✓ 出戰中", "en": "✓ Deployed"},
	"select_hero": {"zh_cn": "⚔ 出战", "zh_tw": "⚔ 出戰", "en": "⚔ Deploy"},
	"star_up_hero": {"zh_cn": "★ 升星", "zh_tw": "★ 升星", "en": "★ Star Up"},
	"anom_blood": {"zh_cn": "❂血月狂潮 (怪速+18% · 赏金+35%)", "zh_tw": "❂血月狂潮 (怪速+18% · 賞金+35%)", "en": "❂Blood Moon (+18% Spd · +35% Gold)"},
	"anom_rift": {"zh_cn": "⚡时空裂隙 (技能与神塔攻速+25%)", "zh_tw": "⚡時空裂隙 (技能與神塔攻速+25%)", "en": "⚡Time Rift (+25% Tower & Skill Haste)"},
	"anom_soul": {"zh_cn": "◈灵魂井喷 (击杀灵魂掉率翻倍 · 超载增伤)", "zh_tw": "◈靈魂井噴 (擊殺靈魂掉率翻倍 · 超載增傷)", "en": "◈Soul Surge (2x Soul Gain · Overdrive+)"},
	"rank_c": {"zh_cn": "⚔ 环阵守卫", "zh_tw": "⚔ 環陣守衛", "en": "⚔ Ring Defender"},
	"rank_a": {"zh_cn": "🛡 深渊先锋", "zh_tw": "🛡 深淵先鋒", "en": "🛡 Abyss Vanguard"},
	"rank_s": {"zh_cn": "⚡ 破界统帅", "zh_tw": "⚡ 破界統帥", "en": "⚡ Realm Breaker"},
	"rank_ss": {"zh_cn": "❂ 噬魂领主", "zh_tw": "❂ 噬魂領主", "en": "❂ Soul Devourer"},
	"rank_sss": {"zh_cn": "♛ 永恒环神", "zh_tw": "♛ 永恆環神", "en": "♛ Eternal Ring-God"},
	"combo_fmt": {"zh_cn": "⚡%d连斩 (+%d%%赏金)", "zh_tw": "⚡%d連斬 (+%d%%賞金)", "en": "⚡%d Combo (+%d%% Gold)"},
	"patrol_desc": {"zh_cn": "离线与在线期间统帅部队持续巡逻环阵，最高累计 12 小时收益", "zh_tw": "離線與在線期間統帥部隊持續巡邏環陣，最高累計 12 小時收益", "en": "Your vanguard patrols the ring up to 12 hours, yielding Souls, Stardust & Gems"},

	# Secondary Pages v15 Storybook UI Keys
	"short_archer": {"zh_cn": "神箭", "zh_tw": "神箭", "en": "Archer"},
	"short_frost": {"zh_cn": "寒冰", "zh_tw": "寒冰", "en": "Frost"},
	"short_poison": {"zh_cn": "剧毒", "zh_tw": "劇毒", "en": "Poison"},
	"short_cannon": {"zh_cn": "重炮", "zh_tw": "重砲", "en": "Cannon"},
	"short_lightning": {"zh_cn": "雷霆", "zh_tw": "雷霆", "en": "Storm"},
	"short_aura": {"zh_cn": "战鼓", "zh_tw": "戰鼓", "en": "Aura"},
	"gem_equipped_tag": {"zh_cn": "已镶嵌", "zh_tw": "已鑲嵌", "en": "Socketed"},
	"unequip_btn": {"zh_cn": "卸下", "zh_tw": "卸下", "en": "Unequip"},
	"forge_select_tip": {"zh_cn": "点击任意宝石卡片快速镶嵌，或置于星辉铁砧锁定与洗练", "zh_tw": "點擊任意寶石卡片快速鑲嵌，或置於星輝鐵砧鎖定與洗煉", "en": "Tap any gem card to socket, or place on the Starlight Anvil to reforge"},
	"gem_vault_empty": {"zh_cn": "当前筛选暂无宝石 · 开启左下方秘宝箱获取！", "zh_tw": "當前篩選暫無寶石 · 開啟左下方秘寶箱獲取！", "en": "No gems in this filter · Open chests on the left to forge gems!"},
	"forge_anvil_title": {"zh_cn": "⚒ 矮人星辉洗练砧", "zh_tw": "⚒ 矮人星輝洗煉砧", "en": "⚒ Dwarven Starlight Anvil"},
	"merge_toast_fmt": {"zh_cn": "✦ 三合一升阶完成！合成了 %d 颗高阶宝石", "zh_tw": "✦ 三合一升階完成！合成了 %d 顆高階寶石", "en": "✦ Forged %d higher-tier gems via 3-in-1 Merge!"},
	"merge_none_toast": {"zh_cn": "暂无可合成宝石（需3颗同塔同品且未镶嵌/未锁定）", "zh_tw": "暫無可合成寶石（需3顆同塔同品且未鑲嵌/未鎖定）", "en": "Need 3 unequipped, unlocked gems of same tower & rarity"},
	"gacha_reveal_title": {"zh_cn": "✦ 秘宝开启 ✦", "zh_tw": "✦ 秘寶開啟 ✦", "en": "✦ Royal Treasure Reveal ✦"},
	"gacha_collect": {"zh_cn": "✓ 收入囊中", "zh_tw": "✓ 收入囊中", "en": "✓ Collect All"},
	"gacha_again_10": {"zh_cn": "✦ 继续十连", "zh_tw": "✦ 繼續十連", "en": "✦ Pull ×10 Again"},
	"gacha_again_1": {"zh_cn": "再开一箱", "zh_tw": "再開一箱", "en": "Open ×1 Again"},
	"deploy_stamp": {"zh_cn": "出战中", "zh_tw": "出戰中", "en": "ACTIVE"},
	"hero_max_star": {"zh_cn": "★ 已满星", "zh_tw": "★ 已滿星", "en": "★ Max Star"},
	"hero_stat_atk": {"zh_cn": "攻击威力", "zh_tw": "攻擊威力", "en": "Attack DMG"},
	"hero_stat_spd": {"zh_cn": "攻击攻速", "zh_tw": "攻擊攻速", "en": "Attack SPD"},
	"hero_stat_rng": {"zh_cn": "索敌射程", "zh_tw": "索敵射程", "en": "Attack RNG"},
	"ult_desc_blademaster": {"zh_cn": "化作狂暴剑刃旋风横扫周围敌群，造成多段高频范围斩击", "zh_tw": "化作狂暴劍刃旋風橫掃周圍敵群，造成多段高頻範圍斬擊", "en": "Spins into a fierce Bladestorm dealing rapid AoE slashes"},
	"ult_desc_archmage": {"zh_cn": "召唤毁灭奥术流星雨轰炸密集怪群，辉煌光环缩减技能冷却", "zh_tw": "召喚毀滅奧術流星雨轟炸密集怪群，輝煌光環縮減技能冷卻", "en": "Calls arcane meteors on dense packs while hasting skill cooldowns"},
	"ult_desc_shadow_hunter": {"zh_cn": "布下剧毒蛇棒图腾阵持续集火，妖术破甲令首领承受额外重创", "zh_tw": "布下劇毒蛇棒圖騰陣持續集火，妖術破甲令首領承受額外重創", "en": "Deploys Serpent Wards for sustained fire & Hex boss vulnerability"},
	"talent_research_fmt": {"zh_cn": "⚒ 研习升级 (%d◈)", "zh_tw": "⚒ 研習升級 (%d◈)", "en": "⚒ Research (%d◈)"},
	"talent_maxed": {"zh_cn": "已满级", "zh_tw": "已滿級", "en": "MAXED"},
	"codex_hp": {"zh_cn": "生命 HP", "zh_tw": "生命 HP", "en": "HP"},
	"codex_spd": {"zh_cn": "移速 SPD", "zh_tw": "移速 SPD", "en": "SPEED"},
	"codex_arm": {"zh_cn": "护甲 ARM", "zh_tw": "護甲 ARM", "en": "ARMOR"},
	"codex_gold": {"zh_cn": "赏金 GOLD", "zh_tw": "賞金 GOLD", "en": "BOUNTY"},
	"trait_boss": {"zh_cn": "♛ 首领", "zh_tw": "♛ 首領", "en": "♛ Boss"},
	"trait_bounty": {"zh_cn": "🪙 赏金王", "zh_tw": "🪙 賞金王", "en": "🪙 Bounty"},
	"trait_xp_boss": {"zh_cn": "★ 经验首领", "zh_tw": "★ 經驗首領", "en": "★ Hero XP"},
	"trait_flying": {"zh_cn": "❄ 飞行", "zh_tw": "❄ 飛行", "en": "❄ Flying"},
	"trait_regen": {"zh_cn": "✦ 高速再生", "zh_tw": "✦ 高速再生", "en": "✦ Regen"},
	"trait_evasion": {"zh_cn": "◎ 闪避幻影", "zh_tw": "◎ 閃避幻影", "en": "◎ Evasion"},
	"trait_iceseal": {"zh_cn": "❄ 冰封塔咒", "zh_tw": "❄ 冰封塔咒", "en": "❄ Ice Seal"},
	"trait_ground": {"zh_cn": "⚔ 先锋魔物", "zh_tw": "⚔ 先鋒魔物", "en": "⚔ Ground"},
	"codex_counter_hdr": {"zh_cn": "⚔ 战术克制指南", "zh_tw": "⚔ 戰術克制指南", "en": "⚔ Tactical Counter"},
	"codex_unseen_title": {"zh_cn": "未知魔物档案", "zh_tw": "未知魔物檔案", "en": "Undiscovered Fiend"},
	"codex_unseen_hint": {"zh_cn": "在战役或无尽深渊中遭遇该魔物后，即可解锁完整属性与悬赏奖励。", "zh_tw": "在戰役或無盡深淵中遭遇該魔物後，即可解鎖完整屬性與懸賞獎勵。", "en": "Encounter this monster in battle to unlock its tactical dossier & bounty."},
	"codex_claim_single": {"zh_cn": "领取悬赏 (+15◈ +25★)", "zh_tw": "領取懸賞 (+15◈ +25★)", "en": "Claim (+15◈ +25★)"},
	"codex_claimed_single": {"zh_cn": "✓ 悬赏已领", "zh_tw": "✓ 懸賞已領", "en": "✓ Claimed"},
	"codex_locked_btn": {"zh_cn": "🔒 尚未遭遇", "zh_tw": "🔒 尚未遭遇", "en": "🔒 Locked"},
	"codex_hint_ghoul": {"zh_cn": "成群涌入的轻甲食尸鬼，使用重炮溅射或疾风连弩可瞬间清场。", "zh_tw": "成群湧入的輕甲食屍鬼，使用重砲濺射或疾風連弩可瞬間清場。", "en": "Swarming light-armor ghouls; clear packs fast with Cannon splash or Multishot."},
	"codex_hint_grunt": {"zh_cn": "皮糙肉厚的兽人前锋，搭配寒冰减速与火炮破甲稳步压制。", "zh_tw": "皮糙肉厚的獸人前鋒，搭配寒冰減速與火砲破甲穩步壓制。", "en": "Sturdy Orc frontline; combine Frost slow with Siege Cannon armor crush."},
	"codex_hint_troll": {"zh_cn": "拥有持续回血能力，建造剧毒塔施加禁疗可彻底瓦解其再生。", "zh_tw": "擁有持續回血能力，建造劇毒塔施加禁療可徹底瓦解其再生。", "en": "Regenerates HP rapidly; Poison Tower anti-heal shuts down its recovery."},
	"codex_hint_gargoyle": {"zh_cn": "高速掠空的飞行魔物，优先在黄金高台部署神箭塔与雷霆塔拦截。", "zh_tw": "高速掠空的飛行魔物，優先在黃金高台部署神箭塔與雷霆塔攔截。", "en": "Fast flying gargoyles; prioritize Archer & Lightning towers on VIP pads."},
	"codex_hint_knight": {"zh_cn": "身披重甲的死亡骑士，鹰眼狙击破甲与奥术雷霆链对其最为致命。", "zh_tw": "身披重甲的死亡騎士，鷹眼狙擊破甲與奧術雷霆鏈對其最為致命。", "en": "Heavily armored Death Knight; counter with Deadeye armor pierce & Lightning."},
	"codex_hint_shade": {"zh_cn": "具备暗影闪避的高速怨灵，利用冰环冻结与高频闪电链密集打击。", "zh_tw": "具備暗影閃避的高速怨靈，利用冰環凍結與高頻閃電鏈密集打擊。", "en": "Evasive fast shade; lock it down with Glacial freeze and rapid chain arcs."},
	"codex_hint_abomination": {"zh_cn": "高血量自愈憎恶巨怪，腐化蚀骨叠毒禁疗配合重炮眩晕可轻松击溃。", "zh_tw": "高血量自癒憎惡巨怪，腐化蝕骨疊毒禁療配合重砲眩暈可輕鬆擊潰。", "en": "Massive regenerating brute; stack Corrosive Venom anti-heal and Cannon stuns."},
	"codex_hint_goblin_bounty": {"zh_cn": "携带巨额黄金的赏金首领，开启圣印超载并集火大招抢在脱逃前斩杀！", "zh_tw": "攜帶巨額黃金的賞金首領，開啟聖印超載並集火大招搶在脫逃前斬殺！", "en": "Rich Bounty King; trigger Soul Overdrive & Hero Ultimate to burst him down!"},
	"codex_hint_infernal": {"zh_cn": "烈焰重甲首领，提前将主力塔索敌设为首领优先，用碎冰魔枪重创。", "zh_tw": "烈焰重甲首領，提前將主力塔索敵設為首領優先，用碎冰魔槍重創。", "en": "Armored Infernal boss; set towers to Boss First and burst with Shatter Lance."},
	"codex_hint_abom_boss": {"zh_cn": "每秒高额回血的瘟疫暴君，必须保持剧毒禁疗不断档才能将其讨伐！", "zh_tw": "每秒高額回血的瘟疫暴君，必須保持劇毒禁療不斷檔才能將其討伐！", "en": "Extreme HP regen tyrant; maintain constant Poison anti-heal to defeat it!"},
	"codex_hint_frost_wyrm": {"zh_cn": "翱翔天际的冰霜骨龙王，合体雷暴神箭祭坛或月神圣殿实施对空制裁！", "zh_tw": "翱翔天際的冰霜骨龍王，合體雷暴神箭祭壇或月神聖殿實施對空制裁！", "en": "Flying Frost Wyrm boss; fuse Tempest Shrine or Lunar Temple for supreme anti-air!"},
	"codex_hint_xp_sage": {"zh_cn": "主动召唤的秘法经验智者，击杀可提供巨额英雄经验与满级全塔溢流增伤！", "zh_tw": "主動召喚的秘法經驗智者，擊殺可提供巨額英雄經驗與滿級全塔溢流增傷！", "en": "Summonable Arcane XP Sage — defeat it for huge Hero XP and max-level tower Overload damage!"},
	"codex_hint_lich_lord": {"zh_cn": "终极巫妖之王会冰封防御塔：咏唱预警时丢雷霆可打断延后，被冰封后可点塔或丢雷霆破冰！", "zh_tw": "終極巫妖之王會冰封防禦塔：詠唱預警時丟雷霆可打斷延後，被冰封後可點塔或丟雷霆破冰！", "en": "Casts Ice Seal on towers: drop Thunder during cast windup to delay it, or tap/Thunder frozen pads to thaw!"},
	"boss_cast_warn_fmt": {"zh_cn": "⚡ 咏唱 %.1fs", "zh_tw": "⚡ 詠唱 %.1fs", "en": "⚡ CAST %.1fs"},
	"boss_delay_callout": {"zh_cn": "⚡打断!", "zh_tw": "⚡打斷!", "en": "⚡DELAY!"},
	"stat_dps": {"zh_cn": "秒伤 DPS", "zh_tw": "秒傷 DPS", "en": "DPS"},
	"stat_pen": {"zh_cn": "护甲穿透", "zh_tw": "護甲穿透", "en": "Armor Pen"},
	"stat_crit": {"zh_cn": "暴击率", "zh_tw": "暴擊率", "en": "Crit"},
	"patrol_banner_caption": {"zh_cn": "✦ 巡逻营地 · 离线自动清剿魔物", "zh_tw": "✦ 巡邏營地 · 離線自動清剿魔物", "en": "✦ Ranger Outpost · Automated Monster Patrol"},
	"patrol_time_title": {"zh_cn": "沙漏累计巡逻", "zh_tw": "沙漏累計巡邏", "en": "Hourglass Patrol"},
	"patrol_rate_tip": {"zh_cn": "满15分钟额外掉落随机宝石 · 满25分钟加赠银钥匙", "zh_tw": "滿15分鐘額外掉落隨機寶石 · 滿25分鐘加贈銀鑰匙", "en": "15m+ drops a bonus Gem · 25m+ adds a Silver Key"},
	"patrol_claim_btn": {"zh_cn": "✦ 领取巡逻战利品", "zh_tw": "✦ 領取巡邏戰利品", "en": "✦ Claim Patrol Spoils"},
	"loot_souls_name": {"zh_cn": "灵魂晶石", "zh_tw": "靈魂晶石", "en": "Soul Crystals"},
	"loot_dust_name": {"zh_cn": "星辉粉尘", "zh_tw": "星輝粉塵", "en": "Stardust"},
	"loot_silver_name": {"zh_cn": "秘银钥匙", "zh_tw": "秘銀鑰匙", "en": "Silver Keys"},
	"loot_gold_name": {"zh_cn": "璀璨金钥", "zh_tw": "璀璨金鑰", "en": "Gold Keys"},
	"carnival_day_fmt": {"zh_cn": "第 %d 天", "zh_tw": "第 %d 天", "en": "Day %d"},
	"carnival_day7_title": {"zh_cn": "♛ 第 7 天 · 终极大礼", "zh_tw": "♛ 第 7 天 · 終極大禮", "en": "♛ Day 7 · Grand Prize"},
	"carnival_upcoming": {"zh_cn": "待解锁", "zh_tw": "待解鎖", "en": "Locked"},
	"carnival_epic_gem": {"zh_cn": "❖ 史诗宝石", "zh_tw": "❖ 史詩寶石", "en": "❖ Epic Gem"},
	"carnival_legend_gem": {"zh_cn": "❖ 传说宝石", "zh_tw": "❖ 傳說寶石", "en": "❖ Legend Gem"},
	"mutator_summary_fmt": {"zh_cn": "已签发禁忌契约: %d / 3   ·   多重契约可叠加巨额结算魂晶、星尘与秘宝钥匙！", "zh_tw": "已簽發禁忌契約: %d / 3   ·   多重契約可疊加巨額結算魂晶、星塵與秘寶鑰匙！", "en": "Active Contracts: %d / 3   ·   Stack contracts for massive bonus Souls, Stardust & Keys!"},
	"mutator_active_stamp": {"zh_cn": "契约生效", "zh_tw": "契約生效", "en": "ACTIVE"},
	"mutator_sign": {"zh_cn": "✦ 签发契约", "zh_tw": "✦ 簽發契約", "en": "✦ Sign Contract"},
	"mutator_unsign": {"zh_cn": "✕ 解除封印", "zh_tw": "✕ 解除封印", "en": "✕ Unseal Pact"},
	"mutator_risk_hdr": {"zh_cn": "☠ 凶险代价", "zh_tw": "☠ 兇險代價", "en": "☠ Demon Risk"},
	"mutator_rew_hdr": {"zh_cn": "✦ 契约悬赏", "zh_tw": "✦ 契約懸賞", "en": "✦ Pact Spoils"},
	"mut_risk_greed_rush": {"zh_cn": "场上怪物溢出上限 -6", "zh_tw": "場上怪物溢出上限 -6", "en": "-6 Monster Overflow Cap"},
	"mut_rew_greed_rush": {"zh_cn": "击杀赏金 +25% · 灵魂晶石 +30%", "zh_tw": "擊殺賞金 +25% · 靈魂晶石 +30%", "en": "+25% Kill Bounty · +30% Souls"},
	"mut_risk_ironclad": {"zh_cn": "全体敌军护甲 +5", "zh_tw": "全體敵軍護甲 +5", "en": "+5 Enemy Armor"},
	"mut_rew_ironclad": {"zh_cn": "结算星尘与秘宝钥匙收益 +35%", "zh_tw": "結算星塵與秘寶鑰匙收益 +35%", "en": "+35% Stardust & Key Rewards"},
	"mut_risk_frenzy_loop": {"zh_cn": "全体敌军移动速度 +20%", "zh_tw": "全體敵軍移動速度 +20%", "en": "+20% Enemy Move Speed"},
	"mut_rew_frenzy_loop": {"zh_cn": "结算灵魂晶石收益 +35%", "zh_tw": "結算靈魂晶石收益 +35%", "en": "+35% Soul Crystal Rewards"},
	"relic_blessing_sub": {"zh_cn": "✦ 远古圣物赐福", "zh_tw": "✦ 遠古聖物賜福", "en": "✦ Ancient Relic Blessing"},
	"relic_abyss_sub": {"zh_cn": "❂ 深渊叠加赐福", "zh_tw": "❂ 深淵疊加賜福", "en": "❂ Stackable Abyss Pact"},
	"relic_inscribe_btn": {"zh_cn": "✦ 刻印圣物", "zh_tw": "✦ 刻印聖物", "en": "✦ Inscribe Relic"},
	"relic_pact_btn": {"zh_cn": "❂ 缔结契约", "zh_tw": "❂ 締結契約", "en": "❂ Forge Dark Pact"},
	"settle_bonus_gem_fmt": {"zh_cn": "✦ 秘宝额外掉落: %s", "zh_tw": "✦ 秘寶額外掉落: %s", "en": "✦ Bonus Gem Drop: %s"},
	"settle_wave_reached_fmt": {"zh_cn": "战局波次: %s", "zh_tw": "戰局波次: %s", "en": "Battle Stage: %s"},
	"pause_wave_lbl": {"zh_cn": "当前波次", "zh_tw": "當前波次", "en": "Wave"},
	"pause_zoom_lbl": {"zh_cn": "战术视距", "zh_tw": "戰術視距", "en": "Camera Zoom"},
	"pause_relics_lbl": {"zh_cn": "已获圣物", "zh_tw": "已獲聖物", "en": "Relics"},
	"pause_mutators_lbl": {"zh_cn": "生效契约", "zh_tw": "生效契約", "en": "Contracts"},
	"auto_combat_toggle": {"zh_cn": "⚔ 自动战斗", "zh_tw": "⚔ 自動戰鬥", "en": "⚔ Auto-Combat"},
	"dps_scroll_title": {"zh_cn": "📊 实时伤害卷轴", "zh_tw": "📊 實時傷害卷軸", "en": "📊 Damage Scroll"}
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
