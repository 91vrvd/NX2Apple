import Foundation

/// Ultra-low-latency mobile client runtime:
/// - 44-byte binary WebSocket input packets with congestion coalescing & angular-velocity integration
/// - Multi-touch PointerEvent tracking for buttons, D-Pad & dual analog sticks (with deadzone & sensitivity)
/// - Cross-platform iOS Safari + Android Chrome 6-axis IMU engine (Switch frame transform, orientation rotation,
///   manual calibration/recenter, racing wheel steering, gyro aiming, shake gesture)
/// - WakeLock + iOS silent video keepawake fallback, 30s token-based seamless reconnect, HD rumble feedback
package enum PhonePadWebJS {
    package static let script: String = part1 + PhonePadWebJSRuntime.part2

    private static let part1: String = #"""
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

"""#
}
