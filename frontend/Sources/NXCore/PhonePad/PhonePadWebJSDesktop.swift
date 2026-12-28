import Foundation

/// Device-form detection (phone / tablet / desktop), desktop keyboard-to-controller mapping,
/// and Web Gamepad API passthrough for connecting physical controllers via another computer or tablet browser.
package enum PhonePadWebJSDesktop {
    package static let script: String = #"""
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
"""#
}
