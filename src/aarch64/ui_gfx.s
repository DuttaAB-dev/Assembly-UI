// ==============================================================================
// assembly-ui: Pure ARMv8 2D Rasterizer, Typography & Widgets (src/aarch64/ui_gfx.s)
// ==============================================================================
.include "src/aarch64/ui_defs.inc"

.global gfx_clear, gfx_draw_window_bg, gfx_draw_headerbar, gfx_draw_button
.global gfx_measure_string
.global draw_rect, blend_pixel, draw_squircle, draw_glyph, draw_string
.global draw_clock_icon, draw_close_icon, font_data

.extern win_w, win_h, fb_ptr, ui_strlen

.section .rodata
.align 4
font_data:
    .incbin "assets/font.bin"

.section .text

// ------------------------------------------------------------------------------
// gfx_clear(w0=color)
// ------------------------------------------------------------------------------
gfx_clear:
    adrp x1, fb_ptr
    ldr  x1, [x1, :lo12:fb_ptr]
    adrp x2, win_w
    ldr  w2, [x2, :lo12:win_w]
    adrp x3, win_h
    ldr  w3, [x3, :lo12:win_h]
    mul  w2, w2, w3
    cmp  w2, #0
    b.le 2f
1:  str  w0, [x1], #4
    subs w2, w2, #1
    b.ne 1b
2:  ret

// ------------------------------------------------------------------------------
// gfx_draw_window_bg(w0=fill, w1=border)
// ------------------------------------------------------------------------------
gfx_draw_window_bg:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    mov  w19, w0
    mov  w20, w1
    bl   gfx_clear

    mov  w0, #0
    mov  w1, #0
    adrp x2, win_w
    ldr  w2, [x2, :lo12:win_w]
    adrp x3, win_h
    ldr  w3, [x3, :lo12:win_h]
    mov  w4, w19
    mov  w5, w20
    mov  w6, #16
    bl   draw_squircle

    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

