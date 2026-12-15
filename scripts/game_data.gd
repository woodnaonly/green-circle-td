extends Node

const SAVE_PATH: String = "user://save_v14.dat"
const BATTLE_SAVE_PATH: String = "user://battle_resume_v14.dat"
const HMAC_SALT: String = "WarcraftGreenCircleTD_v14_EndlessAbyss2"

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
		"boss_label": "炼狱炎魔 / 恐惧魔王",
		"boss_label_tw": "煉獄炎魔 / 恐懼魔王",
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
		"rec_cp": 1200,
		"start_gold": 260,
		"hp_mul": 3.05,
		"monster_cap": 40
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
		"desc_en": "Connected figure-8 frost loops; clear W30 to unlock 2nd Gem Slot (12 total)",
		"ring_tag": "❄ 8字双环互通 · ❖ 解锁双宝石槽",
		"ring_tag_tw": "❄ 8字雙環互通 · ❖ 解鎖雙寶石槽",
		"ring_tag_en": "❄ Dual-Loop · ❖ 2nd Gem Slot",
		"boss_label": "冰霜骨龙 / 巫妖冰封",
		"boss_label_tw": "冰霜骨龍 / 巫妖冰封",
		"boss_label_en": "Frost Wyrm & Ice Seal",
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
		"rec_cp": 3500,
		"start_gold": 435,
		"hp_mul": 6.15,
		"monster_cap": 46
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
		"boss_label": "巫妖之王 / 熔核领主",
		"boss_label_tw": "巫妖之王 / 熔核領主",
		"boss_label_en": "Lich Lord & Magma Core",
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
		"rec_cp": 7800,
		"start_gold": 560,
		"hp_mul": 7.65,
		"monster_cap": 52
	}
]

