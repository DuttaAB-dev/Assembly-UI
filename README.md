# assembly-ui

A standalone, zero-dependency **x86_64 Linux UI framework** written entirely in GNU assembly (`as` + `ld`), extracted from [Assembly-Calculator](https://github.com/DuttaAB-dev/Assembly-Calculator).

- **Zero libc / zero external libraries**: communicates directly with the Linux kernel (`syscall`), Wayland compositor sockets, and X11 UNIX domain sockets.
- **Dual Display Backends**: native Wayland (`wl_compositor`, `wl_shm` via `memfd_create` + `SCM_RIGHTS`, `xdg_wm_base`/`xdg_toplevel`, `wl_seat`, `wp_cursor_shape_manager_v1`) with automatic X11 fallback (`MIT-MAGIC-COOKIE-1`, `PutImage`, `SHAPE`, `_MOTIF_WM_HINTS`, `_NET_WM_MOVERESIZE`, glyph cursors) and `--x11` flag.
- **Resizable CSD Windows**: Libadwaita-inspired frameless client-side decorations, 16px rounded corners (ARGB8888 alpha masking on Wayland, ShapeRectangles on X11), interactive titlebar dragging, and edge/corner resize gestures with dynamic resize cursors.
- **Software 2D Rasterizer**: `draw_rect`, fixed-point `blend_pixel`, 2x2 SSAA `draw_squircle`, antialiased 16x32 typography (`draw_glyph`, `draw_string`), and reusable headerbar/button widgets.
- **Headless Frame Dumping**: built-in `--dump <file.ppm> [w] [h]` flag for CI verification.

## Layout

```text
assembly-ui/
├── assets/
│   └── font.bin          # Embedded 105-glyph multi-scale (16/32/48px) antialiased atlas
├── examples/
│   └── demo_app.s        # Interactive component gallery demo with sample code drawer
├── src/
│   ├── ui_defs.inc       # Shared syscalls, palette, and ui_app_desc offsets
│   ├── ui_core.s         # Entry runtime, CLI flags, event loop, hit-testing
│   ├── ui_gfx.s          # 2D rasterizer, typography, and widgets
│   ├── ui_wayland.s      # Native Wayland wire protocol driver
│   └── ui_x11.s          # Native X11 wire protocol driver
└── Makefile
```

## Build & Run

```bash
make
./demo              # Native Wayland (auto-falls back to X11 if unavailable)
./demo --x11        # Force X11 backend
./demo --dump out.ppm
```

## Application ABI (`ui_app_desc`)

Applications pass `%rdi = %rsp` and `%rsi = &app_desc` to `ui_run`:

| Offset | Field | Description |
|---|---|---|
| `0` | `title_ptr` | Null-terminated window title |
| `8` | `app_id_ptr` | Null-terminated Wayland `app_id` |
| `16` | `init_w`, `init_h` | Initial window size (2x `long`) |
| `24` | `min_w`, `min_h` | Minimum resize bounds (2x `long`) |
| `32` | `max_w`, `max_h` | Maximum resize bounds (2x `long`, 0 = 3840x2160) |
| `40` | `on_init` | `void (*)(void)` (optional) |
| `48` | `on_render` | `void (*)(void)` |
| `56` | `on_motion` | `void (*)(int x, int y)` (optional; `(-1,-1)` on leave) |
| `64` | `on_bpress` | `void (*)(int x, int y)` (optional) |
| `72` | `on_brelease` | `void (*)(int x, int y)` (optional) |
| `80` | `on_key` | `void (*)(int x11_keycode, int shift)` (optional) |
| `88` | `on_resize` | `void (*)(int w, int h)` (optional) |
