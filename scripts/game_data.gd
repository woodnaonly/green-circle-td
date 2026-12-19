extends Node

const SAVE_PATH: String = "user://save_v14.dat"
const BATTLE_SAVE_PATH: String = "user://battle_resume_v14.dat"
const HMAC_SALT: String = "WarcraftGreenCircleTD_v14_EndlessAbyss2"

const CAMPAIGN_WAVES: int = 40
const EXCHANGE_SILVER_DUST_COST: int = 250
const EXCHANGE_GOLD_DUST_COST: int = 900
const EXCHANGE_SOUL_GOLD_KEY_COST: int = 400
const PARAGON_MAX_LV: int = 30
const BOSS_WAVE_ORDER: Array[String] = [
	"infernal",
	"abom_boss",
	"dreadlord",
	"frost_wyrm",
	"pit_lord",
	"magma_titan",
	"void_reaper",
	"lich_lord"
]

const TOWER_ORDER: Array[String] = ["archer", "frost", "poison", "cannon", "lightning", "aura"]

const CHAPTERS: Array[Dictionary] = [
	{
		"tier": 0,
		"name": "第1章 · 翡翠林单环",
		"name_tw": "第1章 · 翡翠林單環",
		"name_en": "Ch.1 · Emerald Single Loop",
		"short_name": "翡翠林单环",
		"short_name_tw": "翡翠林單環",
		"short_name_en": "Emerald Ring",
		"desc": "经典翡翠单环草地，24座塔基（4处拐角黄金高台）",
		"desc_tw": "經典翡翠單環草地，24座塔基（4處拐角黃金高台）",
		"desc_en": "Classic single loop meadow, 24 pads (4 corner VIP pads)",
		"ring_tag": "⚔ 24 塔基 · ★ 4 黄金高台",
		"ring_tag_tw": "⚔ 24 塔基 · ★ 4 黃金高台",
		"ring_tag_en": "⚔ 24 Pads · ★ 4 VIP Highgrounds",
		"boss_label": "地狱火领主 / 恐惧魔王",
		"boss_label_tw": "地獄火領主 / 恐懼魔王",
		"boss_label_en": "Infernal & Dreadlord",
		"boss_sprite": "res://assets/sprites/enemies/infernal_walk.png",
		"map_art": "res://assets/ui/lobby_map_0.jpg",
		"fallback_tile": "res://assets/maps/tile_grass.png",
		"biome_accent": Color(0.24, 0.66, 0.30),
		"loot_icons": [
			"res://assets/ui/kr2_gem_r2.png",
			"res://assets/ui/chest_silver.png",
			"res://assets/sprites/loot/loot_rune.png"
		],
		"world_w": 1280.0,
		"world_h": 720.0,
		"rec_cp": 950,
		"start_gold": 270,
		"hp_mul": 1.35,
		"econ_mul": 1.00,
		"monster_cap": 34
	},
	{
		"tier": 1,
		"name": "第2章 · 诺森德冰环",
		"name_tw": "第2章 · 諾森德冰環",
		"name_en": "Ch.2 · Northrend Twin Frost",
		"short_name": "诺森德冰环",
		"short_name_tw": "諾森德冰環",
		"short_name_en": "Ice Ring",
		"desc": "极寒冻土8字互通双环，通关解锁每塔第2宝石槽（共12槽）",
		"desc_tw": "極寒凍土8字互通雙環，通關解鎖每塔第2寶石槽（共12槽）",
		"desc_en": "Connected figure-8 frost loops; clear W40 to unlock 2nd Gem Slot (12 total)",
		"ring_tag": "❄ 8字双环互通 · ❖ 解锁双宝石槽",
		"ring_tag_tw": "❄ 8字雙環互通 · ❖ 解鎖雙寶石槽",
		"ring_tag_en": "❄ Dual-Loop · ❖ 2nd Gem Slot",
		"boss_label": "冰霜骨龙王 / 深渊领主",
		"boss_label_tw": "冰霜骨龍王 / 深淵領主",
		"boss_label_en": "Frost Wyrm & Pit Lord",
		"boss_sprite": "res://assets/sprites/enemies/boss_frost_wyrm_walk.png",
		"map_art": "res://assets/ui/lobby_map_1.jpg",
		"fallback_tile": "res://assets/maps/tile_snow.png",
		"biome_accent": Color(0.24, 0.58, 0.84),
		"loot_icons": [
			"res://assets/ui/kr2_gem_r3.png",
			"res://assets/ui/chest_gold.png",
			"res://assets/ui/kr2_star_full.png"
		],
		"world_w": 2560.0,
		"world_h": 720.0,
		"rec_cp": 2000,
		"start_gold": 400,
		"campaign_start_gold": 510,
		"hp_mul": 1.95,
		"campaign_hp_mul": 1.77,
		"econ_mul": 1.15,
		"monster_cap": 40
	},
	{
		"tier": 2,
		"name": "第3章 · 熔岩深渊环",
		"name_tw": "第3章 · 熔岩深淵環",
		"name_en": "Ch.3 · Molten Abyss Triple Loop",
		"short_name": "熔岩深渊环",
		"short_name_tw": "熔岩深淵環",
		"short_name_en": "Lava Ring",
		"desc": "三环贯通大回环，中环黄金收益区+右环首领分流汇合道，解锁苦痛1-10阶",
		"desc_tw": "三環貫通大回環，中環黃金收益區+右環首領分流匯合道，解鎖苦痛1-10階",
		"desc_en": "Connected triple-ring circuit + Golden Zone + Split Boss Lane; unlocks Ascension 1-10",
		"ring_tag": "❂ 三环熔岩大回环 · ♛ 苦痛 1-10 阶",
		"ring_tag_tw": "❂ 三環熔岩大回環 · ♛ 苦痛 1-10 階",
		"ring_tag_en": "❂ Triple Lava Loop · ♛ Torment 1-10",
		"boss_label": "熔核泰坦 / 虚空收割者 / 巫妖之王",
		"boss_label_tw": "熔核泰坦 / 虛空收割者 / 巫妖之王",
		"boss_label_en": "Magma Titan · Void Reaper · Lich Lord",
		"boss_sprite": "res://assets/sprites/enemies/boss_lich_lord_walk.png",
		"map_art": "res://assets/ui/lobby_map_2.jpg",
		"fallback_tile": "res://assets/maps/tile_lava.png",
		"biome_accent": Color(0.84, 0.34, 0.18),
		"loot_icons": [
			"res://assets/ui/kr2_gem_r4.png",
			"res://assets/ui/kr2_mutator_skull.png",
			"res://assets/sprites/loot/loot_rune.png"
		],
		"world_w": 4480.0,
		"world_h": 720.0,
		"rec_cp": 3400,
		"start_gold": 530,
		"campaign_start_gold": 650,
		"hp_mul": 2.95,
		"campaign_hp_mul": 2.62,
		"econ_mul": 1.28,
		"monster_cap": 46
	}
]