const TOWERS: Dictionary = {
	"archer": {
		"name": "神箭塔", "name_tw": "神箭塔", "name_en": "Archer Tower",
		"cost": 85, "up_cost": [75, 140, 280, 450],
		"dmg": 21.0, "rate": 0.52, "range": 235.0,
		"color": Color(0.32, 0.86, 0.42),
		"sprite": "res://assets/sprites/towers/tower_archer.png",
		"turret": "res://assets/sprites/towers/turret_archer.png",
		"branches": [
			{"id": "sniper", "name": "鹰眼狙击", "name_tw": "鷹眼狙擊", "name_en": "Deadeye Sniper", "desc": "射程+35%、攻速+10%，必中无视闪避，高暴击+12穿透，首领/精英2.45倍", "desc_tw": "射程+35%、攻速+10%，必中無視閃避，高暴擊+12穿透，首領/精英2.45倍", "desc_en": "+35% Range, +10% SPD, True-Sight, +12 Pierce & 1.95x/2.45x Boss"},
			{"id": "multishot", "name": "疾风连弩", "name_tw": "疾風連弩", "name_en": "Gale Multishot", "desc": "攻速+20%、+10穿透，齐射3支箭矢（单目标1.85倍聚焦）", "desc_tw": "攻速+20%、+10穿透，齊射3支箭矢（單目標1.85倍聚焦）", "desc_en": "+20% SPD, +10 Pierce, 3-arrow volley (1.85x solo focus)"}
		]
	},
	"frost": {
		"name": "寒冰塔", "name_tw": "寒冰塔", "name_en": "Frost Tower",
		"cost": 95, "up_cost": [80, 150, 300, 480],
		"dmg": 17.0, "rate": 0.72, "range": 210.0,
		"color": Color(0.35, 0.78, 1.0),
		"sprite": "res://assets/sprites/towers/tower_frost.png",
		"branches": [
			{"id": "blizzard_spire", "name": "极寒冰环", "name_tw": "極寒冰環", "name_en": "Glacial Nova", "desc": "攻速+16%、+8穿透，冰环50%减速+破甲，对减速/冰冻1.70/2.05倍（小群聚焦）", "desc_tw": "攻速+16%、+8穿透，冰環50%減速+破甲，對減速/冰凍1.70/2.05倍（小群聚焦）", "desc_en": "+16% SPD, +8 Pierce, 50% slow+shred, 1.70x/2.05x chill (pack focus)"},
			{"id": "ice_lance", "name": "碎冰魔枪", "name_tw": "碎冰魔槍", "name_en": "Shatter Lance", "desc": "攻速+24%、+12穿透，对减速/冰冻3.60/4.40倍必中碎冰并破甲", "desc_tw": "攻速+24%、+12穿透，對減速/冰凍3.60/4.40倍必中碎冰並破甲", "desc_en": "+24% SPD, +12 Pierce, 3.60x/4.40x shatter DMG + shred vs slow/frozen"}
		]
	},
	"poison": {
		"name": "剧毒塔", "name_tw": "劇毒塔", "name_en": "Poison Tower",
		"cost": 95, "up_cost": [80, 150, 300, 480],
		"dmg": 16.0, "rate": 0.66, "range": 215.0,
		"color": Color(0.55, 0.94, 0.22),
		"sprite": "res://assets/sprites/towers/tower_poison.png",
		"branches": [
			{"id": "venom_lord", "name": "腐化蚀骨", "name_tw": "腐化蝕骨", "name_en": "Corrosive Venom", "desc": "攻速+18%、+11穿透，叠毒破甲+禁疗，2.15倍/首领2.70倍噬咬", "desc_tw": "攻速+18%、+11穿透，疊毒破甲+禁療，2.15倍/首領2.70倍噬咬", "desc_en": "+18% SPD, +11 Pierce, stack DoT+shred & 2.15x/2.70x Boss bite"},
			{"id": "plague_cloud", "name": "瘟疫毒雾", "name_tw": "瘟疫毒霧", "name_en": "Plague Miasma", "desc": "攻速+14%、+8穿透，大范围毒云破甲+禁疗（小群聚焦）并死亡传染", "desc_tw": "攻速+14%、+8穿透，大範圍毒雲破甲+禁療（小群聚焦）並死亡傳染", "desc_en": "+14% SPD, +8 Pierce, wide splash DoT+shred (pack focus) & contagion"}
		]
	},
	"cannon": {
		"name": "重炮塔", "name_tw": "重砲塔", "name_en": "Siege Cannon",
		"cost": 115, "up_cost": [95, 175, 340, 540],
		"dmg": 39.0, "rate": 1.12, "range": 225.0,
		"color": Color(1.0, 0.56, 0.2),
		"sprite": "res://assets/sprites/towers/tower_cannon.png",
		"turret": "res://assets/sprites/towers/turret_cannon.png",
		"branches": [
			{"id": "cluster_bomb", "name": "集束轰炸", "name_tw": "集束轟炸", "name_en": "Cluster Mortar", "desc": "可对空、攻速+12%、+6穿透，超大溅射破甲并分裂高伤子炸弹", "desc_tw": "可對空、攻速+12%、+6穿透，超大濺射破甲並分裂高傷子炸彈", "desc_en": "Anti-air, +12% SPD, +6 Pierce, wide shred splash & cluster bombs"},
			{"id": "siege_breaker", "name": "震地巨炮", "name_tw": "震地巨砲", "name_en": "Earthshaker", "desc": "攻速+15%、+11穿透，2.35倍/首领3.10倍震地破甲并28%震晕", "desc_tw": "攻速+15%、+11穿透，2.35倍/首領3.10倍震地破甲並28%震暈", "desc_en": "+15% SPD, +11 Pierce, 2.35x/3.10x Boss crush, shred & 28% Stun"}
		]
	},
	"lightning": {
		"name": "雷霆塔", "name_tw": "雷霆塔", "name_en": "Lightning Spire",
		"cost": 110, "up_cost": [90, 170, 330, 520],
		"dmg": 29.0, "rate": 0.78, "range": 230.0,
		"color": Color(0.62, 0.52, 1.0),
		"sprite": "res://assets/sprites/towers/tower_lightning.png",
		"branches": [
			{"id": "chain_storm", "name": "狂雷闪电链", "name_tw": "狂雷閃電鏈", "name_en": "Tempest Chain", "desc": "攻速+20%、+10穿透，弹跳6目标并感电+20%（单目标90%回响）", "desc_tw": "攻速+20%、+10穿透，彈跳6目標並感電+20%（單目標90%迴響）", "desc_en": "+20% SPD, +10 Pierce, 6 chains +20% shock (90% solo echo)"},
			{"id": "thunder_orb", "name": "天罚雷神", "name_tw": "天罰雷神", "name_en": "Wrath Conduit", "desc": "高频+10穿透天雷，1.80倍轰击首领/精英/飞行（单目标1.65倍聚焦）", "desc_tw": "高頻+10穿透天雷，1.80倍轟擊首領/精英/飛行（單目標1.65倍聚焦）", "desc_en": "Rapid +10 Pierce smite (1.80x vs Boss/Elite/Air, 1.65x solo)"}
		]
	},
	"aura": {
		"name": "战鼓光环塔", "name_tw": "戰鼓光環塔", "name_en": "War Drum Aura",
		"cost": 110, "up_cost": [90, 160, 330, 530],
		"dmg": 12.0, "rate": 0.95, "range": 280.0,
		"color": Color(1.0, 0.82, 0.28),
		"sprite": "res://assets/sprites/towers/tower_aura.png",
		"branches": [
			{"id": "war_drum", "name": "嗜血战鼓", "name_tw": "嗜血戰鼓", "name_en": "Bloodlust Drums", "desc": "周围友塔伤害+44%、攻速+34%、暴击+8%", "desc_tw": "周圍友塔傷害+44%、攻速+34%、暴擊+8%", "desc_en": "Nearby towers +44% DMG, +34% SPD & +8% Crit"},
			{"id": "gold_totem", "name": "财神圣坛", "name_tw": "財神聖壇", "name_en": "Fortune Totem", "desc": "周围赏金+34%、友塔伤害+28%/攻速+22%，暴击率+16%起（至高+30%）", "desc_tw": "周圍賞金+34%、友塔傷害+28%/攻速+22%，暴擊率+16%起（至高+30%）", "desc_en": "Nearby +34% Bounty, +28% DMG/+22% SPD & +16% Crit (up to +30%)"}
		]
	}
}

