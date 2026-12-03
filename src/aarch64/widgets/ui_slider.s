// ==============================================================================
// assembly-ui Widget: Sliders & Progress Bars (src/aarch64/widgets/ui_slider.s)
// Pure ARMv8 (AArch64) GNU Assembly
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_slider_draw, ui_slider_scrub_x, ui_progressbar_draw

.extern draw_squircle

.section .text

// ------------------------------------------------------------------------------
// ui_slider_draw(x0=&UI_SLIDER)
// ------------------------------------------------------------------------------
ui_slider_draw:
    stp  x29, x30, [sp, #-64]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    str  x23, [sp, #48]

    mov  x19, x0
    ldr  w20, [x19, #SL_X]
    ldr  w21, [x19, #SL_W]
    ldr  w22, [x19, #SL_H]
    sub  w22, w22, #10
    lsr  w22, w22, #1
    ldr  w8, [x19, #SL_Y]
    add  w22, w22, w8                        // track_y

    ldr  w23, =COL_ACCENT
    ldr  w8, [x19, #SL_COLOR]
    cbz  w8, 1f
    mov  w23, w8
1:
    // Track background
    mov  w0, w20
    mov  w1, w22
    mov  w2, w21
    mov  w3, #10
    ldr  w4, =COL_CODE_BG
    ldr  w5, =COL_SEP
    mov  w6, #5
    bl   draw_squircle

    // Filled span
    mov  w8, #0
    ldr  w9, [x19, #SL_MAX]
    cmp  w9, #0
    b.le 2f
    ldr  w10, [x19, #SL_VAL]
    mul  w8, w21, w10
    udiv w8, w8, w9
2:
    mov  w19, w8                             // reuse w19 = fill_w
    cmp  w19, #10
    b.lt 3f
    mov  w0, w20
    mov  w1, w22
    mov  w2, w19
    mov  w3, #10
    mov  w4, w23
    mov  w5, w23
    mov  w6, #5
    bl   draw_squircle

3:
    // Circular 22x22 knob
    add  w0, w20, w19
    sub  w0, w0, #11
    sub  w1, w22, #6
    mov  w2, #22
    mov  w3, #22
    ldr  w4, =COL_TEXT_PRI
    mov  w5, w23
    mov  w6, #11
    bl   draw_squircle

    ldr  x23, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// ui_slider_scrub_x(x0=&UI_SLIDER, w1=mouse_x) -> w0=new_val
// ------------------------------------------------------------------------------
ui_slider_scrub_x:
    ldr  w2, [x0, #SL_MAX]
    cmp  w2, #0
    b.gt 1f
    mov  w0, #0
    ret
1:
    ldr  w3, [x0, #SL_X]
    sub  w3, w1, w3
    cmp  w3, #0
    b.ge 2f
    mov  w3, #0
2:
    ldr  w4, [x0, #SL_W]
    cmp  w4, #0
    b.gt 3f
    mov  w0, #0
    ret
3:
    cmp  w3, w4
    b.le 4f
    mov  w3, w4
4:
    mul  w5, w3, w2
    lsr  w6, w4, #1
    add  w5, w5, w6
    udiv w5, w5, w4
    cmp  w5, w2
    b.le 5f
    mov  w5, w2
5:
    str  w5, [x0, #SL_VAL]
    mov  w0, w5
    ret

// ------------------------------------------------------------------------------
// ui_progressbar_draw(w0=x, w1=y, w2=w, w3=h, w4=val, w5=max, w6=color)
// ------------------------------------------------------------------------------
ui_progressbar_draw:
    stp  x29, x30, [sp, #-80]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]
    stp  x25, x26, [sp, #64]

    mov  w19, w0
    mov  w20, w1
    mov  w21, w2
    mov  w22, w3
    mov  w23, w4                             // val
    mov  w24, w5                             // max
    mov  w25, w6                             // color
    lsr  w26, w22, #1                        // radius = h / 2

    ldr  w4, =COL_CODE_BG
    ldr  w5, =COL_SEP
    mov  w6, w26
    bl   draw_squircle

    cmp  w24, #0
    b.le .upbd_done
    mul  w2, w21, w23
    udiv w2, w2, w24
    cmp  w2, w22
    b.lt .upbd_done                          // only fill when >= h for clean pill ends

    ldr  w4, =COL_ACCENT
    cbz  w25, 1f
    mov  w4, w25
1:  mov  w5, w4
    mov  w0, w19
    mov  w1, w20
    mov  w3, w22
    mov  w6, w26
    bl   draw_squircle

.upbd_done:
    ldp  x25, x26, [sp, #64]
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #80
    ret