const TOWERS: Dictionary = {
	"archer": {
		"name": "神箭塔", "name_tw": "神箭塔", "name_en": "Archer Tower",
		"cost": 85, "up_cost": [75, 140, 280, 490],
		"dmg": 26.0, "rate": 0.52, "range": 235.0,
		"color": Color(0.32, 0.86, 0.42),
		"sprite": "res://assets/sprites/towers/tower_archer.png",
		"turret": "res://assets/sprites/towers/turret_archer.png",
		"branches": [
			{"id": "sniper", "name": "鹰眼狙击", "name_tw": "鷹眼狙擊", "name_en": "Deadeye Sniper", "desc": "单体远射，射程+35%、攻速+12%、穿透+6，必中且高暴击。普通1.35倍，首领/精英2.06倍", "desc_tw": "單體遠射，射程+35%、攻速+12%、穿透+6，必中且高暴擊。普通1.35倍，首領/精英2.06倍", "desc_en": "Long-range single-target fire: +35% range, +12% speed, +6 pierce, no evasion and high crit. 1.35x normal, 2.06x vs bosses/elites."},
			{"id": "multishot", "name": "疾风连弩", "name_tw": "疾風連弩", "name_en": "Gale Multishot", "desc": "攻速+12%、穿透+3，齐射至多3个目标，单/双目标聚焦1.25/1.12倍", "desc_tw": "攻速+12%、穿透+3，齊射至多3個目標，單/雙目標聚焦1.25/1.12倍", "desc_en": "+12% speed, +3 pierce; fire at up to 3 targets (1.25x/1.12x focus against 1/2 targets)."}
		]
	},
	"frost": {
		"name": "寒冰塔", "name_tw": "寒冰塔", "name_en": "Frost Tower",
		"cost": 95, "up_cost": [70, 135, 285, 475],
		"dmg": 21.0, "rate": 0.72, "range": 210.0,
		"color": Color(0.35, 0.78, 1.0),
		"sprite": "res://assets/sprites/towers/tower_frost.png",
		"branches": [
			{"id": "blizzard_spire", "name": "极寒冰环", "name_tw": "極寒冰環", "name_en": "Glacial Nova", "desc": "攻速+16%、+8穿透，冰环50%减速+破甲，对减速/冰冻1.35/1.60倍（小群聚焦）", "desc_tw": "攻速+16%、+8穿透，冰環50%減速+破甲，對減速/冰凍1.35/1.60倍（小群聚焦）", "desc_en": "+16% SPD, +8 Pierce, 50% slow+shred, 1.35x/1.60x chill (pack focus)"},
			{"id": "ice_lance", "name": "碎冰魔枪", "name_tw": "碎冰魔槍", "name_en": "Shatter Lance", "desc": "攻速+24%、+12穿透，对减速/冰冻2.65/3.25倍必中碎冰并破甲", "desc_tw": "攻速+24%、+12穿透，對減速/冰凍2.65/3.25倍必中碎冰並破甲", "desc_en": "+24% SPD, +12 Pierce, 2.65x/3.25x shatter DMG + shred vs slow/frozen"}
		]
	},
	"poison": {
		"name": "剧毒塔", "name_tw": "劇毒塔", "name_en": "Poison Tower",
		"cost": 95, "up_cost": [75, 135, 285, 475],
		"dmg": 20.0, "rate": 0.66, "range": 215.0,
		"color": Color(0.55, 0.94, 0.22),
		"sprite": "res://assets/sprites/towers/tower_poison.png",
		"branches": [
			{"id": "venom_lord", "name": "腐化蚀骨", "name_tw": "腐化蝕骨", "name_en": "Corrosive Venom", "desc": "攻速+18%、+11穿透，叠毒破甲+禁疗，1.70倍/首领2.15倍噬咬", "desc_tw": "攻速+18%、+11穿透，疊毒破甲+禁療，1.70倍/首領2.15倍噬咬", "desc_en": "+18% SPD, +11 Pierce, stack DoT+shred & 1.70x/2.15x Boss bite"},
			{"id": "plague_cloud", "name": "瘟疫毒雾", "name_tw": "瘟疫毒霧", "name_en": "Plague Miasma", "desc": "攻速+14%、+8穿透，大范围毒云破甲+禁疗（小群聚焦）并死亡传染", "desc_tw": "攻速+14%、+8穿透，大範圍毒雲破甲+禁療（小群聚焦）並死亡傳染", "desc_en": "+14% SPD, +8 Pierce, wide splash DoT+shred (pack focus) & contagion"}
		]
	},
	"cannon": {
		"name": "重炮塔", "name_tw": "重砲塔", "name_en": "Siege Cannon",
		"cost": 115, "up_cost": [95, 160, 320, 540],
		"dmg": 47.0, "rate": 1.12, "range": 225.0,
		"color": Color(1.0, 0.56, 0.2),
		"sprite": "res://assets/sprites/towers/tower_cannon.png",
		"turret": "res://assets/sprites/towers/turret_cannon.png",
		"branches": [
			{"id": "cluster_bomb", "name": "集束轰炸", "name_tw": "集束轟炸", "name_en": "Cluster Mortar", "desc": "可对空、攻速+12%、+9穿透，大范围破甲轰炸并分裂子炸弹", "desc_tw": "可對空、攻速+12%、+9穿透，大範圍破甲轟炸並分裂子炸彈", "desc_en": "Anti-air, +12% SPD, +9 Pierce, wide shred blast & cluster bombs"},
			{"id": "siege_breaker", "name": "震地巨炮", "name_tw": "震地巨砲", "name_en": "Earthshaker", "desc": "攻速+15%、+15穿透，2.10倍/首领与重甲3.60倍震地破甲并28%震晕", "desc_tw": "攻速+15%、+15穿透，2.10倍/首領與重甲3.60倍震地破甲並28%震暈", "desc_en": "+15% SPD, +15 Pierce, 2.10x/3.60x Boss & Armored crush, shred & 28% Stun"}
		]
	},
	"lightning": {
		"name": "雷霆塔", "name_tw": "雷霆塔", "name_en": "Lightning Spire",
		"cost": 110, "up_cost": [90, 155, 310, 515],
		"dmg": 35.0, "rate": 0.78, "range": 230.0,
		"color": Color(0.62, 0.52, 1.0),
		"sprite": "res://assets/sprites/towers/tower_lightning.png",
		"branches": [
			{"id": "chain_storm", "name": "狂雷闪电链", "name_tw": "狂雷閃電鏈", "name_en": "Tempest Chain", "desc": "攻速+20%、+10穿透，弹跳6目标并感电+20%（单目标80%回响）", "desc_tw": "攻速+20%、+10穿透，彈跳6目標並感電+20%（單目標80%迴響）", "desc_en": "+20% SPD, +10 Pierce, 6 chains +20% shock (80% solo echo)"},
			{"id": "thunder_orb", "name": "天罚雷神", "name_tw": "天罰雷神", "name_en": "Wrath Conduit", "desc": "高频+10穿透3目标天雷+10破甲，1.55倍轰击首领/精英/飞行（单目标1.50倍）", "desc_tw": "高頻+10穿透3目標天雷+10破甲，1.55倍轟擊首領/精英/飛行（單目標1.50倍）", "desc_en": "Rapid +10 Pierce 3-target smite +10 shred (1.55x vs Boss/Elite/Air, 1.50x solo)"}
		]
	},
	"aura": {
		"name": "战鼓光环塔", "name_tw": "戰鼓光環塔", "name_en": "War Drum Aura",
		"cost": 110, "up_cost": [80, 145, 295, 495],
		"dmg": 15.0, "rate": 0.95, "range": 280.0,
		"color": Color(1.0, 0.82, 0.28),
		"sprite": "res://assets/sprites/towers/tower_aura.png",
		"branches": [
			{"id": "war_drum", "name": "嗜血战鼓", "name_tw": "嗜血戰鼓", "name_en": "Bloodlust Drums", "desc": "周围友塔独立增伤+25%/+30%、攻速+22%/+26%、暴击+10%/+12%", "desc_tw": "周圍友塔獨立增傷+25%/+30%、攻速+22%/+26%、暴擊+10%/+12%", "desc_en": "Nearby towers +25%/+30% mult DMG, +22%/+26% SPD & +10%/+12% Crit"},
			{"id": "gold_totem", "name": "财神圣坛", "name_tw": "財神聖壇", "name_en": "Fortune Totem", "desc": "周围赏金+15%~22%(突破上限+15%)、独立增伤+14%/+18%、攻速+12%/+15%、暴击+10%", "desc_tw": "周圍賞金+15%~22%(突破上限+15%)、獨立增傷+14%/+18%、攻速+12%/+15%、暴擊+10%", "desc_en": "Nearby +15%-22% Bounty (+15% cap break), +14%/+18% mult DMG, +12%/+15% SPD & +10% Crit"}
		]
	}
}