const MYTHIC_TOWERS: Dictionary = {
	"frost_dragon": {
		"p1": "frost", "p2": "lightning", "cost": 880,
		"name": "冰霜巨龙栖木", "name_tw": "冰霜巨龍棲木", "name_en": "Frost Wyrm Roost",
		"dmg": 385.0, "rate": 0.58, "range": 300.0,
		"color": Color(0.38, 0.88, 1.0),
		"sprite": "res://assets/sprites/towers/tower_frost_dragon.png",
		"desc": "寒冰+雷霆合体：冰雷吐息+12穿透破甲，连锁5目标并深度冻结（单首领触发65%回响）",
		"desc_tw": "寒冰+雷霆合體：冰雷吐息+12穿透破甲，連鎖5目標並深度凍結（單首領觸發65%迴響）",
		"desc_en": "Frost+Lightning: +12 Pierce & shred cryo-chain across 5 foes (65% solo echo)"
	},
	"plague_doom": {
		"p1": "poison", "p2": "cannon", "cost": 880,
		"name": "瘟疫末日巨炮", "name_tw": "瘟疫末日巨砲", "name_en": "Plague Doom Cannon",
		"dmg": 485.0, "rate": 0.72, "range": 295.0,
		"color": Color(0.68, 0.96, 0.24),
		"sprite": "res://assets/sprites/towers/tower_plague_doom.png",
		"desc": "剧毒+重炮合体：大范围腐蚀核爆+碎甲+14秒禁疗",
		"desc_tw": "劇毒+重砲合體：大範圍腐蝕核爆+碎甲+14秒禁療",
		"desc_en": "Poison+Cannon: Massive corrosive blast, armor shred & 14s anti-heal"
	},
	"lunar_temple": {
		"p1": "archer", "p2": "aura", "cost": 890,
		"name": "月神裁决圣殿", "name_tw": "月神裁決聖殿", "name_en": "Lunar Judgment Temple",
		"dmg": 410.0, "rate": 0.54, "range": 320.0,
		"color": Color(0.95, 0.88, 1.0),
		"sprite": "res://assets/sprites/towers/tower_lunar_temple.png",
		"desc": "神箭+光环合体：降下5道+12穿透无视护甲月火真伤并增幅全队（单目标1.85倍聚焦）",
		"desc_tw": "神箭+光環合體：降下5道+12穿透無視護甲月火真傷並增幅全隊（單目標1.85倍聚焦）",
		"desc_en": "Archer+Aura: 5-target +12 Pierce true lunar beams + aura (1.85x solo focus)"
	},
	"storm_shrine": {
		"p1": "archer", "p2": "lightning", "cost": 890,
		"name": "雷暴神箭祭坛", "name_tw": "雷暴神箭祭壇", "name_en": "Tempest Arrow Shrine",
		"dmg": 250.0, "rate": 0.46, "range": 310.0,
		"color": Color(0.56, 0.68, 1.0),
		"sprite": "res://assets/sprites/towers/tower_storm_shrine.png",
		"desc": "神箭+雷霆合体：4连齐射×4次跳跃闪电箭雨，+14穿透且单目标高额聚焦",
		"desc_tw": "神箭+雷霆合體：4連齊射×4次跳躍閃電箭雨，+14穿透且單目標高額聚焦",
		"desc_en": "Archer+Lightning: 4-arrow volley × 4-chain storm arcs, +14 pierce & single-target focus"
	},
	"cryo_fortress": {
		"p1": "cannon", "p2": "frost", "cost": 880,
		"name": "极寒冰爆要塞", "name_tw": "極寒冰爆要塞", "name_en": "Absolute Zero Fortress",
		"dmg": 505.0, "rate": 0.72, "range": 290.0,
		"color": Color(0.45, 0.84, 0.98),
		"sprite": "res://assets/sprites/towers/tower_cryo_fortress.png",
		"desc": "重炮+寒冰合体：绝对零度重炮+10穿透，范围冰封、破甲与1.85倍冰冻碎冰",
		"desc_tw": "重砲+寒冰合體：絕對零度重砲+10穿透，範圍冰封、破甲與1.85倍冰凍碎冰",
		"desc_en": "Cannon+Frost: +10 Pierce subzero blast freezing & shredding for 1.85x frozen shatter"
	},
	"wither_altar": {
		"p1": "poison", "p2": "aura", "cost": 880,
		"name": "凋零巫毒祭坛", "name_tw": "凋零巫毒祭壇", "name_en": "Wither Voodoo Altar",
		"dmg": 310.0, "rate": 0.56, "range": 300.0,
		"color": Color(0.72, 0.42, 0.95),
		"sprite": "res://assets/sprites/towers/tower_wither_altar.png",
		"desc": "剧毒+光环合体：310基础+8穿透+1.8%最大生命真伤(单体2.15倍)+18破甲与禁疗光环",
		"desc_tw": "劇毒+光環合體：310基礎+8穿透+1.8%最大生命真傷(單體2.15倍)+18破甲與禁療光環",
		"desc_en": "Poison+Aura: 310 DMG +8 Pierce + 1.8% Max-HP true burn (2.15x solo focus) + 18 shred & anti-heal aura"
	}
}

