import Foundation

/// Offline zero-CDN PWA assets served by the iPhone/iPad shared shell wireless gamepad host.
/// Generated from `frontend/Sources/NXCore/PhonePad/` so mobile, tablet, and desktop UX stay identical.
public enum ShellPhonePadWebAssets {
    public static let html: String = ###"""
<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="mobile-web-app-capable" content="yes">
<meta name="theme-color" content="#0b0c10">
<link rel="manifest" href="/manifest.webmanifest">
<title>NX2Apple 无线手柄</title>
<link rel="stylesheet" href="/app.css?v=4">
</head>
<body class="theme-dark_glass">

<!-- Hidden iOS 17.4+ native Taptic Engine trigger (checkbox switch; fixed at 0,0 so Safari never jumps scroll) -->
<div class="ios-haptic-bridge" aria-hidden="true">
  <input id="ios-haptic-input" type="checkbox" switch>
  <label id="ios-haptic-label" for="ios-haptic-input"></label>
</div>

<!-- 1. Quick Join Screen -->
<div id="join-screen" class="screen active">
  <div class="join-card">
    <div class="brand-row">
      <div class="brand-badge">NX</div>
      <div style="flex:1">
        <h1>NX2Apple 无线手柄</h1>
        <p id="join-subtitle" class="muted">局域网低延迟直连 · 无需安装 App</p>
      </div>
      <span id="device-chip" class="hud-chip on">检测中</span>
    </div>

    <div id="https-banner" class="notice-box hidden">
      <div class="notice-title">提示：当前为 HTTP 快速连接（普通按键/摇杆可直接玩）</div>
      <div class="notice-desc">如需开启 iPhone / 安卓完整六轴体感陀螺仪与常亮，请切换至安全 HTTPS 连接：</div>
      <div class="notice-actions">
        <button id="btn-switch-https" class="btn btn-sm btn-accent">切换 HTTPS 体感模式</button>
        <a id="link-ca-ios" href="/ca.mobileconfig" class="btn btn-sm btn-ghost">下载 iOS 本地证书</a>
      </div>
    </div>

    <div class="form-grid">
      <label class="field">
        <span>玩家昵称</span>
        <input id="input-name" type="text" maxlength="16" placeholder="例如：iPhone / 玩家1" autocomplete="off">
      </label>
      <label id="pin-field" class="field">
        <span>房间 PIN 码</span>
        <input id="input-pin" type="tel" inputmode="numeric" maxlength="6" placeholder="4位数字" autocomplete="off">
      </label>
      <label class="field">
        <span>手柄模式</span>
        <select id="select-mode">
          <option value="pro">Switch Pro 手柄（完整全键）</option>
          <option value="joy_l">单左 Joy-Con（横握/多人派对）</option>
          <option value="joy_r">单右 Joy-Con（竖握/体感挥拍）</option>
          <option value="joy_dual">双 Joy-Con 配对</option>
        </select>
      </label>
      <label class="field">
        <span>手柄布局模板</span>
        <select id="select-template"></select>
      </label>
    </div>

    <div id="join-error" class="error-box hidden"></div>

    <button id="btn-join" class="btn btn-primary btn-lg">立即连接开始游戏</button>
    <p class="tiny-note">连接时将自动申请体感与常亮权限 · 游戏过程中保持屏幕不休眠</p>
  </div>
</div>

<!-- 2. Active Controller Screen -->
<div id="pad-screen" class="screen">
  <!-- Ultra-slim floating top HUD -->
  <div id="hud-bar" class="hud-bar">
    <div class="hud-left">
      <span id="player-pill" class="player-pill p1">P1</span>
      <span id="conn-dot" class="conn-dot ok"></span>
      <span id="rtt-label" class="hud-stat">-- ms</span>
      <span id="gyro-pill" class="hud-chip off">体感关</span>
    </div>
    <div class="hud-right">
      <button id="btn-hud-kb" type="button" class="hud-btn hidden" title="启用/关闭电脑键盘直连控制">键盘</button>
      <button id="btn-hud-keymap" type="button" class="hud-btn hidden" title="查看电脑键位与手柄状态">键位</button>
      <button id="btn-hud-swap-left" type="button" class="hud-btn" title="互换十字键与左摇杆位置">十字⇄摇杆</button>
      <button id="btn-hud-motion" type="button" class="hud-btn" title="体感设置与校准">体感</button>
      <button id="btn-hud-edit" type="button" class="hud-btn" title="编辑布局">布局</button>
      <button id="btn-hud-menu" type="button" class="hud-btn" title="切换模式/模板">设置</button>
      <button id="btn-hud-full" type="button" class="hud-btn" title="全屏/沉浸模式">全屏</button>
    </div>
  </div>
  <button id="btn-hud-restore" type="button" class="hud-restore hidden">展开菜单</button>

  <!-- Wheel / Motion Feedback Indicator -->
  <div id="wheel-bar" class="wheel-bar hidden"><div id="wheel-thumb" class="wheel-thumb"></div></div>

  <!-- Main Multi-Touch Gamepad Surface -->
  <div id="pad-surface" class="pad-surface"></div>

  <!-- Visual Rumble Pulse Overlay (especially useful on iOS Safari without Vibration API) -->
  <div id="rumble-glow" class="rumble-glow"></div>
  <div id="pad-toast" class="pad-toast hidden"></div>

  <!-- Reconnect Overlay -->
  <div id="reconn-overlay" class="overlay hidden">
    <div class="modal-card compact">
      <h3 id="reconn-title">连接暂时中断</h3>
      <p id="reconn-desc" class="muted">已自动松开所有按键，正在原位重连（30 秒内保留原玩家编号）…</p>
      <button id="btn-reconn-now" class="btn btn-primary">立即重连</button>
    </div>
  </div>
</div>

<!-- 3. Motion / Gyro Settings & Calibration Modal -->
<div id="motion-modal" class="overlay hidden">
  <div class="modal-card">
    <div class="modal-head">
      <h3>六轴体感控制与校准</h3>
      <button class="btn-icon close-modal" data-close="motion-modal">✕</button>
    </div>
    <div class="modal-body">
      <div id="motion-perm-box" class="notice-box">
        <div id="motion-status-text" class="notice-title">体感传感器未启用</div>
        <div class="notice-actions">
          <button id="btn-enable-gyro" class="btn btn-sm btn-primary">启用并授权六轴传感器</button>
          <button id="btn-calibrate-now" class="btn btn-sm btn-ghost">一键水平校准 / 归中</button>
        </div>
      </div>

      <label class="field">
        <span>体感工作模式</span>
        <select id="motion-mode">
          <option value="sixaxis">完整六轴 Joy-Con / Pro（派对、Switch Sports、塞尔达）</option>
          <option value="wheel">方向盘倾斜转向（马力欧卡丁车，重力直驱左摇杆）</option>
          <option value="aim">体感辅助瞄准（陀螺仪微调右摇杆 + 六轴）</option>
          <option value="shake_only">挥动 / 摇晃触发（甩动手机触发游戏摇晃动作）</option>
          <option value="off">关闭体感（更省电）</option>
        </select>
      </label>

      <div class="slider-row">
        <span>体感灵敏度 <strong id="val-gyro-sens">1.0x</strong></span>
        <input id="range-gyro-sens" type="range" min="0.3" max="2.5" step="0.1" value="1.0">
      </div>
      <div class="slider-row">
        <span>防抖死区 <strong id="val-gyro-dead">0.03</strong></span>
        <input id="range-gyro-dead" type="range" min="0" max="0.2" step="0.01" value="0.03">
      </div>
      <label class="toggle-row">
        <span>翻转体感 X 轴（适配不同握持习惯）</span>
        <input id="chk-gyro-invx" type="checkbox">
      </label>
      <label class="toggle-row">
        <span>翻转体感 Y 轴</span>
        <input id="chk-gyro-invy" type="checkbox">
      </label>
      <label class="toggle-row">
        <span>开启甩动/挥拍触发 Shake 动作</span>
        <input id="chk-shake-trigger" type="checkbox" checked>
      </label>

      <div class="telemetry-grid">
        <div><span class="t-label">加速度 (G)</span><code id="tel-acc">0.00, 0.00, -1.00</code></div>
        <div><span class="t-label">角速度 (rad/s)</span><code id="tel-gyro">0.00, 0.00, 0.00</code></div>
        <div><span class="t-label">握持方向</span><code id="tel-orient">0°</code></div>
        <div><span class="t-label">采样频率</span><code id="tel-hz">0 Hz</code></div>
      </div>
      <p class="tiny-note">说明：iPhone Safari 需通过 HTTPS 页面点击上方按钮授权传感器；iOS 浏览器暂不支持系统级马达震动，将自动以边缘光效脉冲反馈游戏震动。</p>
    </div>
  </div>
</div>

<!-- 4. Quick Settings / Mode / Template Switcher Modal -->
<div id="menu-modal" class="overlay hidden">
  <div class="modal-card">
    <div class="modal-head">
      <h3>手柄设置与模板</h3>
      <button class="btn-icon close-modal" data-close="menu-modal">✕</button>
    </div>
    <div class="modal-body">
      <label class="field">
        <span>玩家昵称</span>
        <input id="menu-name" type="text" maxlength="16">
      </label>
      <label class="field">
        <span>手柄类型（实时同步至游戏）</span>
        <select id="menu-mode">
          <option value="pro">Switch Pro 手柄</option>
          <option value="joy_l">单左 Joy-Con</option>
          <option value="joy_r">单右 Joy-Con</option>
          <option value="joy_dual">双 Joy-Con</option>
        </select>
      </label>
      <label class="field">
        <span>切换手柄布局模板</span>
        <select id="menu-template"></select>
      </label>
      <label class="field">
        <span>视觉主题风格</span>
        <select id="menu-theme">
          <option value="dark_glass">Dark Glass 深邃玻璃（默认）</option>
          <option value="neon_switch">Switch 霓虹红蓝</option>
          <option value="retro_gray">经典复古灰</option>
          <option value="minimal_clear">极简透明</option>
        </select>
      </label>
      <div class="slider-row">
        <span>摇杆灵敏度 <strong id="val-stick-sens">1.0x</strong></span>
        <input id="range-stick-sens" type="range" min="0.5" max="1.8" step="0.05" value="1.0">
      </div>
      <div class="slider-row">
        <span>摇杆死区 <strong id="val-stick-dead">8%</strong></span>
        <input id="range-stick-dead" type="range" min="0" max="0.3" step="0.01" value="0.08">
      </div>
      <label class="toggle-row">
        <span>触摸与游戏震动反馈</span>
        <input id="chk-haptic" type="checkbox" checked>
      </label>
      <label class="toggle-row">
        <span>左手模式（左右镜像翻转布局）</span>
        <input id="chk-lefthand" type="checkbox">
      </label>
      <div class="btn-row">
        <button id="btn-open-editor" class="btn btn-accent">进入可视化布局编辑器</button>
        <button id="btn-disconnect" class="btn btn-danger">断开返回</button>
      </div>
    </div>
  </div>
</div>

<!-- 5. Visual Layout Editor Overlay Controls (Draggable + Collapsible) -->
<div id="editor-toolbar" class="editor-toolbar hidden">
  <div id="ed-toolbar-handle" class="ed-row drag-handle">
    <strong>⋮⋮ 布局工具栏（可拖动）</strong>
    <div class="ed-head-btns">
      <button id="ed-toolbar-fold" type="button" class="btn btn-sm btn-ghost">收起</button>
      <button id="ed-save" type="button" class="btn btn-sm btn-primary">完成</button>
    </div>
  </div>
  <div id="ed-toolbar-body" class="ed-actions">
    <select id="ed-tpl-switch" class="ed-tpl-select" title="实时切换内置模板"></select>
    <button id="ed-add-btn" type="button" class="btn btn-sm btn-ghost">+ 按键</button>
    <button id="ed-add-macro" type="button" class="btn btn-sm btn-ghost">+ 组合键</button>
    <button id="ed-mirror" type="button" class="btn btn-sm btn-ghost">镜像</button>
    <button id="ed-dup" type="button" class="btn btn-sm btn-ghost">复制</button>
    <button id="ed-export" type="button" class="btn btn-sm btn-ghost">导出</button>
    <button id="ed-import" type="button" class="btn btn-sm btn-ghost">导入</button>
    <button id="ed-reset" type="button" class="btn btn-sm btn-ghost">恢复默认</button>
  </div>
</div>

<div id="editor-inspector" class="editor-inspector hidden">
  <div id="ed-inspector-handle" class="ed-ins-head drag-handle">
    <span id="ed-sel-label">⋮⋮ 属性（可拖动）</span>
    <div class="ed-head-btns">
      <button id="ed-inspector-fold" type="button" class="btn btn-sm btn-ghost">收起</button>
      <button id="ed-hide-ctrl" type="button" class="btn btn-sm btn-ghost">隐藏</button>
      <button id="ed-delete-ctrl" type="button" class="btn btn-sm btn-danger">删除</button>
    </div>
  </div>
  <div id="ed-inspector-body" class="ed-ins-grid">
    <label>名称 <input id="ed-label" type="text" maxlength="8" placeholder="自定义字"></label>
    <label>映射
      <select id="ed-map">
        <option value="A">A</option><option value="B">B</option><option value="X">X</option><option value="Y">Y</option>
        <option value="L">L</option><option value="R">R</option><option value="ZL">ZL</option><option value="ZR">ZR</option>
        <option value="LS">L3</option><option value="RS">R3</option><option value="PLUS">+</option><option value="MINUS">-</option>
        <option value="UP">十字 ↑</option><option value="DOWN">十字 ↓</option><option value="LEFT">十字 ←</option><option value="RIGHT">十字 →</option>
        <option value="HOME">HOME</option><option value="CAP">截图</option><option value="LSL">SL</option><option value="LSR">SR</option>
        <option value="SHAKE">摇晃</option><option value="A+B">组合 A+B</option><option value="B+Y">跑跳 B+Y</option>
        <option value="X+Y">组合 X+Y</option><option value="L+R">组合 L+R</option><option value="ZL+ZR">组合 ZL+ZR</option>
      </select>
    </label>
    <label>大小 <input id="ed-size" type="range" min="0.55" max="1.75" step="0.05" value="1"></label>
    <label>透明 <input id="ed-alpha" type="range" min="0.2" max="1" step="0.05" value="0.9"></label>
    <label>形状
      <select id="ed-shape">
        <option value="circle">圆形</option>
        <option value="pill">胶囊</option>
        <option value="rect">圆角矩形</option>
      </select>
    </label>
    <label>颜色 <input id="ed-color" type="color" value="#f5e6c8"></label>
  </div>
</div>

<!-- 6. Fullscreen / iOS PWA Tip Modal -->
<div id="full-modal" class="overlay hidden">
  <div class="modal-card compact">
    <div class="modal-head">
      <h3>已开启沉浸隐藏顶栏</h3>
      <button type="button" class="btn-icon close-modal" data-close="full-modal">✕</button>
    </div>
    <p class="muted" style="text-align:left;line-height:1.55;margin-bottom:12px">
      iPhone Safari 受苹果系统限制，网页无法一键隐藏底部地址栏。如需<strong>真正全屏无地址栏</strong>：<br>
      1. 点击 Safari 底部 <strong>分享按钮 ↑</strong><br>
      2. 选择 <strong>「添加到主屏幕」</strong><br>
      3. 从桌面图标打开即可永久真全屏！
    </p>
    <button type="button" class="btn btn-primary btn-lg close-modal" data-close="full-modal">知道了（继续游戏）</button>
  </div>
</div>

<!-- 7. Desktop Keyboard & Web Gamepad Status Modal -->
<div id="desktop-modal" class="overlay hidden">
  <div class="modal-card">
    <div class="modal-head">
      <h3>电脑键盘 &amp; 实体手柄转发</h3>
      <button type="button" class="btn-icon close-modal" data-close="desktop-modal">✕</button>
    </div>
    <div class="modal-body">
      <div class="notice-box">
        <div id="desktop-gp-status" class="notice-title">未检测到外接 USB / 蓝牙手柄</div>
        <div class="notice-desc">直接把任意手柄插到这台电脑或平板上按一下按钮，网页即可自动 60Hz 转发按键、摇杆与震动。</div>
      </div>
      <div class="keymap-grid">
        <div><span>左摇杆</span><code>W A S D</code></div>
        <div><span>十字键</span><code>↑ ↓ ← →</code></div>
        <div><span>A / B</span><code>J / K</code> 或 <code>Z / X</code></div>
        <div><span>X / Y</span><code>U / I</code> 或 <code>V / C</code></div>
        <div><span>L / R</span><code>Q / E</code></div>
        <div><span>ZL / ZR</span><code>1 / 3</code> 或 <code>Shift / Tab</code></div>
        <div><span>+ / -</span><code>Enter / Backspace</code></div>
        <div><span>L3 / R3</span><code>F / G</code></div>
        <div><span>HOME / 截图</span><code>H / P</code></div>
        <div><span>体感摇晃</span><code>Space</code></div>
      </div>
      <label class="toggle-row">
        <span>启用电脑键盘控制</span>
        <input id="chk-kb-enabled" type="checkbox" checked>
      </label>
      <button type="button" class="btn btn-primary close-modal" data-close="desktop-modal">关闭</button>
    </div>
  </div>
</div>

<script src="/desktop.js?v=4"></script>
<script src="/editor.js?v=4"></script>
<script src="/app.js?v=4"></script>
</body>
</html>
"""###

    public static let css: String = ###"""
:root {
  --bg: #0b0c10;
  --surface: rgba(26, 29, 38, 0.86);
  --border: rgba(255, 255, 255, 0.14);
  --text: #f3f5f8;
  --muted: #98a2b3;
  --accent: #f3e3c3;
  --accent-text: #121318;
  --danger: #ef4444;
  --ok: #22c55e;
  --btn-bg: rgba(34, 38, 50, 0.78);
  --btn-active: rgba(243, 227, 195, 0.92);
  --stick-bg: rgba(255, 255, 255, 0.08);
  --stick-knob: rgba(243, 227, 195, 0.88);
}

body.theme-neon_switch {
  --bg: #0f1117;
  --btn-bg: rgba(30, 34, 46, 0.85);
  --accent: #00d2ff;
  --btn-active: #ff3b5c;
  --stick-knob: #00d2ff;
}

body.theme-retro_gray {
  --bg: #23252a;
  --btn-bg: rgba(74, 78, 88, 0.88);
  --accent: #c73e55;
  --accent-text: #fff;
  --btn-active: #e05268;
  --stick-knob: #d1d5db;
}

body.theme-minimal_clear {
  --bg: #050608;
  --btn-bg: rgba(255, 255, 255, 0.09);
  --border: rgba(255, 255, 255, 0.24);
  --accent: #ffffff;
  --btn-active: rgba(255, 255, 255, 0.85);
  --stick-knob: rgba(255, 255, 255, 0.75);
}

* {
  box-sizing: border-box;
  -webkit-tap-highlight-color: transparent;
  -webkit-touch-callout: none;
  user-select: none;
  -webkit-user-select: none;
}

html, body {
  margin: 0;
  padding: 0;
  width: 100%;
  height: 100%;
  overflow: hidden;
  overscroll-behavior: none;
  background: var(--bg);
  color: var(--text);
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "PingFang SC", "Helvetica Neue", sans-serif;
  touch-action: none;
}

.hidden { display: none !important; }
.ios-haptic-bridge {
  position: fixed;
  top: 0;
  left: 0;
  width: 1px;
  height: 1px;
  opacity: 0.001;
  overflow: hidden;
  pointer-events: none;
  z-index: -1;
}
.screen { position: fixed; inset: 0; display: none; }
.screen.active { display: flex; }

/* Join Screen */
#join-screen {
  overflow-y: auto;
  touch-action: pan-y;
  align-items: center;
  justify-content: center;
  padding: max(16px, env(safe-area-inset-top)) max(16px, env(safe-area-inset-right)) max(16px, env(safe-area-inset-bottom)) max(16px, env(safe-area-inset-left));
  background: radial-gradient(circle at 20% 10%, rgba(243,227,195,0.12), transparent 50%), var(--bg);
}