const MYTHIC_TOWERS: Dictionary = {
	"frost_dragon": {
		"p1": "frost", "p2": "lightning", "cost": 580,
		"name": "冰霜巨龙栖木", "name_tw": "冰霜巨龍棲木", "name_en": "Frost Wyrm Roost",
		"dmg": 385.0, "rate": 0.58, "range": 300.0,
		"color": Color(0.38, 0.88, 1.0),
		"sprite": "res://assets/sprites/towers/tower_frost_dragon.png",
		"desc": "寒冰+雷霆合体：冰雷吐息+12穿透破甲，连锁5目标并深度冻结（单首领触发65%回响）",
		"desc_tw": "寒冰+雷霆合體：冰雷吐息+12穿透破甲，連鎖5目標並深度凍結（單首領觸發65%迴響）",
		"desc_en": "Frost+Lightning: +12 Pierce & shred cryo-chain across 5 foes (65% solo echo)"
	},
	"plague_doom": {
		"p1": "poison", "p2": "cannon", "cost": 580,
		"name": "瘟疫末日巨炮", "name_tw": "瘟疫末日巨砲", "name_en": "Plague Doom Cannon",
		"dmg": 545.0, "rate": 0.72, "range": 295.0,
		"color": Color(0.68, 0.96, 0.24),
		"sprite": "res://assets/sprites/towers/tower_plague_doom.png",
		"desc": "剧毒+重炮合体：腐蚀核爆，中心首领/精英2.00倍，最多12破甲，禁疗14秒",
		"desc_tw": "劇毒+重砲合體：腐蝕核爆，中心首領/精英2.00倍，最多12破甲，禁療14秒",
		"desc_en": "Poison+Cannon: Corrosive blast, 2.00x to bosses/elites at the center, up to 12 shred and 14s anti-heal."
	},
	"lunar_temple": {
		"p1": "archer", "p2": "aura", "cost": 620,
		"name": "月神裁决圣殿", "name_tw": "月神裁決聖殿", "name_en": "Lunar Judgment Temple",
		"dmg": 385.0, "rate": 0.54, "range": 320.0,
		"color": Color(0.95, 0.88, 1.0),
		"sprite": "res://assets/sprites/towers/tower_lunar_temple.png",
		"desc": "神箭+光环合体：5道月火真伤，单/双目标聚焦1.45/1.40倍；光环增幅友军，不作用于自身",
		"desc_tw": "神箭+光環合體：5道月火真傷，單/雙目標聚焦1.45/1.40倍；光環增幅友軍，不作用於自身",
		"desc_en": "Archer+Aura: 5 true-damage beams (1.45x / 1.40x focus vs 1 / 2 targets). Aura buffs allies, not itself."
	},
	"storm_shrine": {
		"p1": "archer", "p2": "lightning", "cost": 620,
		"name": "雷暴神箭祭坛", "name_tw": "雷暴神箭祭壇", "name_en": "Tempest Arrow Shrine",
		"dmg": 285.0, "rate": 0.46, "range": 310.0,
		"color": Color(0.56, 0.68, 1.0),
		"sprite": "res://assets/sprites/towers/tower_storm_shrine.png",
		"desc": "神箭+雷霆合体：4连齐射×4次跳跃闪电箭雨，+14穿透并附带感电破甲与单目标聚焦",
		"desc_tw": "神箭+雷霆合體：4連齊射×4次跳躍閃電箭雨，+14穿透並附帶感電破甲與單目標聚焦",
		"desc_en": "Archer+Lightning: 4-arrow volley × 4-chain storm arcs, +14 pierce, shock shred & solo focus"
	},
	"cryo_fortress": {
		"p1": "cannon", "p2": "frost", "cost": 580,
		"name": "极寒冰爆要塞", "name_tw": "極寒冰爆要塞", "name_en": "Absolute Zero Fortress",
		"dmg": 505.0, "rate": 0.72, "range": 290.0,
		"color": Color(0.45, 0.84, 0.98),
		"sprite": "res://assets/sprites/towers/tower_cryo_fortress.png",
		"desc": "重炮+寒冰合体：范围减速、冻结与破甲，对减速/冰冻目标造成1.50/1.80倍碎冰伤害，爆心额外1.30倍",
		"desc_tw": "重砲+寒冰合體：範圍減速、冰凍與破甲，對減速/冰凍目標造成1.50/1.80倍碎冰傷害，爆心額外1.30倍",
		"desc_en": "Cannon+Frost: Area slow, freeze and shred. 1.50x/1.80x shatter damage vs slowed/frozen foes, with 1.30x at the center."
	},
	"wither_altar": {
		"p1": "poison", "p2": "aura", "cost": 580,
		"name": "凋零巫毒祭坛", "name_tw": "凋零巫毒祭壇", "name_en": "Wither Voodoo Altar",
		"dmg": 310.0, "rate": 0.56, "range": 300.0,
		"color": Color(0.72, 0.42, 0.95),
		"sprite": "res://assets/sprites/towers/tower_wither_altar.png",
		"desc": "剧毒+光环合体：附加最大生命真伤（首领单次≤0.8%）、最多10破甲与禁疗；光环增幅友军，不作用于自身",
		"desc_tw": "劇毒+光環合體：附加最大生命真傷（首領單次≤0.8%）、最多10破甲與禁療；光環增幅友軍，不作用於自身",
		"desc_en": "Poison+Aura: Bonus Max-HP true burn (≤0.8%/hit vs boss), up to 10 shred and anti-heal. Aura buffs allies, not itself."
	}
}

const BONDS: Array[Dictionary] = [
	{"id": "frost_shatter", "req": ["frost", "cannon"], "name": "碎冰重击", "name_tw": "碎冰重擊", "name_en": "Cryo Shatter", "desc": "重炮+25%/寒冰与冰龙+15%对减速敌军伤害（双塔Lv1~2=35%/Lv3~4=70%/≥Lv5满效）", "desc_tw": "重砲+25%/寒冰與冰龍+15%對減速敵軍傷害（雙塔Lv1~2=35%/Lv3~4=70%/≥Lv5滿效）", "desc_en": "+25% Cannon & +15% Frost/Wyrm DMG vs slowed (Lv1-2: 35%, Lv3-4: 70%, Lv5+: 100%)"},
	{"id": "storm_hunt", "req": ["archer", "lightning"], "name": "风雷狩猎", "name_tw": "風雷狩獵", "name_en": "Storm Hunt", "desc": "神箭与雷霆攻速+16%（双塔Lv1~2=35%/Lv3~4=70%/≥Lv5满效）", "desc_tw": "神箭與雷霆攻速+16%（雙塔Lv1~2=35%/Lv3~4=70%/≥Lv5滿效）", "desc_en": "+16% Archer & Lightning SPD (Lv1-2: 35%, Lv3-4: 70%, Lv5+: 100%)"},
	{"id": "toxic_rot", "req": ["poison", "frost"], "name": "寒毒蚀心", "name_tw": "寒毒蝕心", "name_en": "Venom Chill", "desc": "中毒移速-12%、毒伤+22%，冰毒同中易伤+18%（双塔Lv1~2=35%/Lv3~4=70%/≥Lv5满效）", "desc_tw": "中毒移速-12%、毒傷+22%，冰毒同中易傷+18%（雙塔Lv1~2=35%/Lv3~4=70%/≥Lv5滿效）", "desc_en": "Poisoned -12% spd, +22% DoT & +18% DMG if chilled (Lv1-2: 35%, Lv3-4: 70%, Lv5+: 100%)"},
	{"id": "war_volley", "req": ["archer", "aura"], "name": "精灵战歌", "name_tw": "精靈戰歌", "name_en": "Elven Warcry", "desc": "全军暴击率+10%且暴击伤害+20%（双塔Lv1~2=35%/Lv3~4=70%/≥Lv5满效）", "desc_tw": "全軍暴擊率+10%且暴擊傷害+20%（雙塔Lv1~2=35%/Lv3~4=70%/≥Lv5滿效）", "desc_en": "+10% Global Crit & +20% Crit DMG (Lv1-2: 35%, Lv3-4: 70%, Lv5+: 100%)"},
	{"id": "siege_thunder", "req": ["cannon", "lightning"], "name": "雷火轰鸣", "name_tw": "雷火轟鳴", "name_en": "Thunder Siege", "desc": "溅射与闪电链伤害+18%（双塔Lv1~2=35%/Lv3~4=70%/≥Lv5满效）", "desc_tw": "濺射與閃電鏈傷害+18%（雙塔Lv1~2=35%/Lv3~4=70%/≥Lv5滿效）", "desc_en": "+18% Splash & Chain DMG (Lv1-2: 35%, Lv3-4: 70%, Lv5+: 100%)"},
	{"id": "dark_ritual", "req": ["poison", "aura"], "name": "巫毒祭礼", "name_tw": "巫毒祭禮", "name_en": "Voodoo Rite", "desc": "首领与精英承受伤害+22%（双塔Lv1~2=35%/Lv3~4=70%/≥Lv5满效）", "desc_tw": "首領與精英承受傷害+22%（雙塔Lv1~2=35%/Lv3~4=70%/≥Lv5滿效）", "desc_en": "+22% DMG to Bosses & Elites (Lv1-2: 35%, Lv3-4: 70%, Lv5+: 100%)"}
]

