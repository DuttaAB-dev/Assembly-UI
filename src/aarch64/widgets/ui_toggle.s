// ==============================================================================
// assembly-ui Widget: Switches, Checkboxes & Radio Buttons
// File: src/aarch64/widgets/ui_toggle.s (Pure ARMv8 / AArch64 GNU Assembly)
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_switch_draw, ui_checkbox_draw, ui_radio_draw

.extern draw_squircle, draw_string

.section .rodata
str_ui_chk_mark: .asciz "x"

.section .text

// ------------------------------------------------------------------------------
// ui_switch_draw(w0=x, w1=y, w2=on_off, w3=accent_col_or_0)
// Draws a 46x24 Adwaita pill switch with 18x18 sliding circular knob.
// ------------------------------------------------------------------------------
ui_switch_draw:
    stp  x29, x30, [sp, #-48]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    str  x21, [sp, #32]

    mov  w19, w0
    mov  w20, w1
    mov  w21, w2

    ldr  w4, =COL_ACCENT
    cbz  w3, 1f
    mov  w4, w3
1:  cbnz w21, 2f
    ldr  w4, =COL_BTN_HOVER
2:  mov  w5, w4
    mov  w0, w19
    mov  w1, w20
    mov  w2, #46
    mov  w3, #24
    mov  w6, #12
    bl   draw_squircle

    add  w0, w19, #3
    cbz  w21, 3f
    add  w0, w0, #22
3:  add  w1, w20, #3
    mov  w2, #18
    mov  w3, #18
    ldr  w4, =COL_TEXT_PRI
    mov  w5, w4
    mov  w6, #9
    bl   draw_squircle

    ldr  x21, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #48
    ret

// ------------------------------------------------------------------------------
// ui_checkbox_draw(w0=x, w1=y, w2=checked, x3=label_or_0, w4=accent_or_0)
// Draws a 20x20 rounded checkbox + optional label at x+28.
// ------------------------------------------------------------------------------
ui_checkbox_draw:
    stp  x29, x30, [sp, #-48]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  w19, w0
    mov  w20, w1
    mov  w21, w2
    mov  x22, x3

    ldr  w5, =COL_TEXT_SEC
    ldr  w6, =COL_BG
    cbz  w21, 2f
    ldr  w6, =COL_ACCENT
    cbz  w4, 1f
    mov  w6, w4
1:  mov  w5, w6
2:
    mov  w0, w19
    mov  w1, w20
    mov  w2, #20
    mov  w3, #20
    mov  w4, w6
    mov  w6, #5
    bl   draw_squircle

    cbz  w21, 3f
    add  w0, w19, #6
    add  w1, w20, #2
    adrp x2, str_ui_chk_mark
    add  x2, x2, :lo12:str_ui_chk_mark
    ldr  w3, =COL_TEXT_PRI
    mov  w4, #1
    bl   draw_string

3:  cbz  x22, .ucd_done
    add  w0, w19, #28
    add  w1, w20, #2
    mov  x2, x22
    ldr  w3, =COL_TEXT_PRI
    mov  w4, #1
    bl   draw_string

.ucd_done:
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #48
    ret

// ------------------------------------------------------------------------------
// ui_radio_draw(w0=x, w1=y, w2=selected, x3=label_or_0, w4=accent_or_0)
// Draws a 20x20 circular radio button + optional label at x+28.
// ------------------------------------------------------------------------------
ui_radio_draw:
    stp  x29, x30, [sp, #-48]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  w19, w0
    mov  w20, w1
    mov  w21, w2
    mov  x22, x3

    ldr  w5, =COL_TEXT_SEC
    ldr  w6, =COL_BG
    cbz  w21, 2f
    ldr  w6, =COL_ACCENT
    cbz  w4, 1f
    mov  w6, w4
1:  mov  w5, w6
2:
    mov  w0, w19
    mov  w1, w20
    mov  w2, #20
    mov  w3, #20
    mov  w4, w6
    mov  w6, #10
    bl   draw_squircle

    cbz  w21, 3f
    add  w0, w19, #6
    add  w1, w20, #6
    mov  w2, #8
    mov  w3, #8
    ldr  w4, =COL_TEXT_PRI
    mov  w5, w4
    mov  w6, #4
    bl   draw_squircle

3:  cbz  x22, .urd_done
    add  w0, w19, #28
    add  w1, w20, #2
    mov  x2, x22
    ldr  w3, =COL_TEXT_PRI
    mov  w4, #1
    bl   draw_string

.urd_done:
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #48
    ret
