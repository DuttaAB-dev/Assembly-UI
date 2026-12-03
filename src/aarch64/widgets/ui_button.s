// ==============================================================================
// assembly-ui Widget: Buttons (src/aarch64/widgets/ui_button.s)
// Pure ARMv8 (AArch64) GNU Assembly
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_button_pick_fill, ui_button_draw, ui_button_draw_pill

.extern gfx_draw_button, gfx_measure_string, draw_squircle, draw_string

.section .text

// ------------------------------------------------------------------------------
// ui_button_pick_fill:
// Selects fill color based on hover_id / active_id state.
// Inputs:
//   w0 = hit_id, w1 = hover_id, w2 = active_id
//   w3 = idle_col, w4 = hover_col, w5 = active_col
// Output:
//   w0 = chosen color
// ------------------------------------------------------------------------------
ui_button_pick_fill:
    cmp  w0, w2
    b.ne 1f
    mov  w0, w5
    ret
1:  cmp  w0, w1
    b.ne 2f
    mov  w0, w4
    ret
2:  mov  w0, w3
    ret

// ------------------------------------------------------------------------------
// ui_button_draw:
// Standard rounded squircle button (radius = 12px).
// Inputs:
//   w0=x, w1=y, w2=w, w3=h, x4=label, w5=fill, w6=border, w7=scale
// ------------------------------------------------------------------------------
ui_button_draw:
    b    gfx_draw_button

// ------------------------------------------------------------------------------
// ui_button_draw_pill:
// Full pill-shaped button (radius = h / 2) with centered label.
// Inputs:
//   w0=x, w1=y, w2=w, w3=h, x4=label, w5=fill, w6=border, w7=scale
// ------------------------------------------------------------------------------
ui_button_draw_pill:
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
    lsr  w6, w22, #1
    bl   draw_squircle

    cbz  x23, .ubdp_done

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

.ubdp_done:
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #64
    ret
