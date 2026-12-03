/* ==============================================================================
 * assembly-ui: Widget Constants & Struct Offsets (src/include/ui_widgets.inc)
 * Include alongside src/include/ui_defs.inc when using widgets/*.s modules.
 * Architecture- and OS-independent definitions (x86_64 & AArch64 compatible)
 * ============================================================================== */

/* Notification Banner severity kinds */
.equ UI_BANNER_INFO,       0
.equ UI_BANNER_SUCCESS,    1
.equ UI_BANNER_WARNING,    2
.equ UI_BANNER_ERROR,      3

/* Extended Adwaita UI palette tokens (0x00RRGGBB) */
.equ COL_GREEN,            0x2EC27E
.equ COL_GREEN_HOV,        0x3FD691
.equ COL_GREEN_ACT,        0x26A269
.equ COL_SEL_BG,           0x2E3B4E
.equ COL_CODE_BG,          0x161616
.equ COL_BAN_INFO_BG,      0x1D2E42
.equ COL_BAN_OK_BG,        0x1A3327
.equ COL_BAN_WARN_BG,      0x382A16
.equ COL_BAN_ERR_BG,       0x3B1A1F

/* UI_TEXTBOX struct offsets (64 bytes) */
.equ TB_X,                 0
.equ TB_Y,                 4
.equ TB_W,                 8
.equ TB_H,                 12
.equ TB_BUF,               16    /* .quad ptr to mutable ASCII buffer */
.equ TB_PH,                24    /* .quad ptr to placeholder string (or 0) */
.equ TB_CAP,               32    /* .long max char capacity */
.equ TB_LEN,               36    /* .long current byte length */
.equ TB_FOCUSED,           40    /* .long 0/1 */
.equ TB_MASKED,            44    /* .long 0/1 (password mask '*') */
.equ TB_FLAGS,             48    /* .long bit0=error, bit1=clear_btn, bit2=readonly */
.equ TB_HOVER_CLR,         52    /* .long 0/1 (inline clear button hovered) */
.equ UI_TEXTBOX_SIZE,      64

.equ TB_FLAG_ERROR,        1
.equ TB_FLAG_CLEAR,        2
.equ TB_FLAG_READONLY,     4

/* UI_BANNER struct offsets (48 bytes) */
.equ BN_X,                 0
.equ BN_Y,                 4
.equ BN_W,                 8
.equ BN_H,                 12
.equ BN_MSG,               16    /* .quad ptr to null-terminated message */
.equ BN_ACT_LBL,           24    /* .quad ptr to action button label (or 0) */
.equ BN_KIND,              32    /* .long UI_BANNER_* (0..3) */
.equ BN_VISIBLE,           36    /* .long 0/1 */
.equ BN_DISMISSIBLE,       40    /* .long 0/1 */
.equ BN_HOVER_MASK,        44    /* .long bit0=action hover, bit1=dismiss hover */
.equ UI_BANNER_SIZE,       48

/* UI_SCROLLBAR struct offsets (32 bytes) */
.equ SB_X,                 0
.equ SB_Y,                 4
.equ SB_W,                 8
.equ SB_H,                 12
.equ SB_TOTAL,             16    /* .long total item count */
.equ SB_VISIBLE,           20    /* .long visible item count */
.equ SB_OFFSET,            24    /* .long current top offset */
.equ SB_ACTIVE,            28    /* .long 0/1 (hovered or dragging) */
.equ UI_SCROLLBAR_SIZE,    32

/* UI_SLIDER struct offsets (32 bytes) */
.equ SL_X,                 0
.equ SL_Y,                 4
.equ SL_W,                 8
.equ SL_H,                 12
.equ SL_VAL,               16    /* .long 0..SL_MAX */
.equ SL_MAX,               20    /* .long maximum value */
.equ SL_COLOR,             24    /* .long accent color (0 -> COL_ACCENT) */
.equ SL_DRAGGING,          28    /* .long 0/1 */
.equ UI_SLIDER_SIZE,       32

/* UI_POPOVER struct offsets (48 bytes) */
.equ PO_X,                 0
.equ PO_Y,                 4
.equ PO_W,                 8
.equ PO_COUNT,             12    /* .long item count */
.equ PO_ITEMS,             16    /* .quad ptr to table of .quad string pointers */
.equ PO_SEL,               24    /* .long selected index (-1 = none) */
.equ PO_HOVER,             28    /* .long hovered index (-1 = none) */
.equ PO_OPEN,              32    /* .long 0/1 */
.equ PO_DANGER_IDX,        36    /* .long item index tinted red (-1 = none) */
.equ UI_POPOVER_SIZE,      48