.join-card {
  width: 100%;
  max-width: 440px;
  background: var(--surface);
  border: 1px solid var(--border);
  border-radius: 22px;
  padding: 20px;
  backdrop-filter: blur(20px);
  -webkit-backdrop-filter: blur(20px);
  box-shadow: 0 20px 60px rgba(0,0,0,0.55);
}

.brand-row { display: flex; align-items: center; gap: 12px; margin-bottom: 16px; }
.brand-badge {
  width: 42px; height: 42px; border-radius: 12px;
  background: var(--accent); color: var(--accent-text);
  font-weight: 800; font-size: 16px;
  display: flex; align-items: center; justify-content: center;
}
.brand-row h1 { margin: 0; font-size: 19px; font-weight: 700; }
.muted { color: var(--muted); font-size: 13px; margin: 3px 0 0; }
.tiny-note { color: var(--muted); font-size: 11px; text-align: center; margin: 10px 0 0; line-height: 1.45; }

.form-grid { display: grid; gap: 11px; margin-bottom: 14px; }
.field { display: flex; flex-direction: column; gap: 5px; font-size: 12px; color: var(--muted); }
.field input, .field select {
  width: 100%; padding: 11px 12px; border-radius: 12px;
  border: 1px solid var(--border); background: rgba(12, 14, 20, 0.85);
  color: var(--text); font-size: 15px; outline: none;
  user-select: text; -webkit-user-select: text;
}
.field input:focus, .field select:focus { border-color: var(--accent); }

.notice-box {
  background: rgba(243, 227, 195, 0.1);
  border: 1px solid rgba(243, 227, 195, 0.3);
  border-radius: 14px; padding: 11px 12px; margin-bottom: 12px;
}
.notice-title { font-size: 13px; font-weight: 600; margin-bottom: 4px; }
.notice-desc { font-size: 12px; color: var(--muted); line-height: 1.4; }
.notice-actions { display: flex; gap: 8px; flex-wrap: wrap; margin-top: 8px; }

.error-box {
  background: rgba(239, 68, 68, 0.16); border: 1px solid rgba(239, 68, 68, 0.45);
  color: #fecaca; border-radius: 12px; padding: 9px 12px; font-size: 13px; margin-bottom: 12px;
}

