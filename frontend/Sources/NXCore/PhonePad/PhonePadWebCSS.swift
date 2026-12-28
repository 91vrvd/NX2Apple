import Foundation

/// Responsive, Dark Glass mobile CSS with multi-theme support, safe-area inset handling,
/// anti-scroll / anti-zoom locking, and tactile touch feedback.
package enum PhonePadWebCSS {
    package static let stylesheet: String = #"""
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
"""#
}
