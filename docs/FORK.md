# NX2Apple 增强版 · Fork 新增功能说明

> 语言切换：**中文** · [返回仓库主页](../README.md) · [手机无线手柄完整指南](../PHONEPAD_README.md)

## 功能一览

本分支在保留上游 **[LNPANDY/NX2Apple](https://github.com/LNPANDY/NX2Apple)** 完整原生构建、iPhone/Mac 启动与 `sync-upstream.yml` 同步能力的基础上，聚集了：**局域网手机无线手柄**（iOS Safari / Android Chrome 扫码免装直连、Switch Pro 与左/右/双 Joy-Con 四模式、六轴 IMU 体感与 HD 震动、最多 8 人与实体手柄混接、双左控、9 套预设与拖拽自定义布局、内存级本地 HTTPS 防弹窗）以及 **副厂蓝牙 Joy-Con (L) 识别与摇杆自动回中兼容修复**。

## 本分支新增内容

1. **局域网手机无线手柄（`nxnative` 引擎级接入）**
   - iOS Safari / Android Chrome 扫描二维码即可直连，无需安装 App、无需公网中转。
   - 支持 Switch Pro / 左 Joy-Con / 右 Joy-Con / 双 Joy-Con 四种模式。
   - 最多支持 8 人本地多人与实体手柄混接。
   - 支持六轴 IMU 体感与 HD 震动回传。
   - 内存级本地 HTTPS / CA，避免频繁触发系统钥匙串弹窗。
   - 提供十字键 + 摇杆双左控、9 套预设、拖拽自定义布局及 Mac 到手机的实时模板/按键切换。

2. **副厂蓝牙 Joy-Con (L) 兼容修复**
   - 改进副厂蓝牙 Joy-Con (L) 的识别与摇杆自动回中处理。

## 反馈与协议

- 问题反馈请提交到 [本仓库 Issues](https://github.com/91vrvd/NX2Apple/issues)。
- 开源协议沿用上游 [LICENSE](../LICENSE)。
