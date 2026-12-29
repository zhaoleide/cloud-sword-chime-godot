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
| `Shift` | 瞬步闪避 |
| `Ctrl` | 御剑状态下下降 |
| `C` | 开启 / 收起 **御剑飞行**（2.3× 移速掠海飞翔） |
| `左键` / `J` | 三段青锋剑斩 |
| `1` | 仙术 · 万剑归宗 |
| `2` | 仙术 · 业火红莲 |
| `3` | 仙术 · 九天引雷诀 |
| `F` | 与仙镇 NPC 交谈（玄机长老 / 欧冶大师 / 青莲丹仙等） |
| `B` | 敲钟唤出首领「太古青龙影」 |
| `R` | 渡劫破境（消耗 1 枚破境丹或灵石） |
| `Tab` | 打开「道途境界与 VRoid/GLB 热替换槽位」面板 |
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
   ```

## 五、已同步自网页版的 RPG 数据

`data/game_data.json` 直接从网页版 v7.2 导出，包含：
- **10** 阶修仙境界（凡胎境 → 大乘境）
- **12** 章四界主线章节
- **5** 位云深仙镇 NPC
- **12** 环 ascension 主线任务
- **16** 门神通功法与装备稀有度体系