const BONDS: Array[Dictionary] = [
	{"id": "frost_shatter", "req": ["frost", "cannon"], "name": "碎冰重击", "name_tw": "碎冰重擊", "name_en": "Cryo Shatter", "desc": "重炮+25%/寒冰与冰龙+15%对减速敌军伤害", "desc_tw": "重砲+25%/寒冰與冰龍+15%對減速敵軍傷害", "desc_en": "+25% Cannon & +15% Frost/Wyrm DMG vs slowed"},
	{"id": "storm_hunt", "req": ["archer", "lightning"], "name": "风雷狩猎", "name_tw": "風雷狩獵", "name_en": "Storm Hunt", "desc": "神箭与雷霆攻速+20%", "desc_tw": "神箭與雷霆攻速+20%", "desc_en": "+20% Archer & Lightning SPD"},
	{"id": "toxic_rot", "req": ["poison", "frost"], "name": "寒毒蚀心", "name_tw": "寒毒蝕心", "name_en": "Venom Chill", "desc": "中毒移速-12%、毒伤+22%，冰毒同中易伤+12%", "desc_tw": "中毒移速-12%、毒傷+22%，冰毒同中易傷+12%", "desc_en": "Poisoned -12% spd, +22% DoT & +12% DMG if chilled"},
	{"id": "war_volley", "req": ["archer", "aura"], "name": "精灵战歌", "name_tw": "精靈戰歌", "name_en": "Elven Warcry", "desc": "全军暴击率+10%且暴击伤害+20%", "desc_tw": "全軍暴擊率+10%且暴擊傷害+20%", "desc_en": "+10% Global Crit & +20% Crit DMG"},
	{"id": "siege_thunder", "req": ["cannon", "lightning"], "name": "雷火轰鸣", "name_tw": "雷火轟鳴", "name_en": "Thunder Siege", "desc": "溅射与闪电链伤害+18%", "desc_tw": "濺射與閃電鏈傷害+18%", "desc_en": "+18% Splash & Chain DMG"},
	{"id": "dark_ritual", "req": ["poison", "aura"], "name": "巫毒祭礼", "name_tw": "巫毒祭禮", "name_en": "Voodoo Rite", "desc": "首领与精英承受伤害+22%", "desc_tw": "首領與精英承受傷害+22%", "desc_en": "+22% DMG to Bosses & Elites"}
]

const HEROES: Dictionary = {
	"blademaster": {
		"name": "剑圣 · 萨穆罗", "name_tw": "劍聖 · 薩穆羅", "name_en": "Blademaster Samuro",
		"role": "近战暴击 / 剑刃风暴", "role_tw": "近戰暴擊 / 劍刃風暴", "role_en": "Melee Crit / Bladestorm",
		"ult_name": "剑刃风暴", "ult_name_tw": "劍刃風暴", "ult_name_en": "Bladestorm",
		"dmg": 58.0, "rate": 0.46, "range": 162.0, "speed": 285.0,
		"portrait": "res://assets/sprites/heroes/hero_blademaster.png",
		"anim": "res://assets/sprites/heroes/blademaster_anim.png",
		"color": Color(1.0, 0.36, 0.26)
	},
	"archmage": {
		"name": "大法师 · 安东尼达斯", "name_tw": "大法師 · 安東尼達斯", "name_en": "Archmage Antonidas",
		"role": "远程奥术 / 辉煌光环减CD", "role_tw": "遠程奧術 / 輝煌光環減CD", "role_en": "Arcane AoE / Cooldown Aura",
		"ult_name": "奥术流星雨", "ult_name_tw": "奧術流星雨", "ult_name_en": "Arcane Meteor Shower",
		"dmg": 54.0, "rate": 0.54, "range": 255.0, "speed": 240.0,
		"portrait": "res://assets/sprites/heroes/hero_archmage.png",
		"anim": "res://assets/sprites/heroes/archmage_anim.png",
		"color": Color(0.36, 0.78, 1.0)
	},
	"shadow_hunter": {
		"name": "暗影猎手 · 沃金", "name_tw": "暗影獵手 · 沃金", "name_en": "Shadow Hunter Vol'jin",
		"role": "弹射巫毒 / 妖术破甲增伤", "role_tw": "彈射巫毒 / 妖術破甲增傷", "role_en": "Glaive Bounce / Hex Vulnerability",
		"ult_name": "毒蛇守卫图腾阵", "ult_name_tw": "毒蛇守衛圖騰陣", "ult_name_en": "Serpent Ward Totems",
		"dmg": 49.0, "rate": 0.52, "range": 245.0, "speed": 250.0,
		"portrait": "res://assets/sprites/heroes/hero_shadow_hunter.png",
		"anim": "res://assets/sprites/heroes/shadow_hunter_anim.png",
		"color": Color(0.72, 0.42, 0.98)
	}
}

