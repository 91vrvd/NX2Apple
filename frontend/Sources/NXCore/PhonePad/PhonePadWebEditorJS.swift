import Foundation

/// 9 built-in controller layout presets (landscape + portrait aware) & visual drag-and-drop layout editor.
package enum PhonePadWebEditorJS {
    package static let script: String = #"""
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
"""#
}