// ------------------------------------------------------------------------------
// gfx_measure_string(x0=str, w1=scale) -> w0=pixel_width
// ------------------------------------------------------------------------------
gfx_measure_string:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    str  x19, [sp, #16]
    mov  w19, w1
    bl   ui_strlen
    lsl  w0, w0, #3
    mul  w0, w0, w19
    ldr  x19, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

// ------------------------------------------------------------------------------
// gfx_draw_headerbar(x0=title_ptr, w1=show_menu_btn, w2=hover_mask)
// ------------------------------------------------------------------------------
gfx_draw_headerbar:
    stp  x29, x30, [sp, #-48]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    str  x21, [sp, #32]
    mov  x19, x0                             // title_ptr
    mov  w20, w1                             // show_menu_btn
    mov  w21, w2                             // hover_mask

    // Separator line at y = 50
    mov  w0, #0
    mov  w1, #50
    adrp x2, win_w
    ldr  w2, [x2, :lo12:win_w]
    mov  w3, #1
    ldr  w4, =COL_SEP
    bl   draw_rect

    cbz  w20, .hb_title

    ldr  w4, =COL_BTN_IDLE
    tst  w21, #1
    b.eq 1f
    ldr  w4, =COL_BTN_HOVER
1:  mov  w0, #12
    mov  w1, #8
    mov  w2, #36
    mov  w3, #34
    ldr  w5, =COL_BTN_BORDER
    mov  w6, #10
    bl   draw_squircle

    ldr  w4, =COL_TEXT_PRI
    mov  w0, #20; mov w1, #18; mov w2, #20; mov w3, #2; bl draw_rect
    ldr  w4, =COL_TEXT_PRI
    mov  w0, #20; mov w1, #24; mov w2, #20; mov w3, #2; bl draw_rect
    ldr  w4, =COL_TEXT_PRI
    mov  w0, #20; mov w1, #30; mov w2, #20; mov w3, #2; bl draw_rect

.hb_title:
    cbz  x19, .hb_close
    mov  x0, x19
    mov  w1, #1
    bl   gfx_measure_string
    adrp x1, win_w
    ldr  w1, [x1, :lo12:win_w]
    sub  w0, w1, w0
    lsr  w0, w0, #1
    mov  w1, #17
    mov  x2, x19
    ldr  w3, =COL_TEXT_PRI
    mov  w4, #1
    bl   draw_string

.hb_close:
    adrp x0, win_w
    ldr  w0, [x0, :lo12:win_w]
    sub  w0, w0, #48
    mov  w1, #8
    mov  w2, #36
    mov  w3, #34
    ldr  w4, =COL_BTN_IDLE
    tst  w21, #2
    b.eq 1f
    ldr  w4, =COL_BTN_HOVER
1:  ldr  w5, =COL_BTN_BORDER
    mov  w6, #17
    bl   draw_squircle

    adrp x0, win_w
    ldr  w0, [x0, :lo12:win_w]
    sub  w0, w0, #30
    mov  w1, #25
    bl   draw_close_icon

    ldr  x21, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #48
    ret

// ------------------------------------------------------------------------------
// gfx_draw_button(w0=x, w1=y, w2=w, w3=h, x4=label, w5=fill, w6=border, w7=scale)
// ------------------------------------------------------------------------------
gfx_draw_button:
    stp  x29, x30, [sp, #-64]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]

    mov  w19, w0
    mov  w20, w1
    mov  w21, w2
    mov  w22, w3
    mov  x23, x4
    mov  w24, w7
    cbnz w24, 1f
    mov  w24, #1
1:
    mov  w4, w5
    mov  w5, w6
    mov  w6, #12
    bl   draw_squircle

    cbz  x23, .gdb_done
    mov  x0, x23
    mov  w1, w24
    bl   gfx_measure_string
    sub  w0, w21, w0
    lsr  w0, w0, #1
    add  w0, w0, w19

    lsl  w1, w24, #4
    sub  w1, w22, w1
    lsr  w1, w1, #1
    add  w1, w1, w20

    mov  x2, x23
    ldr  w3, =COL_TEXT_PRI
    mov  w4, w24
    bl   draw_string

.gdb_done:
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// draw_rect(w0=x, w1=y, w2=w, w3=h, w4=color)
// ------------------------------------------------------------------------------
draw_rect:
    adrp x5, win_w
    ldr  w5, [x5, :lo12:win_w]
    adrp x6, win_h
    ldr  w6, [x6, :lo12:win_h]
    adrp x7, fb_ptr
    ldr  x7, [x7, :lo12:fb_ptr]
    sxtw x8, w0
    sxtw x9, w5
.dr_row:
    cmp  w3, #0
    b.le .dr_done
    cmp  w1, w6
    b.ge .dr_done
    cmp  w1, #0
    b.lt .dr_skip
    sxtw x10, w1
    mul  x10, x10, x9
    add  x10, x10, x8
    add  x10, x7, x10, lsl #2
    mov  w11, w2
.dr_col:
    cmp  w11, #0
    b.le .dr_skip
    str  w4, [x10], #4
    sub  w11, w11, #1
    b    .dr_col
.dr_skip:
    add  w1, w1, #1
    sub  w3, w3, #1
    b    .dr_row
.dr_done:
    ret

// ------------------------------------------------------------------------------
// blend_pixel(w0=bg, w1=fg, w2=alpha) -> w0=blended
// ------------------------------------------------------------------------------
blend_pixel:
    cmp  w2, #0
    b.le .bp_bg
    cmp  w2, #255
    b.ge .bp_fg

    // Red
    ubfx w3, w0, #16, #8
    ubfx w4, w1, #16, #8
    sub  w4, w4, w3
    mul  w4, w4, w2
    add  w4, w4, #128
    asr  w4, w4, #8
    add  w3, w3, w4
    lsl  w5, w3, #16

    // Green
    ubfx w3, w0, #8, #8
    ubfx w4, w1, #8, #8
    sub  w4, w4, w3
    mul  w4, w4, w2
    add  w4, w4, #128
    asr  w4, w4, #8
    add  w3, w3, w4
    orr  w5, w5, w3, lsl #8

    // Blue
    and  w3, w0, #0xFF
    and  w4, w1, #0xFF
    sub  w4, w4, w3
    mul  w4, w4, w2
    add  w4, w4, #128
    asr  w4, w4, #8
    add  w3, w3, w4
    orr  w0, w5, w3
    ret

.bp_bg:
    ret
.bp_fg:
    mov  w0, w1
    ret

// ------------------------------------------------------------------------------
// draw_squircle(w0=x, w1=y, w2=w, w3=h, w4=fill, w5=border, w6=r)
// ------------------------------------------------------------------------------
draw_squircle:
    stp  x29, x30, [sp, #-112]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]
    stp  x25, x26, [sp, #64]
    stp  x27, x28, [sp, #80]

    mov  w19, w0                             // x
    mov  w20, w1                             // y
    mov  w21, w2                             // w
    mov  w22, w3                             // h
    mov  w23, w4                             // fill
    mov  w24, w5                             // border
    mov  w25, w6                             // r

    cmp  w21, #0; b.le .sq_done
    cmp  w22, #0; b.le .sq_done
    cmp  w25, #0; b.le .sq_fallback

    lsr  w7, w21, #1
    cmp  w25, w7
    csel w25, w7, w25, gt
    lsr  w7, w22, #1
    cmp  w25, w7
    csel w25, w7, w25, gt

    mul  w7, w25, w25
    lsl  w26, w7, #4                         // r_out_sq = r^2 * 16

    sub  w7, w25, #1
    cmp  w7, #0
    b.le .sq_no_rin
    mul  w7, w7, w7
    lsl  w27, w7, #4                         // r_in_sq = (r-1)^2 * 16
    b    .sq_rin_ok
.sq_no_rin:
    mov  w27, #0
.sq_rin_ok:
    adrp x7, win_w
    ldr  w7, [x7, :lo12:win_w]
    str  w7, [sp, #96]                       // win_w
    adrp x7, win_h
    ldr  w7, [x7, :lo12:win_h]
    str  w7, [sp, #100]                      // win_h
    adrp x7, fb_ptr
    ldr  x7, [x7, :lo12:fb_ptr]
    str  x7, [sp, #104]                      // fb_ptr

    mov  w28, #0                             // row = 0
.sq_row_loop:
    cmp  w28, w22
    b.ge .sq_done

    add  w7, w20, w28                        // py
    ldr  w8, [sp, #100]                      // win_h
    cmp  w7, w8
    b.ge .sq_row_next
    cmp  w7, #0
    b.lt .sq_row_next

    // qy
    mov  w8, #-1
    cmp  w28, w25
    b.ge .sq_chk_by
    sub  w8, w25, #1
    sub  w8, w8, w28
    b    .sq_got_qy
.sq_chk_by:
    sub  w9, w22, w25
    cmp  w28, w9
    b.lt .sq_got_qy
    sub  w8, w28, w9
.sq_got_qy:
    // px_ptr = fb_ptr + (py * win_w + x) * 4
    ldr  w9, [sp, #96]                       // win_w
    sxtw x10, w7
    sxtw x11, w9
    mul  x10, x10, x11
    sxtw x11, w19
    add  x10, x10, x11
    ldr  x11, [sp, #104]
    add  x9, x11, x10, lsl #2                // x9 = pixel ptr (caller-saved across blend_pixel? No, keep in callee/scratch carefully!)

    mov  w10, #0                             // col = 0
.sq_col_loop:
    cmp  w10, w21
    b.ge .sq_row_next

    add  w11, w19, w10                       // px
    ldr  w12, [sp, #96]
    cmp  w11, w12
    b.ge .sq_col_next
    cmp  w11, #0
    b.lt .sq_col_next

    mov  w11, #-1                            // qx
    cmp  w10, w25
    b.ge .sq_chk_rx
    sub  w11, w25, #1
    sub  w11, w11, w10
    b    .sq_got_qx
.sq_chk_rx:
    sub  w12, w21, w25
    cmp  w10, w12
    b.lt .sq_got_qx
    sub  w11, w10, w12
.sq_got_qx:
    cmp  w11, #0
    b.lt .sq_straight
    cmp  w8, #0
    b.lt .sq_straight

    // 2x2 SSAA corner distances
    lsl  w12, w11, #2
    add  w13, w12, #1
    mul  w13, w13, w13                       // x1^2
    add  w14, w12, #3
    mul  w14, w14, w14                       // x2^2

    lsl  w12, w8, #2
    add  w15, w12, #1
    mul  w15, w15, w15                       // y1^2
    add  w16, w12, #3
    mul  w16, w16, w16                       // y2^2

    add  w11, w13, w15                       // d0
    add  w12, w14, w15                       // d1
    add  w13, w13, w16                       // d2
    add  w14, w14, w16                       // d3

    mov  w15, #0
    cmp  w11, w26; b.gt 1f; add w15, w15, #1
1:  cmp  w12, w26; b.gt 2f; add w15, w15, #1
2:  cmp  w13, w26; b.gt 3f; add w15, w15, #1
3:  cmp  w14, w26; b.gt 4f; add w15, w15, #1
4:
    cbz  w15, .sq_col_next
    cmp  w15, #4
    b.eq .sq_eval_inner

    lsl  w2, w15, #6
    ldr  w0, [x9]
    mov  w1, w24
    // Save x8, x9, x10 across blend_pixel (blend_pixel only touches w0-w5!)
    bl   blend_pixel
    str  w0, [x9]
    b    .sq_col_next

.sq_eval_inner:
    cmp  w24, w23
    b.eq .sq_write_fill

    mov  w15, #0
    cmp  w11, w27; b.gt 1f; add w15, w15, #1
1:  cmp  w12, w27; b.gt 2f; add w15, w15, #1
2:  cmp  w13, w27; b.gt 3f; add w15, w15, #1
3:  cmp  w14, w27; b.gt 4f; add w15, w15, #1
4:
    cmp  w15, #4
    b.eq .sq_write_fill
    cbz  w15, .sq_write_border

    lsl  w2, w15, #6
    mov  w0, w24
    mov  w1, w23
    bl   blend_pixel
    str  w0, [x9]
    b    .sq_col_next

.sq_straight:
    cbz  w10, .sq_write_border
    sub  w12, w21, #1
    cmp  w10, w12
    b.eq .sq_write_border
    cbz  w28, .sq_write_border
    sub  w12, w22, #1
    cmp  w28, w12
    b.eq .sq_write_border

.sq_write_fill:
    str  w23, [x9]
    b    .sq_col_next

.sq_write_border:
    str  w24, [x9]

.sq_col_next:
    add  x9, x9, #4
    add  w10, w10, #1
    b    .sq_col_loop

.sq_row_next:
    add  w28, w28, #1
    b    .sq_row_loop

.sq_fallback:
    mov  w0, w19
    mov  w1, w20
    mov  w2, w21
    mov  w3, w22
    mov  w4, w23
    bl   draw_rect

.sq_done:
    ldp  x27, x28, [sp, #80]
    ldp  x25, x26, [sp, #64]
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #112
    ret

// ------------------------------------------------------------------------------
// draw_glyph(w0=x, w1=y, w2=glyph_id, w3=color, w4=scale)
// ------------------------------------------------------------------------------
draw_glyph:
    stp  x29, x30, [sp, #-80]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]
    stp  x25, x26, [sp, #64]

    mov  w19, w0                             // x
    mov  w20, w1                             // y
    mov  w21, w3                             // color
    mov  w22, w4                             // scale

    sub  w2, w2, #32
    cmp  w2, #105
    b.hi .dg_ret

    adrp x23, font_data
    add  x23, x23, :lo12:font_data
    uxtw x2, w2
    add  x23, x23, x2, lsl #9

    adrp x24, win_w
    ldr  w24, [x24, :lo12:win_w]
    adrp x25, win_h
    ldr  w25, [x25, :lo12:win_h]
    adrp x26, fb_ptr
    ldr  x26, [x26, :lo12:fb_ptr]

    cmp  w22, #2
    b.eq .dg_scale2
    cmp  w22, #3
    b.eq .dg_scale3

    // Scale 1 (8x16 via 2x2 box filter)
    mov  w6, #0                              // row
.dg_s1_row:
    cmp  w6, #16
    b.ge .dg_ret
    add  w7, w20, w6
    cmp  w7, w25; b.ge .dg_s1_row_next
    cmp  w7, #0;  b.lt .dg_s1_row_next

    sxtw x8, w7
    sxtw x9, w24
    mul  x8, x8, x9
    sxtw x9, w19
    add  x8, x8, x9
    add  x8, x26, x8, lsl #2

    mov  w9, #0                              // col
.dg_s1_col:
    cmp  w9, #8
    b.ge .dg_s1_row_next
    add  w10, w19, w9
    cmp  w10, w24; b.ge .dg_s1_col_next
    cmp  w10, #0;  b.lt .dg_s1_col_next

    lsl  w10, w6, #5
    add  w10, w10, w9, lsl #1
    add  x11, x23, w10, uxtw
    ldrb w12, [x11]
    ldrb w13, [x11, #1];  add w12, w12, w13
    ldrb w13, [x11, #16]; add w12, w12, w13
    ldrb w13, [x11, #17]; add w12, w12, w13
    add  w12, w12, #2
    lsr  w12, w12, #2

    cbz  w12, .dg_s1_col_next
    cmp  w12, #255
    b.eq .dg_s1_solid

    ldr  w0, [x8]
    mov  w1, w21
    mov  w2, w12
    // Save w6, x8, w9 across blend_pixel (note blend_pixel only clobbers w0-w5!)
    bl   blend_pixel
    str  w0, [x8]
    b    .dg_s1_col_next
.dg_s1_solid:
    str  w21, [x8]
.dg_s1_col_next:
    add  x8, x8, #4
    add  w9, w9, #1
    b    .dg_s1_col
.dg_s1_row_next:
    add  w6, w6, #1
    b    .dg_s1_row

    // Scale 2 (16x32 direct)
.dg_scale2:
    mov  w6, #0
.dg_s2_row:
    cmp  w6, #32
    b.ge .dg_ret
    add  w7, w20, w6
    cmp  w7, w25; b.ge .dg_s2_row_next
    cmp  w7, #0;  b.lt .dg_s2_row_next

    sxtw x8, w7
    sxtw x9, w24
    mul  x8, x8, x9
    sxtw x9, w19
    add  x8, x8, x9
    add  x8, x26, x8, lsl #2

    mov  w9, #0
.dg_s2_col:
    cmp  w9, #16
    b.ge .dg_s2_row_next
    add  w10, w19, w9
    cmp  w10, w24; b.ge .dg_s2_col_next
    cmp  w10, #0;  b.lt .dg_s2_col_next

    lsl  w10, w6, #4
    add  w10, w10, w9
    ldrb w12, [x23, w10, uxtw]
    cbz  w12, .dg_s2_col_next
    cmp  w12, #255
    b.eq .dg_s2_solid

    ldr  w0, [x8]
    mov  w1, w21
    mov  w2, w12
    bl   blend_pixel
    str  w0, [x8]
    b    .dg_s2_col_next
.dg_s2_solid:
    str  w21, [x8]
.dg_s2_col_next:
    add  x8, x8, #4
    add  w9, w9, #1
    b    .dg_s2_col
.dg_s2_row_next:
    add  w6, w6, #1
    b    .dg_s2_row

    // Scale 3 (24x48)
.dg_scale3:
    mov  w6, #0
    mov  w14, #3
.dg_s3_row:
    cmp  w6, #48
    b.ge .dg_ret
    add  w7, w20, w6
    cmp  w7, w25; b.ge .dg_s3_row_next
    cmp  w7, #0;  b.lt .dg_s3_row_next

    sxtw x8, w7
    sxtw x9, w24
    mul  x8, x8, x9
    sxtw x9, w19
    add  x8, x8, x9
    add  x8, x26, x8, lsl #2

    lsl  w15, w6, #1
    udiv w15, w15, w14
    lsl  w15, w15, #4                        // src_row * 16

    mov  w9, #0
.dg_s3_col:
    cmp  w9, #24
    b.ge .dg_s3_row_next
    add  w10, w19, w9
    cmp  w10, w24; b.ge .dg_s3_col_next
    cmp  w10, #0;  b.lt .dg_s3_col_next

    lsl  w11, w9, #1
    udiv w11, w11, w14
    add  w11, w15, w11
    ldrb w12, [x23, w11, uxtw]
    cbz  w12, .dg_s3_col_next
    cmp  w12, #255
    b.eq .dg_s3_solid

    ldr  w0, [x8]
    mov  w1, w21
    mov  w2, w12
    bl   blend_pixel
    str  w0, [x8]
    b    .dg_s3_col_next
.dg_s3_solid:
    str  w21, [x8]
.dg_s3_col_next:
    add  x8, x8, #4
    add  w9, w9, #1
    b    .dg_s3_col
.dg_s3_row_next:
    add  w6, w6, #1
    b    .dg_s3_row

.dg_ret:
    ldp  x25, x26, [sp, #64]
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #80
    ret

// ------------------------------------------------------------------------------
// draw_string(w0=x, w1=y, x2=string_ptr, w3=color, w4=scale)
// ------------------------------------------------------------------------------
draw_string:
    stp  x29, x30, [sp, #-64]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    str  x23, [sp, #48]

    mov  w19, w0
    mov  w20, w1
    mov  x21, x2
    mov  w22, w3
    mov  w23, w4

.ds_loop:
    ldrb w2, [x21], #1
    cbz  w2, .ds_done
    mov  w0, w19
    mov  w1, w20
    mov  w3, w22
    mov  w4, w23
    bl   draw_glyph
    add  w19, w19, w23, lsl #3
    b    .ds_loop

.ds_done:
    ldr  x23, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// draw_clock_icon(w0=cx, w1=cy) & draw_close_icon(w0=cx, w1=cy)
// ------------------------------------------------------------------------------
draw_clock_icon:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    mov  w19, w0
    mov  w20, w1

    adrp x5, win_w
    ldr  w5, [x5, :lo12:win_w]
    adrp x6, fb_ptr
    ldr  x6, [x6, :lo12:fb_ptr]
    ldr  w7, =COL_TEXT_PRI

    mov  w2, #-9
.dci_y:
    cmp  w2, #10
    b.ge .dci_hands
    mov  w3, #-9
.dci_x:
    cmp  w3, #10
    b.ge .dci_y_next
    mul  w4, w3, w3
    madd w4, w2, w2, w4
    cmp  w4, #42
    b.lt .dci_x_next
    cmp  w4, #72
    b.gt .dci_x_next

    add  w8, w20, w2
    add  w9, w19, w3
    sxtw x8, w8
    sxtw x10, w5
    mul  x8, x8, x10
    sxtw x9, w9
    add  x8, x8, x9
    str  w7, [x6, x8, lsl #2]
.dci_x_next:
    add  w3, w3, #1
    b    .dci_x
.dci_y_next:
    add  w2, w2, #1
    b    .dci_y

.dci_hands:
    sub  w0, w19, #1
    sub  w1, w20, #6
    mov  w2, #2
    mov  w3, #7
    ldr  w4, =COL_TEXT_PRI
    bl   draw_rect

    mov  w0, w19
    sub  w1, w20, #1
    mov  w2, #6
    mov  w3, #2
    ldr  w4, =COL_TEXT_PRI
    bl   draw_rect

    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

draw_close_icon:
    adrp x2, win_w
    ldr  w2, [x2, :lo12:win_w]
    adrp x3, fb_ptr
    ldr  x3, [x3, :lo12:fb_ptr]
    ldr  w4, =COL_TEXT_PRI
    sxtw x2, w2
    mov  w5, #-5
.dcr_loop:
    cmp  w5, #6
    b.ge .dcr_done

    add  w6, w1, w5
    add  w7, w0, w5
    sxtw x6, w6
    mul  x6, x6, x2
    sxtw x7, w7
    add  x6, x6, x7
    add  x6, x3, x6, lsl #2
    str  w4, [x6]
    str  w4, [x6, #4]

    sub  w6, w1, w5
    sxtw x6, w6
    mul  x6, x6, x2
    add  x6, x6, x7
    add  x6, x3, x6, lsl #2
    str  w4, [x6]
    str  w4, [x6, #4]

    add  w5, w5, #1
    b    .dcr_loop
.dcr_done:
    ret
