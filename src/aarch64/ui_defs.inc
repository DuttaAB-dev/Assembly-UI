// ==============================================================================
// assembly-ui: Shared Constants & Struct Offsets (src/aarch64/ui_defs.inc)
// Pure ARMv8 (AArch64) GNU Assembly (zero libc, direct Linux syscalls)
// ==============================================================================

// Window & Framebuffer Geometry Defaults
.equ UI_MAX_WIN_W,    3840
.equ UI_MAX_WIN_H,    2160
.equ UI_MAX_FB_SIZE,  UI_MAX_WIN_W * UI_MAX_WIN_H * 4
.equ UI_DEF_WIN_W,    480
.equ UI_DEF_WIN_H,    640
.equ UI_DEF_MIN_W,    320
.equ UI_DEF_MIN_H,    320

// Linux AArch64 Syscall Numbers (asm-generic/unistd.h)
.equ SYS_FTRUNCATE,    46
.equ SYS_OPENAT,       56
.equ SYS_CLOSE,        57
.equ SYS_READ,         63
.equ SYS_WRITE,        64
.equ SYS_PPOLL,        73
.equ SYS_EXIT,         93
.equ SYS_SOCKET,       198
.equ SYS_CONNECT,      203
.equ SYS_SENDMSG,      211
.equ SYS_RECVMSG,      212
.equ SYS_MMAP,         222
.equ SYS_MEMFD_CREATE, 279

.equ AT_FDCWD,         -100

// ui_app_desc struct offsets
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

// Libadwaita Dark Theme Palette (0x00RRGGBB)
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

// Headerbar hit-test return codes
.equ HB_HIT_NONE,      0
.equ HB_HIT_MENU,      1
.equ HB_HIT_CLOSE,     2
.equ HB_HIT_DRAG,      3
