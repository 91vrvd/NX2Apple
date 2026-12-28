# NX2Apple 增强版 · Fork 新增功能说明

> 语言切换：**中文** · [返回仓库主页](../README.md) · [全端无线手柄完整指南](../PHONEPAD_README.md) · [下载最新版本](https://github.com/91vrvd/NX2Apple/releases/latest)

## 功能一览

本分支基于上游 **[LNPANDY/NX2Apple v1.5.7](https://github.com/LNPANDY/NX2Apple)**（754 款游戏配置 / 82 款 Switch 2），将所有增强功能彻底归集进软件本体与内置引擎补丁链：
- **内置无线手柄引擎（`patches/0092`）**：无需手工打补丁，构建的每款 Mac / iOS / iPadOS 游戏开箱即支持原生虚拟手柄（Switch Pro、左/右/双 Joy-Con、六轴体感、HD 震动、最多 8 人与实体手柄混接）。
- **三端主机支持**：**Mac 电脑** + **iPad 平板** + **iPhone 手机**（含外接 HDMI / AirPlay 电视客厅大屏扫码派对模式）。
- **全端操控端适配**：离线零 CDN 网页手柄同时深度适配 **手机**（全 9 套竖屏模板 + 灵动岛防误触）、**平板**（iPad 大屏尺寸上限防拉伸 + 双手贴边人体工学 + 原生全屏）、**电脑浏览器**（`WASD`/`JKUI` 键盘直连 + Web Gamepad API 实体手柄 60Hz 转发与震动回传）。
- **副厂蓝牙 Joy-Con (L) 兼容修复（`patches/0093`）**：已内置进引擎，解决 PID 误报与摇杆零偏漂移。
- **Mac 设置归集与自动更新指向本仓**：无线手柄入口已归集进「设置 → 控制器」，支持启动自动开启、客厅大屏扫码与本机浏览器测试。软件与引擎更新源已指向 `91vrvd/NX2Apple`。

## v1.5.7 下载与使用

- **Mac（Apple Silicon，推荐）**：下载 `NX2Apple-macOS-arm64.dmg` 双击拖进「应用程序」（或 `NX2Apple-macOS-arm64.zip` 解压使用）。首次打开请**右键 → 打开**。
- **iPhone / iPad（iOS / iPadOS 26+）**：下载 `NX2Apple-iOS-iPadOS.ipa`，使用 SideStore / AltStore / TrollStore / Sideloadly / Xcode 侧载安装（保留 Increased Memory Limit 权限）。
- **内置引擎包**：`NX2Apple-engine.zip` + `latest.json`（供软件自动校验与引擎同步使用）。

## 反馈与协议

- 问题反馈请提交到 [本仓库 Issues](https://github.com/91vrvd/NX2Apple/issues)。
- 开源协议沿用上游 [LICENSE](../LICENSE)。
