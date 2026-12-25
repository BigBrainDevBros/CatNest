<div align="center">

<img src="docs/icon.png" width="128" height="128" alt="CatNest 图标" />

# CatNest

**纯 Swift + AppKit 打造的 macOS 像素桌面宠物伴侣**

![Platform](https://img.shields.io/badge/Platform-macOS%2013%2B-blue?style=flat-square)
![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange?style=flat-square)
![Release](https://img.shields.io/badge/Release-v0.8.4-blue?style=flat-square)
![License](https://img.shields.io/badge/License-MIT-green?style=flat-square)

[English](readme.md) · [更新日志](changelog.md) · [安全政策](security.md) · [MIT 许可证](license)

[AMFI World](https://amfi-disable.github.io/) · [AMFI Studio](https://amfi-disable.github.io/#studio)

</div>

---

一只住在 macOS 桌面上的像素猫（还可以领养小狗一起散步）。它会在 Dock 上走路、睡觉、玩玩具，跳到你的窗口上趴着，慢慢长大，还能生小猫。支持会议/演示/专注安静模式、低电量省电降帧、情绪与性格怪癖、多猫好感度与社交、二代毛色遗传、饰品与主题、图鉴家族树与每日心愿、便携存档码及可选轻柔音效。纯 Swift + AppKit，只用系统框架，没有第三方依赖。

<table>
  <tr>
    <td align="center" width="42%">
      <img src="docs/panel.png" width="260" alt="右键猫咪弹出的信息面板" /><br />
      <sub><strong>猫咪信息面板</strong> — 状态、亲密度、互动与兑换码</sub>
    </td>
    <td align="center" width="58%">
      <img src="docs/shop.png" width="380" alt="小鱼干商店面板" /><br />
      <sub><strong>小鱼干商店</strong> — 自动喂食器、大水箱、猫爬架、玩具与小狗</sub>
    </td>
  </tr>
</table>

![所有的姿势、毛色和成长阶段](docs/cats.png)

<p align="center">
  <img src="docs/walk-demo.gif" width="600" alt="小狗草地散步动态演示" />
</p>

![六种小狗品种与动作](docs/dogs.png)

<p align="center">
  <img src="docs/tree.png" width="420" alt="七块猫爬架搭建过程" />
</p>

<p align="center">
  <img src="docs/toys.png" width="560" alt="可解锁的物理玩具" />
</p>

## 安装

### 通过 Homebrew Tap 安装（推荐）

```bash
brew tap AMFI-Disable/tap
brew install --cask catnest
```

### 一键脚本安装

打开"终端"，粘贴这一行，回车：

```bash
curl -fsSL https://raw.githubusercontent.com/BigBrainDevBros/CatNest/main/install.sh | bash
```

它会下载最新版、放进"应用程序"文件夹并打开，不需要密码，也不会弹出"无法验证开发者"的提示。脚本只有三十来行，可以先[看看它做了什么](install.sh)。以后有新版本，菜单栏的猫爪会提醒你，点最上面的"更新到 x.y.z"就自动更新；也可以再运行一次同一行命令。猫的存档都会保留。

- 需要 macOS 13 或更新，Apple Silicon 和 Intel 的 Mac 都能用
- CatNest 没有 Dock 图标：猫在 Dock 上方，菜单栏有一个猫爪图标，右键猫可以打开面板
- 不需要任何系统权限（不用屏幕录制、辅助功能）
- 卸载：把"应用程序"里的 CatNest 拖进废纸篓；存档在 `~/Library/Application Support/CatNest/`

不想用终端？也可以在 [Releases](https://github.com/BigBrainDevBros/CatNest/releases/latest) 下载 `CatNest-0.8.4.zip` 手动安装，下载后建议校验 SHA-256（`shasum -a 256 CatNest-0.8.4.zip`），第一次打开时要按[下面的说明](#首次打开与-gatekeeper-说明)放行一次。

## Windows 版（测试中）

Windows 版还在 `windows` 分支上测试，没有正式发布。每次往这个分支推代码，GitHub 会自动在 Windows 上编译一次：

1. 打开 [Actions → Windows build](https://github.com/BigBrainDevBros/CatNest/actions/workflows/windows.yml)，点最新一次绿色的运行
2. 页面最下面 Artifacts 里下载 `CatNest-windows`（要登录 GitHub），解压
3. 双击 `CatNest.exe`。第一次会弹出蓝色的"Windows 已保护你的电脑"，点"更多信息" → "仍要运行"

- 需要 64 位 Windows 10 或 11。文件夹里的 `.dll` 是 Swift 运行库，要和 exe 放在一起
- 猫走在任务栏上方（任务栏不在底部或者自动隐藏时，走在屏幕底边）
- 没有菜单栏：右下角通知区域有一个猫爪图标，点它弹出菜单；右键猫一样能打开面板
- 存档在 `%APPDATA%\CatNest\`

## 从源代码运行

```bash
git clone https://github.com/BigBrainDevBros/CatNest.git
cd CatNest
swift run                 # 编译并运行（开发时用）
swift run CatNest --debug # 同上，并在终端打印猫的每个动作
```

需要 macOS 13 以上，装好 Xcode 或"命令行工具"（`xcode-select --install`）就行。

### 开发用参数

| 参数 | 作用 |
|---|---|
| `--debug` | 打印状态切换、帧率变化 |
| `--debug-fast` | 动作时间缩短到 1/5，而且很爱跳窗口（测试跳跃用） |
| `--debug-sleep` | 落地就睡 10 分钟（测睡觉时的 CPU 占用） |
| `--preview-stage kitten\|young\|adult` | 临时看看各阶段的样子，不改存档 |
| `--debug-play 玩具` | 落地后马上去玩这个玩具（yarn / bell / mouse / wand / laser / box / scratcher / fish / catnip / bubbles） |
| `--debug-cabinet` | 自动演示：开柜子 → 拖出玩具 → 格子换位置 → 把纸箱扔到猫身上 → 关柜子 |
| `--sprite-sheet 路径.png` | 把所有姿势导出成一张大图 |
| `--toy-sheet 路径.png` | 把所有玩具、柜子、置物架、小特效导出成一张图 |
| `--station-sheet 路径.png` | 导出喂食碗、饮水机、猫条架子和猫条的样子 |
| `--debug-tutorial` | 不管是不是第一次都弹出新手教程，并且每 2 秒自动点一次"下一步" |
| `--tutorial-preview 路径.png` | 把新手教程的每一步导出成一张图 |
| `--debug-walk` | 没有狗就送一只（会写进存档，测试前先备份），3 秒后带它去散步，自动扔球、捡小鱼干、摸狗；配合 `--debug-fast` 散步只有 40 秒 |
| `--dog-sheet 路径.png` | 把每个品种、每种毛色的小狗姿势导出成一张图 |
| `--walk-preview 路径.png` | 导出遛狗窗口的样子（可以加 `--walk-seconds 秒数` 先跑一会儿） |
| `--debug-treat` | 自动演示喂猫条：先让一根掉到地上，再把一根直接喂给猫 |
| `--debug-kibble` | 自动演示手喂猫粮：先把一撮直接放到猫身上，再扔一撮到地上 |
| `--tree-sheet 路径.png` | 导出猫爬架的 7 个阶段、自动喂食器 1–5 级、水箱 0–3 级 |
| `--shop-preview 路径.png` | 用假数据导出小鱼干商店的样子 |
| `--debug-tree` | 临时给满 7 层猫爬架（不写进存档），自动演示爬架、抢位置、猫窝、磨爪、拍球、跳下来 |
| `--debug-shop` | 启动 4 秒后加 2000 条小鱼干，把商店里每样东西买一遍（会写进存档，测试前先备份） |
| `--leg-compare 路径.png` | 导出腿的粗细对比图 |
| `--panel-preview 路径.png` | 用假数据导出信息面板的样子 |
| `--debug-panel` | 启动 3 秒后自动弹出信息面板 |
| `--debug-breed` | 凑够两只猫；配合 `--preview-stage adult --debug-fast` 一两分钟就能看到生小猫 |
| `--debug-needs 饱食,精力,心情,亲密度[,水分]` | 临时指定状态，比如 `0.15,0.5,0.3,0` 是又饿又不开心，`0.2,0.8,0.6,0,0.2` 是又饿又渴，`0.9,0.95,0.9,230` 是开心且亲密度满级（会写进存档，测试前先备份） |
| `--iconset 文件夹.iconset` | 导出 App 图标素材 |

完整玩法、商店、代码结构与打包说明见 [玩法与开发指南](docs/guide.zh-cn.md)（[English Guide](docs/guide.md)）。

## 隐私和匿名安装统计

猫和存档都只保存在你的 Mac 上。CatNest 只在两件事上联网：

- **检查更新**：每 6 小时去 GitHub 看一下最新版本号。
- **匿名安装统计**：每天最多一次，发送第一次打开时随机生成的 ID、CatNest 版本号和 `mac`。不含名字、存档内容、电脑或账号信息，只用来知道有多少人在用 CatNest。在 **设置 > 通用 > 发送匿名安装统计** 里可以关掉，关掉后不再发送任何东西。

## 许可证

[MIT](license)