const ENEMIES: Dictionary = {
	"ghoul": {"name": "食尸鬼", "name_tw": "食屍鬼", "name_en": "Ghoul", "hp": 115.0, "spd": 114.0, "armor": 1.0, "gold": 5, "sprite": "res://assets/sprites/enemies/ghoul_walk.png"},
	"grunt": {"name": "兽人步兵", "name_tw": "獸人步兵", "name_en": "Orc Grunt", "hp": 180.0, "spd": 98.0, "armor": 3.0, "gold": 7, "sprite": "res://assets/sprites/enemies/grunt_walk.png"},
	"troll": {"name": "巨魔猎头者", "name_tw": "巨魔獵頭者", "name_en": "Troll Berserker", "hp": 155.0, "spd": 122.0, "armor": 2.0, "gold": 8, "regen": 6.0, "sprite": "res://assets/sprites/enemies/troll_walk.png"},
	"gargoyle": {"name": "石像鬼(飞行)", "name_tw": "石像鬼(飛行)", "name_en": "Gargoyle (Flyer)", "hp": 150.0, "spd": 132.0, "armor": 2.0, "gold": 9, "flying": true, "sprite": "res://assets/sprites/enemies/gargoyle_walk.png"},
	"knight": {"name": "重甲死亡骑士", "name_tw": "重甲死亡騎士", "name_en": "Death Knight", "hp": 295.0, "spd": 90.0, "armor": 8.0, "gold": 11, "sprite": "res://assets/sprites/enemies/knight_walk.png"},
	"shade": {"name": "暗影怨灵", "name_tw": "暗影怨靈", "name_en": "Shadow Shade", "hp": 165.0, "spd": 138.0, "armor": 3.0, "gold": 10, "evasion": 0.16, "sprite": "res://assets/sprites/enemies/shade_walk.png"},
	"abomination": {"name": "缝合憎恶", "name_tw": "縫合憎惡", "name_en": "Abomination", "hp": 390.0, "spd": 78.0, "armor": 6.0, "gold": 14, "regen": 14.0, "sprite": "res://assets/sprites/enemies/abomination_walk.png"},
	"goblin_bounty": {"name": "赏金哥布林大王", "name_tw": "賞金哥布林大王", "name_en": "Goblin Bounty King", "hp": 1220.0, "spd": 112.0, "armor": 4.0, "gold": 240, "boss": true, "bounty_boss": true, "sprite": "res://assets/sprites/enemies/goblin_bounty_walk.png", "cast_sprite": "res://assets/sprites/enemies/goblin_bounty_cast.png", "death_sprite": "res://assets/sprites/enemies/goblin_bounty_death.png"},
	"xp_sage": {"name": "星辉经验魔灵", "name_tw": "星輝經驗魔靈", "name_en": "Arcane XP Sage", "hp": 980.0, "spd": 116.0, "armor": 3.0, "gold": 60, "boss": true, "xp_boss": true, "sprite": "res://assets/sprites/enemies/shade_walk.png"},
	"infernal": {"name": "地狱火领主", "name_tw": "地獄火領主", "name_en": "Infernal Overlord", "hp": 2200.0, "spd": 76.0, "armor": 8.0, "gold": 190, "boss": true, "sprite": "res://assets/sprites/enemies/infernal_walk.png", "cast_sprite": "res://assets/sprites/enemies/infernal_roar.png", "death_sprite": "res://assets/sprites/enemies/infernal_death.png"},
	"abom_boss": {"name": "瘟疫缝合暴君", "name_tw": "瘟疫縫合暴君", "name_en": "Plague Stitched Tyrant", "hp": 2750.0, "spd": 72.0, "armor": 9.0, "gold": 230, "regen": 48.0, "boss": true, "sprite": "res://assets/sprites/enemies/boss_abom_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_abom_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_abom_death.png"},
	"frost_wyrm": {"name": "冰霜骨龙王", "name_tw": "冰霜骨龍王", "name_en": "Frost Wyrm Monarch", "hp": 3200.0, "spd": 88.0, "armor": 10.0, "gold": 280, "flying": true, "boss": true, "sprite": "res://assets/sprites/enemies/boss_frost_wyrm_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_frost_wyrm_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_frost_wyrm_death.png"},
	"lich_lord": {"name": "巫妖之王 · 冰封统帅", "name_tw": "巫妖之王 · 冰封統帥", "name_en": "Lich Lord of Icecrown", "hp": 3750.0, "spd": 74.0, "armor": 13.0, "gold": 420, "boss": true, "ice_seal": true, "sprite": "res://assets/sprites/enemies/boss_lich_lord_walk.png", "cast_sprite": "res://assets/sprites/enemies/boss_lich_lord_cast.png", "death_sprite": "res://assets/sprites/enemies/boss_lich_lord_death.png"}
}