const HEROES: Dictionary = {
	"blademaster": {
		"name": "剑圣 · 萨穆罗", "name_tw": "劍聖 · 薩穆羅", "name_en": "Blademaster Samuro",
		"role": "近战暴击 / 剑刃风暴", "role_tw": "近戰暴擊 / 劍刃風暴", "role_en": "Melee Crit / Bladestorm",
		"ult_name": "剑刃风暴", "ult_name_tw": "劍刃風暴", "ult_name_en": "Bladestorm",
		"dmg": 18.0, "rate": 0.62, "range": 162.0, "speed": 285.0,
		"portrait": "res://assets/sprites/heroes/hero_blademaster.png",
		"anim": "res://assets/sprites/heroes/blademaster_anim.png",
		"color": Color(1.0, 0.36, 0.26)
	},
	"archmage": {
		"name": "大法师 · 安东尼达斯", "name_tw": "大法師 · 安東尼達斯", "name_en": "Archmage Antonidas",
		"role": "远程奥术 / 辉煌光环减CD", "role_tw": "遠程奧術 / 輝煌光環減CD", "role_en": "Arcane AoE / Cooldown Aura",
		"ult_name": "奥术流星雨", "ult_name_tw": "奧術流星雨", "ult_name_en": "Arcane Meteor Shower",
		"dmg": 14.0, "rate": 0.72, "range": 255.0, "speed": 240.0,
		"portrait": "res://assets/sprites/heroes/hero_archmage.png",
		"anim": "res://assets/sprites/heroes/archmage_anim.png",
		"color": Color(0.36, 0.78, 1.0)
	},
	"shadow_hunter": {
		"name": "暗影猎手 · 沃金", "name_tw": "暗影獵手 · 沃金", "name_en": "Shadow Hunter Vol'jin",
		"role": "弹射巫毒 / 妖术破甲增伤", "role_tw": "彈射巫毒 / 妖術破甲增傷", "role_en": "Glaive Bounce / Hex Vulnerability",
		"ult_name": "毒蛇守卫图腾阵", "ult_name_tw": "毒蛇守衛圖騰陣", "ult_name_en": "Serpent Ward Totems",
		"dmg": 15.0, "rate": 0.68, "range": 245.0, "speed": 250.0,
		"portrait": "res://assets/sprites/heroes/hero_shadow_hunter.png",
		"anim": "res://assets/sprites/heroes/shadow_hunter_anim.png",
		"color": Color(0.72, 0.42, 0.98)
	}
}

const ENEMIES: Dictionary = {
	"ghoul": {"name": "食尸鬼", "name_tw": "食屍鬼", "name_en": "Ghoul", "hp": 145.0, "spd": 116.0, "armor": 1.0, "gold": 5, "sprite": "res://assets/sprites/enemies/ghoul_walk.png"},
	"grunt": {"name": "兽人步兵", "name_tw": "獸人步兵", "name_en": "Orc Grunt", "hp": 235.0, "spd": 98.0, "armor": 4.0, "gold": 7, "sprite": "res://assets/sprites/enemies/grunt_walk.png"},
	"troll": {"name": "巨魔猎头者", "name_tw": "巨魔獵頭者", "name_en": "Troll Berserker", "hp": 305.0, "spd": 122.0, "armor": 4.0, "gold": 8, "regen": 4.0, "sprite": "res://assets/sprites/enemies/troll_walk.png"},
	"gargoyle": {"name": "石像鬼(飞行)", "name_tw": "石像鬼(飛行)", "name_en": "Gargoyle (Flyer)", "hp": 345.0, "spd": 130.0, "armor": 2.0, "gold": 9, "flying": true, "sprite": "res://assets/sprites/enemies/gargoyle_walk.png"},
	"knight": {"name": "重甲死亡骑士", "name_tw": "重甲死亡騎士", "name_en": "Death Knight", "hp": 560.0, "spd": 88.0, "armor": 15.0, "gold": 12, "sprite": "res://assets/sprites/enemies/knight_walk.png"},
	"shade": {"name": "暗影怨灵", "name_tw": "暗影怨靈", "name_en": "Shadow Shade", "hp": 325.0, "spd": 140.0, "armor": 2.0, "gold": 11, "evasion": 0.20, "sprite": "res://assets/sprites/enemies/shade_walk.png"},
	"abomination": {"name": "缝合憎恶", "name_tw": "縫合憎惡", "name_en": "Abomination", "hp": 740.0, "spd": 76.0, "armor": 12.0, "gold": 15, "regen": 7.5, "split_on_death": true, "sprite": "res://assets/sprites/enemies/abomination_walk.png"},
	"goblin_bounty": {"name": "赏金哥布林大王", "name_tw": "賞金哥布林大王", "name_en": "Goblin Bounty King", "hp": 2250.0, "spd": 110.0, "armor": 4.0, "gold": 0, "boss": true, "bounty_boss": true, "sprite": "res://assets/sprites/enemies/goblin_bounty_walk.png", "cast_sprite": "res://assets/sprites/enemies/goblin_bounty_cast.png", "death_sprite": "res://assets/sprites/enemies/goblin_bounty_death.png"},
	"xp_sage": {"name": "星辉经验魔灵", "name_tw": "星輝經驗魔靈", "name_en": "Arcane XP Sage", "hp": 1850.0, "spd": 114.0, "armor": 3.0, "gold": 65, "boss": true, "xp_boss": true, "sprite": "res://assets/sprites/enemies/boss_xp_sage_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_xp_sage_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_xp_sage_death.png"},
	"infernal": {"name": "地狱火领主", "name_tw": "地獄火領主", "name_en": "Infernal Overlord", "hp": 2500.0, "spd": 76.0, "armor": 10.0, "gold": 180, "boss": true, "sprite": "res://assets/sprites/enemies/infernal_walk.png", "cast_sprite": "res://assets/sprites/enemies/infernal_roar.png", "death_sprite": "res://assets/sprites/enemies/infernal_death.png"},
	"abom_boss": {"name": "瘟疫缝合暴君", "name_tw": "瘟疫縫合暴君", "name_en": "Plague Stitched Tyrant", "hp": 3400.0, "spd": 72.0, "armor": 11.0, "gold": 220, "regen": 34.0, "boss": true, "sprite": "res://assets/sprites/enemies/boss_abom_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_abom_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_abom_death.png"},
	"dreadlord": {"name": "恐惧魔王 · 暗影统帅", "name_tw": "恐懼魔王 · 暗影統帥", "name_en": "Dreadlord · Shadow Commander", "hp": 4700.0, "spd": 84.0, "armor": 11.0, "gold": 250, "evasion": 0.14, "boss": true, "sprite": "res://assets/sprites/enemies/boss_dreadlord_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_dreadlord_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_dreadlord_death.png"},
	"frost_wyrm": {"name": "冰霜骨龙王", "name_tw": "冰霜骨龍王", "name_en": "Frost Wyrm Monarch", "hp": 6900.0, "spd": 92.0, "armor": 12.0, "gold": 280, "flying": true, "boss": true, "sprite": "res://assets/sprites/enemies/boss_frost_wyrm_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_frost_wyrm_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_frost_wyrm_death.png"},
	"pit_lord": {"name": "深渊领主 · 毁灭巨兽", "name_tw": "深淵領主 · 毀滅巨獸", "name_en": "Pit Lord · Siege Ravager", "hp": 7500.0, "spd": 76.0, "armor": 15.0, "gold": 320, "boss": true, "sprite": "res://assets/sprites/enemies/boss_pit_lord_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_pit_lord_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_pit_lord_death.png"},
	"magma_titan": {"name": "熔核领主 · 炎魔泰坦", "name_tw": "熔核領主 · 炎魔泰坦", "name_en": "Magma Titan · Molten Colossus", "hp": 7600.0, "spd": 68.0, "armor": 17.0, "gold": 360, "boss": true, "sprite": "res://assets/sprites/enemies/boss_magma_titan_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_magma_titan_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_magma_titan_death.png"},
	"void_reaper": {"name": "虚空收割者 · 星界裁决", "name_tw": "虛空收割者 · 星界裁決", "name_en": "Void Reaper · Astral Arbiter", "hp": 7900.0, "spd": 84.0, "armor": 13.0, "gold": 400, "flying": true, "evasion": 0.12, "boss": true, "sprite": "res://assets/sprites/enemies/boss_void_reaper_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_void_reaper_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_void_reaper_death.png"},
	"lich_lord": {"name": "巫妖之王 · 冰封统帅", "name_tw": "巫妖之王 · 冰封統帥", "name_en": "Lich Lord of Icecrown", "hp": 11800.0, "spd": 76.0, "armor": 19.0, "gold": 500, "boss": true, "ice_seal": true, "sprite": "res://assets/sprites/enemies/boss_lich_lord_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_lich_lord_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_lich_lord_death.png"}
}

