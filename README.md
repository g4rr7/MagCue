# MagCue

**看一眼充电线，就知道 Codex 是否在等你。**

MagCue 将 [MagHue](https://github.com/kamenlevi/MagHue) 的 MagSafe 3 灯光控制和 [Mac Agent Beacon](https://github.com/rynzh/Mac-Agent-Beacon) 的任务状态提示整合到一个 macOS 菜单栏应用。保留原有充电阈值与定时控制，重新设计了磨砂银色插头图标，让菜单栏里的小圆灯也能显示颜色和闪烁节奏。

MagCue combines MagHue and Mac Agent Beacon in one bilingual macOS menu bar app. Follow Codex activity on your MagSafe 3 and Caps Lock LEDs, with custom patterns and a redesigned live menu bar icon.

## 灯光能做什么

| 场景 | 可用设置 |
| --- | --- |
| 日常充电 | 自选转绿的电量阈值，按时间或日出日落切换灯效 |
| Codex 处理中、待授权、完成、出错、空闲 | 分别设置绿灯、橙灯、交替或熄灭，调整频率和持续秒数 |
| Caps Lock | 选择常亮、闪烁、熄灭或跟随系统，支持 5 秒试灯。只控制指示灯，不改变键位 |

菜单支持简体中文、英文和跟随系统。自定义显示期间，灯色可能与充电状态或大写锁定状态不同。

## 安装 / Install

需要 Apple Silicon MacBook、macOS 14+ 和带指示灯的 MagSafe 3 线缆。硬件兼容性取决于机型和系统版本。

1. 从 **Releases** 下载 MagCue-macOS-arm64.zip，解压，将 MagHue.app 放到 /Applications。为兼容旧设置，应用名、标识符及辅助服务路径仍沿用 MagHue。请先退出原版，两者无法并行安装。
2. 打开应用。控制 MagSafe 需要管理员授权安装系统级 SMC 辅助服务。此版本使用本地临时签名，未经 Apple 公证，系统可能阻止打开。也可从源码构建。
3. 可选的 Codex 和 Caps Lock 联动需要系统 Ruby。在本仓库根目录运行下方命令。若已安装独立 Agent Beacon，请先停止它，避免重复控制键盘灯。

~~~sh
bash scripts/caps-service.sh
~~~

该命令注册当前用户的 local.maghue.beacon 登录服务，并在备份后更新 ~/.codex/hooks.json。重开 Codex 会话并按提示检查钩子。服务在本地读取 Codex 事件和任务状态，状态文件位于 ~/Library/Application Support/MagHue/Beacon。日出日落计划可选用本地定位。

**English:** Download the arm64 ZIP from Releases and place MagHue.app in /Applications. It shares the upstream app identity and privileged SMC helper. Quit the original first. This build is ad hoc signed and not notarized. For optional status lights, stop standalone Agent Beacon, run the command above from the source tree, review the Codex hooks and restart Codex. The script registers a per-user launch agent and updates your local Codex hook configuration.

## 从源码构建 / Build

Install Xcode Command Line Tools on an Apple Silicon Mac, then run:

~~~sh
make app
/usr/bin/ruby scripts/test-caps.rb
~~~

The result is dist/MagHue.app. The build compiles the Swift app, SMC helper and both native Beacon tools locally.

## 来源与许可 / Credits

Independent integration, modified December 2026. Changes include Codex and Caps Lock controls, a bundled background service, Chinese and English localization, a redesigned application icon and animated menu bar indicator.

- [MagHue](https://github.com/kamenlevi/MagHue/tree/99f4b698e0b9c20c98408e9ddd0c25385ebff313) by Kamen Levi — [GPL v3 or later](LICENSE). The integrated distribution follows the GPL.
- [Mac Agent Beacon 0.3.2](https://github.com/rynzh/Mac-Agent-Beacon/tree/v0.3.2) — [MIT](Beacon/LICENSE). Includes code adapted from CapsPulse. See [third-party notices](Beacon/THIRD_PARTY_NOTICES.md).
