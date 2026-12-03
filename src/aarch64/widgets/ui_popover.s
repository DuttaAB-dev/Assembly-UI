// ==============================================================================
// assembly-ui Widget: Chips, Badges & Popover Menus
// File: src/aarch64/widgets/ui_popover.s (Pure ARMv8 / AArch64 GNU Assembly)
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_chip_draw, ui_badge_draw, ui_popover_draw, ui_popover_hit

.extern draw_squircle, draw_string, gfx_measure_string

.section .text

// ------------------------------------------------------------------------------
// ui_chip_draw(w0=x, w1=y, w2=w, w3=h, x4=label, w5=selected)
// Draws a pill-shaped selectable filter chip (radius = h / 2).
// ------------------------------------------------------------------------------
ui_chip_draw:
    stp  x29, x30, [sp, #-64]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    str  x23, [sp, #48]

    mov  w19, w0
    mov  w20, w1
    mov  w21, w2
    mov  w22, w3
    mov  x23, x4

    ldr  w4, =COL_BTN_IDLE
    ldr  w6, =COL_BTN_BORDER
    cbz  w5, 1f
    ldr  w4, =COL_SEL_BG
    ldr  w6, =COL_ACCENT
1:  mov  w5, w6
    lsr  w6, w22, #1                         // pill radius = h / 2
    bl   draw_squircle

    cbz  x23, .ucd_ret

    mov  x0, x23
    mov  w1, #1
    bl   gfx_measure_string

    sub  w0, w21, w0
    lsr  w0, w0, #1
    add  w0, w0, w19                         // text_x

    sub  w1, w22, #16
    lsr  w1, w1, #1
    add  w1, w1, w20                         // text_y

    mov  x2, x23
    ldr  w3, =COL_TEXT_PRI
    mov  w4, #1
    bl   draw_string

.ucd_ret:
    ldr  x23, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// ui_badge_draw(w0=x, w1=y, w2=w, w3=h, x4=label, w5=bg_col, w6=accent_col)
// Draws a pill status badge with tinted fill, accent border, and centered text.
// ------------------------------------------------------------------------------
ui_badge_draw:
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
    mov  w24, w6                             // accent_col

    mov  w4, w5                              // fill = bg_col
    mov  w5, w24                             // border = accent_col
    cbnz w5, 1f
    ldr  w5, =COL_BTN_BORDER
1:
    lsr  w6, w22, #1                         // pill radius = h / 2
    bl   draw_squircle

    cbz  x23, .ubd_ret

    mov  x0, x23
    mov  w1, #1
    bl   gfx_measure_string

    sub  w0, w21, w0
    lsr  w0, w0, #1
    add  w0, w0, w19                         // text_x

    sub  w1, w22, #16
    lsr  w1, w1, #1
    add  w1, w1, w20                         // text_y

    mov  w3, w24
    cbnz w3, 2f
    ldr  w3, =COL_TEXT_PRI
2:  mov  x2, x23
    mov  w4, #1
    bl   draw_string

.ubd_ret:
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// ui_popover_draw(x0=&UI_POPOVER)
// Renders a floating popover menu card when PO_OPEN != 0.
// Layout: total_h = PO_COUNT * 32 + 12; item rect (x+6, y+8+i*32, w-12, 28).
// ------------------------------------------------------------------------------
ui_popover_draw:
    ldr  w1, [x0, #PO_OPEN]
    cbnz w1, 1f
    ret
1:  ldr  w1, [x0, #PO_COUNT]
    cmp  w1, #0
    b.gt 2f
    ret
2:
    stp  x29, x30, [sp, #-64]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]

    mov  x19, x0                             // x19 = &UI_POPOVER
    ldr  w20, [x19, #PO_X]
    ldr  w21, [x19, #PO_Y]
    ldr  w22, [x19, #PO_W]

    lsl  w3, w1, #5
    add  w3, w3, #12                         // count * 32 + 12
    mov  w0, w20
    mov  w1, w21
    mov  w2, w22
    ldr  w4, =COL_POPOVER_BG
    ldr  w5, =COL_POPOVER_BRD
    mov  w6, #12
    bl   draw_squircle

    mov  w23, #0                             // item index
.upd_loop:
    ldr  w8, [x19, #PO_COUNT]
    cmp  w23, w8
    b.ge .upd_done

    ldr  w4, =COL_POPOVER_BG
    ldr  w8, [x19, #PO_HOVER]
    cmp  w8, w23
    b.ne 1f
    ldr  w4, =COL_POPOVER_HOV
1:  ldr  w8, [x19, #PO_SEL]
    cmp  w8, w23
    b.ne 2f
    ldr  w4, =COL_SEL_BG
2:  mov  w5, w4

    add  w0, w20, #6
    lsl  w1, w23, #5
    add  w1, w1, w21
    add  w1, w1, #8
    sub  w2, w22, #12
    mov  w3, #28
    mov  w6, #7
    bl   draw_squircle

    ldr  x8, [x19, #PO_ITEMS]
    cbz  x8, .upd_next
    ldr  x2, [x8, w23, uxtw #3]
    cbz  x2, .upd_next

    add  w0, w20, #16
    lsl  w1, w23, #5
    add  w1, w1, w21
    add  w1, w1, #14

    ldr  w3, =COL_TEXT_PRI
    ldr  w8, [x19, #PO_DANGER_IDX]
    cmp  w8, w23
    b.ne 3f
    ldr  w3, =0xF66151                       // Adwaita destructive action tint
3:  mov  w4, #1
    bl   draw_string

.upd_next:
    add  w23, w23, #1
    b    .upd_loop

.upd_done:
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret

// ------------------------------------------------------------------------------
// ui_popover_hit(x0=&UI_POPOVER, w1=mx, w2=my) -> w0
// Returns item index (0..PO_COUNT-1) if PO_OPEN != 0 and hit, else -1.
// ------------------------------------------------------------------------------
ui_popover_hit:
    ldr  w3, [x0, #PO_OPEN]
    cbz  w3, .uph_none

    ldr  w3, [x0, #PO_COUNT]
    cmp  w3, #0
    b.le .uph_none

    // Check horizontal bounds [PO_X + 6, PO_X + PO_W - 6)
    ldr  w4, [x0, #PO_X]
    add  w5, w4, #6
    cmp  w1, w5
    b.lt .uph_none
    ldr  w5, [x0, #PO_W]
    add  w4, w4, w5
    sub  w4, w4, #6
    cmp  w1, w4
    b.ge .uph_none

    ldr  w6, [x0, #PO_Y]
    mov  w4, #0
.uph_loop:
    cmp  w4, w3
    b.ge .uph_none

    lsl  w5, w4, #5
    add  w5, w5, w6
    add  w5, w5, #8
    cmp  w2, w5
    b.lt .uph_next
    add  w5, w5, #28
    cmp  w2, w5
    b.ge .uph_next

    mov  w0, w4
    ret

.uph_next:
    add  w4, w4, #1
    b    .uph_loop

.uph_none:
    mov  w0, #-1
    ret