const RELICS: Array[Dictionary] = [
	{"id": "sharp_blades", "name": "锋锐奥金刃", "name_tw": "鋒銳奧金刃", "name_en": "Arcanite Blades", "desc": "全塔伤害 +12%", "desc_tw": "全塔傷害 +12%", "desc_en": "All Towers +12% DMG"},
	{"id": "haste_drums", "name": "疾风战鼓", "name_tw": "疾風戰鼓", "name_en": "Windfury Drums", "desc": "全塔攻速 +11%", "desc_tw": "全塔攻速 +11%", "desc_en": "All Towers +11% Attack Speed"},
	{"id": "eagle_lens", "name": "鹰眼望远镜", "name_tw": "鷹眼望遠鏡", "name_en": "Eagle Scope", "desc": "射程 +12%，暴击 +8%，暴伤 +20%", "desc_tw": "射程 +12%，暴擊 +8%，暴傷 +20%", "desc_en": "+12% Range, +8% Crit & +20% Crit DMG"},
	{"id": "goblin_ledger", "name": "地精黄金账本", "name_tw": "地精黃金賬本", "name_en": "Goblin Gold Ledger", "desc": "击杀赏金 +12%，每波利息倍率 ×1.15 且上限 +12G", "desc_tw": "擊殺賞金 +12%，每波利息倍率 ×1.15 且上限 +12G", "desc_en": "+12% Kill Gold, ×1.15 Interest Rate & +12G Cap"},
	{"id": "giant_slayer", "name": "弑神破甲矛", "name_tw": "弒神破甲矛", "name_en": "Titan Slayer Spear", "desc": "对首领与精英最终增伤 ×1.12，穿透 +2", "desc_tw": "對首領與精英最終增傷 ×1.12，穿透 +2", "desc_en": "×1.12 Boss/Elite DMG & +2 Armor Pierce"},
	{"id": "frost_heart", "name": "凛冬冰晶核", "name_tw": "凜冬冰晶核", "name_en": "Winter Core", "desc": "减速效果增强且对被控敌人最终增伤 ×1.11", "desc_tw": "減速效果增強且對被控敵人最終增傷 ×1.11", "desc_en": "Stronger Slow & ×1.11 DMG vs Slowed"},
	{"id": "arcane_tome", "name": "达拉然秘典", "name_tw": "達拉然秘典", "name_en": "Dalaran Tome", "desc": "全塔伤 +10%、主动技伤 +35%、冷却 -15%（含冲刺），首领灵魂 +1", "desc_tw": "全塔傷 +10%、主動技傷 +35%、冷卻 -15%（含衝刺），首領靈魂 +1", "desc_en": "+10% Tower DMG, +35% Skill DMG, -15% CD & +1 Boss Soul"},
	{"id": "mythic_crown", "name": "诸神合体冠冕", "name_tw": "諸神合體冠冕", "name_en": "Mythic Fusion Crown", "desc": "神话合体神塔伤害 +14% 且合体费 -15%", "desc_tw": "神話合體神塔傷害 +14% 且合體費 -15%", "desc_en": "+14% Mythic DMG & -15% Fusion Cost"}
]

const ABYSS_BLESSINGS: Array[Dictionary] = [
	{"id": "abyss_wrath", "abyss": true, "name": "❂深渊赐福 · 弑神狂怒", "name_tw": "❂深淵賜福 · 弒神狂怒", "name_en": "❂Abyss Blessing: Godslayer", "desc": "可叠加：全军终伤1~3层+10%/4~6层+6%/7+层+3%，穿甲+1.5", "desc_tw": "可疊加：全軍終傷1~3層+10%/4~6層+6%/7+層+3%，穿甲+1.5", "desc_en": "Stackable: Final DMG +10% (1-3) / +6% (4-6) / +3% (7+), +1.5 Pierce"},
	{"id": "abyss_starforge", "abyss": true, "name": "❂深渊赐福 · 星铸神威", "name_tw": "❂深淵賜福 · 星鑄神威", "name_en": "❂Abyss Blessing: Starforge", "desc": "可叠加：立获 2~4⚒ 与金币，星破费 -8%(上限-32%)，星破塔1~3层+10%/4~6层+6%/7+层+3%", "desc_tw": "可疊加：立獲 2~4⚒ 與金幣，星破費 -8%(上限-32%)，星破塔1~3層+10%/4~6層+6%/7+層+3%", "desc_en": "Stackable: +2~4⚒ & Gold, -8% Star Cost (max -32%), Starred DMG +10%/+6%/+3%"},
	{"id": "abyss_chrono", "abyss": true, "name": "❂深渊赐福 · 永恒极速", "name_tw": "❂深淵賜福 · 永恆極速", "name_en": "❂Abyss Blessing: Eternal Haste", "desc": "可叠加：攻速1~3层+10%/4~6层+6%/7+层+3%、暴击+4%、暴伤+18%且冷却+8%", "desc_tw": "可疊加：攻速1~3層+10%/4~6層+6%/7+層+3%、暴擊+4%、暴傷+18%且冷卻+8%", "desc_en": "Stackable: Tower SPD +10%/+6%/+3%, +4% Crit, +18% Crit DMG & +8% CD"}
]

