# Wireless Phone / Tablet / Desktop Gamepad Engine

The wireless gamepad transport (`dm/host/pad_phone_apple.{h,c}`) and third-party Bluetooth `Joy-Con (L)` compatibility fix (`dm/host/pad_jc1_mac.h`) are now built directly into `patches/series` and synced into `engine/` automatically by `python3 tools/engine.py sync`.

No manual patching is required.

This folder keeps the standalone loopback C integration test (`t_pad_phone.c`).
