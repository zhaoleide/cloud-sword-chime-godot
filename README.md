# 云剑鸣（Cloud Sword Chime）— Godot 4.8 仙侠动作 RPG

由网页原型 [zhaoleide/cloud-sword-chime](https://github.com/zhaoleide/cloud-sword-chime)（v7.2 封版）升级迁移而来的原生桌面端 **Godot 4.8-stable（GDScript）** 3D 仙侠动作 RPG 工程。采用三渲二（NPR）国风着色器、原生 **Metal Forward+** 渲染（macOS Apple Silicon + Intel 通用包）、零 `.NET` 依赖，并预留了 **13 个 VRoid / Blender `.glb` 零代码热替换美术槽位**。

---

## 一、下载与安装 macOS 客户端

1. 前往本仓库右侧 **Releases** 页面下载最新安装包：
   - `CloudSwordChime-macOS-universal.dmg`（推荐：双击打开拖入「应用程序」）
   - 或 `CloudSwordChime-macOS-universal.zip`（解压即得 `CloudSwordChime.app`）
2. **首次打开说明（未购买 Apple Developer 公证的自签名包）**：
   若系统提示“无法打开，因为无法验证开发者”或“已损坏”，请打开 macOS **终端** 执行一次：
   ```bash
   xattr -cr /Applications/CloudSwordChime.app
   ```
   然后双击正常启动（或在访达中按住 `Control` 右键点击 →「打开」）。

---

## 二、操作按键表

| 按键 | 功能 |
| --- | --- |
| `WASD` / 方向键 | 镜头朝向移动 |
| `鼠标右键拖动` / `Q` `E` | 自由旋转视角 |
| `鼠标滚轮` | 缩放镜头距离 |
| `V` | 切换三档预设视角（原神越肩 / 仙侠标准 / 高空俯瞰） |
| `Space` | 跳跃 / 二段跳（御剑状态下爬升） |
| `Shift` | 瞬步 / **极限闪避**（无敌帧躲避招式与弹幕回复灵力） |
| `Z` / `鼠标中键` | **锁定目标**（优先锁定首领，软跟随镜头与自动瞄准） |
| `Ctrl` | 御剑状态下下降 |
| `C` | 开启 / 收起 **御剑飞行**（2.3× 移速掠海飞翔） |
| `左键` / `J` | 三段青锋剑斩（含击退、削韧、火花与连击计数） |
| `1` | 仙术 · 万剑归宗 |
| `2` | 仙术 · 业火红莲 |
| `3` | 仙术 · 九天引雷诀 |
| `4` / `G` | 祭出 **本命法宝**（10 件法宝各自独立主动特效） |
| `F` | 交互（镇中 NPC / 山门传送阵 / 古宝箱 / 敲钟唤首领 / 归镇阵） |
| `B` | 敲钟唤出本关守关首领（镇内唤太古青龙影） |
| `R` | 渡劫破境（消耗 1 枚破境丹或灵石） |
| `M` | 打开「十二章出征 · 四界征途」选关星盘 |
| `Tab` | 打开「十二章征途与洞府系统」六标签面板（章节/秘境/炼器与背包/神通/法宝/槽位） |
| `Esc` | 关闭当前弹窗，或呼出 **暂停与设置界面**（配乐/音效/灵敏度/存档/返回标题） |
| `F9` | 切换画质档位（流畅 / 均衡 / 极致） |

---

## 三、VRoid Studio / Blender 零代码换模指南

所有角色、NPC、怪物和主建筑当前使用程序化三渲二 NPR 模型兜底，支持随时替换为 `.glb` / `.gltf` / `.vrm` 文件：

- **免重打包热替换（推荐）**：放入以下目录后重启游戏即可自动生效并等比归一化高度：
  ```text
  ~/Library/Application Support/Godot/app_userdata/云剑鸣 · Cloud Sword Chime/custom_models/<分类>/<槽位名>.glb
  ```
- **内置打包替换**：放入本仓库 `assets/models/<分类>/<槽位名>.glb` 后提交推送，GitHub Actions 会自动打进新版 `.app`。

完整槽位列表见 [assets/models/README.md](assets/models/README.md)。

---

## 四、本地开发与自动校验

1. 下载并打开 **Godot 4.8-stable（Standard，非 .NET 版）**。
2. 导入本仓库根目录的 `project.godot` 即可直接按 `F5` 运行调试。
3. 无头逻辑回归测试命令：
   ```bash
   godot --headless --path . --import --quit
   godot --headless --path . --script res://tests/headless_verify.gd
   godot --headless --path . --script res://tests/chapters_verify.gd
   godot --headless --path . --script res://tests/models_verify.gd
   godot --headless --path . --script res://tests/combat_ux_verify.gd
   godot --headless --path . --script res://tests/ai_vfx_saves_verify.gd
   ```

## 五、已同步并可游玩的完整 RPG 内容

- **4 大界域 × 12 章完整主线关卡**（凡间界 / 魔渊界 / 仙灵界 / 太虚神界）：每章独立地貌、天色雾效、水体/熔岩着色、场景机关、可击碎灵瓮、探索古宝箱与守关首领。
- **普通怪物 AI 原型与四大精英词缀**：区分远程（`ranged` 游走弹幕）、突袭（`dasher` 蓄力冲刺）、重装（`heavy` 抗击退与震地预警）三类 AI；章节与秘境刷新 **狂暴 / 玄甲 / 疾风 / 噬魂** 精英怪（专属脚环、小地图金标、高额灵石玄铁与保底灵品装备掉落）。
- **首领招式、架势破防与动作手感**：四类首领预警招式（双环震爆+径向弹幕 / 错落天柱 / 扇形弹幕冲波 / 冲锋裂地斩）、可闪避首领/远程弹幕、**架势破防（+35% 受创僵直）**、**极限闪避（无敌帧回灵）**、**目标锁定（`Z`/中键 + 3D 青玉光环）**、连击计数与命中火花。
- **国风战斗视觉反馈**：着色器受击闪白（敌我与首领通用，含破防青脉与突袭蓄力金闪）、程序化双层渐尖 **新月剑弧拖尾**（随挥斩方向淡出）、出招腰身扭转与 **御剑飞行青金流光尾迹**。
- **仙侠程序化雅乐与音效**：8 声道音效池（剑鸣/击中/暴击/闪避/极限闪避/破防/首领怒吼/雷霆/开箱/破境/凯歌）与 6 首循环五声音阶环境/首领 BGM，支持独立开关与持久化。
- **开屏标题、暂停设置与三档位存档**：实景仙镇开屏界面与 `Esc` 设置面板、`Tab` 洞府「境界与槽位」标签均支持 **3 档位独立存档（`save_slot_1..3.json`）** 实时摘要显示、切换、手动存读与清空；**炼器与背包**（按战力评分降序、穿戴对比差值 `▲/▼`、手动穿戴与锁定防熔炼保护）。
- **5 大试炼秘境（1–10 层）** 与 **5 档天道难度**（轻松 / 标准 / 困难 / 修罗 / 神罚）。
- **10 阶修仙境界**（凡胎境 → 鸿蒙神尊）、**5 位云深仙镇 NPC**、**12 环可真实推进并领取的主线任务**。
- **10 件本命法宝**（含主动技与升星）、**16 门神通功法**（悟道点升级与系别加成）、**炼器槽位永久强化与未锁装备熔炼**。