const RELICS: Array[Dictionary] = [
	{"id": "sharp_blades", "name": "锋锐奥金刃", "name_tw": "鋒銳奧金刃", "name_en": "Arcanite Blades", "desc": "全塔伤害 +26%", "desc_tw": "全塔傷害 +26%", "desc_en": "All Towers +26% DMG"},
	{"id": "haste_drums", "name": "疾风战鼓", "name_tw": "疾風戰鼓", "name_en": "Windfury Drums", "desc": "全塔攻速 +24%", "desc_tw": "全塔攻速 +24%", "desc_en": "All Towers +24% Attack Speed"},
	{"id": "eagle_lens", "name": "鹰眼望远镜", "name_tw": "鷹眼望遠鏡", "name_en": "Eagle Scope", "desc": "全塔射程 +14%，暴击率 +12% 且暴击伤害 +30%", "desc_tw": "全塔射程 +14%，暴擊率 +12% 且暴擊傷害 +30%", "desc_en": "+14% Range, +12% Crit Chance & +30% Crit DMG"},
	{"id": "goblin_ledger", "name": "地精黄金账本", "name_tw": "地精黃金賬本", "name_en": "Goblin Gold Ledger", "desc": "击杀赏金 +20%，每波利息收益 ×1.25、上限 +25G 且档位 +25%", "desc_tw": "擊殺賞金 +20%，每波利息收益 ×1.25、上限 +25G 且檔位 +25%", "desc_en": "+20% Kill Gold, ×1.25 Interest Rate, +25G Cap & +25% Tiers"},
	{"id": "giant_slayer", "name": "弑神破甲矛", "name_tw": "弒神破甲矛", "name_en": "Titan Slayer Spear", "desc": "对首领与精英最终增伤 ×1.20，穿透 +3", "desc_tw": "對首領與精英最終增傷 ×1.20，穿透 +3", "desc_en": "×1.20 Boss/Elite DMG & +3 Armor Pierce"},
	{"id": "frost_heart", "name": "凛冬冰晶核", "name_tw": "凜冬冰晶核", "name_en": "Winter Core", "desc": "减速效果增强且对被控敌人最终增伤 ×1.20", "desc_tw": "減速效果增強且對被控敵人最終增傷 ×1.20", "desc_en": "Stronger Slow & ×1.20 DMG vs Slowed"},
	{"id": "arcane_tome", "name": "达拉然秘典", "name_tw": "達拉然秘典", "name_en": "Dalaran Tome", "desc": "主动技伤 +55%、全塔伤 +10%、冷却 -20%（含冲刺），首领灵魂 +1", "desc_tw": "主動技傷 +55%、全塔傷 +10%、冷卻 -20%（含衝刺），首領靈魂 +1", "desc_en": "+55% Skill DMG, +10% Tower DMG, -20% CD & +1 Boss Soul"},
	{"id": "mythic_crown", "name": "诸神合体冠冕", "name_tw": "諸神合體冠冕", "name_en": "Mythic Fusion Crown", "desc": "神话合体神塔伤害 +30% 且合体费 -15%", "desc_tw": "神話合體神塔傷害 +30% 且合體費 -15%", "desc_en": "+30% Mythic DMG & -15% Fusion Cost"}
]

const ABYSS_BLESSINGS: Array[Dictionary] = [
	{"id": "abyss_wrath", "abyss": true, "name": "❂深渊赐福 · 弑神狂怒", "name_tw": "❂深淵賜福 · 弒神狂怒", "name_en": "❂Abyss Blessing: Godslayer", "desc": "可叠加：全塔终伤 ×1.20（英雄 ×1.18 / 技能 ×1.16，累乘）、穿透 +3 且负甲下限 -1.5（最低 -16）", "desc_tw": "可疊加：全塔終傷 ×1.20（英雄 ×1.18 / 技能 ×1.16，累乘）、穿透 +3 且負甲下限 -1.5（最低 -16）", "desc_en": "Stackable: ×1.20 Tower DMG (×1.18 Hero / ×1.16 Skills, multiplicative), +3 Pierce & -1.5 Armor Floor (to -16)"},
	{"id": "abyss_starforge", "abyss": true, "name": "❂深渊赐福 · 星铸神威", "name_tw": "❂深淵賜福 · 星鑄神威", "name_en": "❂Abyss Blessing: Starforge", "desc": "可叠加：即刻获赠 2~4⚒ 神铸锤 + 520G+，突破费 -8%(上限-36%)，星铸塔伤 ×1.11~1.22(累乘)", "desc_tw": "可疊加：即刻獲贈 2~4⚒ 神鑄錘 + 520G+，突破費 -8%(上限-36%)，星鑄塔傷 ×1.11~1.22(累乘)", "desc_en": "Stackable: +2~4⚒ Hammers, +520G+, -8% Star Cost (max -36%) & ×1.11~1.22 Starred DMG (mult)"},
	{"id": "abyss_chrono", "abyss": true, "name": "❂深渊赐福 · 永恒极速", "name_tw": "❂深淵賜福 · 永恆極速", "name_en": "❂Abyss Blessing: Eternal Haste", "desc": "可叠加：全塔攻速 ×1.12(累乘)、英雄 +22%、暴击率 +6%、暴伤 +35% 且冷却加快 +8%", "desc_tw": "可疊加：全塔攻速 ×1.12(累乘)、英雄 +22%、暴擊率 +6%、暴傷 +35% 且冷卻加快 +8%", "desc_en": "Stackable: ×1.12 Tower SPD (mult), +22% Hero SPD, +6% Crit, +35% Crit DMG & +8% CD"}
]

