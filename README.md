<div align="center">

# 一个完美的todolist · GlassList

**原生 macOS 毛玻璃待办清单 · 鼠标靠边自动滑出 · 纯本地零打扰**

[![Release](https://img.shields.io/github/v/release/tianmengchu/GlassList?color=21695C&label=最新版本&style=flat-square)](https://github.com/tianmengchu/GlassList/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-26%2B-1C2728?style=flat-square&logo=apple&logoColor=white)](#下载与安装)
[![Swift](https://img.shields.io/badge/Swift-6.0%20%7C%20SwiftUI-F05138?style=flat-square&logo=swift&logoColor=white)](#项目结构)
[![Arch](https://img.shields.io/badge/Universal-Apple%20Silicon%20%26%20Intel-21695C?style=flat-square)](#下载与安装)
[![Stars](https://img.shields.io/github/stars/tianmengchu/GlassList?style=flat-square&color=E57C1F&label=Stars)](https://github.com/tianmengchu/GlassList/stargazers)

[功能亮点](#功能亮点) · [下载与安装](#下载与安装) · [使用指南](#使用指南) · [快捷键](#快捷键) · [桌面小组件](#桌面小组件) · [开发与构建](#开发与构建)

</div>

---

## 简介

**一个完美的todolist（GlassList）** 是一款使用 **Swift 6、SwiftUI 与 WidgetKit** 打造的原生 macOS 轻量待办应用。它聚焦于「低打扰、快记录、高颜值」的桌面工作流：平时收起为屏幕边缘的一条贴边标签，鼠标移入即刻滑出毛玻璃待办面板，离开自动收起，所有数据纯本地存储，无广告、无账号绑定、无任何追踪。

---

## 功能亮点

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🪟 侧边贴合毛玻璃</h3>
      <ul>
        <li>支持贴合屏幕<strong>左侧或右侧</strong>，鼠标移入自动滑出、移开自动收起。</li>
        <li>贴边条可沿屏幕边缘<strong>上下自由拖动</strong>，右键可换边、复位或唤出主窗口。</li>
        <li>内置 <strong>4 档侧边清单宽度</strong>（标准 350 / 较宽 440 / 宽屏 540 / 超宽 640 pt）及 <strong>0%–100% 自由透明度</strong>（顶栏水滴按钮含 4 档预设 + 设置滑块），实时生效。</li>
        <li>支持「登录时启动」与「启动时自动贴边」，开机零干扰。</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h3>🚩 待办优先级（P0 / P1 / P2）</h3>
      <ul>
        <li>支持设置 <strong>P0 紧急（红）</strong>、<strong>P1 重要（橙）</strong>、<strong>P2 普通（蓝）</strong>或无优先级。</li>
        <li>同一日期分组内自动按优先级从高到低排序，桌面小组件同步生效。</li>
        <li>提供 <strong>3 种展示样式</strong>并在设置内实时对比预览：
          <br>① <code>标题旁</code> 彩色徽章 · ② <code>伸出标签</code> 书签耳 · ③ <code>卡片着色</code> 整卡染色。</li>
        <li>新建弹窗、编辑弹窗、右键菜单与 <code>⋯</code> 菜单均可一键切换。</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>⚡️ 极速记录与日期分组</h3>
      <ul>
        <li>主窗口与侧边清单底部输入标题后，<strong>回车直接秒记到今天</strong>；点「详细」或 <kbd>⌘</kbd>+<kbd>N</kbd> 设置提醒与备注。</li>
        <li><strong>过期待办自动标红置顶</strong>，昨天没做完的事不会消失。</li>
        <li>主窗口与侧边统一<strong>自定义主题月历</strong>，红色标记未完成、绿色标记已完成，可在设置内切换 <code>圆点标记 / 色块着色</code> 两种样式，无待办日期自动置灰不可选；支持「明天 / 本周 / 本月」快捷添加与跨组<strong>拖拽改期</strong>（保留原提醒时刻）。</li>
        <li>支持 <kbd>⌘</kbd>+<kbd>F</kbd> 实时搜索标题与备注、误删 <strong>4 秒内一键撤销</strong>。</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h3>🎨 高颜值主题与实用细节</h3>
      <ul>
        <li>内置 <strong>6 套日夜双模式主题</strong>：默认青绿、晴海、紫雾、暖沙、落日玫瑰、石墨。</li>
        <li>日间/夜间可独立自定义背景、导航栏、卡片、文字、强调色、时间/备注标签及侧边条颜色。</li>
        <li>支持低耗<strong>实时倒计时</strong>、系统到期通知、最多 <strong>10 个快捷时间预设</strong>。</li>
        <li>支持完成项移入「已完成」或在首页划线保留（1 / 7 / 30 天 / 永远保留）。</li>
      </ul>
    </td>
  </tr>
</table>

### 更多贴心打磨
- **内置「桌面小窗」（免签名推荐）**：桌面层级固定毛玻璃悬浮窗（跨桌面空间、不挡普通窗口），无需 Apple 开发者签名即可在任意 Mac 上使用完整功能——与侧边清单共享统一的未来任务及完成项显示策略，支持 **`300×320 ~ 760×1000`** 自由缩放、锁定位置与大小、**`0%–100%`** 自由透明度（含 4 档快捷预设）、实时搜索、日历选日、可折叠分组拖拽改期、卡片内直接编辑与底部快速新建。
- **原生桌面小组件（WidgetKit）**：支持小 / 中 / 大 3 种尺寸，已同步应用主题配色、时间/备注色、3 种优先级样式与动态行数适配，不同尺寸独立记住外观（跟随系统 / 日间 / 夜间）。
- **菜单栏常驻**：关闭主窗口后驻留顶部菜单栏，随时一键呼出主窗口、开关/锁定/复位桌面小窗或退出。
- **纯净视觉**：隐藏主列表、日期栏、侧边清单与设置页的冗余垂直滚动条，空日期/空备注不再显示占位标签，任务卡片支持悬浮高亮与快捷编辑。
- **本地数据保护**：App Group 共享本地存储，文件异常损坏时自动逐条抢救可读任务并备份原文件为 `list.damaged-*.json`。
- **内置更新检测**：默认开启自动检查 GitHub Releases（API + 网页双兜底），有新版时在主窗口顶部、设置红点及菜单栏同步提示，并直接展示更新日志与直链。

---

## 下载与安装

### 系统要求
- **系统版本**：macOS 26 及以上
- **芯片架构**：Universal 通用版（原生支持 Apple Silicon M 系列与 Intel Mac）

### 安装步骤
1. 前往 [**GitHub Releases 最新版本页**](https://github.com/tianmengchu/GlassList/releases/latest) 下载 `GlassList-x.x.x-universal.dmg`。
2. 双击打开 DMG，将 **「一个完美的todolist」** 拖入 **「应用程序（Applications）」** 文件夹。
3. 从启动台或应用程序文件夹打开即可使用。

> [!NOTE]
> **首次打开提示「无法验证开发者」？**
> 公开版本使用临时签名（Ad-hoc），未经 Apple 公证。如系统弹出安全提示，请打开 **系统设置 → 隐私与安全性**，向下滚动找到拦截提示并点击 **「仍要打开」** 即可正常运行。如需使用桌面小组件的直接勾选交互，请参考下方「[给桌面小组件签名](#给桌面小组件签名)」自行签名构建。

---

## 使用指南

### 1. 创建与管理待办
- **快速新建**：在主窗口或侧边清单底部输入框写下标题后按 <kbd>Return</kbd>，立即保存到「今天」。
- **详细编辑**：点击右侧「详细」、按 <kbd>⌘</kbd>+<kbd>N</kbd>、双击任务标题，或悬停卡片点击编辑图标，即可设置日期、提醒时刻（小时/分钟栏支持鼠标滚轮调节或直接输入）、优先级、备注以及快捷时间预设。
- **快捷改优先级 / 删除**：右键任意待办或点击 `⋯` 菜单，可一键修改 `P0 / P1 / P2` 优先级或删除；误删后可在底部浮条 4 秒内一键撤销。
- **拖拽改期**：直接将待办拖到左侧日期栏或主列表中的任意日期分组即可改期，并保留原有提醒时刻；拖到「未安排日期」会清除日期与提醒。

### 2. 侧边贴合清单
- 点击主窗口右上角 **「侧边贴合」** 选择左侧或右侧，主窗口将收起为屏幕边缘的贴边标签。
- 鼠标移入标签自动滑出毛玻璃清单，支持勾选、快速新建、编辑、拖拽改期与右键删除。
- 点击右上角 **「添加日期」** 可在月历上多选有待办的日期（包括过去日期）或一键添加「明天 / 本周 / 本月」中的未来有任务日期；点击回转箭头恢复默认显示（今天与未安排日期）；含未完成任务的过去日期会自动以红色「已过期」置顶。

### 3. 外观与个性化设置
- 主窗口左下角可随时切换 **跟随系统 / 日间 / 夜间** 外观。
- 按 <kbd>⌘</kbd>+<kbd>,</kbd> 或点击右上角 **「设置」**，可配置：
  - **启动**：登录时启动、启动时自动贴边（沿用上次贴边方向，首次默认右侧）。
  - **显示**：倒计时开关、优先级样式（标题旁 / 伸出标签 / 卡片着色）、日历标记样式（圆点标记 / 色块着色）、侧边清单宽度（350 / 440 / 540 / 640 pt）与侧边清单透明度（0%–100%）。
  - **桌面小组件**：桌面小窗开关、锁定位置与大小、背景透明度（0%–100%）、独立外观切换与位置复位。
  - **配色与标签**：6 套预设主题、日夜独立调色、时间/备注标签色与侧边条颜色。
  - **完成项与快捷时间**：完成项归档策略、最多 10 个自定义快捷提醒时间、到期通知授权与版本更新检查。

---

## 快捷键

| 快捷键 | 功能 |
| :---: | :--- |
| <kbd>Return</kbd> | 在底部输入框快速新建待办到「今天」 |
| <kbd>⌘</kbd> + <kbd>N</kbd> | 打开完整「新建待办」窗口 |
| <kbd>⌘</kbd> + <kbd>F</kbd> | 打开实时搜索栏（按标题与备注检索） |
| <kbd>⌘</kbd> + <kbd>,</kbd> | 打开应用内设置面板 |
| <kbd>Esc</kbd> | 关闭搜索栏 / 取消弹窗编辑 |

---

## 桌面小组件

### 方式一：内置「桌面小窗」（免签名推荐）
1. 点击主窗口顶栏 **「桌面小窗」**、菜单栏托盘 **「显示桌面小组件」** 或在 **设置 → 桌面小组件** 中开启。
2. 固定在桌面层级，不依赖开发者签名或系统时间线刷新；与侧边清单采用统一的未来任务和完成项显示策略，支持实时搜索、日历选日、拖拽改期、窗口内完整编辑/新建、自由缩放、锁定位置以及 **`0%–100%` 实时透明度调节**（顶栏水滴按钮含通透 / 半透 / 磨砂 / 不透明预设）。

### 方式二：macOS 原生桌面小组件（WidgetKit）
1. 在 macOS 桌面空白处点击右键 → 选择 **「编辑小组件」** → 搜索 **「一个完美的todolist」** 添加小 / 中 / 大尺寸小组件。
2. 小组件实时显示时钟、待办优先级、提醒时间、备注与倒计时，自动同步应用主题色与 3 种优先级样式，按到期时间与优先级排序，支持按尺寸动态适配条数。
3. 点击小组件右上角外观按钮可按尺寸独立切换 **跟随系统 / 日间 / 夜间**；系统单色外观下自动适配配色。

---

## 开发与构建

使用 **Xcode 26** 或更新版本打开 `GlassList.xcodeproj`，选择 `GlassList` scheme 与 `My Mac` 即可运行。

> [!TIP]
> 工程默认使用 `Sign to Run Locally`（Ad-hoc 签名）构建。在 macOS 26/27 上，Ad-hoc 签名缺少 App Intents 连接 WidgetKit 扩展所需的 `TeamIdentifier`，如需完整体验小组件点击勾选，请按下方步骤配置签名。

<details>
<summary><b>🔐 给桌面小组件签名（展开查看步骤）</b></summary>

1. 打开 Xcode 的 **Settings → Accounts** 并登录 Apple 账户，选择你的 Team，在 **Manage Certificates** 中确认存在 **Apple Development** 证书（或点击 **+ → Apple Development** 创建；普通账户可先使用 **Personal Team**）。参考：[Apple 证书设置说明](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates)
2. 在 **Targets → GlassList** 和 **Targets → GlassListWidget → Signing & Capabilities** 中分别选择同一个 **Team**，开启 **Automatically manage signing**。若 **Build Settings → Code Signing Identity** 仍为 `Sign to Run Locally`，请改为 **Apple Development**。
3. 两个 target 需共用同一个 App Group，统一由 **Build Settings → `GLASSLIST_APP_GROUP`** 控制：
   - 已有授权团队可沿用 `group.com.tian.glasslist`。
   - 若 Xcode 无法注册该组，可改为 `你的TeamID.com.tian.glasslist`（macOS 团队编号前缀格式无需额外注册 App Group）。更换前请先备份旧容器内的 `Tasks` 文件夹再迁入新容器。参考：[Apple macOS App Group 说明](https://developer.apple.com/documentation/xcode/accessing-app-group-containers)
4. 使用 `GlassList` scheme 重新构建并替换本地应用，重新添加桌面小组件。确认主应用与 `Contents/PlugIns/GlassListWidget.appex` 的 `codesign -dv` 输出显示相同的 `TeamIdentifier`。

</details>

<details>
<summary><b>📦 打包与发布到 GitHub Releases（展开查看步骤）</b></summary>

1. 更新 `GlassList.xcodeproj` 中的 `MARKETING_VERSION`（如 `3.3.0`）与 `CURRENT_PROJECT_VERSION`。
2. 构建通用二进制（`arm64` + `x86_64`）：
   ```bash
   xcodebuild -project GlassList.xcodeproj -scheme GlassList -configuration Release \
     -destination 'generic/platform=macOS' ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
   ```
3. 使用纯数字版本标签（如 `v3.3.0`）创建 GitHub Release，并上传对应命名的安装包附件 `GlassList-3.3.0-universal.dmg` 或 `GlassList-3.3.0-universal.zip`。
4. 应用内置的更新检测会自动查询最新正式 Release 并解析附件直链。参考：[GitHub Releases API](https://docs.github.com/en/rest/releases/releases#get-the-latest-release) · [Apple 分发签名说明](https://developer.apple.com/developer-id/)

</details>

---

## 项目结构

```text
GlassList/
├── App/                              # 主应用（SwiftUI + AppKit）
│   ├── GlassListApp.swift            # 应用入口、菜单栏常驻、快捷键命令与通知代理
│   ├── TaskListView.swift            # 主窗口界面、搜索、撤销条、卡片渲染与统一月历
│   ├── TaskListModel.swift           # 任务状态管理、文件监听防抖与删除撤销
│   ├── TaskDateSections.swift        # 日期分组、过期置顶、优先级排序与拖拽改期
│   ├── TaskEditor.swift              # 新建/编辑弹窗、滚轮时间选择器与低耗倒计时
│   ├── WindowDock.swift              # 侧边贴合浮窗控制器、动画与多档宽度管理
│   ├── DockTaskList.swift            # 侧边毛玻璃清单视图、多日选择器与透明度弹窗
│   ├── DesktopWidget.swift           # 内置免签名桌面小窗（完整待办面板与自由透明度）
│   ├── ReminderShortcutSettings.swift# 设置页面、快捷时间预设、外观与优先级预览
│   ├── AppearanceTheme.swift         # 6 套日夜双模式主题配色与组件样式
│   └── AppUpdates.swift              # GitHub Releases 自动更新检查（API + 网页兜底）
├── Widget/                           # WidgetKit 桌面小组件扩展
│   └── TaskWidget.swift              # 小/中/大尺寸小组件视图与时间线提供器
└── Shared/                           # 主应用与小组件共享代码
    ├── TaskStore.swift               # Todo / 优先级 / 显示设置模型、文件锁与损坏恢复
    ├── DetailColors.swift            # 标签配色、优先级徽章与伸出索引标签组件
    ├── DisplayMode.swift             # 外观模式（跟随系统 / 日间 / 夜间）
    └── WidgetActions.swift           # App Intents（小组件完成/切换外观）与提醒同步
```

---

<div align="center">
  <sub>如果这个项目对你有帮助，欢迎点一个 ⭐ Star 支持！</sub>
</div>
