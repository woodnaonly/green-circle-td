# 翡翠回环 · 丹青英雄谱

原始绘制文件为 `art/heroes.mjs`。沿用各职业的识别色、外形与彩色底座。路径、渐变、图纹、抬手、手持物、转头、胡须、肩带和步幅均在矢量源中定义，不读取旧 PNG。三张 512 × 512 透明立绘与两条 1728 × 192 战斗动作带共用角色矢量部件。绘本背光、祥云与台座只在立绘出现，战斗中让位给地面光环；小尺寸头像与动作带使用 mipmaps。剑圣的原六帧战斗图不改。

## 重绘

在项目根目录运行 `node art/heroes.mjs`，覆盖五张 PNG。可在命令后追加一个输出目录，同时留存五张可编辑 SVG。验证环境：Node 24、Inkscape 1.4、Godot 4.7.2；打包和游戏运行无须 Node 或 Inkscape。不要删除 art/.gdignore。

## 分镜

两名远程英雄采用 192 px 正方单元，零基索引。第 0 格兼容巡逻页的首帧预览。英雄状态由 Arena._hero_frame 按战斗时钟选择，不写入存档，不修改伤害、寻敌、移动、技能或冷却。

- 0–1 待机：轻呼吸、视线与衣饰起伏。
- 2–3 移动：跨步、摆臂与衣饰回摆；冲刺加速。
- 4–5 普攻：实际攻击后的 0.24 秒，出手和回收各半。
- 6–8 大招：实际释放成功后，沿用 1.65 秒显示时长，起势、举起和释放三格循环三次。大法师唤出星轮，猎手施放蛇灵。该演出优先于自动普攻和位移，暂停不推进；脉冲仅是画面节拍，不代表追加伤害。

## 验证

在项目根目录使用独立存档目录运行：

```sh
profile="$(mktemp -d)"
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
godot --headless --path . --editor --quit
GREEN_CIRCLE_SCOUT_TEST=1 godot --headless --path . --quit-after 180 res://tests/hero_motion.tscn
```

检查 `hero-motion: 0 failures`，并确认无 SCRIPT ERROR。使用真实主场景、受控敌人位置、HUD 鼠标事件；不是原生设备或整局通关测试。