const MUTATORS: Array[Dictionary] = [
	{"id": "greed_rush", "name": "贪婪狂潮", "name_tw": "貪婪狂潮", "name_en": "Greed Rush", "desc": "怪物上限 -8，击杀赏金 +18% · 灵魂 +35% · 星尘/钥匙 +25% · 无尽每10波+1⚒", "desc_tw": "怪物上限 -8，擊殺賞金 +18% · 靈魂 +35% · 星塵/鑰匙 +25% · 無盡每10波+1⚒", "desc_en": "-8 Cap; +18% Bounty, +35% Souls, +25% Dust/Keys & +1⚒/10 Endless W"},
	{"id": "ironclad", "name": "钢铁洪流", "name_tw": "鋼鐵洪流", "name_en": "Ironclad Legion", "desc": "敌军护甲 +3~5（随波次递增），结算灵魂 +35% · 星尘/钥匙 +25% · 无尽每10波+1🗝", "desc_tw": "敵軍護甲 +3~5（隨波次遞增），結算靈魂 +35% · 星塵/鑰匙 +25% · 無盡每10波+1🗝", "desc_en": "+3~5 Enemy Armor (scales with wave), +35% Souls, +25% Dust/Keys & +1🗝/10 Endless W"},
	{"id": "frenzy_loop", "name": "疾速回环", "name_tw": "疾速回環", "name_en": "Frenzy Loop", "desc": "敌军移速 +20% 且出怪加快，结算灵魂 +40% · 星尘/钥匙 +35% · 无尽首领灵魂 +1", "desc_tw": "敵軍移速 +20% 且出怪加快，結算靈魂 +40% · 星塵/鑰匙 +35% · 無盡首領靈魂 +1", "desc_en": "+20% Enemy Speed & faster spawns; +40% Souls, +35% Dust/Keys & +1 Endless Boss Soul"}
]

const TALENTS: Array[Dictionary] = [
	{"id": "atk_mastery", "max": 10, "base_cost": 18, "step_cost": 14, "name": "火力专精", "name_tw": "火力專精", "name_en": "Firepower Mastery", "desc": "每级全塔伤害 +7.5% 且护甲穿透 +0.4", "desc_tw": "每級全塔傷害 +7.5% 且護甲穿透 +0.4", "desc_en": "+7.5% Tower DMG & +0.4 Pierce/lv"},
	{"id": "econ_mastery", "max": 10, "base_cost": 16, "step_cost": 10, "name": "黄金储备", "name_tw": "黃金儲備", "name_en": "War Chest", "desc": "每级开局金币 +25G、利息上限 +6G、档位 +4% 且赏金 +1.5%", "desc_tw": "每級開局金幣 +25G、利息上限 +6G、檔位 +4% 且賞金 +1.5%", "desc_en": "+25 Start Gold, +6 Interest Cap, +4% Tiers & +1.5% Bounty/lv"},
	{"id": "mythic_mastery", "max": 10, "base_cost": 18, "step_cost": 14, "name": "神话共鸣", "name_tw": "神話共鳴", "name_en": "Mythic Resonance", "desc": "每级神话神塔伤害 +9% 且暴击 +2%", "desc_tw": "每級神話神塔傷害 +9% 且暴擊 +2%", "desc_en": "+9% Mythic DMG & +2% Crit/lv"},
	{"id": "cap_mastery", "max": 8, "base_cost": 12, "step_cost": 8, "name": "环阵扩容", "name_tw": "環陣擴容", "name_en": "Ring Capacity", "desc": "每级怪物上限 +2 且全塔攻速 +2.5%", "desc_tw": "每級怪物上限 +2 且全塔攻速 +2.5%", "desc_en": "+2 Monster Cap & +2.5% Tower SPD/lv"}
]

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "clear_ch1", "reward_souls": 40, "reward_keys": 1, "name": "翡翠守护者", "name_tw": "翡翠守護者", "name_en": "Emerald Guardian", "desc": "通关第1章第30波", "desc_tw": "通關第1章第30波", "desc_en": "Clear Chapter 1 Wave 30"},
	{"id": "clear_ch2", "reward_souls": 75, "reward_keys": 2, "name": "诺森德破冰者", "name_tw": "諾森德破冰者", "name_en": "Northrend Breaker", "desc": "通关第2章并解锁双宝石槽", "desc_tw": "通關第2章並解鎖雙寶石槽", "desc_en": "Clear Chapter 2 & unlock 2nd Gem Slot"},
	{"id": "clear_ch3", "reward_souls": 120, "reward_keys": 3, "name": "熔岩深渊征服者", "name_tw": "熔岩深淵征服者", "name_en": "Molten Conqueror", "desc": "通关第3章并开启苦痛深渊", "desc_tw": "通關第3章並開啟苦痛深淵", "desc_en": "Clear Chapter 3 & unlock Ascension"},
	{"id": "first_mythic", "reward_souls": 50, "reward_keys": 1, "name": "神话降临", "name_tw": "神話降臨", "name_en": "Mythic Awakening", "desc": "首次合体任意 Lv.6 神话神塔", "desc_tw": "首次合體任意 Lv.6 神話神塔", "desc_en": "Fuse any Lv.6 Mythic God-Tower"},
	{"id": "endless_40", "reward_souls": 90, "reward_keys": 2, "name": "深渊先锋 (W40)", "name_tw": "深淵先鋒 (W40)", "name_en": "Abyss Vanguard (W40)", "desc": "无尽深渊突破至第 40 波", "desc_tw": "無盡深淵突破至第 40 波", "desc_en": "Reach Wave 40 in Endless Abyss"},
	{"id": "endless_60", "reward_souls": 180, "reward_keys": 4, "name": "永恒噬魂领主 (W60)", "name_tw": "永恆噬魂領主 (W60)", "name_en": "Eternal Overlord (W60)", "desc": "无尽深渊突破至第 60 波", "desc_tw": "無盡深淵突破至第 60 波", "desc_en": "Reach Wave 60 in Endless Abyss"}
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
var vault_tickets: int = 2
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
		vault_tickets = 2
	if carnival_last_day_key != tk:
		if carnival_last_day_key != "" and carnival_claimed_days.has(carnival_day):
			carnival_day = mini(7, carnival_day + 1)

