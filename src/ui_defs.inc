# ==============================================================================
# assembly-ui: Shared Constants & Struct Offsets (src/ui_defs.inc)
# Pure x86_64 GNU Assembly (zero libc, direct Linux syscalls)
# ==============================================================================

# Window & Framebuffer Geometry Defaults
.equ UI_MAX_WIN_W,    3840
.equ UI_MAX_WIN_H,    2160
.equ UI_MAX_FB_SIZE,  UI_MAX_WIN_W * UI_MAX_WIN_H * 4
.equ UI_DEF_WIN_W,    480
.equ UI_DEF_WIN_H,    640
.equ UI_DEF_MIN_W,    320
.equ UI_DEF_MIN_H,    320

# Linux x86_64 Syscall Numbers
.equ SYS_READ,         0
.equ SYS_WRITE,        1
.equ SYS_OPEN,         2
.equ SYS_CLOSE,        3
.equ SYS_POLL,         7
.equ SYS_MMAP,         9
.equ SYS_SOCKET,       41
.equ SYS_CONNECT,      42
.equ SYS_SENDMSG,      46
.equ SYS_RECVMSG,      47
.equ SYS_EXIT,         60
.equ SYS_FTRUNCATE,    77
.equ SYS_MEMFD_CREATE, 319

# ui_app_desc struct offsets
.equ APP_DESC_TITLE,      0
.equ APP_DESC_APP_ID,     8
.equ APP_DESC_INIT_W,     16
.equ APP_DESC_INIT_H,     20
.equ APP_DESC_MIN_W,      24
.equ APP_DESC_MIN_H,      28
.equ APP_DESC_MAX_W,      32
.equ APP_DESC_MAX_H,      36
.equ APP_DESC_ON_INIT,    40
.equ APP_DESC_ON_RENDER,  48
.equ APP_DESC_ON_MOTION,  56
.equ APP_DESC_ON_BPRESS,  64
.equ APP_DESC_ON_BREL,    72
.equ APP_DESC_ON_KEY,     80
.equ APP_DESC_ON_RESIZE,  88

# Libadwaita Dark Theme Palette (0x00RRGGBB)
.equ COL_BG,           0x242424
.equ COL_HEADER,       0x242424
.equ COL_SEP,          0x303030
.equ COL_WIN_BORDER,   0x383838
.equ COL_CARD_BG,      0x1E1E1E
.equ COL_CARD_BORDER,  0x333333
.equ COL_TEXT_PRI,     0xFFFFFF
.equ COL_TEXT_SEC,     0x8E8E93
.equ COL_BTN_IDLE,     0x323232
.equ COL_BTN_HOVER,    0x3D3D3D
.equ COL_BTN_ACTIVE,   0x282828
.equ COL_BTN_BORDER,   0x3E3E3E
.equ COL_ACCENT,       0x3584E4
.equ COL_ACC_HOV,      0x4790E8
.equ COL_ACC_ACT,      0x1C71D8
.equ COL_DEST,         0xE01B24
.equ COL_DEST_HOV,     0xE63840
.equ COL_DEST_ACT,     0xC01C28
.equ COL_AMBER,        0xED9A1E
.equ COL_POPOVER_BG,   0x2A2A2A
.equ COL_POPOVER_BRD,  0x444444
.equ COL_POPOVER_HOV,  0x383838

# Headerbar hit-test return codes
.equ HB_HIT_NONE,      0
.equ HB_HIT_MENU,      1
.equ HB_HIT_CLOSE,     2
.equ HB_HIT_DRAG,      3