.btn {
  border: none; border-radius: 12px; padding: 10px 14px;
  font-size: 14px; font-weight: 600; cursor: pointer; text-decoration: none;
  display: inline-flex; align-items: center; justify-content: center; gap: 6px;
}
.btn-lg { width: 100%; padding: 13px 16px; font-size: 16px; border-radius: 14px; }
.btn-sm { padding: 7px 11px; font-size: 12px; border-radius: 9px; }
.btn-primary { background: var(--accent); color: var(--accent-text); }
.btn-accent { background: rgba(243, 227, 195, 0.22); color: var(--accent); border: 1px solid rgba(243, 227, 195, 0.38); }
.btn-ghost { background: rgba(255,255,255,0.08); color: var(--text); border: 1px solid var(--border); }
.btn-danger { background: rgba(239, 68, 68, 0.2); color: #fca5a5; border: 1px solid rgba(239, 68, 68, 0.45); }
.btn-icon { width: 32px; height: 32px; border-radius: 10px; border: 1px solid var(--border); background: rgba(255,255,255,0.08); color: var(--text); font-size: 15px; }

/* Gamepad Screen */
#pad-screen { flex-direction: column; background: var(--bg); }

.hud-bar {
  position: fixed;
  top: max(6px, env(safe-area-inset-top));
  left: max(8px, env(safe-area-inset-left));
  right: max(8px, env(safe-area-inset-right));
  z-index: 45;
  display: flex; align-items: center; justify-content: space-between; gap: 6px;
  flex-wrap: wrap;
  pointer-events: none;
}
.hud-left, .hud-right {
  display: flex; align-items: center; gap: 5px;
  background: rgba(15, 17, 24, 0.80);
  border: 1px solid var(--border);
  border-radius: 999px;
  padding: 4px 7px;
  backdrop-filter: blur(12px);
  -webkit-backdrop-filter: blur(12px);
  pointer-events: auto;
  touch-action: manipulation;
}
.hud-restore {
  position: fixed;
  top: max(6px, env(safe-area-inset-top));
  right: max(10px, env(safe-area-inset-right));
  z-index: 48;
  border: 1px solid rgba(255,255,255,0.22);
  background: rgba(15, 17, 24, 0.52);
  color: rgba(243, 245, 248, 0.82);
  font-size: 11px; font-weight: 700;
  padding: 6px 11px; border-radius: 999px;
  backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px);
  touch-action: manipulation;
}
.player-pill {
  font-size: 11px; font-weight: 800; padding: 2px 7px; border-radius: 999px; color: #fff;
}
.player-pill.p1 { background: #ef4444; }
.player-pill.p2 { background: #3b82f6; }
.player-pill.p3 { background: #eab308; color: #111; }
.player-pill.p4 { background: #22c55e; color: #111; }
.player-pill.p5, .player-pill.p6, .player-pill.p7, .player-pill.p8 { background: #a855f7; }

.conn-dot { width: 7px; height: 7px; border-radius: 50%; background: var(--ok); }
.conn-dot.warn { background: #f59e0b; }
.conn-dot.err { background: var(--danger); }
.hud-stat { font-size: 11px; color: var(--muted); font-variant-numeric: tabular-nums; }
.hud-chip { font-size: 10px; padding: 2px 6px; border-radius: 999px; font-weight: 700; }
.hud-chip.on { background: rgba(34, 197, 94, 0.2); color: #86efac; }
.hud-chip.off { background: rgba(255,255,255,0.08); color: var(--muted); }

.hud-btn {
  border: none; background: rgba(255,255,255,0.11); color: var(--text);
  font-size: 12px; font-weight: 600; padding: 6px 10px; min-height: 30px;
  border-radius: 999px; cursor: pointer; touch-action: manipulation;
  white-space: nowrap;
}
.hud-btn:active { background: var(--accent); color: var(--accent-text); }
.hud-btn.active { background: var(--accent); color: var(--accent-text); }

.wheel-bar {
  position: fixed; top: calc(max(6px, env(safe-area-inset-top)) + 38px); left: 50%;
  transform: translateX(-50%); width: 180px; height: 8px; border-radius: 999px;
  background: rgba(255,255,255,0.12); z-index: 30; pointer-events: none; overflow: hidden;
}
.wheel-thumb {
  position: absolute; top: 0; left: 50%; width: 28px; height: 8px; margin-left: -14px;
  border-radius: 999px; background: var(--accent); transition: transform 0.03s linear;
}

.pad-surface {
  position: fixed;
  top: 0;
  bottom: 0;
  left: env(safe-area-inset-left);
  right: env(safe-area-inset-right);
  touch-action: none;
  overflow: hidden;
}

.ctrl {
  position: absolute;
  transform: translate(-50%, -50%);
  display: flex; align-items: center; justify-content: center;
  touch-action: none;
  transition: transform 0.04s ease-out, background 0.04s ease-out;
}
.ctrl.hidden-ctrl { opacity: 0.16 !important; border-style: dashed !important; }
.ctrl.editing { outline: 2px dashed rgba(243, 227, 195, 0.7); outline-offset: 2px; }
.ctrl.selected { outline: 2.5px solid #38bdf8; outline-offset: 3px; z-index: 25; }

.ctrl-btn {
  background: var(--btn-bg);
  border: 1.5px solid var(--border);
  color: var(--text);
  font-weight: 800;
  font-size: 16px;
  box-shadow: 0 6px 18px rgba(0, 0, 0, 0.35), inset 0 1px 0 rgba(255,255,255,0.14);
}
.ctrl-btn.shape-circle { border-radius: 50%; }
.ctrl-btn.shape-pill { border-radius: 999px; }
.ctrl-btn.shape-rect { border-radius: 14px; }
.ctrl-btn.pressed {
  background: var(--btn-active) !important;
  color: #111 !important;
  transform: translate(-50%, -50%) scale(0.92);
  box-shadow: 0 0 22px rgba(243, 227, 195, 0.55);
}

/* Analog Stick */
.ctrl-stick {
  border-radius: 50%;
  background: radial-gradient(circle at center, rgba(255,255,255,0.06), rgba(255,255,255,0.12));
  border: 2px solid rgba(255, 255, 255, 0.22);
  box-shadow: inset 0 4px 18px rgba(0,0,0,0.48);
}
.ctrl-stick.stick-active {
  border-color: var(--accent);
  box-shadow: inset 0 4px 18px rgba(0,0,0,0.48), 0 0 18px rgba(243, 227, 195, 0.28);
}
.stick-ring {
  position: absolute;
  width: 68%; height: 68%;
  border-radius: 50%;
  border: 1px dashed rgba(255, 255, 255, 0.16);
  pointer-events: none;
}
.stick-knob {
  position: absolute;
  width: 44%; height: 44%;
  border-radius: 50%;
  background: var(--stick-knob);
  box-shadow: 0 6px 16px rgba(0,0,0,0.55);
  pointer-events: none;
  will-change: transform;
}
.stick-label {
  position: absolute; bottom: 6%; font-size: 10px; font-weight: 700; color: var(--muted); pointer-events: none;
}

/* D-Pad cross */
.ctrl-dpad {
  border-radius: 50%;
  background: rgba(255,255,255,0.03);
  border: 1px solid rgba(255,255,255,0.10);
}
.dpad-center {
  position: absolute;
  left: 33%; top: 33%; width: 34%; height: 34%;
  background: var(--btn-bg);
  border-radius: 6px;
  pointer-events: none;
}
.dpad-arm {
  position: absolute; background: var(--btn-bg); border: 1.5px solid rgba(255,255,255,0.22);
  display: flex; align-items: center; justify-content: center;
  font-size: 14px; color: var(--text); font-weight: 800; pointer-events: none;
  box-shadow: 0 4px 12px rgba(0,0,0,0.32);
}
.dpad-up    { top: 2%; left: 33%; width: 34%; height: 36%; border-radius: 12px 12px 3px 3px; }
.dpad-down  { bottom: 2%; left: 33%; width: 34%; height: 36%; border-radius: 3px 3px 12px 12px; }
.dpad-left  { left: 2%; top: 33%; width: 36%; height: 34%; border-radius: 12px 3px 3px 12px; }
.dpad-right { right: 2%; top: 33%; width: 36%; height: 34%; border-radius: 3px 12px 12px 3px; }
.dpad-arm.pressed { background: var(--btn-active); color: #111; border-color: var(--accent); }

/* Rumble visual pulse */
.rumble-glow {
  position: fixed; inset: 0; pointer-events: none; z-index: 35;
  box-shadow: inset 0 0 0 0 rgba(243, 227, 195, 0);
  transition: box-shadow 0.06s linear;
}

/* Modals */
.overlay {
  position: fixed; inset: 0; z-index: 80;
  background: rgba(0, 0, 0, 0.68);
  backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px);
  display: flex; align-items: center; justify-content: center;
  padding: 16px;
  touch-action: manipulation;
}
.modal-card {
  width: 100%; max-width: 430px; max-height: 88vh; overflow-y: auto; touch-action: pan-y;
  background: #141720; border: 1px solid var(--border); border-radius: 20px; padding: 16px;
}
.modal-card.compact { max-width: 340px; text-align: center; }
.modal-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px; }
.modal-head h3 { margin: 0; font-size: 16px; }
.modal-body { display: grid; gap: 11px; }
.slider-row { display: flex; flex-direction: column; gap: 4px; font-size: 12px; color: var(--muted); }
.slider-row input { width: 100%; accent-color: var(--accent); }
.toggle-row { display: flex; align-items: center; justify-content: space-between; font-size: 13px; padding: 4px 0; }
.toggle-row input { width: 20px; height: 20px; accent-color: var(--accent); }
.btn-row { display: flex; gap: 8px; margin-top: 6px; }
.btn-row .btn { flex: 1; }

.telemetry-grid {
  display: grid; grid-template-columns: 1fr 1fr; gap: 8px;
  background: rgba(0,0,0,0.35); border: 1px solid var(--border); border-radius: 12px; padding: 10px;
}
.t-label { display: block; font-size: 10px; color: var(--muted); margin-bottom: 2px; }
.telemetry-grid code { font-size: 11px; color: var(--accent); }

/* Visual Layout Editor (Freely Draggable & Collapsible) */
.editor-toolbar {
  position: fixed; top: max(46px, calc(env(safe-area-inset-top) + 42px)); left: 50%; transform: translateX(-50%);
  z-index: 65; background: rgba(18, 21, 30, 0.94); border: 1px solid rgba(243,227,195,0.45);
  border-radius: 14px; padding: 7px 10px; width: min(88vw, 480px);
  display: flex; flex-direction: column; gap: 6px;
  box-shadow: 0 12px 32px rgba(0,0,0,0.55);
  transition: opacity 0.12s ease;
}
.editor-inspector {
  position: fixed; bottom: max(8px, env(safe-area-inset-bottom)); left: 50%; transform: translateX(-50%);
  z-index: 65; background: rgba(18, 21, 30, 0.94); border: 1px solid var(--border);
  border-radius: 14px; padding: 8px 10px; width: min(88vw, 480px);
  box-shadow: 0 12px 32px rgba(0,0,0,0.55);
  transition: opacity 0.12s ease;
}
.editor-toolbar.folded, .editor-inspector.folded {
  width: auto; min-width: 205px;
}
.editor-toolbar.dragging-ctrl, .editor-inspector.dragging-ctrl {
  opacity: 0.22; pointer-events: none;
}
.drag-handle {
  cursor: move; touch-action: none; padding: 2px 0;
}
.ed-head-btns { display: flex; align-items: center; gap: 5px; }
.ed-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; font-size: 12px; }
.ed-actions { display: flex; flex-wrap: wrap; gap: 5px; }
.ed-ins-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 4px; font-size: 12px; font-weight: 700; }
.ed-ins-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(96px, 1fr)); gap: 6px; font-size: 11px; color: var(--muted); }
.ed-ins-grid label { display: flex; flex-direction: column; gap: 3px; }
.ed-ins-grid select, .ed-ins-grid input { width: 100%; touch-action: manipulation; }
.ed-ins-grid input[type="text"], .ed-ins-grid select, .ed-tpl-select {
  background: rgba(10, 12, 18, 0.9); color: var(--text);
  border: 1px solid var(--border); border-radius: 8px;
  padding: 4px 6px; font-size: 12px;
  user-select: text; -webkit-user-select: text;
}
.ed-tpl-select { max-width: 170px; }
.pad-toast {
  position: fixed; bottom: max(18px, env(safe-area-inset-bottom)); left: 50%;
  transform: translateX(-50%); z-index: 75;
  background: rgba(18, 21, 30, 0.92); color: var(--accent);
  border: 1px solid rgba(243, 227, 195, 0.45);
  border-radius: 999px; padding: 7px 14px; font-size: 12px; font-weight: 600;
  pointer-events: none; box-shadow: 0 10px 28px rgba(0,0,0,0.5);
}

/* Tablet & Desktop Adaptive Ergonomics */
body.device-tablet .hud-btn { padding: 7px 13px; font-size: 13px; min-height: 34px; }
body.device-tablet .join-card { max-width: 520px; padding: 26px; }
body.device-desktop .join-card { max-width: 540px; padding: 26px; }
body.device-desktop .ctrl-btn { cursor: pointer; }
body.device-desktop .ctrl-btn:hover { border-color: rgba(243, 227, 195, 0.55); }
.keymap-grid {
  display: grid; grid-template-columns: 1fr 1fr; gap: 7px;
  background: rgba(0,0,0,0.32); border: 1px solid var(--border);
  border-radius: 12px; padding: 10px; font-size: 12px;
}
.keymap-grid > div { display: flex; justify-content: space-between; gap: 6px; align-items: center; }
.keymap-grid span { color: var(--muted); }
.keymap-grid code { color: var(--accent); font-size: 11px; }
@media (max-width: 480px) {
  .hud-btn { padding: 5px 8px; font-size: 11px; min-height: 28px; }
  .hud-left, .hud-right { padding: 3px 5px; gap: 4px; }
  .hud-stat { display: none; }
}
"""###

    public static let desktopJS: String = ###"""
(function () {
  'use strict';

  const BTN = {
    A: 1 << 0, B: 1 << 1, X: 1 << 2, Y: 1 << 3,
    LS: 1 << 4, RS: 1 << 5, L: 1 << 6, R: 1 << 7,
    ZL: 1 << 8, ZR: 1 << 9, PLUS: 1 << 10, MINUS: 1 << 11,
    LEFT: 1 << 12, UP: 1 << 13, RIGHT: 1 << 14, DOWN: 1 << 15
  };

  function detectDevice() {
    const ua = navigator.userAgent || '';
    const touchPoints = navigator.maxTouchPoints || 0;
    const isIPad = /iPad/.test(ua) || (navigator.platform === 'MacIntel' && touchPoints > 1);
    const isIPhone = /iPhone|iPod/.test(ua);
    const isAndroid = /Android/i.test(ua);
    const isMobileUA = /Mobile/i.test(ua);
    const minDim = Math.min(window.innerWidth || 0, window.innerHeight || 0);
    const hasTouch = touchPoints > 0 || 'ontouchstart' in window;

    let deviceClass = 'desktop';
    if (isIPad || (isAndroid && !isMobileUA) || (hasTouch && minDim >= 600)) {
      deviceClass = 'tablet';
    } else if (isIPhone || isAndroid || (hasTouch && minDim > 0 && minDim < 600)) {
      deviceClass = 'phone';
    }

    let platform = 'Web PC';
    if (isIPhone) platform = 'iPhone';
    else if (isIPad) platform = 'iPad';
    else if (isAndroid) platform = deviceClass === 'tablet' ? 'Android Tablet' : 'Android Phone';
    else if (/Mac/i.test(navigator.platform || ua)) platform = 'macOS';
    else if (/Win/i.test(navigator.platform || ua)) platform = 'Windows';

    let defaultName = 'Web PC';
    if (platform === 'iPhone') defaultName = 'iPhone';
    else if (platform === 'iPad') defaultName = 'iPad';
    else if (platform === 'Android Tablet') defaultName = 'Android 平板';
    else if (platform === 'Android Phone') defaultName = 'Android';
    else if (platform === 'macOS') defaultName = 'Mac 浏览器';
    else if (platform === 'Windows') defaultName = 'Windows PC';

    return { deviceClass, platform, defaultName, isIOS: isIPhone || isIPad, isIPhone, isIPad, hasTouch };
  }

  // Desktop keyboard -> Switch Pro mapping (active when keyboardEnabled = true and not typing in an input)
  const KEY_BTNS = {
    KeyJ: BTN.A, KeyZ: BTN.A,
    KeyK: BTN.B, KeyX: BTN.B,
    KeyU: BTN.X, KeyV: BTN.X,
    KeyI: BTN.Y, KeyC: BTN.Y,
    KeyQ: BTN.L, KeyE: BTN.R,
    Digit1: BTN.ZL, ShiftLeft: BTN.ZL,
    Digit3: BTN.ZR, ShiftRight: BTN.ZR, Tab: BTN.ZR,
    KeyF: BTN.LS, KeyG: BTN.RS,
    Enter: BTN.PLUS, Backspace: BTN.MINUS,
    ArrowUp: BTN.UP, ArrowDown: BTN.DOWN, ArrowLeft: BTN.LEFT, ArrowRight: BTN.RIGHT
  };

  const KEY_FLAGS = {
    KeyH: 1 << 1, // HOME
    KeyP: 1 << 2, // CAPTURE
    Space: 1 << 3 // SHAKE
  };

  function createInputHub(opts) {
    let kbEnabled = opts.initialKBEnabled;
    let kbButtons = 0;
    let kbFlags = 0;
    let kbLX = 0, kbLY = 0;
    const held = new Set();

    let gpConnected = false;
    let gpName = '';
    let gpButtons = 0;
    let gpLX = 0, gpLY = 0, gpRX = 0, gpRY = 0;
    let gpIndex = -1;
    let lastActiveSignature = '';

    function recomputeKeyboard() {
      let b = 0, f = 0;
      for (const code of held) {
        if (KEY_BTNS[code]) b |= KEY_BTNS[code];
        if (KEY_FLAGS[code]) f |= KEY_FLAGS[code];
      }
      const lx = (held.has('KeyD') ? 1 : 0) - (held.has('KeyA') ? 1 : 0);
      const ly = (held.has('KeyW') ? 1 : 0) - (held.has('KeyS') ? 1 : 0);
      kbButtons = b; kbFlags = f; kbLX = lx; kbLY = ly;
      opts.onChange();
    }

    function clearKeyboard() {
      if (held.size === 0) return;
      held.clear();
      recomputeKeyboard();
    }

    function isEditableTarget(el) {
      if (!el) return false;
      const tag = (el.tagName || '').toUpperCase();
      return tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || el.isContentEditable;
    }

    window.addEventListener('keydown', (e) => {
      if (!kbEnabled || !opts.isActive() || isEditableTarget(e.target)) return;
      if (e.metaKey || e.ctrlKey) return;
      if (KEY_BTNS[e.code] || KEY_FLAGS[e.code] || e.code === 'KeyW' || e.code === 'KeyA' || e.code === 'KeyS' || e.code === 'KeyD') {
        e.preventDefault();
        if (!held.has(e.code)) {
          held.add(e.code);
          recomputeKeyboard();
        }
      }
    });

    window.addEventListener('keyup', (e) => {
      if (!held.has(e.code)) return;
      held.delete(e.code);
      recomputeKeyboard();
    });

    window.addEventListener('blur', clearKeyboard);
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState !== 'visible') clearKeyboard();
    });

    // Web Gamepad API polling (standard mapping -> Switch Npad)
    function applyDeadzone(v, dz) {
      return Math.abs(v) < dz ? 0 : Math.max(-1, Math.min(1, (v - Math.sign(v) * dz) / (1 - dz)));
    }

    function pollGamepad() {
      if (!navigator.getGamepads) return;
      const pads = navigator.getGamepads();
      let pad = null;
      if (gpIndex >= 0 && pads[gpIndex] && pads[gpIndex].connected) {
        pad = pads[gpIndex];
      } else {
        for (let i = 0; i < pads.length; i++) {
          if (pads[i] && pads[i].connected) { pad = pads[i]; gpIndex = i; break; }
        }
      }
      if (!pad) {
        if (gpConnected) {
          gpConnected = false; gpName = ''; gpButtons = 0; gpLX = 0; gpLY = 0; gpRX = 0; gpRY = 0; gpIndex = -1;
          opts.onGamepadStatus(false, '');
          opts.onChange();
        }
        return;
      }
      if (!gpConnected) {
        gpConnected = true;
        gpName = (pad.id || 'USB/蓝牙手柄').slice(0, 28);
        opts.onGamepadStatus(true, gpName);
      }
      const b = pad.buttons || [];
      const down = (idx) => !!(b[idx] && (b[idx].pressed || b[idx].value > 0.45));
      let mask = 0;
      // Standard Gamepad layout uses physical bottom=0, right=1, left=2, top=3
      if (down(1)) mask |= BTN.A;
      if (down(0)) mask |= BTN.B;
      if (down(3)) mask |= BTN.X;
      if (down(2)) mask |= BTN.Y;
      if (down(4)) mask |= BTN.L;
      if (down(5)) mask |= BTN.R;
      if (down(6)) mask |= BTN.ZL;
      if (down(7)) mask |= BTN.ZR;
      if (down(8)) mask |= BTN.MINUS;
      if (down(9)) mask |= BTN.PLUS;
      if (down(10)) mask |= BTN.LS;
      if (down(11)) mask |= BTN.RS;
      if (down(12)) mask |= BTN.UP;
      if (down(13)) mask |= BTN.DOWN;
      if (down(14)) mask |= BTN.LEFT;
      if (down(15)) mask |= BTN.RIGHT;

      const ax = pad.axes || [];
      const dz = 0.1;
      const lx = applyDeadzone(ax[0] || 0, dz);
      const ly = -applyDeadzone(ax[1] || 0, dz);
      const rx = applyDeadzone(ax[2] || 0, dz);
      const ry = -applyDeadzone(ax[3] || 0, dz);

      const sig = `${mask}|${lx.toFixed(2)}|${ly.toFixed(2)}|${rx.toFixed(2)}|${ry.toFixed(2)}`;
      if (sig !== lastActiveSignature) {
        lastActiveSignature = sig;
        gpButtons = mask; gpLX = lx; gpLY = ly; gpRX = rx; gpRY = ry;
        opts.onChange();
      }
    }

    function rumbleGamepad(low, high, durMs) {
      if (gpIndex < 0 || !navigator.getGamepads) return;
      const pad = navigator.getGamepads()[gpIndex];
      const act = pad && (pad.vibrationActuator || (pad.hapticActuators && pad.hapticActuators[0]));
      if (!act) return;
      try {
        if (typeof act.playEffect === 'function') {
          act.playEffect('dual-rumble', {
            startDelay: 0,
            duration: Math.max(20, Math.min(250, durMs)),
            weakMagnitude: Math.min(1, Math.max(0, high)),
            strongMagnitude: Math.min(1, Math.max(0, low))
          }).catch(() => {});
        } else if (typeof act.pulse === 'function') {
          act.pulse(Math.min(1, Math.max(low, high)), durMs).catch(() => {});
        }
      } catch (_) {}
    }

    setInterval(() => {
      if (opts.isActive()) pollGamepad();
    }, 16);

    window.addEventListener('gamepadconnected', pollGamepad);
    window.addEventListener('gamepaddisconnected', pollGamepad);

    return {
      isKeyboardEnabled: () => kbEnabled,
      setKeyboardEnabled(on) {
        kbEnabled = !!on;
        if (!kbEnabled) clearKeyboard();
        localStorage.setItem('nx2pad_kb_on', kbEnabled ? '1' : '0');
      },
      isGamepadConnected: () => gpConnected,
      getGamepadName: () => gpName,
      getButtons: () => kbButtons | gpButtons,
      getFlags: () => kbFlags,
      getStickL: () => ({
        x: Math.abs(gpLX) > Math.abs(kbLX) ? gpLX : kbLX,
        y: Math.abs(gpLY) > Math.abs(kbLY) ? gpLY : kbLY
      }),
      getStickR: () => ({ x: gpRX, y: gpRY }),
      rumbleGamepad,
      clearKeyboard
    };
  }

  window.NX2PadDesktop = { detectDevice, createInputHub };
})();
"""###

    public static let editorJS: String = ###"""
