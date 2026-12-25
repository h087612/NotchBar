<p align="center">
  <img src="assets/app-icon.png" width="112" height="112" alt="NotchBar 应用图标" />
</p>

<h1 align="center">NotchBar</h1>

<p align="center">
  <strong>专为 MacBook 刘海屏打造的极简原生菜单栏工具 —— 纯 AppKit 实现，零第三方依赖。</strong>
</p>

<p align="center">
  <a href="https://github.com/h087612/NotchBar/actions/workflows/ci.yml"><img src="https://github.com/h087612/NotchBar/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/h087612/NotchBar/releases/latest"><img src="https://img.shields.io/github/v/release/h087612/NotchBar?color=2b7de9&label=Release" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white" alt="macOS 14.0+" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/Dependencies-0-16a34a" alt="零第三方依赖" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="MIT License" /></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <strong>简体中文</strong>
</p>

<p align="center">
  <img src="assets/hero-banner.jpg" width="100%" alt="NotchBar 展示被 MacBook 刘海遮挡的菜单栏应用" />
</p>

---

## 为什么选择 NotchBar？

很多 macOS 菜单栏管理工具需要申请**屏幕录制权限**、在后台高频轮询、注入全局鼠标监听，或者附带厚重的常驻设置窗口。

**NotchBar** 坚持克制与原生：

- **单个状态栏图标 + 原生 `NSMenu`** —— 无常驻设置窗口，完全融入系统体验。
- **零第三方依赖** —— 纯 Swift 与 Apple 原生框架（`AppKit`、`Carbon`、`CoreGraphics`、`ApplicationServices`、`ServiceManagement`）。
- **严格按需扫描** —— 仅在你点开菜单时读取 WindowServer 窗口元数据；**无屏幕录制、无后台轮询、无全局鼠标监听**。
- **安全优先的交互设计** —— 绝不瞬移鼠标光标、不向隐藏坐标盲发点击事件、不提供强制退出、不破坏其他工具修改过的间距配置。
- **开箱即用中英双语** —— 自动跟随 macOS 系统语言切换 **简体中文** 与 **English**。

## 核心特性

- **刘海遮挡精准识别**：优先在菜单顶部列出被物理刘海遮挡或被挤出可视区域的菜单栏图标，正常可见的应用自动收纳在 **其他顶部栏应用** 子菜单中。
- **临界位置安全兜底**：微信等普通应用有时恰好停在刘海右缘以外且在屏状态不明。NotchBar 会将其标注为 **打开窗口**，直接安全唤起窗口，绝不向位置存疑的区域发送鼠标事件。
- **直达状态栏菜单**：授予可选的 **辅助功能权限** 后，NotchBar 会在后台线程带超时保护地查询目标支持的辅助功能动作（`AXPress` / `AXShowMenu`），尝试直接打开对应应用的状态菜单；未授权时普通应用仍可正常唤起窗口。
- **安全的 `⌥` 退出机制**：通过鼠标打开菜单后按住 `⌥`，可向符合条件的应用发送正常的退出请求（不提供强制退出，且自动排除系统应用与位置存疑项）。通过 `⌥⌘B` 快捷键打开菜单时会自动隐藏退出动作，避免误触。
- **全局紧凑顶部栏间距（可安全恢复）**：一键切换当前用户的 `NSStatusItemSpacing` / `NSStatusItemSelectionPadding`（`6` / `6`）。开启前自动备份原始设置，关闭时无损恢复并保留你之后用其他工具做出的改动；若本机预先已是 `6/6` 且无备份，则只读显示状态，不擅自覆盖。
- **原生登录自启**：基于 macOS 原生 `SMAppService.mainApp`，需要批准时可直接跳转系统设置。
- **多显示器与边缘适配**：完整支持异构坐标、上下排列显示器、光标贴紧屏幕顶边/外缘，以及快捷键弹窗位置防溢出裁剪。

## 安装方式

### 方式一：下载预编译版本（Universal 通用架构，兼容 Apple Silicon 与 Intel）

