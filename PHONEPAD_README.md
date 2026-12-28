# NX2Apple 全端无线手柄模块（手机 / 平板 / 电脑）

本模块已正式归集进 **NX2Apple 增强版 `v1.5.7`** 的内置引擎补丁链（`patches/0092` 与 `patches/0093`），无需任何手工终端打补丁：通过本软件构建出的每款 Mac、iPhone 与 iPad 游戏，默认即自带原生虚拟手柄桥接与副厂 `Joy-Con (L)` 兼容修复。

<img src="frontend/screenshots/phonepad-center.jpg" width="100%" alt="NX2Apple 局域网无线手柄中心">

---

## 1. 支持的主机端与操控端

### 主机端（运行游戏）
- **Mac 电脑（`NX2Apple.app`）**：顶部栏图标按钮与「设置 → 控制器 → 局域网无线手柄」双入口归集，支持客厅大屏扫码模式、本机浏览器测试、启动自动开启、按游戏绑定模板、实时按键/六轴测试仪。
- **iPhone / iPad 共享壳（`NX2Apple-iOS-iPadOS.ipa`）**：内置纯 Swift/CryptoKit `ShellPhonePad` 无线手柄主机，控制器设置页一键开启，支持外接 HDMI / AirPlay **电视客厅大屏派对扫码**。游戏在同进程启动后无线手柄后台持续直连。

### 操控端（免安装离线网页 PWA）
- **手机（iPhone / 安卓）**：全 9 套模板补齐横竖屏独立坐标，避开灵动岛与底部手势条，支持 64° 宽主方向十字键 + 360° 摇杆双左控、一键互换、防误放大锁定、iOS 17.4+ Taptic Engine 轻触震动与 Android 震动反馈。
- **平板（iPad / 安卓平板）**：自动识别大屏平板形态，限制按键与摇杆物理像素上限（防止 11"/12.9" 拉伸变形），横屏双手贴边人体工学排版，iPadOS Safari 放开原生全屏 API 并兼容分屏/台前调度。
- **电脑浏览器（Mac / Windows / Web）**：支持 **`WASD` 左摇杆 / 方向键十字键 / `JKUI` (`ZXVC`) ABXY / `QE` LR / `13` (`Shift/Tab`) ZLZR / `Enter/Backspace` +/- / `Space` 体感摇晃 / `H` Home / `P` 截图** 键盘直连控制，并内置 **Web Gamepad API** 60Hz 转发外接 USB / 蓝牙手柄及震动回传。

---

## 2. 架构与内置补丁清单

```
操控端（手机 / 平板 / 电脑浏览器，离线零 CDN PWA）
  ├─ 44B 二进制实时帧 (60Hz+): 按键 + 双摇杆 + 六轴 IMU + 键盘/Gamepad 转发
  ├─ 8B  二进制震动回传帧: HD 震动振幅 -> 手机震动 / 手柄震动 / 边缘光效脉冲
  └─ JSON 控制信令: PIN、30s 令牌重连、RTT、实时模板推送 (apply_template)
        │  局域网 HTTP/WS (:26759) 与 HTTPS/WSS (:26760)
        ▼
主机端（Mac NX2Apple.app / iOS & iPadOS DmShell.app）
  ├─ Mac：NXCore/PhonePad/（内存级 TLS 零钥匙串弹窗 + 本地 CA + .mobileconfig）
  └─ iOS/iPadOS：ShellPhonePad/（纯 Swift + CryptoKit ASN.1 DER X.509 v3 本地 CA）
        │  本机回环 UDP 127.0.0.1:26761 <-> 26762（零公网暴露）
        ▼
nxnative 内置引擎（patches/0092 + patches/0093，自动编入 macOS / iOS / iPadOS / Windows）
  ├─ dm/host/pad_phone_apple.{h,c}（原生 8 玩家 g_slots 混接 + 六轴 IMU + HD 震动 + teardown 零泄漏）
  ├─ dm/host/controllers_mac.m & dm/ios/Sources/DmGamepad.m（P1 占位隐藏触控，P2–P8 保留本机 P1 触控）
  └─ dm/host/pad_jc1_mac.h（副厂蓝牙 Joy-Con (L) PID 识别与 0.5s 自动回中 15% 防漂死区）
```

---

## 3. 快速上手与连接

1. **开启主机服务**：Mac 点顶部栏「手机无线手柄」或「设置 → 控制器 → 无线手柄中心」，iPhone/iPad 在控制器页点「无线手柄主机（扫码直连）」。
2. **客厅派对扫码**：开启「客厅大屏扫码 / 电视大屏扫码」放大二维码与 4 位 PIN，朋友远距离一扫即连。
3. **iPhone 完整六轴体感**：首次点「iOS 证书」下载描述文件，在「设置 → 通用 → 关于本机 → 证书信任设置」开启一次完全信任即可在无外网局域网永久使用陀螺仪。不需体感可直接扫「HTTP 免证书」。
4. **电脑浏览器接入**：直接点击「本机浏览器打开」或在另一台电脑访问界面显示的地址，自动启用「电脑模式」（支持键盘与外接手柄转发）。

---

## 4. 本地构建与测试

```bash
# 校验内置补丁链与静态变量 teardown 安全
python3 tools/engine.py check
python3 tools/verify_teardown_statics.py

# C 回环集成测试（使用 pad_phone_apple.c）
# Mac 启动器测试
cd frontend && swift test --filter "PhonePadTests|LayerImportsTests|SourceSizeTests"

# iOS/iPadOS 共享壳测试
cd .. && swift test --package-path frontend-ios --filter ShellPhonePadTests
```

---

## 5. 致谢与协议

基于 [LNPANDY/NX2Apple](https://github.com/LNPANDY/NX2Apple) 与 [seedds/nxnative](https://github.com/seedds/nxnative) 开发，遵循原仓库 **MIT License**。