(function () {
  'use strict';

  // Switch NpadButton bitmask definitions matching dm_input.h exactly
  const BTN = {
    A: 1 << 0, B: 1 << 1, X: 1 << 2, Y: 1 << 3,
    LS: 1 << 4, RS: 1 << 5, L: 1 << 6, R: 1 << 7,
    ZL: 1 << 8, ZR: 1 << 9, PLUS: 1 << 10, MINUS: 1 << 11,
    LEFT: 1 << 12, UP: 1 << 13, RIGHT: 1 << 14, DOWN: 1 << 15,
    LSL: 1 << 24, LSR: 1 << 25, RSL: 1 << 26, RSR: 1 << 27
  };

  function resolveMask(mapStr) {
    if (!mapStr) return { buttons: 0, flags: 0 };
    let buttons = 0, flags = 0;
    for (const raw of String(mapStr).split('+')) {
      const k = raw.trim().toUpperCase();
      if (k === 'HOME') flags |= (1 << 1);
      else if (k === 'CAP' || k === 'CAPTURE') flags |= (1 << 2);
      else if (k === 'SHAKE') flags |= (1 << 3);
      else if (BTN[k]) buttons |= BTN[k];
    }
    return { buttons, flags };
  }

  function cBtn(id, label, map, x, y, w, h, shape, color) {
    return { id, kind: 'button', label, map, x, y, w, h, scale: 1, alpha: 0.92, shape: shape || 'circle', color: color || '', hidden: false };
  }
  function cStick(id, label, side, x, y, size) {
    return { id, kind: 'stick', label, side, x, y, w: size, h: size, scale: 1, alpha: 0.9, shape: 'circle', color: '', hidden: false };
  }
  function cDpad(id, x, y, size) {
    return { id, kind: 'dpad', label: '十字键', x, y, w: size, h: size, scale: 1, alpha: 0.9, shape: 'rect', color: '', hidden: false };
  }

  const TEMPLATES = [
    {
      id: 'pro_classic', name: '经典 Switch Pro 手柄', mode: 'pro', motionMode: 'sixaxis',
      build(portrait, deviceClass) {
        if (portrait) {
          return [
            cBtn('zl', 'ZL', 'ZL', 14, 18, 16, 7, 'pill'),
            cBtn('l', 'L', 'L', 34, 18, 15, 7, 'pill'),
            cBtn('r', 'R', 'R', 66, 18, 15, 7, 'pill'),
            cBtn('zr', 'ZR', 'ZR', 86, 18, 16, 7, 'pill'),
            cBtn('minus', '-', 'MINUS', 28, 30, 11, 5.5, 'pill'),
            cBtn('home', '⌂', 'HOME', 43, 30, 10, 5.5, 'pill'),
            cBtn('cap', '◎', 'CAP', 57, 30, 10, 5.5, 'pill'),
            cBtn('plus', '+', 'PLUS', 72, 30, 11, 5.5, 'pill'),
            cDpad('dpad', 24, 50, 26),
            cStick('lstick', '摇杆', 'left', 24, 78, 25),
            cBtn('x', 'X', 'X', 76, 42, 13, 13, 'circle'),
            cBtn('y', 'Y', 'Y', 63, 50, 13, 13, 'circle'),
            cBtn('a', 'A', 'A', 89, 50, 13, 13, 'circle', '#f3e3c3'),
            cBtn('b', 'B', 'B', 76, 58, 13, 13, 'circle'),
            cStick('rstick', 'R', 'right', 76, 78, 23),
            cBtn('ls', 'L3', 'LS', 45, 89, 10, 5.5, 'pill'),
            cBtn('rs', 'R3', 'RS', 56, 89, 10, 5.5, 'pill')
          ];
        }
        if (deviceClass === 'tablet') {
          return [
            cBtn('zl', 'ZL', 'ZL', 10, 22, 10, 8, 'pill'),
            cBtn('l', 'L', 'L', 22, 22, 9, 8, 'pill'),
            cBtn('r', 'R', 'R', 78, 22, 9, 8, 'pill'),
            cBtn('zr', 'ZR', 'ZR', 90, 22, 10, 8, 'pill'),
            cBtn('minus', '-', 'MINUS', 40, 22, 6, 6, 'pill'),
            cBtn('cap', '◎', 'CAP', 47, 22, 5.5, 6, 'pill'),
            cBtn('home', '⌂', 'HOME', 53, 22, 5.5, 6, 'pill'),
            cBtn('plus', '+', 'PLUS', 60, 22, 6, 6, 'pill'),
            cDpad('dpad', 13, 50, 22),
            cStick('lstick', '摇杆', 'left', 26, 74, 21),
            cBtn('x', 'X', 'X', 86, 40, 9, 14, 'circle'),
            cBtn('y', 'Y', 'Y', 78, 52, 9, 14, 'circle'),
            cBtn('a', 'A', 'A', 93, 52, 9, 14, 'circle', '#f3e3c3'),
            cBtn('b', 'B', 'B', 86, 64, 9, 14, 'circle'),
            cStick('rstick', 'R', 'right', 73, 74, 20),
            cBtn('ls', 'L3', 'LS', 44, 88, 6.5, 6.5, 'pill'),
            cBtn('rs', 'R3', 'RS', 56, 88, 6.5, 6.5, 'pill')
          ];
        }
        return [
          cBtn('zl', 'ZL', 'ZL', 11, 18, 12, 11, 'pill'),
          cBtn('l', 'L', 'L', 25, 18, 11, 11, 'pill'),
          cBtn('r', 'R', 'R', 75, 18, 11, 11, 'pill'),
          cBtn('zr', 'ZR', 'ZR', 89, 18, 12, 11, 'pill'),
          cBtn('minus', '-', 'MINUS', 40, 19, 7, 8, 'pill'),
          cBtn('cap', '◎', 'CAP', 47, 19, 6.5, 8, 'pill'),
          cBtn('home', '⌂', 'HOME', 53, 19, 6.5, 8, 'pill'),
          cBtn('plus', '+', 'PLUS', 60, 19, 7, 8, 'pill'),
          cDpad('dpad', 15, 47, 25),
          cStick('lstick', '摇杆', 'left', 33, 73, 24),
          cBtn('x', 'X', 'X', 84, 37, 10.5, 17, 'circle'),
          cBtn('y', 'Y', 'Y', 76, 51, 10.5, 17, 'circle'),
          cBtn('a', 'A', 'A', 92, 51, 10.5, 17, 'circle', '#f3e3c3'),
          cBtn('b', 'B', 'B', 84, 65, 10.5, 17, 'circle'),
          cStick('rstick', 'R', 'right', 67, 73, 22),
          cBtn('ls', 'L3', 'LS', 45, 89, 7, 9, 'pill'),
          cBtn('rs', 'R3', 'RS', 55, 89, 7, 9, 'pill')
        ];
      }
    },
    {
      id: 'joycon_sideways', name: 'Joy-Con 横握模式（含 SL/SR）', mode: 'joy_l', motionMode: 'sixaxis',
      build(portrait) {
        if (portrait) {
          return [
            cBtn('lsl', 'SL', 'LSL', 20, 20, 24, 8, 'pill', '#38bdf8'),
            cBtn('lsr', 'SR', 'LSR', 80, 20, 24, 8, 'pill', '#38bdf8'),
            cBtn('minus', '-', 'MINUS', 36, 33, 14, 6, 'pill'),
            cBtn('plus', '+', 'PLUS', 64, 33, 14, 6, 'pill'),
            cBtn('x', 'X', 'X', 74, 48, 15, 10, 'circle'),
            cBtn('y', 'Y', 'Y', 58, 56, 15, 10, 'circle'),
            cBtn('a', 'A', 'A', 89, 56, 15, 10, 'circle', '#f3e3c3'),
            cBtn('b', 'B', 'B', 74, 64, 15, 10, 'circle'),
            cStick('lstick', '摇杆', 'left', 26, 60, 28),
            cBtn('shake', '摇晃', 'SHAKE', 50, 84, 24, 7, 'pill')
          ];
        }
        return [
          cBtn('lsl', 'SL', 'LSL', 16, 18, 18, 13, 'pill', '#38bdf8'),
          cBtn('lsr', 'SR', 'LSR', 84, 18, 18, 13, 'pill', '#38bdf8'),
          cBtn('minus', '-', 'MINUS', 42, 20, 8, 9, 'pill'),
          cBtn('plus', '+', 'PLUS', 58, 20, 8, 9, 'pill'),
          cStick('lstick', '摇杆', 'left', 22, 58, 28),
          cBtn('x', 'X', 'X', 78, 39, 12, 20, 'circle'),
          cBtn('y', 'Y', 'Y', 68, 56, 12, 20, 'circle'),
          cBtn('a', 'A', 'A', 88, 56, 12, 20, 'circle', '#f3e3c3'),
          cBtn('b', 'B', 'B', 78, 73, 12, 20, 'circle'),
          cBtn('shake', '摇晃', 'SHAKE', 50, 82, 13, 11, 'pill')
        ];
      }
    },
    {
      id: 'joycon_vertical', name: 'Joy-Con 竖握体感模式', mode: 'joy_r', motionMode: 'sixaxis',
      build() {
        return [
          cBtn('r', 'R', 'R', 26, 17, 26, 9, 'pill'),
          cBtn('zr', 'ZR', 'ZR', 74, 17, 26, 9, 'pill'),
          cBtn('plus', '+', 'PLUS', 24, 30, 14, 6, 'pill'),
          cBtn('home', '⌂', 'HOME', 50, 30, 14, 6, 'pill'),
          cBtn('shake', '挥拍', 'SHAKE', 76, 30, 18, 6, 'pill', '#38bdf8'),
          cBtn('x', 'X', 'X', 50, 44, 17, 10, 'circle'),
          cBtn('y', 'Y', 'Y', 28, 54, 17, 10, 'circle'),
          cBtn('a', 'A', 'A', 72, 54, 17, 10, 'circle', '#f3e3c3'),
          cBtn('b', 'B', 'B', 50, 64, 17, 10, 'circle'),
          cStick('lstick', '摇杆', 'left', 50, 83, 28)
        ];
      }
    },
    {
      id: 'retro_dpad', name: '2D 平台双控手柄（大十字键 + 圆形摇杆）', mode: 'pro', motionMode: 'shake_only',
      build(portrait) {
        if (portrait) {
          return [
            cBtn('zl', 'ZL', 'ZL', 14, 18, 16, 7, 'pill'),
            cBtn('l', 'L', 'L', 34, 18, 15, 7, 'pill'),
            cBtn('r', 'R', 'R', 66, 18, 15, 7, 'pill'),
            cBtn('zr', 'ZR', 'ZR', 86, 18, 16, 7, 'pill'),
            cBtn('minus', '-', 'MINUS', 36, 30, 12, 5.5, 'pill'),
            cBtn('plus', '+', 'PLUS', 64, 30, 12, 5.5, 'pill'),
            cDpad('dpad', 25, 50, 29),
            cStick('lstick', '摇杆', 'left', 25, 79, 25),
            cBtn('x', 'X', 'X', 76, 44, 14, 11, 'circle'),
            cBtn('y', 'Y', 'Y', 62, 53, 14, 11, 'circle'),
            cBtn('a', 'A', 'A', 89, 53, 14, 11, 'circle', '#f3e3c3'),
            cBtn('b', 'B', 'B', 76, 62, 14, 11, 'circle')
          ];
        }
        return [
          cBtn('zl', 'ZL', 'ZL', 12, 16, 13, 11, 'pill'),
          cBtn('l', 'L', 'L', 28, 16, 13, 11, 'pill'),
          cBtn('r', 'R', 'R', 72, 16, 13, 11, 'pill'),
          cBtn('zr', 'ZR', 'ZR', 88, 16, 13, 11, 'pill'),
          cBtn('minus', '-', 'MINUS', 43, 17, 8, 9, 'pill'),
          cBtn('plus', '+', 'PLUS', 57, 17, 8, 9, 'pill'),
          cDpad('dpad', 16, 48, 28),
          cStick('lstick', '摇杆', 'left', 37, 72, 24),
          cBtn('x', 'X', 'X', 82, 36, 12, 20, 'circle'),
          cBtn('y', 'Y', 'Y', 72, 53, 12, 20, 'circle'),
          cBtn('a', 'A', 'A', 91, 53, 12, 20, 'circle', '#f3e3c3'),
          cBtn('b', 'B', 'B', 82, 70, 12, 20, 'circle')
        ];
      }
    },
    {
      id: 'racing_wheel', name: '赛车方向盘手柄（马力欧卡丁车）', mode: 'pro', motionMode: 'wheel',
      build(portrait) {
        if (portrait) {
          return [
            cBtn('plus', '+', 'PLUS', 50, 20, 16, 6.5, 'pill'),
            cBtn('zl', '道具 ZL', 'ZL', 26, 36, 36, 13, 'rect', '#38bdf8'),
            cBtn('zr', '漂移 ZR', 'ZR', 74, 36, 36, 13, 'rect', '#f59e0b'),
            cBtn('b', '刹车 B', 'B', 26, 56, 36, 13, 'rect'),
            cBtn('a', '加速 A', 'A', 74, 56, 36, 14, 'rect', '#22c55e'),
            cStick('lstick', '微调', 'left', 30, 80, 24),
            cBtn('x', '后视 X', 'X', 74, 80, 22, 10, 'pill')
          ];
        }
        return [
          cBtn('zl', '道具 ZL', 'ZL', 17, 34, 22, 24, 'rect', '#38bdf8'),
          cBtn('zr', '漂移 ZR', 'ZR', 83, 34, 22, 24, 'rect', '#f59e0b'),
          cBtn('b', '刹车 B', 'B', 17, 70, 22, 24, 'rect'),
          cBtn('a', '加速 A', 'A', 83, 70, 22, 26, 'rect', '#22c55e'),
          cStick('lstick', '微调', 'left', 42, 66, 20),
          cBtn('x', '后视 X', 'X', 60, 74, 11, 16, 'circle'),
          cBtn('plus', '+', 'PLUS', 50, 22, 10, 10, 'pill')
        ];
      }
    },
    {
      id: 'motion_sports', name: '体感运动手柄（Switch Sports）', mode: 'joy_r', motionMode: 'sixaxis',
      build() {
        return [
          cBtn('zr', '按住发球 / 握拍 ZR', 'ZR', 50, 26, 56, 16, 'pill', '#38bdf8'),
          cBtn('a', '确认 A', 'A', 72, 54, 24, 14, 'circle', '#f3e3c3'),
          cBtn('b', '取消 B', 'B', 28, 54, 24, 14, 'circle'),
          cBtn('plus', '+', 'PLUS', 30, 82, 18, 8, 'pill'),
          cBtn('home', 'HOME', 'HOME', 70, 82, 18, 8, 'pill')
        ];
      }
    },
    {
      id: 'fighting_smash', name: '格斗 / 大乱斗手柄', mode: 'pro', motionMode: 'off',
      build(portrait) {
        if (portrait) {
          return [
            cBtn('zl', '防御 ZL', 'ZL', 15, 19, 20, 7, 'pill'),
            cBtn('l', '抓投 L', 'L', 38, 19, 18, 7, 'pill'),
            cBtn('r', '抓投 R', 'R', 62, 19, 18, 7, 'pill'),
            cBtn('zr', '防御 ZR', 'ZR', 85, 19, 20, 7, 'pill'),
            cBtn('plus', '+', 'PLUS', 50, 30, 14, 5.5, 'pill'),
            cStick('lstick', '移动', 'left', 24, 58, 28),
            cStick('rstick', '猛击 C', 'right', 76, 80, 24),
            cBtn('x', '跳 X', 'X', 74, 42, 15, 10, 'circle'),
            cBtn('y', '跳 Y', 'Y', 58, 49, 13, 9, 'circle'),
            cBtn('a', '攻击 A', 'A', 86, 54, 16, 12, 'circle', '#22c55e'),
            cBtn('b', '必杀 B', 'B', 70, 62, 15, 11, 'circle', '#ef4444')
          ];
        }
        return [
          cBtn('zl', '防御 ZL', 'ZL', 14, 18, 16, 12, 'pill'),
          cBtn('l', '抓投 L', 'L', 31, 18, 13, 12, 'pill'),
          cBtn('r', '抓投 R', 'R', 69, 18, 13, 12, 'pill'),
          cBtn('zr', '防御 ZR', 'ZR', 86, 18, 16, 12, 'pill'),
          cBtn('plus', '+', 'PLUS', 50, 18, 9, 9, 'pill'),
          cStick('lstick', '移动', 'left', 18, 58, 28),
          cStick('rstick', '猛击 C', 'right', 55, 76, 20),
          cBtn('x', '跳 X', 'X', 80, 35, 11, 18, 'circle'),
          cBtn('y', '跳 Y', 'Y', 70, 44, 10, 16, 'circle'),
          cBtn('a', '攻击 A', 'A', 87, 56, 15, 25, 'circle', '#22c55e'),
          cBtn('b', '必杀 B', 'B', 73, 66, 13, 21, 'circle', '#ef4444')
        ];
      }
    },
    {
      id: 'minimal', name: '极简入门手柄', mode: 'pro', motionMode: 'off',
      build(portrait) {
        if (portrait) {
          return [
            cBtn('plus', '+', 'PLUS', 50, 22, 18, 7, 'pill'),
            cBtn('a', 'A', 'A', 76, 48, 20, 14, 'circle', '#f3e3c3'),
            cBtn('b', 'B', 'B', 26, 48, 18, 13, 'circle'),
            cStick('lstick', '移动', 'left', 50, 76, 30)
          ];
        }
        return [
          cStick('lstick', '移动', 'left', 22, 58, 30),
          cBtn('a', 'A', 'A', 84, 52, 15, 25, 'circle', '#f3e3c3'),
          cBtn('b', 'B', 'B', 70, 68, 14, 23, 'circle'),
          cBtn('plus', '+', 'PLUS', 50, 20, 10, 10, 'pill')
        ];
      }
    },
    {
      id: 'custom', name: '完全自定义手柄', mode: 'pro', motionMode: 'sixaxis',
      build(portrait, deviceClass) { return TEMPLATES[0].build(portrait, deviceClass); }
    }
  ];

  function cloneControls(list) {
    return JSON.parse(JSON.stringify(list));
  }

  function storageKey(templateId, portrait, deviceClass) {
    const dc = deviceClass || 'phone';
    return `nx2pad_layout_v3_${dc}_${templateId}_${portrait ? 'p' : 'l'}`;
  }

  function loadLayout(templateId, portrait, serverLayouts, deviceClass) {
    const dc = deviceClass || 'phone';
    try {
      const saved = localStorage.getItem(storageKey(templateId, portrait, dc));
      if (saved) {
        const parsed = JSON.parse(saved);
        if (Array.isArray(parsed) && parsed.length > 0) return parsed;
      }
    } catch (_) {}
    if (Array.isArray(serverLayouts) && serverLayouts.length > 0) {
      const orient = portrait ? 'portrait' : 'landscape';
      const matches = serverLayouts.filter(l => l && l.baseTemplate === templateId && l.orientation === orient && l.controlsJSON);
      if (matches.length > 0) {
        matches.sort((a, b) => String(b.updatedAt || '').localeCompare(String(a.updatedAt || '')));
        try {
          const arr = JSON.parse(matches[0].controlsJSON);
          if (Array.isArray(arr) && arr.length > 0) return arr;
        } catch (_) {}
      }
    }
    const tpl = TEMPLATES.find(t => t.id === templateId) || TEMPLATES[0];
    return cloneControls(tpl.build(portrait, dc));
  }

  function loadFactoryLayout(templateId, portrait, deviceClass) {
    const tpl = TEMPLATES.find(t => t.id === templateId) || TEMPLATES[0];
    return cloneControls(tpl.build(portrait, deviceClass || 'phone'));
  }

  function saveLayoutLocal(templateId, portrait, controls, deviceClass) {
    try {
      localStorage.setItem(storageKey(templateId, portrait, deviceClass || 'phone'), JSON.stringify(controls));
    } catch (_) {}
  }

  function mirrorControls(controls) {
    return controls.map(c => Object.assign({}, c, { x: Math.round((100 - c.x) * 10) / 10 }));
  }

  // Make an editor overlay panel freely draggable via its handle bar
  function makePanelDraggable(panel, handle) {
    if (!panel || !handle) return;
    let pDrag = null;
    handle.addEventListener('pointerdown', (e) => {
      if (e.target.closest('button, input, select')) return;
      e.preventDefault();
      e.stopPropagation();
      const rect = panel.getBoundingClientRect();
      // Convert centered transform positioning into explicit left/top px on first drag
      panel.style.left = rect.left + 'px';
      panel.style.top = rect.top + 'px';
      panel.style.bottom = 'auto';
      panel.style.transform = 'none';
      pDrag = { pid: e.pointerId, startX: e.clientX, startY: e.clientY, origL: rect.left, origT: rect.top };
      try { handle.setPointerCapture(e.pointerId); } catch (_) {}
    });
    handle.addEventListener('pointermove', (e) => {
      if (!pDrag || e.pointerId !== pDrag.pid) return;
      e.preventDefault();
      const maxL = Math.max(4, window.innerWidth - panel.offsetWidth - 4);
      const maxT = Math.max(4, window.innerHeight - panel.offsetHeight - 4);
      const nextL = Math.max(4, Math.min(maxL, pDrag.origL + (e.clientX - pDrag.startX)));
      const nextT = Math.max(4, Math.min(maxT, pDrag.origT + (e.clientY - pDrag.startY)));
      panel.style.left = Math.round(nextL) + 'px';
      panel.style.top = Math.round(nextT) + 'px';
    });
    const stop = (e) => { if (pDrag && e.pointerId === pDrag.pid) pDrag = null; };
    handle.addEventListener('pointerup', stop);
    handle.addEventListener('pointercancel', stop);
    handle.addEventListener('lostpointercapture', stop);
  }

  // Visual drag-and-drop layout editor controller
  function createEditor(opts) {
    let active = false;
    let selectedId = null;
    let dragState = null;

    const toolbar = document.getElementById('editor-toolbar');
    const inspector = document.getElementById('editor-inspector');
    const tbHandle = document.getElementById('ed-toolbar-handle');
    const insHandle = document.getElementById('ed-inspector-handle');
    const tbBody = document.getElementById('ed-toolbar-body');
    const insBody = document.getElementById('ed-inspector-body');
    const btnTbFold = document.getElementById('ed-toolbar-fold');
    const btnInsFold = document.getElementById('ed-inspector-fold');
    const selLabel = document.getElementById('ed-sel-label');
    const elLabel = document.getElementById('ed-label');
    const elSize = document.getElementById('ed-size');
    const elAlpha = document.getElementById('ed-alpha');
    const elShape = document.getElementById('ed-shape');
    const elColor = document.getElementById('ed-color');
    const elMap = document.getElementById('ed-map');
    const elTplSwitch = document.getElementById('ed-tpl-switch');
    const btnHide = document.getElementById('ed-hide-ctrl');
    const btnDel = document.getElementById('ed-delete-ctrl');

    makePanelDraggable(toolbar, tbHandle);
    makePanelDraggable(inspector, insHandle);

    btnTbFold.addEventListener('click', (e) => {
      e.stopPropagation();
      const folded = tbBody.classList.toggle('hidden');
      toolbar.classList.toggle('folded', folded);
      btnTbFold.textContent = folded ? '展开' : '收起';
    });
    btnInsFold.addEventListener('click', (e) => {
      e.stopPropagation();
      const folded = insBody.classList.toggle('hidden');
      inspector.classList.toggle('folded', folded);
      btnInsFold.textContent = folded ? '展开' : '收起';
    });

    function autoSave() {
      if (opts.onAutoSave) opts.onAutoSave();
    }

    function getSelected() {
      return opts.getControls().find(c => c.id === selectedId) || null;
    }

    function syncInspector() {
      const c = getSelected();
      if (!c) {
        selLabel.textContent = '⋮⋮ 属性（点选按键，可拖动面板）';
        elLabel.value = '';
        elLabel.disabled = true;
        elMap.disabled = true;
        btnDel.disabled = true;
        return;
      }
      selLabel.textContent = `⋮⋮ ${c.label || c.id}${c.hidden ? ' (隐藏)' : ''}`;
      elLabel.disabled = false;
      elLabel.value = c.label || '';
      elSize.value = String(c.scale || 1);
      elAlpha.value = String(c.alpha != null ? c.alpha : 0.9);
      elShape.value = c.shape || 'circle';
      elColor.value = c.color && c.color.startsWith('#') ? c.color : '#f3e3c3';
      elMap.disabled = c.kind !== 'button';
      if (c.kind === 'button') elMap.value = c.map || 'A';
      btnHide.textContent = c.hidden ? '显示' : '隐藏';
      btnDel.disabled = opts.getControls().length <= 1;
    }

    function enter() {
      active = true;
      selectedId = null;
      toolbar.classList.remove('hidden');
      inspector.classList.remove('hidden');
      opts.render();
      syncInspector();
    }

    function exit(shouldSave) {
      active = false;
      selectedId = null;
      dragState = null;
      toolbar.classList.remove('dragging-ctrl');
      inspector.classList.remove('dragging-ctrl');
      toolbar.classList.add('hidden');
      inspector.classList.add('hidden');
      if (shouldSave) opts.onSave();
      opts.render();
    }

    function onPointerDown(ctrl, e) {
      if (!active) return false;
      e.preventDefault();
      e.stopPropagation();
      const el = e.currentTarget;
      const surf = el.parentElement;
      selectedId = ctrl.id;
      // Highlight selection in-place without destroying DOM node so pointer capture stays rock solid
      if (surf) {
        surf.querySelectorAll('.ctrl.selected').forEach(n => n.classList.remove('selected'));
      }
      el.classList.add('selected');
      dragState = {
        id: ctrl.id,
        el,
        surfW: (surf && surf.clientWidth) || window.innerWidth,
        surfH: (surf && surf.clientHeight) || window.innerHeight,
        pointerId: e.pointerId,
        startX: e.clientX,
        startY: e.clientY,
        origX: ctrl.x,
        origY: ctrl.y,
        moved: false
      };
      try { el.setPointerCapture(e.pointerId); } catch (_) {}
      toolbar.classList.add('dragging-ctrl');
      inspector.classList.add('dragging-ctrl');
      syncInspector();
      return true;
    }

    function onPointerMove(e) {
      if (!active || !dragState || dragState.pointerId !== e.pointerId) return;
      e.preventDefault();
      const c = opts.getControls().find(x => x.id === dragState.id);
      if (!c) return;
      const dxPct = ((e.clientX - dragState.startX) / dragState.surfW) * 100;
      const dyPct = ((e.clientY - dragState.startY) / dragState.surfH) * 100;
      c.x = Math.max(4, Math.min(96, Math.round((dragState.origX + dxPct) * 2) / 2));
      c.y = Math.max(8, Math.min(94, Math.round((dragState.origY + dyPct) * 2) / 2));
      dragState.moved = true;
      // Update coordinates in-place at 60fps (no innerHTML wipe!)
      dragState.el.style.left = c.x + '%';
      dragState.el.style.top = c.y + '%';
    }

    function onPointerUp(e) {
      if (!dragState || dragState.pointerId !== e.pointerId) return;
      const didMove = dragState.moved;
      dragState = null;
      toolbar.classList.remove('dragging-ctrl');
      inspector.classList.remove('dragging-ctrl');
      if (didMove) autoSave();
    }

    elLabel.addEventListener('input', () => {
      const c = getSelected(); if (!c) return;
      c.label = elLabel.value; opts.render(); autoSave();
    });
    elSize.addEventListener('input', () => {
      const c = getSelected(); if (!c) return;
      c.scale = parseFloat(elSize.value) || 1; opts.render(); autoSave();
    });
    elAlpha.addEventListener('input', () => {
      const c = getSelected(); if (!c) return;
      c.alpha = parseFloat(elAlpha.value) || 0.9; opts.render(); autoSave();
    });
    elShape.addEventListener('change', () => {
      const c = getSelected(); if (!c) return;
      c.shape = elShape.value; opts.render(); autoSave();
    });
    elColor.addEventListener('input', () => {
      const c = getSelected(); if (!c) return;
      c.color = elColor.value; opts.render(); autoSave();
    });
    elMap.addEventListener('change', () => {
      const c = getSelected(); if (!c || c.kind !== 'button') return;
      c.map = elMap.value; c.label = elMap.value; opts.render(); syncInspector(); autoSave();
    });
    btnHide.addEventListener('click', () => {
      const c = getSelected(); if (!c) return;
      c.hidden = !c.hidden; opts.render(); syncInspector(); autoSave();
    });
    btnDel.addEventListener('click', () => {
      const list = opts.getControls();
      if (!selectedId || list.length <= 1) return;
      opts.setControls(list.filter(x => x.id !== selectedId));
      selectedId = null;
      opts.render(); syncInspector(); autoSave();
    });

    if (elTplSwitch) {
      elTplSwitch.addEventListener('change', () => {
        if (opts.onTemplateSwitch) {
          selectedId = null;
          opts.onTemplateSwitch(elTplSwitch.value);
          syncInspector();
        }
      });
    }
    document.getElementById('ed-add-btn').addEventListener('click', () => {
      const list = opts.getControls();
      const id = 'btn_' + Date.now().toString(36).slice(-4);
      const next = cBtn(id, 'A', 'A', 50, 50, 11, 16, 'circle', '#f3e3c3');
      list.push(next);
      selectedId = id;
      opts.render(); syncInspector(); autoSave();
    });
    document.getElementById('ed-add-macro').addEventListener('click', () => {
      const list = opts.getControls();
      const id = 'macro_' + Date.now().toString(36).slice(-4);
      const next = cBtn(id, 'A+B', 'A+B', 50, 50, 12, 12, 'pill', '#38bdf8');
      list.push(next);
      selectedId = id;
      opts.render(); syncInspector(); autoSave();
    });
    document.getElementById('ed-mirror').addEventListener('click', () => {
      opts.setControls(mirrorControls(opts.getControls()));
      opts.render(); autoSave();
    });
    document.getElementById('ed-dup').addEventListener('click', () => {
      const c = getSelected();
      if (!c) return;
      const copy = JSON.parse(JSON.stringify(c));
      copy.id = c.id + '_' + Math.floor(Math.random() * 999);
      copy.x = Math.min(92, copy.x + 6);
      copy.y = Math.min(88, copy.y + 6);
      opts.getControls().push(copy);
      selectedId = copy.id;
      opts.render(); syncInspector(); autoSave();
    });
    document.getElementById('ed-export').addEventListener('click', () => {
      const json = JSON.stringify(opts.getControls(), null, 2);
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(json).then(() => alert('已复制当前布局 JSON 到剪贴板')).catch(() => prompt('复制下方布局 JSON：', json));
      } else {
        prompt('复制下方布局 JSON：', json);
      }
    });
    document.getElementById('ed-import').addEventListener('click', () => {
      const raw = prompt('粘贴布局 JSON：');
      if (!raw) return;
      try {
        const arr = JSON.parse(raw);
        if (!Array.isArray(arr) || !arr.length) throw new Error('格式无效');
        opts.setControls(arr);
        opts.render(); autoSave();
      } catch (err) {
        alert('导入失败：' + err.message);
      }
    });
    document.getElementById('ed-reset').addEventListener('click', () => {
      opts.onReset();
      selectedId = null;
      syncInspector();
    });
    document.getElementById('ed-save').addEventListener('click', () => exit(true));

    return {
      isActive: () => active,
      getSelectedId: () => selectedId,
      enter, exit, onPointerDown, onPointerMove, onPointerUp
    };
  }

  window.NX2PadEditor = {
    BTN, TEMPLATES, resolveMask, loadLayout, loadFactoryLayout, saveLayoutLocal, mirrorControls, createEditor
  };
})();
"""###

    public static let appJS: String = ###"""