const MUTATORS: Array[Dictionary] = [
	{"id": "greed_rush", "name": "贪婪狂潮", "name_tw": "貪婪狂潮", "name_en": "Greed Rush", "desc": "怪物上限 -8（下限24），击杀赏金 +18% · 灵魂 +35% · 星尘 +25% · 钥匙 +12.5% · 无尽每10波+1⚒", "desc_tw": "怪物上限 -8（下限24），擊殺賞金 +18% · 靈魂 +35% · 星塵 +25% · 鑰匙 +12.5% · 無盡每10波+1⚒", "desc_en": "-8 Cap (min 24); +18% Bounty, +35% Souls, +25% Dust, +12.5% Keys & +1⚒/10 Endless W"},
	{"id": "ironclad", "name": "钢铁洪流", "name_tw": "鋼鐵洪流", "name_en": "Ironclad Legion", "desc": "敌军护甲 +4 且获得 25% 减穿甲抗性，灵魂 +35% · 星尘 +25% · 钥匙 +12.5% · 无尽每10波+1🗝", "desc_tw": "敵軍護甲 +4 且獲得 25% 減穿甲抗性，靈魂 +35% · 星塵 +25% · 鑰匙 +12.5% · 無盡每10波+1🗝", "desc_en": "+4 Enemy Armor & 25% Pierce Resist; +35% Souls, +25% Dust, +12.5% Keys & +1🗝/10 Endless W"},
	{"id": "frenzy_loop", "name": "疾速回环", "name_tw": "疾速回環", "name_en": "Frenzy Loop", "desc": "敌军移速 +25% 且出怪间隔 -15%，灵魂 +40% · 星尘 +35% · 钥匙 +17.5% · 无尽首领灵魂 +1", "desc_tw": "敵軍移速 +25% 且出怪間隔 -15%，靈魂 +40% · 星塵 +35% · 鑰匙 +17.5% · 無盡首領靈魂 +1", "desc_en": "+25% Enemy Speed & -15% spawn interval; +40% Souls, +35% Dust, +17.5% Keys & +1 Endless Boss Soul"}
]

const TALENTS: Array[Dictionary] = [
	{"id": "atk_mastery", "max": 10, "base_cost": 18, "step_cost": 14, "name": "火力专精", "name_tw": "火力專精", "name_en": "Firepower Mastery", "desc": "每级全塔伤害 +3% 且护甲穿透 +0.3（满级+30%/+3.0）", "desc_tw": "每級全塔傷害 +3% 且護甲穿透 +0.3（滿級+30%/+3.0）", "desc_en": "+3% Tower DMG & +0.3 Pierce/lv (max +30%/+3.0)"},
	{"id": "econ_mastery", "max": 10, "base_cost": 16, "step_cost": 10, "name": "黄金储备", "name_tw": "黃金儲備", "name_en": "War Chest", "desc": "每级开局金币 +15G、利息倍率 +3%、利息上限 +4G 且赏金 +1%", "desc_tw": "每級開局金幣 +15G、利息倍率 +3%、利息上限 +4G 且賞金 +1%", "desc_en": "+15 Start Gold, +3% Interest Rate, +4 Interest Cap & +1% Bounty/lv"},
	{"id": "mythic_mastery", "max": 10, "base_cost": 18, "step_cost": 14, "name": "神话共鸣", "name_tw": "神話共鳴", "name_en": "Mythic Resonance", "desc": "每级神话神塔伤害 +2.5% 且暴击 +1%（满级+25%/+10%）", "desc_tw": "每級神話神塔傷害 +2.5% 且暴擊 +1%（滿級+25%/+10%）", "desc_en": "+2.5% Mythic DMG & +1% Crit/lv (max +25%/+10%)"},
	{"id": "cap_mastery", "max": 8, "base_cost": 12, "step_cost": 8, "name": "环阵扩容", "name_tw": "環陣擴容", "name_en": "Ring Capacity", "desc": "每级怪物上限 +1.5（满级+12）且全塔攻速 +1.5%", "desc_tw": "每級怪物上限 +1.5（滿級+12）且全塔攻速 +1.5%", "desc_en": "+1.5 Monster Cap (max +12) & +1.5% Tower SPD/lv"}
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "clear_ch1", "reward_souls": 40, "reward_keys": 1, "name": "翡翠守护者", "name_tw": "翡翠守護者", "name_en": "Emerald Guardian", "desc": "通关第1章第40波", "desc_tw": "通關第1章第40波", "desc_en": "Clear Chapter 1 Wave 40"},
	{"id": "clear_ch2", "reward_souls": 75, "reward_keys": 2, "name": "诺森德破冰者", "name_tw": "諾森德破冰者", "name_en": "Northrend Breaker", "desc": "通关第2章第40波并解锁双宝石槽", "desc_tw": "通關第2章第40波並解鎖雙寶石槽", "desc_en": "Clear Chapter 2 Wave 40 & unlock 2nd Gem Slot"},
	{"id": "clear_ch3", "reward_souls": 120, "reward_keys": 3, "name": "熔岩深渊征服者", "name_tw": "熔岩深淵征服者", "name_en": "Molten Conqueror", "desc": "通关第3章第40波并开启苦痛深渊", "desc_tw": "通關第3章第40波並開啟苦痛深淵", "desc_en": "Clear Chapter 3 Wave 40 & unlock Ascension"},
	{"id": "first_mythic", "reward_souls": 50, "reward_keys": 1, "name": "神话降临", "name_tw": "神話降臨", "name_en": "Mythic Awakening", "desc": "首次合体任意 Lv.6 神话神塔", "desc_tw": "首次合體任意 Lv.6 神話神塔", "desc_en": "Fuse any Lv.6 Mythic God-Tower"},
	{"id": "endless_50", "reward_souls": 95, "reward_keys": 2, "name": "深渊先锋 (W50)", "name_tw": "深淵先鋒 (W50)", "name_en": "Abyss Vanguard (W50)", "desc": "无尽深渊突破至第 50 波", "desc_tw": "無盡深淵突破至第 50 波", "desc_en": "Reach Wave 50 in Endless Abyss"},
	{"id": "endless_70", "reward_souls": 190, "reward_keys": 4, "name": "永恒噬魂领主 (W70)", "name_tw": "永恆噬魂領主 (W70)", "name_en": "Eternal Overlord (W70)", "desc": "无尽深渊突破至第 70 波", "desc_tw": "無盡深淵突破至第 70 波", "desc_en": "Reach Wave 70 in Endless Abyss"}
]

var souls: int = 60
var stardust: int = 120
var silver_keys: int = 3
var gold_keys: int = 2
var selected_hero: String = "blademaster"
var hero_stars: Dictionary = {"blademaster": 1, "archmage": 1, "shadow_hunter": 1}
var talents: Dictionary = {"atk_mastery": 0, "econ_mastery": 0, "mythic_mastery": 0, "cap_mastery": 0}
var best_waves: Dictionary = {0: 0, 1: 0, 2: 0}
var max_ascension_unlocked: int = 0
var selected_ascension: int = 0
var active_mutators: Array[String] = []
var mythic_fused_once: bool = false
var codex_seen: Dictionary = {"ghoul": true, "grunt": true}
var codex_claimed: Dictionary = {}
var ach_claimed: Dictionary = {}
var patrol_last_ts: int = 0
var carnival_day: int = 1
var carnival_last_day_key: String = ""
var carnival_claimed_days: Array[int] = []
var vault_day_key: String = ""
const VAULT_DAILY_TICKETS: int = 2
const VAULT_MAX_TICKETS: int = 5
var vault_tickets: int = VAULT_DAILY_TICKETS
var paragon_lv: int = 0
var highest_endless_title: String = "rank_c"

func _ready() -> void:
	patrol_last_ts = int(Time.get_unix_time_from_system()) - 1800
	load_data()
	_refresh_daily_counters()

func _today_key() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]

func _refresh_daily_counters() -> void:
	var tk: String = _today_key()
	if vault_day_key != tk:
		vault_day_key = tk
		vault_tickets = maxi(vault_tickets, VAULT_DAILY_TICKETS)
	if carnival_last_day_key != tk:
		if carnival_last_day_key != "" and carnival_claimed_days.has(carnival_day):
			carnival_day = mini(7, carnival_day + 1)

func is_chapter_unlocked(tier: int) -> bool:
	if tier <= 0:
		return true
	return is_chapter_cleared(tier - 1)

func is_chapter_cleared(tier: int) -> bool:
	return int(best_waves.get(tier, 0)) >= CAMPAIGN_WAVES