1. 前往 [**GitHub Releases**](https://github.com/h087612/NotchBar/releases/latest) 下载最新的 `NotchBar-<version>-universal.dmg`（或 `.zip`）。
2. 将 `NotchBar.app` 拖入 `/Applications`。
3. **首次运行说明（临时签名 / Ad-Hoc Signed）**：由于开源版本使用临时签名而非付费 Apple Developer ID 公证，直接从浏览器下载后 macOS Gatekeeper 可能会拦截或提示“已损坏”。将应用拖入 `/Applications` 后，在终端执行一次即可：

```bash
xattr -dr com.apple.quarantine /Applications/NotchBar.app
open /Applications/NotchBar.app
```

> 升级新版时，请先从菜单退出旧版 NotchBar，再打开新版。若系统提示，请在 **系统设置 → 隐私与安全性 → 辅助功能** 中重新批准权限。

### 方式二：从源码构建

需要 **Swift 5.9+** 以及 **macOS 14.0+** SDK。

```bash
git clone https://github.com/h087612/NotchBar.git
cd NotchBar

# 运行单元测试
make test

# 构建本机架构应用包到 dist/NotchBar.app
make app
open dist/NotchBar.app
```

更多常用命令：

```bash
# 原子安装到 /Applications（安装前会校验 Bundle ID 与代码签名）
make install

# 安装到用户目录 ~/Applications
make install INSTALL_DIR="$HOME/Applications"

# 构建 Universal（arm64 + x86_64）通用二进制并生成 DMG、ZIP 与 SHA256SUMS
make release
```

## 使用与快捷键

| 操作 | 说明 |
| :--- | :--- |
| **点击 NotchBar 图标** | 按需读取当前屏幕顶部栏，优先展示被遮挡或未显示的应用 |
| **`⌥⌘B`** | 在光标所在显示器呼出菜单（自动隐藏退出其他应用的动作，防止误触） |
| **`⌘` + 拖动图标** | 建议将 NotchBar 图标拖到控制中心旁，避免被挤进刘海后方 |
| **鼠标打开菜单后按住 `⌥`** | 将普通第三方应用项切换为 **退出 \<应用名\>**（仅正常请求退出） |

## 权限与隐私说明

| 权限 | 是否需要 | 说明 |
| :--- | :---: | :--- |
| **屏幕录制** | **完全不需要** | 不截取屏幕像素，也不读取任何窗口画面。 |
| **辅助功能** | 可选 | 仅用于尝试通过 `AXPress` / `AXShowMenu` 直接打开其他应用的状态栏菜单（纯菜单栏应用通常需要此权限）。 |
| **登录项** | 可选 | 仅在你主动勾选 **登录时自动启动** 时注册系统登录项。 |

## 代码结构与验证

```text
Sources/
├── NotchBar/main.swift                 # 极简启动入口
└── NotchBarCore/
    ├── AppIdentity.swift               # 统一应用标识与版本元数据
    ├── Localization.swift              # 中英双语本地化（Bundle + 安全兜底）
    ├── NotchDetector.swift             # 屏幕刘海几何、CGWindow 过滤与链式相邻判定
    ├── AppTrigger.swift                # 后台线程 AX 触发、安全点击与窗口回退
    ├── MenuBarSpacing.swift            # 顶部栏间距原子备份、恢复与失败回滚
    └── StatusBarController.swift       # 原生 NSMenu、全局快捷键与登录项控制
Resources/
├── en.lproj/Localizable.strings
└── zh-Hans.lproj/Localizable.strings
Tests/NotchBarTests/                    # 32 项单元测试（全部内存替身，不改动本机偏好）
```

单元测试覆盖刘海临界位置、在屏字段缺失、相邻与错位多显示器、屏幕边缘光标命中、连续隐藏图标链式检测、目标变动/PID 校验、辅助功能动作优先级选择、间距写入回滚与外部修改保留、快捷键弹窗边界裁剪，以及中英本地化键严格同步校验。

## 常见问题

<details>
<summary><strong>为什么部分应用后面标注了“打开窗口”而不是直接展开菜单？</strong></summary>

微信等普通应用有时停在刘海右缘附近且窗口在屏状态不明。为了避免向隐藏位置误发鼠标事件，NotchBar 会将其标注为 **打开窗口**，点击后安全激活对应应用窗口。
</details>

<details>
<summary><strong>开启“紧凑顶部栏间距”后，为什么部分图标没有立刻变紧凑？</strong></summary>

macOS 会在各应用启动时缓存 `NSStatusItemSpacing` 和 `NSStatusItemSelectionPadding`。新打开的应用会立刻生效，已运行的应用需要重新打开或重新登录后更新。NotchBar 不会擅自重启控制中心。
</details>

<details>
<summary><strong>为什么“紧凑间距”显示为置灰的“已有外部设置”？</strong></summary>

如果你的系统在 NotchBar 保存备份之前就已经由其他工具设为了 `6` / `6`，NotchBar 不会贸然覆盖原有外部配置，而是以只读状态保护你的设置。
</details>

## 开源协议

本项目基于 **MIT License** 开源，详见 [LICENSE](LICENSE)。