(function () {
  'use strict';

  const E = window.NX2PadEditor;
  const D = window.NX2PadDesktop;
  const DEV = D ? D.detectDevice() : { deviceClass: 'phone', platform: 'Web', defaultName: 'Phone', isIOS: false, isIPhone: false, isIPad: false, hasTouch: true };
  const STICK_MAX = 32767;
  const DEG2RAD = Math.PI / 180;
  const G_STD = 9.80665;
  const isIOS = DEV.isIOS;
  document.body.classList.add('device-' + DEV.deviceClass);

  const state = {
    ws: null,
    connected: false,
    joined: false,
    token: sessionStorage.getItem('nx2pad_token') || '',
    pin: new URLSearchParams(location.search).get('pin') || localStorage.getItem('nx2pad_pin') || '',
    name: localStorage.getItem('nx2pad_name') || DEV.defaultName,
    platform: DEV.platform,
    deviceClass: DEV.deviceClass,
    mode: localStorage.getItem('nx2pad_mode') || 'pro',
    templateId: localStorage.getItem('nx2pad_template') || 'pro_classic',
    theme: localStorage.getItem('nx2pad_theme') || 'dark_glass',
    stickSens: parseFloat(localStorage.getItem('nx2pad_stick_sens') || '1.0'),
    stickDead: parseFloat(localStorage.getItem('nx2pad_stick_dead') || '0.08'),
    hapticOn: localStorage.getItem('nx2pad_haptic') !== '0',
    leftHanded: localStorage.getItem('nx2pad_lefthand') === '1',
    playerSlot: 0,
    rttMs: 0,
    seq: 0,
    serverInfo: null,
    serverLayouts: [],
    lastPortrait: null,
    immersiveMode: false,
    controls: [],
    // Live input state
    activePointers: new Map(), // pointerId -> { kind, ctrlId, mask, flags, cx, cy, radius, side }
    dpadPointers: new Map(),   // pointerId -> mask
    stickL: { x: 0, y: 0 },
    stickR: { x: 0, y: 0 },
    buttons: 0,
    extraFlags: 0,
    dirtyInput: false,
    // Motion / 6-axis IMU
    motionMode: localStorage.getItem('nx2pad_motion_mode') || 'sixaxis',
    gyroSens: parseFloat(localStorage.getItem('nx2pad_gyro_sens') || '1.0'),
    gyroDead: parseFloat(localStorage.getItem('nx2pad_gyro_dead') || '0.03'),
    gyroInvX: localStorage.getItem('nx2pad_gyro_invx') === '1',
    gyroInvY: localStorage.getItem('nx2pad_gyro_invy') === '1',
    shakeTrigger: localStorage.getItem('nx2pad_shake') !== '0',
    gyroPermissionGranted: false,
    gyroListening: false,
    acc: [0, 0, -1],
    gyro: [0, 0, 0],
    gyroBias: [0, 0, 0],
    calibratingSamples: null,
    wheelZero: null,
    wheelSteer: 0,
    aimStickR: [0, 0],
    shakeUntil: 0,
    pendingRecenter: false,
    lastMotionTs: 0,
    // Congestion angular-rate integration (PhoneGyro technique: never drop fast swings)
    accSum: [0, 0, 0],
    gyroInt: [0, 0, 0],
    intDtUs: 0,
    intCount: 0,
    motionHzCount: 0,
    motionHz: 0,
    wakeLock: null,
    reconnTimer: null,
    reconnAttempt: 0,
    userDisconnected: false
  };

  // Pre-allocated 44-byte binary packet buffer (zero GC pressure in 120Hz loop)
  const txBuf = new ArrayBuffer(44);
  const txView = new DataView(txBuf);

  function isPortrait() { return window.innerHeight > window.innerWidth; }
  function screenAngle() {
    if (screen.orientation && typeof screen.orientation.angle === 'number') return screen.orientation.angle;
    if (typeof window.orientation === 'number') return window.orientation;
    return isPortrait() ? 0 : 90;
  }

  // Map phone body axes (x right, y up, z out of screen in portrait) -> Switch frame for current orientation
  function phoneToSwitchAxes(v, angle) {
    const a = ((angle % 360) + 360) % 360;
    if (a === 90)  return [v[1], -v[0], v[2]];  // landscape left (top to left)
    if (a === 270) return [-v[1], v[0], v[2]];  // landscape right (top to right)
    if (a === 180) return [-v[0], -v[1], v[2]]; // upside down
    return [v[0], v[1], v[2]];                  // portrait
  }

  function applyTheme() {
    document.body.className = 'theme-' + state.theme + ' device-' + state.deviceClass;
  }

  function populateTemplates() {
    const html = E.TEMPLATES.map(t => `<option value="${t.id}">${t.name}</option>`).join('');
    ['select-template', 'menu-template', 'ed-tpl-switch'].forEach(id => {
      const el = document.getElementById(id);
      if (el) { el.innerHTML = html; el.value = state.templateId; }
    });
  }

  let toastTimer = null;
  function showToast(text) {
    const el = document.getElementById('pad-toast');
    if (!el) return;
    el.textContent = text;
    el.classList.remove('hidden');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.add('hidden'), 1800);
  }

  function loadCurrentControls() {
    const port = isPortrait();
    state.lastPortrait = port;
    let list = E.loadLayout(state.templateId, port, state.serverLayouts, state.deviceClass);
    if (!Array.isArray(list) || list.length === 0) {
      list = E.loadFactoryLayout(state.templateId, port, state.deviceClass);
    }
    if (state.leftHanded) list = E.mirrorControls(list);
    state.controls = list;
  }

  let autoSyncTimer = null;
  function persistCurrentLayout(immediateSync) {
    const toStore = state.leftHanded ? E.mirrorControls(state.controls) : state.controls;
    E.saveLayoutLocal(state.templateId, isPortrait(), toStore, state.deviceClass);
    if (immediateSync) {
      clearTimeout(autoSyncTimer);
      syncLayoutToMac(toStore);
    } else {
      clearTimeout(autoSyncTimer);
      autoSyncTimer = setTimeout(() => syncLayoutToMac(toStore), 600);
    }
  }

  // ---- Screen WakeLock (with iOS fallback) ----
  async function requestWakeLock() {
    try {
      if ('wakeLock' in navigator && navigator.wakeLock) {
        state.wakeLock = await navigator.wakeLock.request('screen');
      }
    } catch (_) {}
  }
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible' && state.joined) requestWakeLock();
  });

  // ---- Haptics & Visual Rumble Feedback ----
  let rumbleClearTimer = null;
  let lastHapticAt = 0;
  const iosHapticLabel = document.getElementById('ios-haptic-label');
  function triggerTapFeedback() {
    if (!state.hapticOn) return;
    const now = performance.now();
    if (now - lastHapticAt < 28) return;
    lastHapticAt = now;
    if (navigator.vibrate) {
      try { navigator.vibrate(14); return; } catch (_) {}
    }
    // iOS 17.4+ Safari native Taptic Engine click via hidden <input type="checkbox" switch> inside user gesture
    if (isIOS && iosHapticLabel) {
      try { iosHapticLabel.click(); } catch (_) {}
    }
  }
  function triggerGameRumble(low, high, durMs) {
    if (!state.hapticOn) return;
    if (desktopHub) desktopHub.rumbleGamepad(low, high, durMs);
    const strength = Math.max(low, high);
    const glow = document.getElementById('rumble-glow');
    if (strength > 0.05) {
      const px = Math.round(18 + strength * 36);
      const alpha = (0.18 + strength * 0.55).toFixed(2);
      glow.style.boxShadow = `inset 0 0 ${px}px ${Math.round(px/2.5)}px rgba(243, 227, 195, ${alpha})`;
      if (navigator.vibrate) {
        try { navigator.vibrate(Math.max(18, Math.min(200, Math.round(durMs * (0.45 + strength * 0.85))))); } catch (_) {}
      }
      clearTimeout(rumbleClearTimer);
      rumbleClearTimer = setTimeout(() => { glow.style.boxShadow = 'inset 0 0 0 0 rgba(243,227,195,0)'; }, durMs + 50);
    } else {
      glow.style.boxShadow = 'inset 0 0 0 0 rgba(243,227,195,0)';
      if (navigator.vibrate) { try { navigator.vibrate(0); } catch (_) {} }
    }
  }

  // ---- 6-Axis Motion Sensor Engine ----
  async function requestMotionPermission() {
    if (!window.isSecureContext) {
      updateMotionUI('需要 HTTPS 才能开启传感器（请点“切换 HTTPS”或下载证书）', false);
      return false;
    }
    try {
      if (typeof DeviceMotionEvent !== 'undefined' && typeof DeviceMotionEvent.requestPermission === 'function') {
        const res = await DeviceMotionEvent.requestPermission();
        if (res !== 'granted') {
          updateMotionUI('体感权限被拒绝，请在 Safari 网站设置中允许访问动作与方向', false);
          return false;
        }
      }
      if (typeof DeviceOrientationEvent !== 'undefined' && typeof DeviceOrientationEvent.requestPermission === 'function') {
        try { await DeviceOrientationEvent.requestPermission(); } catch (_) {}
      }
      state.gyroPermissionGranted = true;
      startMotionListener();
      updateMotionUI('六轴陀螺仪与加速度计已启用 ✓', true);
      sendMeta();
      return true;
    } catch (err) {
      updateMotionUI('传感器授权失败：' + (err && err.message ? err.message : String(err)), false);
      return false;
    }
  }

  function startMotionListener() {
    if (state.gyroListening || typeof window.DeviceMotionEvent === 'undefined') return;
    state.gyroListening = true;
    window.addEventListener('devicemotion', onDeviceMotion, { passive: true });
    setInterval(() => {
      state.motionHz = state.motionHzCount;
      state.motionHzCount = 0;
      const el = document.getElementById('tel-hz');
      if (el) el.textContent = `${state.motionHz} Hz`;
    }, 1000);
  }

  function calibrateMotion() {
    state.calibratingSamples = [];
    state.wheelZero = null;
    state.aimStickR = [0, 0];
    state.pendingRecenter = true;
    sendStatePacket(true);
    updateMotionUI('正在 0.4 秒静止校准零偏，请保持手机稳定…', state.gyroListening);
  }

  function onDeviceMotion(ev) {
    if (state.motionMode === 'off') return;
    const now = performance.now();
    const dtMs = state.lastMotionTs ? Math.min(100, Math.max(1, now - state.lastMotionTs)) : 16;
    state.lastMotionTs = now;
    state.motionHzCount++;

    const ag = ev.accelerationIncludingGravity;
    const rr = ev.rotationRate;
    if (!ag && !rr) return;

    // Normalize acceleration to Switch G units (flat face-up = (0, 0, -1))
    // iOS Safari reports gravity as negative (-9.8 m/s^2 on Z when face up); Android Chrome reports +9.8 m/s^2.
    const accSign = isIOS ? 1.0 : -1.0;
    const rawAcc = ag ? [
      ((ag.x || 0) / G_STD) * accSign,
      ((ag.y || 0) / G_STD) * accSign,
      ((ag.z || 0) / G_STD) * accSign
    ] : [0, 0, -1];

    // Normalize rotationRate to rad/s
    // W3C DeviceMotion: alpha=z, beta=x, gamma=y (deg/s on browsers; iOS & Android both deg/s)
    const rawGyro = rr ? [
      (rr.beta  || 0) * DEG2RAD,
      (rr.gamma || 0) * DEG2RAD,
      (rr.alpha || 0) * DEG2RAD
    ] : [0, 0, 0];

    const angle = screenAngle();
    let swAcc = phoneToSwitchAxes(rawAcc, angle);
    let swGyro = phoneToSwitchAxes(rawGyro, angle);

    // Collect 0.4s rest calibration samples for zero-bias elimination
    if (state.calibratingSamples) {
      state.calibratingSamples.push(swGyro);
      if (state.calibratingSamples.length >= 20) {
        const b = [0, 0, 0];
        for (const s of state.calibratingSamples) { b[0] += s[0]; b[1] += s[1]; b[2] += s[2]; }
        state.gyroBias = [b[0] / state.calibratingSamples.length, b[1] / state.calibratingSamples.length, b[2] / state.calibratingSamples.length];
        state.wheelZero = swAcc.slice();
        state.calibratingSamples = null;
        updateMotionUI('校准完成 ✓ 零偏已归零', true);
      }
    }

    swGyro = [
      (swGyro[0] - state.gyroBias[0]) * state.gyroSens * (state.gyroInvX ? -1 : 1),
      (swGyro[1] - state.gyroBias[1]) * state.gyroSens * (state.gyroInvY ? -1 : 1),
      (swGyro[2] - state.gyroBias[2]) * state.gyroSens
    ];
    for (let i = 0; i < 3; i++) {
      if (Math.abs(swGyro[i]) < state.gyroDead) swGyro[i] = 0;
    }

    state.acc = swAcc;
    state.gyro = swGyro;

    // Shake / swing gesture detection
    if (state.shakeTrigger) {
      const mag = Math.hypot(swAcc[0], swAcc[1], swAcc[2]);
      const gmag = Math.hypot(swGyro[0], swGyro[1], swGyro[2]);
      if (Math.abs(mag - 1.0) > 1.35 || gmag > 6.5) {
        state.shakeUntil = now + 260;
      }
    }

    // Racing wheel steering: tilt phone left/right to drive left stick X (auto-immune to orientation via swAcc[0])
    if (state.motionMode === 'wheel') {
      const baseX = state.wheelZero ? state.wheelZero[0] : 0;
      const tilt = Math.max(-1, Math.min(1, ((swAcc[0] - baseX) / 0.52) * state.gyroSens * (state.gyroInvX ? -1 : 1)));
      state.wheelSteer = Math.abs(tilt) < 0.06 ? 0 : tilt;
      const bar = document.getElementById('wheel-bar');
      const thumb = document.getElementById('wheel-thumb');
      if (bar && thumb) {
        bar.classList.remove('hidden');
        thumb.style.transform = `translateX(${Math.round(state.wheelSteer * 76)}px)`;
      }
    } else {
      state.wheelSteer = 0;
      const bar = document.getElementById('wheel-bar');
      if (bar) bar.classList.add('hidden');
    }

    // Gyro aim assist: map yaw/pitch angular velocity to right stick deflection
    if (state.motionMode === 'aim') {
      state.aimStickR[0] = Math.max(-1, Math.min(1, -swGyro[2] * 0.45));
      state.aimStickR[1] = Math.max(-1, Math.min(1,  swGyro[0] * 0.45));
    } else {
      state.aimStickR[0] = 0; state.aimStickR[1] = 0;
    }

    // Accumulate angular integral if WS buffer has queued data (PhoneGyro anti-drop integration)
    const dtSec = dtMs / 1000;
    state.accSum[0] += swAcc[0]; state.accSum[1] += swAcc[1]; state.accSum[2] += swAcc[2];
    state.gyroInt[0] += swGyro[0] * dtSec; state.gyroInt[1] += swGyro[1] * dtSec; state.gyroInt[2] += swGyro[2] * dtSec;
    state.intDtUs += Math.round(dtMs * 1000);
    state.intCount++;

    if (state.connected && state.joined && state.ws && state.ws.bufferedAmount === 0) {
      sendStatePacket(true);
    }

    // Update telemetry modal if visible
    const m = document.getElementById('motion-modal');
    if (m && !m.classList.contains('hidden')) {
      document.getElementById('tel-acc').textContent = swAcc.map(v => v.toFixed(2)).join(', ');
      document.getElementById('tel-gyro').textContent = swGyro.map(v => v.toFixed(2)).join(', ');
      document.getElementById('tel-orient').textContent = `${angle}°`;
    }
  }

  function updateMotionUI(text, active) {
    const st = document.getElementById('motion-status-text');
    if (st) st.textContent = text;
    const pill = document.getElementById('gyro-pill');
    if (pill) {
      const on = active && state.motionMode !== 'off';
      pill.textContent = on ? '体感开' : '体感关';
      pill.className = 'hud-chip ' + (on ? 'on' : 'off');
    }
  }

  // ---- Input Aggregation & 44B Binary Transmission ----
  function recomputeButtons() {
    let b = 0, f = 0;
    for (const p of state.activePointers.values()) {
      if (p.kind === 'button') { b |= p.mask; f |= p.flags; }
    }
    for (const m of state.dpadPointers.values()) b |= m;
    state.buttons = b;
    state.extraFlags = f;
  }

  function clampStick(v) {
    const s = Math.max(-1, Math.min(1, v));
    return Math.round(s * STICK_MAX);
  }

  const desktopHub = D ? D.createInputHub({
    initialKBEnabled: localStorage.getItem('nx2pad_kb_on') !== '0' && !DEV.isIPhone,
    isActive: () => state.joined && !editor.isActive(),
    onChange: () => { state.dirtyInput = true; sendStatePacket(false); },
    onGamepadStatus: (connected, name) => {
      const el = document.getElementById('desktop-gp-status');
      if (el) el.textContent = connected ? `已接入外接手柄：${name}` : '未检测到外接 USB / 蓝牙手柄';
      if (connected) showToast(`已连接外接手柄：${name}`);
    }
  }) : null;

  function sendStatePacket(includeIMU) {
    if (!state.ws || state.ws.readyState !== WebSocket.OPEN || !state.joined) return;

    const extBtns = desktopHub ? desktopHub.getButtons() : 0;
    const extFlags = desktopHub ? desktopHub.getFlags() : 0;
    const extL = desktopHub ? desktopHub.getStickL() : { x: 0, y: 0 };
    const extR = desktopHub ? desktopHub.getStickR() : { x: 0, y: 0 };

    let flags = state.extraFlags | extFlags;
    if (performance.now() < state.shakeUntil) flags |= (1 << 3);
    if (state.pendingRecenter) { flags |= (1 << 4); state.pendingRecenter = false; }

    let ax = state.acc[0], ay = state.acc[1], az = state.acc[2];
    let gx = state.gyro[0], gy = state.gyro[1], gz = state.gyro[2];
    let dtUs = 0;

    const sendIMU = includeIMU && state.gyroListening && state.motionMode !== 'off' && state.intCount > 0;
    if (sendIMU) {
      flags |= (1 << 0);
      const dtSec = Math.max(0.001, state.intDtUs / 1e6);
      ax = state.accSum[0] / state.intCount;
      ay = state.accSum[1] / state.intCount;
      az = state.accSum[2] / state.intCount;
      gx = state.gyroInt[0] / dtSec;
      gy = state.gyroInt[1] / dtSec;
      gz = state.gyroInt[2] / dtSec;
      dtUs = state.intDtUs;
      state.accSum = [0, 0, 0];
      state.gyroInt = [0, 0, 0];
      state.intDtUs = 0;
      state.intCount = 0;
    }

    let lx = state.motionMode === 'wheel' && Math.abs(state.wheelSteer) > Math.abs(state.stickL.x)
      ? state.wheelSteer : state.stickL.x;
    let ly = state.stickL.y;
    let rx = state.motionMode === 'aim' && Math.abs(state.aimStickR[0]) > Math.abs(state.stickR.x)
      ? state.aimStickR[0] : state.stickR.x;
    let ry = state.motionMode === 'aim' && Math.abs(state.aimStickR[1]) > Math.abs(state.stickR.y)
      ? state.aimStickR[1] : state.stickR.y;
    if (Math.abs(extL.x) > Math.abs(lx)) lx = extL.x;
    if (Math.abs(extL.y) > Math.abs(ly)) ly = extL.y;
    if (Math.abs(extR.x) > Math.abs(rx)) rx = extR.x;
    if (Math.abs(extR.y) > Math.abs(ry)) ry = extR.y;

    state.seq = (state.seq + 1) & 0xFFFF;
    txView.setUint8(0, 0x01);
    txView.setUint8(1, flags);
    txView.setUint16(2, state.seq, true);
    txView.setUint32(4, ((state.buttons | extBtns) >>> 0), true);
    txView.setInt16(8,  clampStick(lx), true);
    txView.setInt16(10, clampStick(ly), true);
    txView.setInt16(12, clampStick(rx), true);
    txView.setInt16(14, clampStick(ry), true);
    txView.setFloat32(16, ax, true);
    txView.setFloat32(20, ay, true);
    txView.setFloat32(24, az, true);
    txView.setFloat32(28, gx, true);
    txView.setFloat32(32, gy, true);
    txView.setFloat32(36, gz, true);
    txView.setUint32(40, dtUs >>> 0, true);

    try { state.ws.send(txBuf); } catch (_) {}
    state.dirtyInput = false;
  }

  // Heartbeat keepalive + dirty stick flush at 60Hz when idle/moving without IMU
  setInterval(() => {
    if (!state.connected || !state.joined) return;
    if (state.dirtyInput || state.buttons !== 0 || state.stickL.x !== 0 || state.stickL.y !== 0 || state.stickR.x !== 0 || state.stickR.y !== 0) {
      if (state.ws && state.ws.bufferedAmount < 512) sendStatePacket(false);
    }
  }, 16);

  // 1s RTT PING/PONG & keepalive packet (prevents 1.5s watchdog release while standing still)
  setInterval(() => {
    if (!state.ws || state.ws.readyState !== WebSocket.OPEN || !state.joined) return;
    sendStatePacket(false);
    try { state.ws.send(JSON.stringify({ type: 'ping', t: Math.round(performance.now()), rtt: state.rttMs })); } catch (_) {}
  }, 900);

  // ---- Multi-Touch Gamepad Renderer ----
  const surface = document.getElementById('pad-surface');
  const editor = E.createEditor({
    getControls: () => state.controls,
    setControls: (list) => { state.controls = list; },
    render: () => renderPad(),
    onAutoSave: () => persistCurrentLayout(false),
    onSave: () => { persistCurrentLayout(true); showToast('布局已自动缓存并同步至 Mac ✓'); },
    onTemplateSwitch: (tplId) => {
      state.templateId = tplId;
      localStorage.setItem('nx2pad_template', tplId);
      ['select-template', 'menu-template', 'ed-tpl-switch'].forEach(id => {
        const el = document.getElementById(id); if (el) el.value = tplId;
      });
      loadCurrentControls();
      renderPad();
      sendMeta();
      showToast('已切换模板 ✓');
    },
    onReset: () => {
      const port = isPortrait();
      localStorage.removeItem(`nx2pad_layout_v3_${state.deviceClass}_${state.templateId}_${port ? 'p' : 'l'}`);
      const factory = E.loadFactoryLayout(state.templateId, port, state.deviceClass);
      state.controls = state.leftHanded ? E.mirrorControls(factory) : factory;
      persistCurrentLayout(true);
      renderPad();
    }
  });

  // Block iOS Safari edge-swipe, rubber-band scroll & 2-finger pinch on blank background
  surface.addEventListener('touchmove', (e) => {
    if (!editor.isActive()) e.preventDefault();
  }, { passive: false });
  surface.addEventListener('touchstart', (e) => {
    if (e.target === surface && e.touches.length >= 2) e.preventDefault();
  }, { passive: false });

  function swapLeftControls() {
    const dpad = state.controls.find(c => c.id === 'dpad');
    const lstick = state.controls.find(c => c.id === 'lstick');
    if (!dpad || !lstick) return;
    const tx = dpad.x, ty = dpad.y;
    dpad.x = lstick.x; dpad.y = lstick.y;
    lstick.x = tx; lstick.y = ty;
    persistCurrentLayout(true);
    renderPad();
  }

  function renderPad() {
    if (!Array.isArray(state.controls) || state.controls.length === 0) {
      loadCurrentControls();
    }
    const surfW = Math.max(280, surface.clientWidth || window.innerWidth || 390);
    const surfH = Math.max(220, surface.clientHeight || window.innerHeight || 390);
    const minDim = Math.min(surfW, surfH);
    const editing = editor.isActive();
    const selId = editor.getSelectedId();

    const frag = document.createDocumentFragment();
    for (const c of state.controls) {
      if (c.hidden && !editing) continue;
      const el = document.createElement('div');
      el.className = 'ctrl';
      el.dataset.id = c.id;
      el.style.left = c.x + '%';
      el.style.top = c.y + '%';
      el.style.opacity = String(c.alpha != null ? c.alpha : 0.92);
      if (c.hidden) el.classList.add('hidden-ctrl');
      if (editing) el.classList.add('editing');
      if (editing && c.id === selId) el.classList.add('selected');

      const sc = c.scale || 1;
      const isTablet = state.deviceClass === 'tablet';
      const isDesktop = state.deviceClass === 'desktop';
      if (c.kind === 'button') {
        el.classList.add('ctrl-btn', 'shape-' + (c.shape || 'circle'));
        const wPx = Math.round((c.w / 100) * surfW * sc);
        const hPx = c.shape === 'circle' ? Math.round((c.w / 100) * Math.max(surfW * 0.56, minDim) * sc) : Math.round((c.h / 100) * surfH * sc);
        const rawDim = c.shape === 'circle' ? Math.max(46, Math.min(wPx, hPx || wPx)) : wPx;
        const dim = c.shape === 'circle' ? ((isTablet || isDesktop) ? Math.max(50, Math.min(82, rawDim)) : rawDim) : rawDim;
        const finalW = (isTablet || isDesktop) && c.shape !== 'circle' ? Math.max(52, Math.min(138, wPx)) : Math.max(44, wPx);
        const finalH = (isTablet || isDesktop) && c.shape !== 'circle' ? Math.max(38, Math.min(68, hPx)) : Math.max(34, hPx);
        el.style.width = (c.shape === 'circle' ? dim : finalW) + 'px';
        el.style.height = (c.shape === 'circle' ? dim : finalH) + 'px';
        el.textContent = c.label;
        if (c.color) el.style.borderColor = c.color;
        bindButton(el, c);
      } else if (c.kind === 'stick') {
        el.classList.add('ctrl-stick');
        const rawSz = Math.max(102, Math.round((c.w / 100) * minDim * 1.42 * sc));
        const sz = (isTablet || isDesktop) ? Math.max(124, Math.min(174, rawSz)) : rawSz;
        el.style.width = sz + 'px';
        el.style.height = sz + 'px';
        el.innerHTML = `<div class="stick-ring"></div><div class="stick-knob"></div><span class="stick-label">${c.label || ''}</span>`;
        bindStick(el, c);
      } else if (c.kind === 'dpad') {
        el.classList.add('ctrl-dpad');
        const rawSz = Math.max(108, Math.round((c.w / 100) * minDim * 1.46 * sc));
        const sz = (isTablet || isDesktop) ? Math.max(128, Math.min(178, rawSz)) : rawSz;
        el.style.width = sz + 'px';
        el.style.height = sz + 'px';
        el.innerHTML = `<div class="dpad-center"></div><div class="dpad-arm dpad-up">▲</div><div class="dpad-arm dpad-down">▼</div><div class="dpad-arm dpad-left">◀</div><div class="dpad-arm dpad-right">▶</div>`;
        bindDpad(el, c);
      }
      frag.appendChild(el);
    }
    surface.innerHTML = '';
    surface.appendChild(frag);
  }

  function bindButton(el, c) {
    const resolved = E.resolveMask(c.map);
    el.addEventListener('pointerdown', (e) => {
      if (editor.onPointerDown(c, e)) return;
      e.preventDefault();
      try { el.setPointerCapture(e.pointerId); } catch (_) {}
      el.classList.add('pressed');
      state.activePointers.set(e.pointerId, { kind: 'button', ctrlId: c.id, mask: resolved.buttons, flags: resolved.flags });
      recomputeButtons();
      triggerTapFeedback();
      sendStatePacket(false);
    });
    const release = (e) => {
      if (editor.isActive()) { editor.onPointerUp(e); return; }
      if (!state.activePointers.has(e.pointerId)) return;
      state.activePointers.delete(e.pointerId);
      el.classList.remove('pressed');
      recomputeButtons();
      sendStatePacket(false);
    };
    el.addEventListener('pointermove', (e) => editor.onPointerMove(e));
    el.addEventListener('pointerup', release);
    el.addEventListener('pointercancel', release);
    el.addEventListener('lostpointercapture', release);
  }

  function bindStick(el, c) {
    const knob = el.querySelector('.stick-knob');
    const target = c.side === 'right' ? 'stickR' : 'stickL';

    function updateFromPoint(clientX, clientY, cx, cy, maxR) {
      const dx = clientX - cx;
      const dy = -(clientY - cy); // Switch stick Y: up is positive
      const dist = Math.hypot(dx, dy);
      const k = dist > maxR ? maxR / dist : 1;
      knob.style.transform = `translate3d(${Math.round(dx * k)}px, ${Math.round(-dy * k)}px, 0)`;

      // Clamped normalized deflection (open-web-controller formula: sliding past rim stays 100% full speed)
      const mag = Math.min(dist / maxR, 1);
      const dz = Math.min(0.45, Math.max(0, state.stickDead));
      if (mag <= dz || dist === 0) {
        state[target].x = 0; state[target].y = 0;
      } else {
        const rescaled = Math.min(1, ((mag - dz) / (1 - dz)) * state.stickSens);
        state[target].x = (dx / dist) * rescaled;
        state[target].y = (dy / dist) * rescaled;
      }
      state.dirtyInput = true;
      sendStatePacket(false);
    }

    el.addEventListener('pointerdown', (e) => {
      if (editor.onPointerDown(c, e)) return;
      e.preventDefault();
      try { el.setPointerCapture(e.pointerId); } catch (_) {}
      const rect = el.getBoundingClientRect();
      const cx = rect.left + rect.width / 2;
      const cy = rect.top + rect.height / 2;
      const maxR = Math.max(24, rect.width * 0.34);
      el.classList.add('stick-active');
      state.activePointers.set(e.pointerId, { kind: 'stick', side: c.side, cx, cy, maxR });
      updateFromPoint(e.clientX, e.clientY, cx, cy, maxR);
    });
    el.addEventListener('pointermove', (e) => {
      if (editor.isActive()) { editor.onPointerMove(e); return; }
      const p = state.activePointers.get(e.pointerId);
      if (!p || p.kind !== 'stick') return;
      e.preventDefault();
      updateFromPoint(e.clientX, e.clientY, p.cx, p.cy, p.maxR);
    });
    const release = (e) => {
      if (editor.isActive()) { editor.onPointerUp(e); return; }
      if (!state.activePointers.has(e.pointerId)) return;
      state.activePointers.delete(e.pointerId);
      el.classList.remove('stick-active');
      knob.style.transform = 'translate3d(0px, 0px, 0)';
      state[target].x = 0; state[target].y = 0;
      state.dirtyInput = true;
      sendStatePacket(false);
    };
    el.addEventListener('pointerup', release);
    el.addEventListener('pointercancel', release);
    el.addEventListener('lostpointercapture', release);
  }

  function bindDpad(el, c) {
    const up = el.querySelector('.dpad-up');
    const dn = el.querySelector('.dpad-down');
    const lt = el.querySelector('.dpad-left');
    const rt = el.querySelector('.dpad-right');
    const dpadGeom = new Map(); // pointerId -> { cx, cy, size }

    function applyDpadVisuals(all) {
      up.classList.toggle('pressed', !!(all & E.BTN.UP));
      dn.classList.toggle('pressed', !!(all & E.BTN.DOWN));
      lt.classList.toggle('pressed', !!(all & E.BTN.LEFT));
      rt.classList.toggle('pressed', !!(all & E.BTN.RIGHT));
    }

    function evalDpad(e) {
      const g = dpadGeom.get(e.pointerId);
      if (!g) return;
      const dx = e.clientX - g.cx;
      const dy = e.clientY - g.cy;
      const dist = Math.hypot(dx, dy);
      let m = 0;
      // Wide-cardinal 8-way D-Pad (open-web-controller 64° cardinal / 26° diagonal): no accidental crouch while running!
      if (dist >= g.size * 0.10) {
        const ax = Math.abs(dx);
        const ay = Math.abs(dy);
        if (ay >= ax * 0.62) m |= (dy < 0 ? E.BTN.UP : E.BTN.DOWN);
        if (ax >= ay * 0.62) m |= (dx < 0 ? E.BTN.LEFT : E.BTN.RIGHT);
      }
      const prev = state.dpadPointers.get(e.pointerId) || 0;
      state.dpadPointers.set(e.pointerId, m);
      let all = 0; for (const v of state.dpadPointers.values()) all |= v;
      applyDpadVisuals(all);
      if (m !== prev) {
        recomputeButtons();
        sendStatePacket(false);
      }
    }

    el.addEventListener('pointerdown', (e) => {
      if (editor.onPointerDown(c, e)) return;
      e.preventDefault();
      try { el.setPointerCapture(e.pointerId); } catch (_) {}
      const rect = el.getBoundingClientRect();
      dpadGeom.set(e.pointerId, { cx: rect.left + rect.width / 2, cy: rect.top + rect.height / 2, size: rect.width || 120 });
      triggerTapFeedback();
      evalDpad(e);
    });
    el.addEventListener('pointermove', (e) => {
      if (editor.isActive()) { editor.onPointerMove(e); return; }
      if (!dpadGeom.has(e.pointerId)) return;
      e.preventDefault();
      evalDpad(e);
    });
    const release = (e) => {
      if (editor.isActive()) { editor.onPointerUp(e); return; }
      if (!dpadGeom.has(e.pointerId)) return;
      dpadGeom.delete(e.pointerId);
      state.dpadPointers.delete(e.pointerId);
      let all = 0; for (const v of state.dpadPointers.values()) all |= v;
      applyDpadVisuals(all);
      recomputeButtons();
      sendStatePacket(false);
    };
    el.addEventListener('pointerup', release);
    el.addEventListener('pointercancel', release);
    el.addEventListener('lostpointercapture', release);
  }

  // ---- WebSocket Connection & Seamless Reconnect ----
  function connectWS() {
    clearTimeout(state.reconnTimer);
    if (state.ws) { try { state.ws.close(); } catch (_) {} }
    const scheme = location.protocol === 'https:' ? 'wss:' : 'ws:';
    const ws = new WebSocket(`${scheme}//${location.host}/ws`);
    ws.binaryType = 'arraybuffer';
    state.ws = ws;

    ws.onopen = () => {
      state.connected = true;
      state.reconnAttempt = 0;
      document.getElementById('reconn-overlay').classList.add('hidden');
      document.getElementById('conn-dot').className = 'conn-dot ok';
      ws.send(JSON.stringify({
        type: 'join',
        pin: state.pin,
        token: state.token,
        name: state.name,
        platform: state.platform,
        mode: state.mode,
        templateId: state.templateId,
        hasGyro: typeof window.DeviceMotionEvent !== 'undefined' && window.isSecureContext
      }));
    };

    ws.onmessage = (ev) => {
      if (ev.data instanceof ArrayBuffer) {
        const dv = new DataView(ev.data);
        if (dv.byteLength >= 8 && dv.getUint8(0) === 0x02) {
          const low = dv.getUint16(2, true) / 65535;
          const high = dv.getUint16(4, true) / 65535;
          const dur = dv.getUint16(6, true);
          triggerGameRumble(low, high, dur);
        }
        return;
      }
      try {
        const msg = JSON.parse(ev.data);
        if (msg.type === 'welcome') {
          state.joined = true;
          state.token = msg.token || state.token;
          sessionStorage.setItem('nx2pad_token', state.token);
          if (Array.isArray(msg.customLayouts) && msg.customLayouts.length > 0) {
            state.serverLayouts = msg.customLayouts;
          }
          updatePlayerPill(msg.playerSlot || 0);
          document.getElementById('join-screen').classList.remove('active');
          document.getElementById('pad-screen').classList.add('active');
          loadCurrentControls();
          renderPad();
          sendMeta();
          // Send immediate neutral state on join/reconnect so no key is ever stuck
          sendStatePacket(false);
        } else if (msg.type === 'slot') {
          updatePlayerPill(msg.playerSlot || 0);
          if (msg.mode && msg.mode !== state.mode) {
            state.mode = msg.mode;
            document.getElementById('menu-mode').value = state.mode;
          }
        } else if (msg.type === 'apply_template') {
          if (msg.templateId) {
            state.templateId = msg.templateId;
            localStorage.setItem('nx2pad_template', state.templateId);
            ['select-template', 'menu-template', 'ed-tpl-switch'].forEach(id => {
              const el = document.getElementById(id); if (el) el.value = state.templateId;
            });
          }
          let appliedCustom = false;
          if (msg.controlsJSON) {
            try {
              const arr = JSON.parse(msg.controlsJSON);
              if (Array.isArray(arr) && arr.length > 0) {
                state.controls = state.leftHanded ? E.mirrorControls(arr) : arr;
                E.saveLayoutLocal(state.templateId, isPortrait(), arr, state.deviceClass);
                appliedCustom = true;
              }
            } catch (_) {}
          }
          if (!appliedCustom) loadCurrentControls();
          renderPad();
          const tplObj = E.TEMPLATES.find(t => t.id === state.templateId);
          showToast('Mac 已实时切换布局：' + (tplObj ? tplObj.name : state.templateId));
        } else if (msg.type === 'pong') {
          const rtt = Math.max(1, Math.round(performance.now() - (msg.t || 0)));
          state.rttMs = rtt;
          document.getElementById('rtt-label').textContent = `${rtt} ms`;
          document.getElementById('conn-dot').className = 'conn-dot ' + (rtt < 25 ? 'ok' : (rtt < 60 ? 'warn' : 'err'));
        } else if (msg.type === 'error' || msg.type === 'kicked') {
          state.userDisconnected = true;
          showJoinError(msg.message || '连接被拒绝');
          document.getElementById('pad-screen').classList.remove('active');
          document.getElementById('join-screen').classList.add('active');
          try { ws.close(); } catch (_) {}
        }
      } catch (_) {}
    };

    ws.onclose = () => {
      state.connected = false;
      state.buttons = 0; state.stickL = { x: 0, y: 0 }; state.stickR = { x: 0, y: 0 };
      state.activePointers.clear(); state.dpadPointers.clear();
      document.getElementById('conn-dot').className = 'conn-dot err';
      if (state.joined && !state.userDisconnected) {
        document.getElementById('reconn-overlay').classList.remove('hidden');
        const delay = Math.min(4000, 600 * Math.pow(1.4, state.reconnAttempt++));
        state.reconnTimer = setTimeout(connectWS, delay);
      }
    };
  }

  function sendMeta() {
    if (!state.ws || state.ws.readyState !== WebSocket.OPEN || !state.joined) return;
    const payload = {
      type: 'meta',
      name: state.name,
      mode: state.mode,
      platform: state.platform,
      templateId: state.templateId,
      hasGyro: typeof window.DeviceMotionEvent !== 'undefined' && window.isSecureContext,
      gyroActive: state.gyroListening && state.motionMode !== 'off'
    };
    if (navigator.getBattery) {
      navigator.getBattery().then(b => {
        payload.battery = Math.round(b.level * 100);
        try { state.ws.send(JSON.stringify(payload)); } catch (_) {}
      }).catch(() => { try { state.ws.send(JSON.stringify(payload)); } catch (_) {} });
    } else {
      try { state.ws.send(JSON.stringify(payload)); } catch (_) {}
    }
  }

  function syncLayoutToMac(controls) {
    if (!state.ws || state.ws.readyState !== WebSocket.OPEN) return;
    const layout = {
      id: `mobile_${state.templateId}_${isPortrait() ? 'p' : 'l'}`,
      name: `${state.name} 的布局 (${state.templateId})`,
      baseTemplate: state.templateId,
      orientation: isPortrait() ? 'portrait' : 'landscape',
      theme: state.theme,
      stickSensitivity: state.stickSens,
      stickDeadzone: state.stickDead,
      gyroSensitivity: state.gyroSens,
      hapticEnabled: state.hapticOn,
      leftHanded: state.leftHanded,
      controlsJSON: JSON.stringify(controls),
      updatedAt: new Date().toISOString()
    };
    try { state.ws.send(JSON.stringify({ type: 'save_layout', layout })); } catch (_) {}
  }

  function updatePlayerPill(slot) {
    state.playerSlot = slot;
    const pill = document.getElementById('player-pill');
    pill.textContent = 'P' + (slot + 1);
    pill.className = 'player-pill p' + Math.min(8, slot + 1);
  }

  function showJoinError(msg) {
    const box = document.getElementById('join-error');
    box.textContent = msg;
    box.classList.remove('hidden');
  }

  // Bulletproof tap binder for iOS Safari HUD & modal buttons (works reliably even with slight thumb movement)
  function bindTap(elOrId, handler) {
    const el = typeof elOrId === 'string' ? document.getElementById(elOrId) : elOrId;
    if (!el) return;
    let downPt = null;
    let lastFired = 0;
    const fire = (e) => {
      const now = performance.now();
      if (now - lastFired < 320) return;
      lastFired = now;
      if (e) e.stopPropagation();
      handler(e);
    };
    el.addEventListener('pointerdown', (e) => {
      e.stopPropagation();
      downPt = { id: e.pointerId, x: e.clientX, y: e.clientY };
    });
    el.addEventListener('pointerup', (e) => {
      if (!downPt || downPt.id !== e.pointerId) return;
      const dist = Math.hypot(e.clientX - downPt.x, e.clientY - downPt.y);
      downPt = null;
      if (dist <= 22) {
        e.preventDefault();
        fire(e);
      }
    });
    el.addEventListener('pointercancel', () => { downPt = null; });
    el.addEventListener('click', (e) => fire(e));
  }

  function toggleImmersive(showTipIfIOS) {
    state.immersiveMode = !state.immersiveMode;
    document.getElementById('hud-bar').classList.toggle('hidden', state.immersiveMode);
    document.getElementById('btn-hud-restore').classList.toggle('hidden', !state.immersiveMode);
    if (state.immersiveMode && showTipIfIOS && DEV.isIPhone && !window.navigator.standalone && !sessionStorage.getItem('nx2pad_full_tip_seen')) {
      sessionStorage.setItem('nx2pad_full_tip_seen', '1');
      document.getElementById('full-modal').classList.remove('hidden');
    }
  }

  // ---- UI Event Wiring ----
  async function init() {
    applyTheme();
    populateTemplates();
    const devChip = document.getElementById('device-chip');
    if (devChip) devChip.textContent = state.deviceClass === 'tablet' ? '平板模式' : (state.deviceClass === 'desktop' ? '电脑模式' : '手机模式');
    const kbBtn = document.getElementById('btn-hud-kb');
    const kmBtn = document.getElementById('btn-hud-keymap');
    const chkKB = document.getElementById('chk-kb-enabled');
    if (desktopHub && (state.deviceClass === 'desktop' || state.deviceClass === 'tablet')) {
      if (kbBtn) {
        kbBtn.classList.remove('hidden');
        kbBtn.classList.toggle('active', desktopHub.isKeyboardEnabled());
        kbBtn.textContent = desktopHub.isKeyboardEnabled() ? '键盘开' : '键盘关';
      }
      if (kmBtn) kmBtn.classList.remove('hidden');
      if (chkKB) chkKB.checked = desktopHub.isKeyboardEnabled();
    }
    if (chkKB && desktopHub) {
      chkKB.addEventListener('change', (e) => {
        desktopHub.setKeyboardEnabled(e.target.checked);
        if (kbBtn) {
          kbBtn.classList.toggle('active', e.target.checked);
          kbBtn.textContent = e.target.checked ? '键盘开' : '键盘关';
        }
      });
    }
    if (kbBtn && desktopHub) {
      bindTap(kbBtn, () => {
        const next = !desktopHub.isKeyboardEnabled();
        desktopHub.setKeyboardEnabled(next);
        kbBtn.classList.toggle('active', next);
        kbBtn.textContent = next ? '键盘开' : '键盘关';
        if (chkKB) chkKB.checked = next;
        showToast(next ? '电脑键盘控制已开启' : '电脑键盘控制已关闭');
      });
    }
    if (kmBtn) {
      bindTap(kmBtn, () => document.getElementById('desktop-modal').classList.remove('hidden'));
    }
    document.getElementById('input-name').value = state.name;
    document.getElementById('input-pin').value = state.pin;
    document.getElementById('select-mode').value = state.mode;
    document.getElementById('menu-name').value = state.name;
    document.getElementById('menu-mode').value = state.mode;
    document.getElementById('menu-theme').value = state.theme;
    document.getElementById('motion-mode').value = state.motionMode;
    document.getElementById('range-gyro-sens').value = String(state.gyroSens);
    document.getElementById('val-gyro-sens').textContent = state.gyroSens.toFixed(1) + 'x';
    document.getElementById('range-gyro-dead').value = String(state.gyroDead);
    document.getElementById('val-gyro-dead').textContent = state.gyroDead.toFixed(2);
    document.getElementById('chk-gyro-invx').checked = state.gyroInvX;
    document.getElementById('chk-gyro-invy').checked = state.gyroInvY;
    document.getElementById('chk-shake-trigger').checked = state.shakeTrigger;
    document.getElementById('range-stick-sens').value = String(state.stickSens);
    document.getElementById('val-stick-sens').textContent = state.stickSens.toFixed(2) + 'x';
    document.getElementById('range-stick-dead').value = String(state.stickDead);
    document.getElementById('val-stick-dead').textContent = Math.round(state.stickDead * 100) + '%';
    document.getElementById('chk-haptic').checked = state.hapticOn;
    document.getElementById('chk-lefthand').checked = state.leftHanded;

    // Wire ALL interactive controls synchronously BEFORE async /api/info fetch
    document.getElementById('select-template').addEventListener('change', (e) => {
      const tpl = E.TEMPLATES.find(t => t.id === e.target.value);
      if (tpl) document.getElementById('select-mode').value = tpl.mode;
    });

    document.getElementById('btn-join').addEventListener('click', async () => {
      document.getElementById('join-error').classList.add('hidden');
      state.userDisconnected = false;
      state.name = document.getElementById('input-name').value.trim() || (isIOS ? 'iPhone' : 'Android');
      state.pin = document.getElementById('input-pin').value.trim();
      state.mode = document.getElementById('select-mode').value;
      state.templateId = document.getElementById('select-template').value;
      localStorage.setItem('nx2pad_name', state.name);
      localStorage.setItem('nx2pad_pin', state.pin);
      localStorage.setItem('nx2pad_mode', state.mode);
      localStorage.setItem('nx2pad_template', state.templateId);
      document.getElementById('menu-name').value = state.name;
      document.getElementById('menu-mode').value = state.mode;
      document.getElementById('menu-template').value = state.templateId;

      await requestWakeLock();
      if (window.isSecureContext && state.motionMode !== 'off') {
        await requestMotionPermission();
      }
      connectWS();
    });

    bindTap('btn-reconn-now', connectWS);
    bindTap('btn-hud-swap-left', swapLeftControls);
    bindTap('btn-hud-motion', () => document.getElementById('motion-modal').classList.remove('hidden'));
    bindTap('btn-hud-menu', () => document.getElementById('menu-modal').classList.remove('hidden'));
    bindTap('btn-hud-edit', () => editor.isActive() ? editor.exit(true) : editor.enter());
    bindTap('btn-hud-restore', () => toggleImmersive(false));
    bindTap('btn-hud-full', () => {
      const docEl = document.documentElement;
      const reqFS = docEl.requestFullscreen || docEl.webkitRequestFullscreen;
      const exitFS = document.exitFullscreen || document.webkitExitFullscreen;
      const isFS = !!(document.fullscreenElement || document.webkitFullscreenElement);
      if (reqFS && !DEV.isIPhone) {
        if (!isFS) {
          Promise.resolve(reqFS.call(docEl)).catch(() => toggleImmersive(false));
        } else if (exitFS) {
          Promise.resolve(exitFS.call(document)).catch(() => {});
        }
      } else {
        // iPhone Safari does not expose Fullscreen API -> collapse HUD + show Add-to-Home-Screen tip once
        toggleImmersive(true);
      }
    });

    document.querySelectorAll('.close-modal').forEach(btn => {
      bindTap(btn, () => document.getElementById(btn.dataset.close).classList.add('hidden'));
    });
    // Allow tapping dark backdrop outside modal card to dismiss
    ['menu-modal', 'motion-modal', 'full-modal', 'desktop-modal'].forEach(id => {
      const ov = document.getElementById(id);
      if (ov) ov.addEventListener('click', (e) => { if (e.target === ov) ov.classList.add('hidden'); });
    });

    document.getElementById('btn-enable-gyro').addEventListener('click', requestMotionPermission);
    document.getElementById('btn-calibrate-now').addEventListener('click', calibrateMotion);
    document.getElementById('motion-mode').addEventListener('change', (e) => {
      state.motionMode = e.target.value;
      localStorage.setItem('nx2pad_motion_mode', state.motionMode);
      updateMotionUI(state.gyroListening ? '六轴传感器运行中' : '体感未授权', state.gyroListening);
      sendMeta();
    });
    document.getElementById('range-gyro-sens').addEventListener('input', (e) => {
      state.gyroSens = parseFloat(e.target.value);
      localStorage.setItem('nx2pad_gyro_sens', String(state.gyroSens));
      document.getElementById('val-gyro-sens').textContent = state.gyroSens.toFixed(1) + 'x';
    });
    document.getElementById('range-gyro-dead').addEventListener('input', (e) => {
      state.gyroDead = parseFloat(e.target.value);
      localStorage.setItem('nx2pad_gyro_dead', String(state.gyroDead));
      document.getElementById('val-gyro-dead').textContent = state.gyroDead.toFixed(2);
    });
    document.getElementById('chk-gyro-invx').addEventListener('change', (e) => { state.gyroInvX = e.target.checked; localStorage.setItem('nx2pad_gyro_invx', state.gyroInvX ? '1' : '0'); });
    document.getElementById('chk-gyro-invy').addEventListener('change', (e) => { state.gyroInvY = e.target.checked; localStorage.setItem('nx2pad_gyro_invy', state.gyroInvY ? '1' : '0'); });
    document.getElementById('chk-shake-trigger').addEventListener('change', (e) => { state.shakeTrigger = e.target.checked; localStorage.setItem('nx2pad_shake', state.shakeTrigger ? '1' : '0'); });

    document.getElementById('menu-name').addEventListener('change', (e) => { state.name = e.target.value.trim() || state.name; localStorage.setItem('nx2pad_name', state.name); sendMeta(); });
    document.getElementById('menu-mode').addEventListener('change', (e) => { state.mode = e.target.value; localStorage.setItem('nx2pad_mode', state.mode); sendMeta(); });
    document.getElementById('menu-template').addEventListener('change', (e) => {
      state.templateId = e.target.value; localStorage.setItem('nx2pad_template', state.templateId);
      const edSel = document.getElementById('ed-tpl-switch'); if (edSel) edSel.value = state.templateId;
      loadCurrentControls(); renderPad(); sendMeta();
      showToast('已切换模板 ✓');
    });
    document.getElementById('menu-theme').addEventListener('change', (e) => { state.theme = e.target.value; localStorage.setItem('nx2pad_theme', state.theme); applyTheme(); });
    document.getElementById('range-stick-sens').addEventListener('input', (e) => {
      state.stickSens = parseFloat(e.target.value); localStorage.setItem('nx2pad_stick_sens', String(state.stickSens));
      document.getElementById('val-stick-sens').textContent = state.stickSens.toFixed(2) + 'x';
    });
    document.getElementById('range-stick-dead').addEventListener('input', (e) => {
      state.stickDead = parseFloat(e.target.value); localStorage.setItem('nx2pad_stick_dead', String(state.stickDead));
      document.getElementById('val-stick-dead').textContent = Math.round(state.stickDead * 100) + '%';
    });
    document.getElementById('chk-haptic').addEventListener('change', (e) => { state.hapticOn = e.target.checked; localStorage.setItem('nx2pad_haptic', state.hapticOn ? '1' : '0'); });
    document.getElementById('chk-lefthand').addEventListener('change', (e) => {
      state.leftHanded = e.target.checked; localStorage.setItem('nx2pad_lefthand', state.leftHanded ? '1' : '0');
      loadCurrentControls(); renderPad();
    });
    bindTap('btn-open-editor', () => {
      document.getElementById('menu-modal').classList.add('hidden');
      editor.enter();
    });
    bindTap('btn-disconnect', () => {
      state.userDisconnected = true; state.joined = false;
      document.getElementById('menu-modal').classList.add('hidden');
      document.getElementById('pad-screen').classList.remove('active');
      document.getElementById('join-screen').classList.add('active');
      if (state.ws) { try { state.ws.close(); } catch (_) {} }
    });

    // Only switch layout when portrait/landscape actually changes (never wipe live edits on Safari toolbar resize!)
    const handleViewportChange = () => {
      if (!state.joined) return;
      const nowPortrait = isPortrait();
      if (state.lastPortrait !== null && nowPortrait !== state.lastPortrait && !editor.isActive()) {
        loadCurrentControls();
      }
      renderPad();
    };
    window.addEventListener('resize', handleViewportChange);
    window.addEventListener('orientationchange', () => setTimeout(handleViewportChange, 140));

    // Comprehensive iOS Safari anti-zoom locks (double-tap zoom + pinch zoom)
    let lastTouchEndAt = 0;
    document.getElementById('pad-screen').addEventListener('touchend', (e) => {
      const t = e.target;
      if (t && t.closest && t.closest('input, select, textarea, button, a')) return;
      const now = performance.now();
      if (now - lastTouchEndAt < 380) e.preventDefault();
      lastTouchEndAt = now;
    }, { passive: false });
    document.addEventListener('dblclick', (e) => {
      if (state.joined) e.preventDefault();
    }, { passive: false });
    ['gesturestart', 'gesturechange', 'gestureend'].forEach(ev => {
      document.addEventListener(ev, (e) => e.preventDefault(), { passive: false });
    });

    // Fetch server room info & cached custom layouts
    try {
      const res = await fetch('/api/info');
      const info = await res.json();
      state.serverInfo = info;
      if (info.customLayoutsRaw) {
        try {
          const parsedLayouts = JSON.parse(info.customLayoutsRaw);
          if (Array.isArray(parsedLayouts)) state.serverLayouts = parsedLayouts;
        } catch (_) {}
      }
      if (!info.requirePIN) document.getElementById('pin-field').classList.add('hidden');
      if (info.gameName) {
        document.getElementById('join-subtitle').textContent = `当前游戏：${info.gameName}`;
      }
      if (!localStorage.getItem('nx2pad_template') && info.defaultTemplateId) {
        state.templateId = info.defaultTemplateId;
        document.getElementById('select-template').value = state.templateId;
        document.getElementById('menu-template').value = state.templateId;
      }
      if (!localStorage.getItem('nx2pad_mode') && info.defaultMode) {
        state.mode = info.defaultMode;
        document.getElementById('select-mode').value = state.mode;
        document.getElementById('menu-mode').value = state.mode;
      }
      if (!window.isSecureContext && info.httpsAvailable && info.httpsPort) {
        document.getElementById('https-banner').classList.remove('hidden');
        document.getElementById('btn-switch-https').onclick = () => {
          location.href = `https://${location.hostname}:${info.httpsPort}/${state.pin ? '?pin=' + encodeURIComponent(state.pin) : ''}`;
        };
      }
    } catch (_) {}
  }

  init();
})();
"""###

    public static let manifest: String = ##"{"name":"NX2Apple 无线手柄","short_name":"NX2手柄","start_url":"/","display":"standalone","orientation":"any","background_color":"#0b0c10","theme_color":"#0b0c10"}"##
}
