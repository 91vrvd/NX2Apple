import Foundation

/// Offline-first mobile PWA HTML shell served directly by the Mac NX2Apple launcher.
package enum PhonePadWebHTML {
    package static let document: String = #"""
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
"""#
}
