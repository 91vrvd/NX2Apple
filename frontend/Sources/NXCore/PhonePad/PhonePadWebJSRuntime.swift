import Foundation

package enum PhonePadWebJSRuntime {
    package static let part2: String = #"""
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
"""#
}
