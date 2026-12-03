// ==============================================================================
// assembly-ui Widget: Vertical Scrollbar (src/aarch64/widgets/ui_scrollbar.s)
// Pure ARMv8 (AArch64) GNU Assembly
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_scrollbar_draw, ui_scrollbar_scrub_y, ui_scrollbar_hit

.extern draw_squircle

.section .text

// Internal helper: ui_sb_calc_thumb(x0=&sb) -> w0=thumb_h, w1=thumb_y, w2=max_off
ui_sb_calc_thumb:
    ldr  w3, [x0, #SB_H]
    ldr  w4, [x0, #SB_TOTAL]
    ldr  w5, [x0, #SB_VISIBLE]
    sub  w2, w4, w5
    cmp  w2, #0
    b.gt 1f
    mov  w2, #0
    mov  w0, w3
    ldr  w1, [x0, #SB_Y]
    ret
1:
    mul  w6, w3, w5
    udiv w6, w6, w4
    cmp  w6, #20
    b.ge 2f
    mov  w6, #20
2:  cmp  w6, w3
    b.le 3f
    mov  w6, w3
3:
    sub  w7, w3, w6                          // travel = h - thumb_h
    ldr  w8, [x0, #SB_OFFSET]
    mul  w7, w7, w8
    udiv w7, w7, w2
    ldr  w8, [x0, #SB_Y]
    add  w1, w7, w8                          // thumb_y
    mov  w0, w6                              // thumb_h
    ret

// ------------------------------------------------------------------------------
// ui_scrollbar_draw(x0=&UI_SCROLLBAR)
// ------------------------------------------------------------------------------
ui_scrollbar_draw:
    stp  x29, x30, [sp, #-48]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  x19, x0
    ldr  w2, [x19, #SB_W]
    lsr  w20, w2, #1                         // radius = w / 2

    ldr  w0, [x19, #SB_X]
    ldr  w1, [x19, #SB_Y]
    ldr  w3, [x19, #SB_H]
    ldr  w4, =COL_BG
    ldr  w5, =COL_SEP
    mov  w6, w20
    bl   draw_squircle

    mov  x0, x19
    bl   ui_sb_calc_thumb
    mov  w21, w0                             // thumb_h
    mov  w22, w1                             // thumb_y

    ldr  w4, =COL_TEXT_SEC
    ldr  w8, [x19, #SB_ACTIVE]
    cbz  w8, 1f
    ldr  w4, =COL_ACCENT
1:
    ldr  w0, [x19, #SB_X]
    mov  w1, w22
    ldr  w2, [x19, #SB_W]
    mov  w3, w21
    mov  w5, w4
    mov  w6, w20
    bl   draw_squircle

    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #48
    ret

// ------------------------------------------------------------------------------
// ui_scrollbar_scrub_y(x0=&UI_SCROLLBAR, w1=mouse_y) -> w0=new_offset
// ------------------------------------------------------------------------------
ui_scrollbar_scrub_y:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]

    mov  x19, x0
    mov  w20, w1
    bl   ui_sb_calc_thumb                    // w0=thumb_h, w2=max_off

    cmp  w2, #0
    b.gt 1f
    str  wzr, [x19, #SB_OFFSET]
    mov  w0, #0
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

1:
    lsr  w3, w0, #1                          // thumb_h / 2
    ldr  w4, [x19, #SB_H]
    sub  w4, w4, w0                          // travel = h - thumb_h
    cmp  w4, #0
    b.gt 2f
    str  wzr, [x19, #SB_OFFSET]
    mov  w0, #0
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

2:
    ldr  w5, [x19, #SB_Y]
    sub  w5, w20, w5
    sub  w5, w5, w3
    cmp  w5, #0
    b.ge 3f
    mov  w5, #0
3:  cmp  w5, w4
    b.le 4f
    mov  w5, w4
4:
    mul  w0, w5, w2
    lsr  w3, w4, #1
    add  w0, w0, w3
    udiv w0, w0, w4
    cmp  w0, w2
    b.le 5f
    mov  w0, w2
5:  str  w0, [x19, #SB_OFFSET]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

// ------------------------------------------------------------------------------
// ui_scrollbar_hit(x0=&UI_SCROLLBAR, w1=mx, w2=my) -> w0 (0/1)
// ------------------------------------------------------------------------------
ui_scrollbar_hit:
    ldr  w3, [x0, #SB_X]
    sub  w3, w3, #4
    cmp  w1, w3
    b.lt 1f
    ldr  w4, [x0, #SB_W]
    add  w3, w3, w4
    add  w3, w3, #8
    cmp  w1, w3
    b.ge 1f
    ldr  w3, [x0, #SB_Y]
    cmp  w2, w3
    b.lt 1f
    ldr  w4, [x0, #SB_H]
    add  w3, w3, w4
    cmp  w2, w3
    b.ge 1f
    mov  w0, #1
    ret
1:  mov  w0, #0
    ret
