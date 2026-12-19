# NX2Apple 手机无线手柄模块（Wireless Phone Gamepad）

本模块是针对 [LNPANDY/NX2Apple](https://github.com/LNPANDY/NX2Apple) 与底层引擎 [seedds/nxnative](https://github.com/seedds/nxnative) 的社区扩展，新增了完整的**本地局域网手机无线手柄**系统及**蓝牙副厂 Joy-Con 兼容与防漂移补丁**。

朋友使用 iPhone、iPad 或安卓手机扫二维码即可在浏览器中将手机变为原生识别的 Switch 手柄（支持 Switch Pro、单/双 Joy-Con、六轴体感、自定义触控布局、本地最多 8 人与实体手柄混接），**实时控制数据纯局域网直连 Mac，无需下载 App，不经过任何公网服务器**。

<img src="frontend/screenshots/phonepad-center.jpg" width="100%" alt="NX2Apple 手机无线手柄中心">

---

## 1. 本 Fork 新增功能总览

### 1.1 底层引擎级原生虚拟手柄（非键盘映射）
- 新增 `phonepad-engine/pad_phone_mac.{h,c}` 及最小侵入式补丁（`pad_slots.h.patch`、`controllers_mac.m.patch`、`hle_lifecycle.c.patch`、`Makefile.patch`）。
- 通过本机回环 UDP（`127.0.0.1:26761 <-> 26762`，零公网暴露）将手机直接注册进 `nxnative` 的 8 玩家原生槽位表 `g_slots`：
  - **与实体蓝牙 / USB 手柄同机混接**，支持实时 P1–P8 换位；
  - 原生支持 **Switch Pro / 左 Joy-Con / 右 Joy-Con / 双 Joy-Con** 模式（直接走 `dm_joy_attach` / `dm_joy_set`）；
  - 手机六轴陀螺仪与加速度计直接注入引擎内置融合管线（`dm_motion_set_hid` / `dm_motion_set_joy`，复用原生 Mahony 姿态融合、静止零漂校准与抗抖动平滑）；
  - 通过 `controller_sink` 将游戏 HD 震动回传至对应手机；
  - 断流 1.5 秒自动松开所有按键防止卡键，30 秒令牌重连自动恢复原玩家位置。

### 1.2 Mac 端「手机无线手柄中心」
- 保持 NX2Apple 原生 Dark Glass 视觉风格，仅在顶部栏增加「手机无线手柄」图标按钮与独立弹窗（严格遵循 `NXCore → NXModel → NXLauncher → NX2Apple` 四层架构及单文件 ≤800 行规范）。
- **三套局域网连接方案（无互联网离线可用）**：
  - **HTTPS / WSS 本地安全直连（`:26760`）**：自动生成本机独立 ECDSA P-256 根证书（带 RFC 5280 `AuthorityKeyIdentifier`）与 iOS 一键安装描述文件 `/ca.mobileconfig`；**采用 `kSecImportToMemoryOnly` 纯内存 TLS 身份加载，彻底消除 macOS 登录钥匙串密码弹窗**。
  - **HTTP / WS 极速兜底（`:26759`）**：免装证书，扫码 1 秒开玩普通按键与摇杆游戏。
  - **个人域名自定义 PEM 证书（可选）**：支持自定义域名证书与私钥，局域网解析直连不绕公网。
- **房间安全与多人管理**：局域网网卡 / 手机热点 IP 切换、动态 4 位房间 PIN、锁房防陌生设备、实时切换玩家 P1–P8 顺位与手柄类型、踢出设备、震动测试、**实时按键/双摇杆/六轴体感测试仪**、按游戏（Title ID）独立配置。
- **双端实时热改按键与模板**：Mac 端可直接为每部已连接手机切换 9 套内置模板，或一键推送自定义布局到所有在线手机（WebSocket `apply_template` 实时无断线生效）。

### 1.3 免安装离线手机端 PWA（零外部 CDN）
- **左侧双主控 & 防误触**：默认同时提供 **64° 宽主方向固定十字键 + 360° 圆形模拟摇杆**，顶栏支持一键 **「十字⇄摇杆」** 互换位置；避开 iPhone 灵动岛与 Safari 边缘返回手势；全面锁定双击空白放大与双指捏合缩放。
- **9 套内置手柄模板**：经典 Switch Pro、Joy-Con 横握（含 SL/SR）、Joy-Con 竖握体感、2D 平台双控手柄（大十字键 + 圆形摇杆）、赛车方向盘、体感运动手柄、格斗/大乱斗手柄、极简入门手柄、完全自定义手柄。
- **可自由拖动与折叠的可视化布局编辑器**：
  - 上下两个编辑器面板均可按标题栏自由拖动、一键收起/展开，拖动按键时自动半透明穿透不挡手；
  - 支持自由调位置、大小、透明度、圆/方/胶囊形状、配色、隐藏/显示、**自定义按键显示名称**、**实时改按键映射**（含十字键与 `A+B` / `B+Y` 跑跳 / `L+R` / `ZL+ZR` 组合宏）、`+ 按键` / `+ 组合键` / `复制` / `删除` / `镜像` / `JSON 导入导出` / `恢复默认`；
  - 每次编辑自动缓存至手机 `localStorage` 并同步至 Mac 服务端，下次重开或新设备首次接入可自动沿用已保存布局。
- **触觉反馈与沉浸全屏**：
  - 接入 iOS 17.4+ Safari 原生 `<input type="checkbox" switch>` Taptic Engine 触发器实现 iPhone 网页按键物理轻触震感，Android Chrome 调用系统 `navigator.vibrate`；
  - 提供 `/manifest.webmanifest`（`standalone`），支持安卓原生全屏与 iPhone 沉浸隐藏顶栏 +「添加到主屏幕」真全屏。

### 1.4 附带引擎修复：蓝牙副厂 Joy-Con (L) 识别与防漂移（`pad_jc1_mac.h.patch`）
- **按设备名优先判断左右手**：解决部分副厂 `Joy-Con (L)` 固件将 Product ID 误报为右手柄 `0x2007` 导致引擎读错按键字节、连上却完全无法操作的问题。
- **无 IMU 副厂手柄握手限流**：对不带陀螺仪的副厂手柄封顶握手重试次数（最多 3 次），避免反复刷包干扰蓝牙连接。
- **硬件摇杆零偏自动回中校准**：检测摇杆静止 0.5 秒（30 帧）且严重偏离 SPI 出厂中心（`>180`）时，自动以真实静止坐标重设中心、自适应四向行程并启用 15% 防微漂径向死区。

---

## 2. 整体架构与文件清单

```
手机浏览器（iOS Safari / Android Chrome，零安装离线 PWA）
  ├─ 44B 二进制实时帧 (60Hz+): 按键位掩码 + 双摇杆 + 六轴 IMU + 功能标志
  ├─ 8B  二进制震动回传帧: HD 震动低频/高频振幅 -> 手机震动 / 视觉脉冲反馈
  └─ JSON 控制信令: PIN 校验、30s 令牌重连、RTT 延迟、实时布局推送 (apply_template)
        │  局域网 WebSocket (HTTP :26759 / HTTPS+WSS :26760，纯内存 TLS 身份)
        ▼
Mac 端 NX2Apple（Swift 原生四层模块）
  ├─ NXCore/PhonePad/   协议编解码、双端口 HTTP/HTTPS + RFC6455 WS、本地 CA 与 .mobileconfig、UDP 桥接、离线 PWA
  ├─ NXModel/           PhonePadStore（房间状态、玩家顺序/模式/模板、按游戏配置、布局持久化）
  ├─ NXLauncher/        PhonePadView、二维码切换、实时按键/双摇杆/六轴测试仪、模板库与热推送
  └─ NX2Apple/          顶部栏入口按钮与 Sheet 最小侵入接入
        │  本机回环 UDP 127.0.0.1:26761 <-> 26762（亚毫秒级，零公网暴露）
        ▼
nxnative 引擎（dm/host/pad_phone_mac.{h,c} + controllers_mac.m + pad_jc1_mac.h）
  ├─ 与实体蓝牙/USB 手柄共用 8 玩家槽位表 g_slots
  ├─ 直接驱动 Pro / 左 Joy-Con / 右 Joy-Con / 双 Joy-Con 原生通道
  ├─ 注入内置六轴融合管线（dm_motion_set_hid / dm_motion_set_joy）
  └─ 通过 controller_sink 将游戏 HD 震动回传至对应手机
```

| 层级 | 文件路径 | 职责 |
|---|---|---|
| 引擎层（源码与补丁） | `phonepad-engine/pad_phone_mac.{h,c}`<br>`phonepad-engine/pad_slots.h.patch`<br>`phonepad-engine/controllers_mac.m.patch`<br>`phonepad-engine/hle_lifecycle.c.patch`<br>`phonepad-engine/Makefile.patch`<br>`phonepad-engine/pad_jc1_mac.h.patch`<br>`phonepad-engine/t_pad_phone.c` | 原生虚拟手柄 UDP 桥接、六轴 IMU 注入、HD 震动回传、1.5s 防卡键、30s 超时释放、蓝牙副厂 Joy-Con 兼容与自动防漂移、C 回环集成测试 |
| Mac 核心层 | `frontend/Sources/NXCore/PhonePad/PhonePadTypes.swift`<br>`PhonePadProtocol.swift`<br>`PhonePadTLS.swift`<br>`PhonePadBridge.swift`<br>`PhonePadWebSocket.swift`<br>`PhonePadServer.swift` | 二进制协议、双协议服务器、纯内存 TLS 与本地 CA / `.mobileconfig`、自定义 PEM 证书、安全房间、实时模板推送 |
| 手机端离线 PWA | `frontend/Sources/NXCore/PhonePad/PhonePadWebHTML.swift`<br>`PhonePadWebCSS.swift`<br>`PhonePadWebJS.swift`<br>`PhonePadWebJSRuntime.swift`<br>`PhonePadWebEditorJS.swift` | 离线手柄页面、9 套模板、双左控（十字键 + 摇杆）、iOS Taptic Engine 轻触震动、可拖动折叠布局编辑器、六轴坐标适配与校准 |
| Mac 状态与界面层 | `frontend/Sources/NXModel/PhonePadStore.swift`<br>`frontend/Sources/NXLauncher/PhonePad/PhonePadView.swift`<br>`PhonePadQRView.swift`<br>`PhonePadTesterCard.swift`<br>`PhonePadLayoutsCard.swift`<br>`frontend/Sources/NX2Apple/PhonePadWiring.swift` | 扫码连接、多网卡/热点切换、房间 PIN 与锁房、玩家 P1–P8 调整与实时切模板、按键/六轴测试仪、按游戏独立配置 |
| 自动化测试 | `frontend/Tests/NXCoreTests/PhonePadTests.swift` | 44B/64B 协议编解码、WebSocket 帧与握手、本地 CA / `.mobileconfig`、自定义布局序列化 |

---

## 3. 快速上手指南

### 3.1 开启无线手柄服务
1. 打开 `NX2Apple.app`，点击顶部栏右侧 **「手机无线手柄」** 图标按钮。
2. 选择局域网网卡（如家用 Wi-Fi `en0` 或手机个人热点 IP；无路由器时 Mac 连手机热点即可离线直连）。
3. 点击右上角 **「开启无线手柄服务」**，界面立即生成二维码和 4 位房间 PIN（二维码链接已附带 `?pin=xxxx`，扫码免手输）。

### 3.2 手机扫码连接（双通道兜底）
- **HTTPS 本地安全直连（推荐，完整六轴体感）**：
  - **iPhone / iPad Safari**：首次点击界面中的 **「iOS 证书」** 扫码下载 `NX2Apple-Local-CA.mobileconfig`，在手机「设置 → 通用 → VPN 与设备管理」安装描述文件，并在「设置 → 通用 → 关于本机 → 证书信任设置」启用完全信任（仅需一次，之后无外网局域网也能永久绿锁开启六轴陀螺仪）。
  - **Android Chrome**：扫「主二维码」，若提示局域网自签名证书，点击「高级 → 继续前往」或安装 `/ca.crt` 即可。
- **HTTP 兜底（免装证书，1 秒开玩）**：玩不需要六轴体感的游戏时，切到 **「HTTP 兜底」** 二维码直接扫码开玩。
- **真全屏技巧（iPhone）**：点 Safari 底部 **「分享 ↑ → 添加到主屏幕」**，从桌面图标打开即为无地址栏真全屏。

---

## 4. 能力支持矩阵

| 功能项 | iPhone / iPad Safari | Android Chrome | 说明 |
|---|---|---|---|
| 完整按键（ABXY/十字键/L/R/ZL/ZR/L3/R3/+/-/SL/SR/HOME/截图） | ✅ 完整支持 | ✅ 完整支持 | 多点触控并发，原生写入 Switch Npad 位掩码 |
| 左侧双主控（固定十字键 + 模拟摇杆，一键互换） | ✅ 完整支持 | ✅ 完整支持 | 64° 宽主方向十字键 + 16-bit 精度原生模拟摇杆 |
| Switch Pro / 左 Joy-Con / 右 Joy-Con / 双 Joy-Con 模式 | ✅ 完整支持 | ✅ 完整支持 | 支持局内实时切换与 P1–P8 换位 |
| 与实体蓝牙/USB 手柄同机混接（最多 8 人） | ✅ 完整支持 | ✅ 完整支持 | 共用引擎 `g_slots` 槽位表 |
| 六轴陀螺仪 + 加速度计（体感瞄准、方向盘、挥动投掷） | ✅ 完整支持（需 HTTPS） | ✅ 完整支持（需 HTTPS） | 接入 `nxnative` 内置 Mahony 融合与零漂校准 |
| 断线自动松键 + 30 秒令牌重连恢复原玩家位 | ✅ 完整支持 | ✅ 完整支持 | 1.5 秒无心跳自动归零，防角色卡死 |
| 触觉与震动反馈 | ✅ 按键物理轻触震感<br>⚠️ 游戏连续震动以光效替代 | ✅ 完整支持（Vibration API） | iOS 17.4+ 通过原生 Switch 触发 Taptic Engine 按键轻触震感；异步游戏马达震动受 Safari 限制自动以边缘光效脉冲提示 |
| 屏幕防熄屏（WakeLock） | ✅ 支持（iOS 16.4+ HTTPS） | ✅ 支持 | 切后台自动释放，返回前台自动重申 |
| Joy-Con 红外摄像头（IR） / Amiibo NFC | ❌ 暂不支持 | ❌ 暂不支持 | 手机浏览器沙盒未开放对应硬件权限；Amiibo 可直接使用 NX2Apple 内置 `.bin` 功能 |

---

## 5. 构建、打补丁与测试

### 5.1 构建 Mac 启动器并运行测试
```bash
cd frontend
swift test --filter "PhonePadTests|LayerImportsTests|SourceSizeTests"
swift build -c release
```

部署到本机 `/Applications/NX2Apple.app`：
```bash
cp .build/release/NX2Apple /Applications/NX2Apple.app/Contents/MacOS/NSPortBuilder
codesign --force --deep --sign - /Applications/NX2Apple.app
```

### 5.2 将引擎层补丁应用到 `nxnative`
将 `phonepad-engine/` 中的虚拟手柄源文件拷贝并打入 `nxnative` 引擎目录（`$ENGINE` 通常为 `~/Library/Application Support/NX2Apple/engine/<hash>` 或本仓库 `engine/`）：
```bash
cp phonepad-engine/pad_phone_mac.h phonepad-engine/pad_phone_mac.c "$ENGINE/dm/host/"
for p in pad_slots.h.patch controllers_mac.m.patch hle_lifecycle.c.patch Makefile.patch pad_jc1_mac.h.patch; do
  patch -d "$ENGINE" -p1 < "phonepad-engine/$p"
done
```
随后重新构建游戏（或针对已有游戏执行 `make -C "$ENGINE/dm/host" GAME=<TITLE_ID> dmhost` 并签名替换 `.app/Contents/MacOS/dmhost`），游戏即可原生接入手机无线手柄与副厂 Joy-Con 兼容修复。

### 5.3 运行引擎层 C 回环集成测试
```bash
clang -O2 -I"$ENGINE/dm/host" -I"$ENGINE/dm/host/gen/<TITLE_ID>" \
  phonepad-engine/t_pad_phone.c "$ENGINE/dm/host/pad_phone_mac.c" \
  -framework CoreFoundation -o /tmp/t_pad_phone && /tmp/t_pad_phone
```

---

## 6. 致谢与协议

本项目基于 [LNPANDY/NX2Apple](https://github.com/LNPANDY/NX2Apple) 与 [seedds/nxnative](https://github.com/seedds/nxnative) 开发，遵循原仓库 **MIT License**。手机端触控与六轴交互设计参考了 `ToTt0G/open-web-controller`、`MrHoustonOff/PhoneGyro`、`raprav/joinstick` 等开源项目的优秀思路。
