# 美术模型内置清单与热替换槽位说明（glTF 2.0 `.glb` / VRoid `.vrm`）

本项目现已内置全部 **31 个原创程序化精绘 `.glb` 3D 模型**（覆盖主角、本命飞剑、5 位仙镇 NPC、4 座宋元飞檐殿宇/牌坊、8 类常驻妖魔与 12 位专属章节 Boss），均自带 UV 贴图、手绘感赛璐璐纹理与节点动画骨骼层级，并自动套用 `shaders/npr_toon_textured.gdshader` 三段式国风三渲二着色器与墨线描边。

同时保留 **「零代码换模」槽位机制**：您仍可随时用 **VRoid Studio**、**Blender** 或 AI 建模工具导出的 `.glb` / `.gltf` / `.vrm` 文件放入用户目录，**无需修改任何脚本或重新打包 `.app` 即可覆盖内置模型**。

## 一键重新生成内置 3D 模型

所有内置 `.glb` 均可由纯 Python 3 + Pillow (`PIL`) 管线复现生成（无需安装 Blender）：

```bash
python3 tools/build_3d_models.py
godot --headless --path . --import --quit
godot --headless --path . --script res://tests/models_verify.gd
```

生成器位于 `tools/model_gen/`（`gltf_builder.py` / `textures.py` / `build_characters.py` / `build_architecture.py` / `build_enemies.py` / `build_bosses.py`）。

## 方式一：免重打包外部热替换（覆盖内置模型）

将模型文件放入用户目录（游戏内按 `Tab` 切至「境界与槽位」可查看实时槽位状态）：

```text
~/Library/Application Support/Godot/app_userdata/云剑鸣 · Cloud Sword Chime/custom_models/<分类>/<槽位名>.glb
```

## 方式二：工程目录内置替换

直接替换 `assets/models/<分类>/<槽位名>.glb` 并重新导入即可。

## 31 个内置 `.glb` 槽位清单

### 角色与兵器（7）
| 槽位 ID | 文件路径 | 目标高度 | 说明 |
| --- | --- | --- | --- |
| `player/hero` | `assets/models/player/hero.glb` | `1.78 m` | 主角（含 `Body`/`Head`/`HairTail`/`Streamers`/`ArmL`/`ArmR`/`LegL`/`LegR`/`WeaponSocket`） |
| `player/sword` | `assets/models/player/sword.glb` | `1.25 m` | 本命飞剑「云鸣青锋」（剑脊符文发光 + 云纹剑格） |
| `npcs/elder_xuanji` | `assets/models/npcs/elder_xuanji.glb` | `1.82 m` | 玄机长老（白发道冠、拂尘、仙鹤道袍） |
| `npcs/master_ouye` | `assets/models/npcs/master_ouye.glb` | `1.84 m` | 欧冶大师（山文甲肩铠、赤铁锻袍、符文巨锤；兼容 `smith_ouye`） |
| `npcs/alchemist_qinglian` | `assets/models/npcs/alchemist_qinglian.glb` | `1.74 m` | 青莲丹仙（双髻莲花簪、花钿、仙女披帛、灵丹葫芦） |
| `npcs/librarian_zangjing` | `assets/models/npcs/librarian_zangjing.glb` | `1.78 m` | 藏经执事（儒巾、山水墨染长袍、发光古卷；兼容 `keeper_qingwei`） |
| `npcs/envoy_tianshu` | `assets/models/npcs/envoy_tianshu.glb` | `1.80 m` | 天枢接引使（鎏金星冠、星宿披风、浑天仪法杖） |

### 宋元飞檐殿宇建筑（4）
| 槽位 ID | 文件路径 | 目标高度 | 说明 |
| --- | --- | --- | --- |
| `architecture/main_palace` | `assets/models/architecture/main_palace.glb` | `11.50 m` | 云深主殿（重檐歇山顶、汉白玉须弥座栏杆、格扇窗、「云深仙殿」牌匾） |
| `architecture/paifang` | `assets/models/architecture/paifang.glb` | `7.20 m` | 云深山门牌坊（四柱三间三楼飞檐、抱鼓石、双面「云深山门」牌匾） |
| `architecture/side_hall_forge` | `assets/models/architecture/side_hall_forge.glb` | `8.20 m` | 百炼阁配殿（赭铜琉璃瓦、「百炼阁」牌匾） |
| `architecture/side_hall_library` | `assets/models/architecture/side_hall_library.glb` | `8.20 m` | 藏经阁配殿（青蓝琉璃瓦、「藏经阁」牌匾） |

