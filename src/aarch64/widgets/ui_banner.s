// ==============================================================================
// assembly-ui Widget: Notification Banner (src/aarch64/widgets/ui_banner.s)
// Pure ARMv8 (AArch64) GNU Assembly
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_banner_draw, ui_banner_hit

.extern draw_squircle, draw_rect, draw_string, draw_close_icon, gfx_draw_button

.section .rodata
.align 2
ubn_bgs:
    .word COL_BAN_INFO_BG, COL_BAN_OK_BG, COL_BAN_WARN_BG, COL_BAN_ERR_BG
ubn_accents:
    .word COL_ACCENT, COL_GREEN, COL_AMBER, COL_DEST

.section .text

// ------------------------------------------------------------------------------
// ui_banner_draw(x0=&UI_BANNER)
// ------------------------------------------------------------------------------
ui_banner_draw:
    ldr  w1, [x0, #BN_VISIBLE]
    cbnz w1, 1f
    ret
1:
    stp  x29, x30, [sp, #-64]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]

    mov  x19, x0

    ldr  w8, [x19, #BN_KIND]
    and  w8, w8, #3
    adrp x9, ubn_bgs
    add  x9, x9, :lo12:ubn_bgs
    ldr  w4, [x9, w8, uxtw #2]
    adrp x9, ubn_accents
    add  x9, x9, :lo12:ubn_accents
    ldr  w24, [x9, w8, uxtw #2]              // accent

    ldr  w20, [x19, #BN_X]
    ldr  w21, [x19, #BN_Y]
    ldr  w22, [x19, #BN_W]
    ldr  w23, [x19, #BN_H]

    // Tinted banner background
    mov  w0, w20
    mov  w1, w21
    mov  w2, w22
    mov  w3, w23
    mov  w5, w24
    mov  w6, #8
    bl   draw_squircle

    // Left 4px severity stripe
    add  w0, w20, #4
    add  w1, w21, #7
    mov  w2, #4
    sub  w3, w23, #14
    cmp  w3, #4
    b.ge 2f
    mov  w3, #4
2:  mov  w4, w24
    bl   draw_rect

    // Message string
    ldr  x2, [x19, #BN_MSG]
    cbz  x2, .ubn_act
    add  w0, w20, #18
    sub  w1, w23, #16
    lsr  w1, w1, #1
    add  w1, w1, w21
    ldr  w3, =COL_TEXT_PRI
    mov  w4, #1
    bl   draw_string

.ubn_act:
    ldr  x4, [x19, #BN_ACT_LBL]
    cbz  x4, .ubn_dismiss

    ldr  w5, =COL_BTN_IDLE
    ldr  w8, [x19, #BN_HOVER_MASK]
    tst  w8, #1
    b.eq 3f
    ldr  w5, =COL_BTN_HOVER
3:
    add  w0, w20, w22
    sub  w0, w0, #82
    ldr  w8, [x19, #BN_DISMISSIBLE]
    cbz  w8, 4f
    sub  w0, w0, #32
4:
    sub  w1, w23, #28
    lsr  w1, w1, #1
    add  w1, w1, w21
    mov  w2, #74
    mov  w3, #28
    mov  w6, w24
    mov  w7, #1
    bl   gfx_draw_button

.ubn_dismiss:
    ldr  w8, [x19, #BN_DISMISSIBLE]
    cbz  w8, .ubn_done

    ldr  w4, =COL_BTN_IDLE
    ldr  w8, [x19, #BN_HOVER_MASK]
    tst  w8, #2
    b.eq 5f
    ldr  w4, =COL_DEST
5:
    add  w0, w20, w22
    sub  w0, w0, #34
    sub  w1, w23, #28
    lsr  w1, w1, #1
    add  w1, w1, w21
    mov  w2, #28
    mov  w3, #28
    ldr  w5, =COL_BTN_BORDER
    mov  w6, #7
    bl   draw_squircle

    add  w0, w20, w22
    sub  w0, w0, #20
    lsr  w1, w23, #1
    add  w1, w1, w21
    bl   draw_close_icon

.ubn_done:
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// ui_banner_hit(x0=&UI_BANNER, w1=mx, w2=my) -> w0
// Returns: 0=none, 1=action, 2=dismiss
// ------------------------------------------------------------------------------
ui_banner_hit:
    ldr  w3, [x0, #BN_VISIBLE]
    cbz  w3, .ubnh_none

    ldr  w3, [x0, #BN_H]
    sub  w3, w3, #28
    lsr  w3, w3, #1
    ldr  w4, [x0, #BN_Y]
    add  w3, w3, w4
    cmp  w2, w3
    b.lt .ubnh_none
    add  w3, w3, #28
    cmp  w2, w3
    b.ge .ubnh_none

    ldr  w3, [x0, #BN_DISMISSIBLE]
    cbz  w3, 1f
    ldr  w4, [x0, #BN_X]
    ldr  w5, [x0, #BN_W]
    add  w4, w4, w5
    sub  w4, w4, #34
    cmp  w1, w4
    b.lt 1f
    add  w4, w4, #28
    cmp  w1, w4
    b.ge 1f
    mov  w0, #2
    ret

1:  ldr  x3, [x0, #BN_ACT_LBL]
    cbz  x3, .ubnh_none
    ldr  w4, [x0, #BN_X]
    ldr  w5, [x0, #BN_W]
    add  w4, w4, w5
    sub  w4, w4, #82
    ldr  w3, [x0, #BN_DISMISSIBLE]
    cbz  w3, 2f
    sub  w4, w4, #32
2:  cmp  w1, w4
    b.lt .ubnh_none
    add  w4, w4, #74
    cmp  w1, w4
    b.ge .ubnh_none
    mov  w0, #1
    ret

.ubnh_none:
    mov  w0, #0
    ret