func get_endless_rank_info(wave: int) -> Dictionary:
	if wave >= CAMPAIGN_WAVES + 35:
		return {"grade": "SSS", "title_key": "rank_sss", "color": Color(1.0, 0.32, 0.36)}
	if wave >= CAMPAIGN_WAVES + 25:
		return {"grade": "SS", "title_key": "rank_ss", "color": Color(1.0, 0.68, 0.18)}
	if wave >= CAMPAIGN_WAVES + 15:
		return {"grade": "S", "title_key": "rank_s", "color": Color(0.76, 0.42, 1.0)}
	if wave >= CAMPAIGN_WAVES + 5:
		return {"grade": "A", "title_key": "rank_a", "color": Color(0.35, 0.8, 1.0)}
	return {"grade": "B", "title_key": "rank_c", "color": Color(0.72, 0.82, 0.78)}

func record_wave_progress(tier: int, wave: int, ascension_used: int, is_campaign_clear: bool = false) -> void:
	var prev: int = int(best_waves.get(tier, 0))
	if wave > prev:
		best_waves[tier] = wave
	var can_unlock_asc: bool = is_campaign_clear or wave >= CAMPAIGN_WAVES + 10
	if wave >= CAMPAIGN_WAVES and can_unlock_asc and tier == 2:
		if max_ascension_unlocked == 0:
			max_ascension_unlocked = 1
		elif ascension_used >= max_ascension_unlocked and max_ascension_unlocked < 10:
			max_ascension_unlocked = mini(10, ascension_used + 1)
	if wave >= CAMPAIGN_WAVES + 5:
		var order: Array[String] = ["rank_c", "rank_a", "rank_s", "rank_ss", "rank_sss"]
		var cur_k: String = str(get_endless_rank_info(wave)["title_key"])
		if order.find(cur_k) > order.find(highest_endless_title):
			highest_endless_title = cur_k
	save_data()

func get_combat_power() -> int:
	var cp: int = 600
	var h_star: int = int(hero_stars.get(selected_hero, 1))
	cp += h_star * 120
	for hk in HEROES.keys():
		if str(hk) != selected_hero:
			cp += maxi(0, int(hero_stars.get(hk, 1)) - 1) * 35
	for tid in talents.keys():
		cp += int(talents[tid]) * 45
	cp += paragon_lv * 20
	cp += GemSystem.get_gem_combat_power()
	return cp

func get_total_talent_levels() -> int:
	var tot: int = 0
	for tid in talents.keys():
		tot += int(talents[tid])
	return tot

func is_endgame_shrine_unlocked() -> bool:
	return get_total_talent_levels() >= 32 or is_chapter_cleared(2)

func get_paragon_cost() -> int:
	return 105 + paragon_lv * 10

func can_upgrade_paragon() -> bool:
	return is_endgame_shrine_unlocked() and paragon_lv < PARAGON_MAX_LV and souls >= get_paragon_cost()

func upgrade_paragon() -> bool:
	if not can_upgrade_paragon():
		return false
	souls -= get_paragon_cost()
	paragon_lv += 1
	save_data()
	return true

func can_exchange_stardust_for_key(is_gold: bool) -> bool:
	var cost: int = EXCHANGE_GOLD_DUST_COST if is_gold else EXCHANGE_SILVER_DUST_COST
	return stardust >= cost

func exchange_stardust_for_key(is_gold: bool) -> bool:
	if not can_exchange_stardust_for_key(is_gold):
		return false
	var cost: int = EXCHANGE_GOLD_DUST_COST if is_gold else EXCHANGE_SILVER_DUST_COST
	stardust -= cost
	if is_gold:
		gold_keys += 1
	else:
		silver_keys += 1
	save_data()
	return true

func can_exchange_souls_for_gold_key() -> bool:
	return is_endgame_shrine_unlocked() and souls >= EXCHANGE_SOUL_GOLD_KEY_COST

func exchange_souls_for_gold_key() -> bool:
	if not can_exchange_souls_for_gold_key():
		return false
	souls -= EXCHANGE_SOUL_GOLD_KEY_COST
	gold_keys += 1
	save_data()
	return true

func get_talent_level(tid: String) -> int:
	return int(talents.get(tid, 0))

func upgrade_talent(tid: String) -> bool:
	for meta in TALENTS:
		if str(meta["id"]) == tid:
			var lv: int = get_talent_level(tid)
			if lv >= int(meta["max"]):
				return false
			var cost: int = int(meta["base_cost"]) + lv * int(meta["step_cost"])
			if souls < cost:
				return false
			souls -= cost
			talents[tid] = lv + 1
			save_data()
			return true
	return false

func upgrade_hero_star(hid: String) -> bool:
	var cur: int = int(hero_stars.get(hid, 1))
	if cur >= 5:
		return false
	var cost: int = 60 * cur
	if souls < cost:
		return false
	souls -= cost
	hero_stars[hid] = cur + 1
	save_data()
	return true

func mark_enemy_seen(eid: String) -> void:
	if not codex_seen.has(eid):
		codex_seen[eid] = true

func is_achievement_unlocked(aid: String) -> bool:
	var max_w: int = maxi(int(best_waves.get(0, 0)), maxi(int(best_waves.get(1, 0)), int(best_waves.get(2, 0))))
	match aid:
		"clear_ch1":
			return is_chapter_cleared(0)
		"clear_ch2":
			return is_chapter_cleared(1)
		"clear_ch3":
			return is_chapter_cleared(2)
		"first_mythic":
			return mythic_fused_once
		"endless_50":
			return max_w >= CAMPAIGN_WAVES + 10
		"endless_70":
			return max_w >= CAMPAIGN_WAVES + 30
	return false

func get_achievement_progress(aid: String) -> Vector2i:
	var max_w: int = maxi(int(best_waves.get(0, 0)), maxi(int(best_waves.get(1, 0)), int(best_waves.get(2, 0))))
	match aid:
		"clear_ch1":
			return Vector2i(mini(CAMPAIGN_WAVES, int(best_waves.get(0, 0))), CAMPAIGN_WAVES)
		"clear_ch2":
			return Vector2i(mini(CAMPAIGN_WAVES, int(best_waves.get(1, 0))), CAMPAIGN_WAVES)
		"clear_ch3":
			return Vector2i(mini(CAMPAIGN_WAVES, int(best_waves.get(2, 0))), CAMPAIGN_WAVES)
		"first_mythic":
			return Vector2i(1 if mythic_fused_once else 0, 1)
		"endless_50":
			return Vector2i(mini(CAMPAIGN_WAVES + 10, max_w), CAMPAIGN_WAVES + 10)
		"endless_70":
			return Vector2i(mini(CAMPAIGN_WAVES + 30, max_w), CAMPAIGN_WAVES + 30)
	return Vector2i(0, 1)

func claim_all_codex() -> int:
	var count: int = 0
	for eid in ENEMIES.keys():
		if bool(codex_seen.get(eid, false)) and not bool(codex_claimed.get(eid, false)):
			codex_claimed[eid] = true
			souls += 15
			stardust += 25
			count += 1
	if count > 0:
		save_data()
	return count

func claim_achievement(aid: String) -> bool:
	if bool(ach_claimed.get(aid, false)) or not is_achievement_unlocked(aid):
		return false
	for meta in ACHIEVEMENTS:
		if str(meta["id"]) == aid:
			ach_claimed[aid] = true
			souls += int(meta["reward_souls"])
			gold_keys += int(meta["reward_keys"])
			save_data()
			return true
	return false

func get_patrol_elapsed_sec() -> int:
	var now_ts: int = int(Time.get_unix_time_from_system())
	return clampi(now_ts - patrol_last_ts, 0, 43200)

func _calc_patrol_rewards(sec: int) -> Dictionary:
	var clamped_sec: int = clampi(sec, 0, 43200)
	var mins: float = float(clamped_sec) / 60.0
	var ch_prog: int = int(is_chapter_cleared(0)) + int(is_chapter_cleared(1)) + int(is_chapter_cleared(2))
	var prog_mul: float = 1.0 + float(ch_prog) * 0.18
	var ready: bool = clamped_sec >= 300
	var gain_souls: int = maxi(1, int(round(mins * 0.12 * prog_mul))) if ready else int(round(mins * 0.12 * prog_mul))
	var gain_dust: int = maxi(3, int(round(mins * 0.35 * prog_mul))) if ready else int(round(mins * 0.35 * prog_mul))
	var gain_silver: int = mini(2, int(mins / 180.0))
	var has_gem: bool = mins >= 15.0
	var pat_r: int = 3 if (mins >= 660.0 and ch_prog >= 3) else (2 if (mins >= 360.0 or (mins >= 180.0 and ch_prog >= 2)) else (1 if mins >= 90.0 else 0))
	return {
		"ready": ready,
		"sec": clamped_sec,
		"mins": mins,
		"souls": gain_souls,
		"dust": gain_dust,
		"silver": gain_silver,
		"has_gem": has_gem,
		"gem_rarity": pat_r if has_gem else -1,
		"prog_mul": prog_mul,
		"ch_prog": ch_prog
	}

