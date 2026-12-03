# assembly-ui

A standalone, zero-dependency **x86_64 / aarch64 UI framework** written in GNU assembly (`as` + `ld`), extracted from [Assembly-Calculator](https://github.com/DuttaAB-dev/Assembly-Calculator).

- **Zero libc / zero external libraries**: on Linux, communicates directly with the kernel (`syscall`), Wayland compositor sockets, and X11 UNIX domain sockets.
- **Architecture & OS Separation**: separated cleanly into `src/include/` (shared ABI/palette/widget definitions), `src/<arch>/core|gfx|widgets/` (OS-independent assembly), and `src/<arch>/<os>/` (OS-specific runtime, syscalls, and display backends; currently `linux/`, with placeholders for `windows/`, `macos/`, `android/`, and `ios/`).
- **Dual Linux Display Backends**: native Wayland (`wl_compositor`, `wl_shm` via `memfd_create` + `SCM_RIGHTS`, `xdg_wm_base`/`xdg_toplevel`, `wl_seat`, `wp_cursor_shape_manager_v1`) with automatic X11 fallback (`MIT-MAGIC-COOKIE-1`, `PutImage`, `SHAPE`, `_MOTIF_WM_HINTS`, `_NET_WM_MOVERESIZE`, glyph cursors) and `--x11` flag.
- **Resizable CSD Windows**: Libadwaita-inspired frameless client-side decorations, 16px rounded corners (ARGB8888 alpha masking on Wayland, ShapeRectangles on X11), interactive titlebar dragging, and edge/corner resize gestures with dynamic resize cursors.
- **Software 2D Rasterizer & Dual Typography**: `draw_rect`, fixed-point `blend_pixel`, 2x2 SSAA `draw_squircle`, proportional (`draw_string` / `font.bin`) + JetBrains-Mono-inspired monospace (`draw_string_mono` / `font_mono.bin`, linked on demand via `ui_font_mono.o`), and CSD `gfx_draw_headerbar`.
- **Reusable Modular Widgets** (`src/<arch>/widgets/*.s` + `src/include/ui_widgets.inc`): standalone object files inside `libassembly-ui.a` so projects only link the widgets they call (`ui_button.s`, `ui_textbox.s`, `ui_banner.s`, `ui_scrollbar.s`, `ui_toggle.s`, `ui_slider.s`, `ui_popover.s`).
- **Headless Frame Dumping**: built-in `--dump <file.ppm> [w] [h]` flag for CI verification.

For an interactive showcase of every widget and primitive, see [`Assembly-UI-Gallery`](https://github.com/DuttaAB-dev/Assembly-UI-Gallery).

## Layout

```text
assembly-ui/
├── assets/
│   ├── font.bin                  # Proportional 105-glyph multi-scale (16/32/48px) atlas
│   └── font_mono.bin             # Monospace 105-glyph (8x16/16x32/24x48px) atlas
├── scripts/
│   └── gen_mono_font.py          # Generates font_mono.bin
├── src/
│   ├── include/
│   │   ├── ui_defs.inc           # Shared geometry, palette, and ui_app_desc offsets
│   │   └── ui_widgets.inc        # Shared widget constants & struct offsets
│   ├── x86_64/
│   │   ├── core/
│   │   │   └── ui_core.s         # OS-independent runtime state, dispatch, hit-testing, utils
│   │   ├── gfx/
│   │   │   ├── ui_gfx.s          # 2D rasterizer, proportional typography, window/headerbar
│   │   │   └── ui_font_mono.s    # On-demand monospace font atlas & draw_string_mono
│   │   ├── widgets/              # Modular x86_64 widgets
│   │   │   ├── ui_button.s       # ui_button_pick_fill, ui_button_draw, ui_button_draw_pill
│   │   │   ├── ui_textbox.s      # ui_textbox_draw/click/handle_key + ui_keymap_translate
│   │   │   ├── ui_banner.s       # ui_banner_draw, ui_banner_hit
│   │   │   ├── ui_scrollbar.s    # ui_scrollbar_draw, ui_scrollbar_scrub_y, ui_scrollbar_hit
│   │   │   ├── ui_toggle.s       # ui_switch_draw, ui_checkbox_draw, ui_radio_draw
│   │   │   ├── ui_slider.s       # ui_slider_draw/scrub_x, ui_progressbar_draw
│   │   │   └── ui_popover.s      # ui_chip_draw, ui_badge_draw, ui_popover_draw/hit
│   │   ├── linux/                # Linux x86_64 backend
│   │   │   ├── linux_defs.inc    # Linux x86_64 syscall numbers
│   │   │   ├── ui_linux.s        # Linux entrypoint (ui_run), CLI, mmap, event loop
│   │   │   ├── ui_wayland.s      # Native Wayland wire protocol driver
│   │   │   └── ui_x11.s          # Native X11 wire protocol driver
│   │   ├── windows/              # Future Windows x86_64 backend
│   │   ├── macos/                # Future macOS x86_64 backend
│   │   ├── android/              # Future Android x86_64 backend
│   │   └── ios/                  # Future iOS simulator x86_64 backend
│   └── aarch64/
│       ├── core/
│       │   └── ui_core.s         # OS-independent ARMv8 core state, dispatch, hit-testing, utils
│       ├── gfx/
│       │   ├── ui_gfx.s          # ARMv8 2D rasterizer, proportional typography, window/headerbar
│       │   └── ui_font_mono.s    # On-demand monospace font atlas & draw_string_mono
│       ├── widgets/              # Modular ARMv8 widgets (feature parity with x86_64)
│       ├── linux/                # Linux ARMv8 backend
│       │   ├── linux_defs.inc    # Linux AArch64 syscall numbers
│       │   ├── ui_linux.s        # Linux entrypoint (ui_run), CLI, mmap, event loop
│       │   ├── ui_wayland.s      # Native Wayland wire protocol driver
│       │   └── ui_x11.s          # Native X11 wire protocol driver
│       ├── windows/              # Future Windows ARM64 backend
│       ├── macos/                # Future macOS Apple Silicon backend
│       ├── android/              # Future Android ARM64 backend
│       └── ios/                  # Future iOS ARM64 backend
└── Makefile
```

## Build & Use in Your Project

```bash
make lib                          # Produces build/x86_64/linux/libassembly-ui.a and ./libassembly-ui.a
make ARCH=aarch64 OS=linux lib    # Cross-build Linux ARMv8 static archive
```

In your assembly application:

```asm
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"        # Optional: when using widgets/*.s
.include "src/x86_64/linux/linux_defs.inc"   # Optional: when making direct Linux syscalls
```

Assemble with `-I /path/to/assembly-ui` and link against `libassembly-ui.a`:

```bash
as -I ../assembly-ui app.s -o app.o
ld app.o ../assembly-ui/build/x86_64/linux/libassembly-ui.a -o app
```

Because `libassembly-ui.a` is a static archive of separate object modules, unreferenced fonts (`ui_font_mono.o`) and unreferenced widgets (`widgets/*.o`) are omitted automatically from your final binary.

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