func is_chapter_unlocked(tier: int) -> bool:
	if tier <= 0:
		return true
	return is_chapter_cleared(tier - 1)

func is_chapter_cleared(tier: int) -> bool:
	return int(best_waves.get(tier, 0)) >= 30

func get_endless_rank_info(wave: int) -> Dictionary:
	if wave >= 65:
		return {"grade": "SSS", "title_key": "rank_sss", "color": Color(1.0, 0.32, 0.36)}
	if wave >= 55:
		return {"grade": "SS", "title_key": "rank_ss", "color": Color(1.0, 0.68, 0.18)}
	if wave >= 45:
		return {"grade": "S", "title_key": "rank_s", "color": Color(0.76, 0.42, 1.0)}
	if wave >= 35:
		return {"grade": "A", "title_key": "rank_a", "color": Color(0.35, 0.8, 1.0)}
	return {"grade": "B", "title_key": "rank_c", "color": Color(0.72, 0.82, 0.78)}

func record_wave_progress(tier: int, wave: int, ascension_used: int, is_campaign_clear: bool = false) -> void:
	var prev: int = int(best_waves.get(tier, 0))
	if wave > prev:
		best_waves[tier] = wave
	var can_unlock_asc: bool = is_campaign_clear or wave >= 40
	if wave >= 30 and can_unlock_asc:
		if tier == 2 and max_ascension_unlocked == 0:
			max_ascension_unlocked = 1
		elif max_ascension_unlocked > 0 and ascension_used >= max_ascension_unlocked and max_ascension_unlocked < 10:
			max_ascension_unlocked = mini(10, ascension_used + 1)
	if wave >= 35:
		var order: Array[String] = ["rank_c", "rank_a", "rank_s", "rank_ss", "rank_sss"]
		var cur_k: String = str(get_endless_rank_info(wave)["title_key"])
		if order.find(cur_k) > order.find(highest_endless_title):
			highest_endless_title = cur_k
	save_data()

func get_combat_power() -> int:
	var cp: int = 620
	var h_star: int = int(hero_stars.get(selected_hero, 1))
	cp += h_star * 240
	for hk in HEROES.keys():
		if str(hk) != selected_hero:
			cp += maxi(0, int(hero_stars.get(hk, 1)) - 1) * 65
	for tid in talents.keys():
		cp += int(talents[tid]) * 145
	cp += GemSystem.get_gem_combat_power()
	return cp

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
		"endless_40":
			return max_w >= 40
		"endless_60":
			return max_w >= 60
	return false

func get_achievement_progress(aid: String) -> Vector2i:
	var max_w: int = maxi(int(best_waves.get(0, 0)), maxi(int(best_waves.get(1, 0)), int(best_waves.get(2, 0))))
	match aid:
		"clear_ch1":
			return Vector2i(mini(30, int(best_waves.get(0, 0))), 30)
		"clear_ch2":
			return Vector2i(mini(30, int(best_waves.get(1, 0))), 30)
		"clear_ch3":
			return Vector2i(mini(30, int(best_waves.get(2, 0))), 30)
		"first_mythic":
			return Vector2i(1 if mythic_fused_once else 0, 1)
		"endless_40":
			return Vector2i(mini(40, max_w), 40)
		"endless_60":
			return Vector2i(mini(60, max_w), 60)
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

func claim_patrol_rewards() -> Dictionary:
	var sec: int = get_patrol_elapsed_sec()
	if sec < 300:
		return {}
	var mins: float = float(sec) / 60.0
	var ch_prog: int = int(is_chapter_cleared(0)) + int(is_chapter_cleared(1)) + int(is_chapter_cleared(2))
	var prog_mul: float = 1.0 + float(ch_prog) * 0.18
	var gain_souls: int = maxi(2, int(round(mins * 0.45 * prog_mul)))
	var gain_dust: int = maxi(5, int(round(mins * 1.1 * prog_mul)))
	var gain_silver: int = mini(4, int(mins / 90.0))
	souls += gain_souls
	stardust += gain_dust
	silver_keys += gain_silver
	var gem: Dictionary = {}
	if mins >= 15.0:
		var pat_r: int = 3 if (mins >= 660.0 and ch_prog >= 3) else (2 if (mins >= 360.0 or (mins >= 180.0 and ch_prog >= 2)) else (1 if mins >= 90.0 else 0))
		gem = GemSystem.roll_gem(pat_r)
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
	vault_tickets = int(d.get("vault_tickets", 2))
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