func preview_patrol_rewards() -> Dictionary:
	return _calc_patrol_rewards(get_patrol_elapsed_sec())

func claim_patrol_rewards() -> Dictionary:
	var est: Dictionary = preview_patrol_rewards()
	if not bool(est.get("ready", false)):
		return {}
	var gain_souls: int = int(est["souls"])
	var gain_dust: int = int(est["dust"])
	var gain_silver: int = int(est["silver"])
	souls += gain_souls
	stardust += gain_dust
	silver_keys += gain_silver
	var gem: Dictionary = {}
	if bool(est.get("has_gem", false)):
		gem = GemSystem.roll_gem(int(est["gem_rarity"]))
	patrol_last_ts = int(Time.get_unix_time_from_system())
	save_data()
	return {"souls": gain_souls, "dust": gain_dust, "silver": gain_silver, "gem": gem}

func claim_carnival_today() -> Dictionary:
	_refresh_daily_counters()
	if carnival_claimed_days.has(carnival_day):
		return {}
	carnival_claimed_days.append(carnival_day)
	carnival_last_day_key = _today_key()
	var s_gain: int = 25 + carnival_day * 12
	var d_gain: int = 40 + carnival_day * 15
	var k_gain: int = 2 if carnival_day == 7 else 1
	souls += s_gain
	stardust += d_gain
	gold_keys += k_gain
	var bonus_gem: Dictionary = {}
	if carnival_day == 3 or carnival_day == 7:
		bonus_gem = GemSystem.roll_gem(3 if carnival_day == 7 else 2)
	save_data()
	return {"day": carnival_day, "souls": s_gain, "dust": d_gain, "gold_keys": k_gain, "gem": bonus_gem}

func _sign_json(json_str: String) -> String:
	return (json_str + "|" + HMAC_SALT).sha256_text()

func save_data() -> void:
	var payload: Dictionary = {
		"lang": I18n.lang,
		"bgm": AudioManager.bgm_enabled,
		"sfx": AudioManager.sfx_enabled,
		"souls": souls,
		"stardust": stardust,
		"silver_keys": silver_keys,
		"gold_keys": gold_keys,
		"selected_hero": selected_hero,
		"hero_stars": hero_stars,
		"talents": talents,
		"best_waves": {"0": int(best_waves.get(0, 0)), "1": int(best_waves.get(1, 0)), "2": int(best_waves.get(2, 0))},
		"max_ascension_unlocked": max_ascension_unlocked,
		"selected_ascension": selected_ascension,
		"active_mutators": active_mutators,
		"mythic_fused_once": mythic_fused_once,
		"codex_seen": codex_seen,
		"codex_claimed": codex_claimed,
		"ach_claimed": ach_claimed,
		"patrol_last_ts": patrol_last_ts,
		"carnival_day": carnival_day,
		"carnival_last_day_key": carnival_last_day_key,
		"carnival_claimed_days": carnival_claimed_days,
		"vault_day_key": vault_day_key,
		"vault_tickets": vault_tickets,
		"paragon_lv": paragon_lv,
		"highest_endless_title": highest_endless_title,
		"gems": GemSystem.serialize()
	}
	var raw_json: String = JSON.stringify(payload)
	var wrapper: Dictionary = {"data": raw_json, "sig": _sign_json(raw_json)}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(wrapper))
		f.close()

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		GemSystem.deserialize({})
		return
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var wrap: Dictionary = parsed
	var raw_json: String = str(wrap.get("data", ""))
	var sig: String = str(wrap.get("sig", ""))
	if raw_json == "" or _sign_json(raw_json) != sig:
		return
	var data_var: Variant = JSON.parse_string(raw_json)
	if typeof(data_var) != TYPE_DICTIONARY:
		return
	var d: Dictionary = data_var
	I18n.set_lang(str(d.get("lang", "zh_cn")))
	AudioManager.bgm_enabled = bool(d.get("bgm", true))
	AudioManager.sfx_enabled = bool(d.get("sfx", true))
	souls = int(d.get("souls", 60))
	stardust = int(d.get("stardust", 120))
	silver_keys = int(d.get("silver_keys", 3))
	gold_keys = int(d.get("gold_keys", 2))
	selected_hero = str(d.get("selected_hero", "blademaster"))
	var hs: Dictionary = d.get("hero_stars", {})
	for k in hero_stars.keys():
		if hs.has(k):
			hero_stars[k] = int(hs[k])
	var tl: Dictionary = d.get("talents", {})
	for k in talents.keys():
		if tl.has(k):
			talents[k] = int(tl[k])
	var bw: Dictionary = d.get("best_waves", {})
	for t in [0, 1, 2]:
		best_waves[t] = int(bw.get(str(t), bw.get(t, 0)))
	max_ascension_unlocked = int(d.get("max_ascension_unlocked", 0))
	selected_ascension = clampi(int(d.get("selected_ascension", 0)), 0, max_ascension_unlocked)
	active_mutators.clear()
	for m in d.get("active_mutators", []):
		active_mutators.append(str(m))
	mythic_fused_once = bool(d.get("mythic_fused_once", false))
	codex_seen = (d.get("codex_seen", {"ghoul": true}) as Dictionary).duplicate(true)
	codex_claimed = (d.get("codex_claimed", {}) as Dictionary).duplicate(true)
	ach_claimed = (d.get("ach_claimed", {}) as Dictionary).duplicate(true)
	patrol_last_ts = int(d.get("patrol_last_ts", patrol_last_ts))
	carnival_day = clampi(int(d.get("carnival_day", 1)), 1, 7)
	carnival_last_day_key = str(d.get("carnival_last_day_key", ""))
	carnival_claimed_days.clear()
	for cd in d.get("carnival_claimed_days", []):
		carnival_claimed_days.append(int(cd))
	vault_day_key = str(d.get("vault_day_key", ""))
	vault_tickets = clampi(int(d.get("vault_tickets", VAULT_DAILY_TICKETS)), 0, VAULT_MAX_TICKETS)
	paragon_lv = clampi(int(d.get("paragon_lv", 0)), 0, PARAGON_MAX_LV)
	highest_endless_title = str(d.get("highest_endless_title", "rank_c"))
	GemSystem.deserialize(d.get("gems", {}))

func has_battle_checkpoint() -> bool:
	return FileAccess.file_exists(BATTLE_SAVE_PATH)

func save_battle_checkpoint(state: Dictionary) -> void:
	var raw_json: String = JSON.stringify(state)
	var wrap: Dictionary = {"data": raw_json, "sig": _sign_json(raw_json)}
	var f: FileAccess = FileAccess.open(BATTLE_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(wrap))
		f.close()

func load_battle_checkpoint() -> Dictionary:
	if not FileAccess.file_exists(BATTLE_SAVE_PATH):
		return {}
	var f: FileAccess = FileAccess.open(BATTLE_SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var wrap: Dictionary = parsed
	var raw_json: String = str(wrap.get("data", ""))
	if raw_json == "" or _sign_json(raw_json) != str(wrap.get("sig", "")):
		return {}
	var st: Variant = JSON.parse_string(raw_json)
	return st if typeof(st) == TYPE_DICTIONARY else {}

func clear_battle_checkpoint() -> void:
	if FileAccess.file_exists(BATTLE_SAVE_PATH):
		DirAccess.remove_absolute(BATTLE_SAVE_PATH)
