# 美术模型热替换槽位说明（VRoid / Blender `.glb` / `.vrm`）

本项目采用 **「零代码换模」槽位机制**：当前所有角色、NPC、怪物与建筑均有内置的**程序化三渲二 NPR 模型**作为兜底，您可以随时用 **VRoid Studio**、**Blender**、**Meshy/Tripo/Hunyuan3D** 导出的 `.glb` / `.gltf` / `.vrm` 文件直接替换，**无需修改任何脚本，甚至无需重新打包 `.app`！**

## 方式一：免重打包热替换（推荐用于已安装的 macOS `.app`）

将模型文件放入 macOS 用户目录（可在游戏内按 `Tab` 查看实时槽位状态）：

```text
~/Library/Application Support/Godot/app_userdata/云剑鸣 · Cloud Sword Chime/custom_models/<分类>/<槽位名>.glb
```

> 也支持 `.vrm` 后缀（若在 VRoid Studio 中导出，建议先用 Blender 或 Godot VRM 插件转为 `.glb`，或直接命名为 `.vrm` 尝试 glTF 兼容导入）。

## 方式二：工程目录内置替换（用于源码开发 / CI 自动打包）

将文件放到本仓库对应子目录下并提交，GitHub Actions 会自动打进 `.app`：

```text
assets/models/<分类>/<槽位名>.glb
```

## 槽位清单

| 槽位 ID | 文件路径 | 推荐高度 | 说明 |
| --- | --- | --- | --- |
| `player/hero` | `assets/models/player/hero.glb` | `1.78 m` | 主角（VRoid / Blender 人形仙侠主角） |
| `player/sword` | `assets/models/player/sword.glb` | `1.25 m` | 本命飞剑 / 主手武器 |
| `npcs/elder_xuanji` | `assets/models/npcs/elder_xuanji.glb` | `1.82 m` | 玄机长老（主线引路） |
| `npcs/master_ouye` | `assets/models/npcs/master_ouye.glb` | `1.84 m` | 欧冶大师（神兵炼器） |
| `npcs/alchemist_qinglian` | `assets/models/npcs/alchemist_qinglian.glb` | `1.74 m` | 青莲丹仙（丹道法宝） |
| `npcs/librarian_zangjing` | `assets/models/npcs/librarian_zangjing.glb` | `1.78 m` | 藏经执事（功法悟道） |
| `npcs/envoy_tianshu` | `assets/models/npcs/envoy_tianshu.glb` | `1.80 m` | 天枢接引使（山门传送） |
| `enemies/ink_wraith` | `assets/models/enemies/ink_wraith.glb` | `2.0 m` | 浊墨幽魂 |
| `enemies/spirit_wolf` | `assets/models/enemies/spirit_wolf.glb` | `1.4 m` | 青影灵狼 |
| `enemies/thunder_guardian` | `assets/models/enemies/thunder_guardian.glb` | `2.5 m` | 雷纹镇守 |
| `enemies/boss_primordial_dragon` | `assets/models/enemies/boss_primordial_dragon.glb` | `5.8 m` | 太古青龙影（章节首领） |
| `architecture/main_palace` | `assets/models/architecture/main_palace.glb` | `11.5 m` | 云深主殿 |
| `architecture/paifang` | `assets/models/architecture/paifang.glb` | `7.2 m` | 云深山门牌坊 |

加载器会自动测算模型 AABB，将底部对齐到 `Y = 0` 并等比缩放至目标高度。