### 常驻妖魔（8）
| 槽位 ID | 文件路径 | 目标高度 | 说明 |
| --- | --- | --- | --- |
| `enemies/ink_wraith` | `assets/models/enemies/ink_wraith.glb` | `2.00 m` | 浊墨幽魂 |
| `enemies/spirit_wolf` | `assets/models/enemies/spirit_wolf.glb` | `1.40 m` | 青影灵狼（四足灵毛纹理 + 焰尾） |
| `enemies/thunder_guardian` | `assets/models/enemies/thunder_guardian.glb` | `2.50 m` | 雷纹镇守（背部旋转雷鼓法轮） |
| `enemies/bamboo_mantis` | `assets/models/enemies/bamboo_mantis.glb` | `1.80 m` | 翠竹刀螂 |
| `enemies/sword_puppet` | `assets/models/enemies/sword_puppet.glb` | `2.10 m` | 断剑尸傀（浮空断剑背环） |
| `enemies/magma_imp` | `assets/models/enemies/magma_imp.glb` | `1.90 m` | 地火魔傀 |
| `enemies/blood_fiend` | `assets/models/enemies/blood_fiend.glb` | `2.00 m` | 嗜血怨鬼 |
| `enemies/frost_wraith` | `assets/models/enemies/frost_wraith.glb` | `2.00 m` | 寒渊冰灵（浮空冰晶背环） |

### 十二章专属首领 Boss（12）
| 槽位 ID | 文件路径 | 目标高度 | 章节与首领 |
| --- | --- | --- | --- |
| `enemies/boss_primordial_dragon` | `assets/models/enemies/boss_primordial_dragon.glb` | `5.80 m` | 第 1 章 · 太古浊龙 / 仙镇太古青龙影 |
| `enemies/boss_bamboo_spirit` | `assets/models/enemies/boss_bamboo_spirit.glb` | `5.20 m` | 第 2 章 · 青竹剑灵 |
| `enemies/boss_sword_colossus` | `assets/models/enemies/boss_sword_colossus.glb` | `6.00 m` | 第 3 章 · 万古剑魔 |
| `enemies/boss_flame_dragon` | `assets/models/enemies/boss_flame_dragon.glb` | `6.20 m` | 第 4 章 · 焚天魔龙 |
| `enemies/boss_blood_asura` | `assets/models/enemies/boss_blood_asura.glb` | `5.80 m` | 第 5 章 · 血海修罗王（四臂双戟） |
| `enemies/boss_abyss_lord` | `assets/models/enemies/boss_abyss_lord.glb` | `6.00 m` | 第 6 章 · 执念魔尊（三目冕冠） |
| `enemies/boss_frost_serpent` | `assets/models/enemies/boss_frost_serpent.glb` | `6.20 m` | 第 7 章 · 玄冥冰蛟 |
| `enemies/boss_lotus_immortal` | `assets/models/enemies/boss_lotus_immortal.glb` | `5.60 m` | 第 8 章 · 瑶台青莲仙灵（十二品莲台） |
| `enemies/boss_celestial_general` | `assets/models/enemies/boss_celestial_general.glb` | `6.00 m` | 第 9 章 · 凌霄金甲神将（雉鸡翎双戟） |
| `enemies/boss_astral_dragon` | `assets/models/enemies/boss_astral_dragon.glb` | `6.60 m` | 第 10 章 · 太虚星辰龙神（浑天仪背轮） |
| `enemies/boss_thunder_deity` | `assets/models/enemies/boss_thunder_deity.glb` | `6.20 m` | 第 11 章 · 九天雷罚神君（八面雷鼓阵） |
| `enemies/boss_chaos_progenitor` | `assets/models/enemies/boss_chaos_progenitor.glb` | `6.80 m` | 第 12 章 · 鸿蒙太古神尊（冕旒剑阵） |

加载器会自动测算模型 AABB，将底部对齐到 `Y = 0`、等比缩放至目标高度，并将 `StandardMaterial3D` 材质转换为国风三渲二贴图着色器（建筑类默认关闭反向轮廓描边以保持飞檐与书法牌匾锐利）。
