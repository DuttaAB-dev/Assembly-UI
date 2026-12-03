// ==============================================================================
// assembly-ui Widget: Editable Text Box & US Keymap
// File: src/aarch64/widgets/ui_textbox.s (Pure ARMv8 / AArch64 GNU Assembly)
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_keymap_translate
.global ui_textbox_draw, ui_textbox_click, ui_textbox_handle_key

.extern draw_squircle, draw_rect, draw_string, draw_close_icon, gfx_measure_string

.section .rodata
ui_keymap_normal:
    .byte 0,0,0,0,0,0,0,0, 0,0,'1','2','3','4','5','6'
    .byte '7','8','9','0','-','=',0,0, 'q','w','e','r','t','y','u','i'
    .byte 'o','p','[',']',0,0,'a','s', 'd','f','g','h','j','k','l',';'
    .byte 39,'`',0,92,'z','x','c','v', 'b','n','m',',','.','/',0,'*'
    .byte 0,' ',0,0,0,0,0,0, 0,0,0,0,0,0,0,'7'
    .byte '8','9','-','4','5','6','+','1', '2','3','0','.',0,0,0,0
    .skip 32, 0

ui_keymap_shift:
    .byte 0,0,0,0,0,0,0,0, 0,0,'!','@','#','$','%','^'
    .byte '&','*','(',')','_','+',0,0, 'Q','W','E','R','T','Y','U','I'
    .byte 'O','P','{','}',0,0,'A','S', 'D','F','G','H','J','K','L',':'
    .byte '"','~',0,'|','Z','X','C','V', 'B','N','M','<','>','?',0,'*'
    .byte 0,' ',0,0,0,0,0,0, 0,0,0,0,0,0,0,'7'
    .byte '8','9','-','4','5','6','+','1', '2','3','0','.',0,0,0,0
    .skip 32, 0

.section .bss
.align 3
tb_mask_scratch:
    .skip 132

.section .text

// ------------------------------------------------------------------------------
// ui_keymap_translate(w0=x11_keycode, w1=shift) -> w0 (ASCII or 0)
// ------------------------------------------------------------------------------
ui_keymap_translate:
    cmp  w0, #0
    b.lt 2f
    cmp  w0, #127
    b.gt 2f
    adrp x2, ui_keymap_normal
    add  x2, x2, :lo12:ui_keymap_normal
    cbz  w1, 1f
    adrp x2, ui_keymap_shift
    add  x2, x2, :lo12:ui_keymap_shift
1:  ldrb w0, [x2, w0, uxtw]
    ret
2:  mov  w0, #0
    ret

// ------------------------------------------------------------------------------
// ui_textbox_draw(x0=&UI_TEXTBOX)
// ------------------------------------------------------------------------------
ui_textbox_draw:
    stp  x29, x30, [sp, #-80]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]
    stp  x23, x24, [sp, #48]
    stp  x25, x26, [sp, #64]

    mov  x19, x0                             // x19 = &tb
    ldr  w20, [x19, #TB_X]
    ldr  w21, [x19, #TB_Y]
    ldr  w22, [x19, #TB_W]
    ldr  w23, [x19, #TB_H]

    // Choose fill & border colors
    ldr  w4, =COL_CODE_BG
    ldr  w5, =COL_BTN_BORDER
    ldr  w8, [x19, #TB_FLAGS]
    tst  w8, #TB_FLAG_ERROR
    b.eq 1f
    ldr  w4, =COL_BAN_ERR_BG
    ldr  w5, =COL_DEST
    b    2f
1:  ldr  w9, [x19, #TB_FOCUSED]
    cbz  w9, 2f
    tst  w8, #TB_FLAG_READONLY
    b.ne 2f
    ldr  w5, =COL_ACCENT
2:  mov  w0, w20
    mov  w1, w21
    mov  w2, w22
    mov  w3, w23
    mov  w6, #10
    bl   draw_squircle

    // Optional inline clear [x] button
    ldr  w8, [x19, #TB_FLAGS]
    tst  w8, #TB_FLAG_CLEAR
    b.eq .utb_calc_maxw

    ldr  w4, =COL_CODE_BG
    ldr  w8, [x19, #TB_HOVER_CLR]
    cbz  w8, 1f
    ldr  w4, =COL_BTN_HOVER
1:  add  w0, w20, w22
    sub  w0, w0, #36
    sub  w1, w23, #28
    lsr  w1, w1, #1
    add  w1, w1, w21
    mov  w2, #28
    mov  w3, #28
    mov  w5, w4
    mov  w6, #7
    bl   draw_squircle

    add  w0, w20, w22
    sub  w0, w0, #22
    lsr  w1, w23, #1
    add  w1, w1, w21
    bl   draw_close_icon

.utb_calc_maxw:
    sub  w24, w22, #26                       // w24 = max_text_w
    ldr  w8, [x19, #TB_FLAGS]
    tst  w8, #TB_FLAG_CLEAR
    b.eq 1f
    sub  w24, w24, #36
1:
    // Scale = 2 when height >= 40 and not read-only, else scale = 1
    mov  w25, #1                             // w25 = scale
    cmp  w23, #40
    b.lt 1f
    tst  w8, #TB_FLAG_READONLY
    b.ne 1f
    mov  w25, #2
1:
    ldr  w8, [x19, #TB_LEN]
    cmp  w8, #0
    b.gt .utb_has_text

    // Placeholder
    mov  w26, #0                             // w26 = text_w = 0
    ldr  x2, [x19, #TB_PH]
    cbz  x2, .utb_caret

    add  w0, w20, #14
    sub  w1, w23, #16
    lsr  w1, w1, #1
    add  w1, w1, w21
    ldr  w3, =COL_TEXT_SEC
    mov  w4, #1
    bl   draw_string
    b    .utb_caret

.utb_has_text:
    ldr  x22, [x19, #TB_BUF]                 // x22 = visible str ptr (TB_W no longer needed)
    cbz  x22, .utb_done

    ldr  w8, [x19, #TB_MASKED]
    cbz  w8, .utb_scroll

    adrp x8, tb_mask_scratch
    add  x8, x8, :lo12:tb_mask_scratch
    ldr  w9, [x19, #TB_LEN]
    cmp  w9, #127
    b.le 1f
    mov  w9, #127
1:  mov  w10, #0
    mov  w11, #'*'
2:  cmp  w10, w9
    b.ge 3f
    strb w11, [x8, w10, uxtw]
    add  w10, w10, #1
    b    2b
3:  strb wzr, [x8, w10, uxtw]
    mov  x22, x8

.utb_scroll:
    mov  x0, x22
    mov  w1, w25
    bl   gfx_measure_string
    mov  w26, w0                             // w26 = text_w
    cmp  w0, w24
    b.le .utb_draw_str
    ldrb w8, [x22]
    cbz  w8, .utb_draw_str
    add  x22, x22, #1
    b    .utb_scroll

.utb_draw_str:
    ldr  w3, =COL_TEXT_PRI
    ldr  w8, [x19, #TB_FLAGS]
    tst  w8, #TB_FLAG_READONLY
    b.eq 1f
    ldr  w3, =COL_TEXT_SEC
1:  lsl  w1, w25, #4
    sub  w1, w23, w1
    lsr  w1, w1, #1
    add  w1, w1, w21
    add  w0, w20, #14
    mov  x2, x22
    mov  w4, w25
    bl   draw_string

.utb_caret:
    ldr  w8, [x19, #TB_FOCUSED]
    cbz  w8, .utb_done
    ldr  w8, [x19, #TB_FLAGS]
    tst  w8, #TB_FLAG_READONLY
    b.ne .utb_done

    add  w0, w20, #15
    add  w0, w0, w26
    add  w1, w21, #8
    mov  w2, #2
    sub  w3, w23, #16
    cmp  w3, #8
    b.ge 1f
    mov  w3, #8
1:  ldr  w4, =COL_ACCENT
    bl   draw_rect

.utb_done:
    ldp  x25, x26, [sp, #64]
    ldp  x23, x24, [sp, #48]
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #80
    ret

// ------------------------------------------------------------------------------
// ui_textbox_click(x0=&UI_TEXTBOX, w1=mx, w2=my) -> w0
// Returns: 0 = outside (unfocused), 1 = focused box, 2 = inline clear clicked
// ------------------------------------------------------------------------------
ui_textbox_click:
    ldr  w3, [x0, #TB_FLAGS]
    tst  w3, #TB_FLAG_READONLY
    b.eq 1f
    str  wzr, [x0, #TB_FOCUSED]
    mov  w0, #0
    ret
1:  ldr  w4, [x0, #TB_X]
    cmp  w1, w4
    b.lt .utbc_out
    ldr  w5, [x0, #TB_W]
    add  w6, w4, w5
    cmp  w1, w6
    b.ge .utbc_out
    ldr  w6, [x0, #TB_Y]
    cmp  w2, w6
    b.lt .utbc_out
    ldr  w7, [x0, #TB_H]
    add  w8, w6, w7
    cmp  w2, w8
    b.ge .utbc_out

    mov  w8, #1
    str  w8, [x0, #TB_FOCUSED]
    tst  w3, #TB_FLAG_CLEAR
    b.eq .utbc_focus

    // Check clear button rect: (x + w - 36, y + (h-28)/2, 28, 28)
    add  w4, w4, w5
    sub  w4, w4, #36
    cmp  w1, w4
    b.lt .utbc_focus
    add  w4, w4, #28
    cmp  w1, w4
    b.ge .utbc_focus
    sub  w7, w7, #28
    lsr  w7, w7, #1
    add  w6, w6, w7
    cmp  w2, w6
    b.lt .utbc_focus
    add  w6, w6, #28
    cmp  w2, w6
    b.ge .utbc_focus

    str  wzr, [x0, #TB_LEN]
    ldr  x4, [x0, #TB_BUF]
    cbz  x4, 2f
    strb wzr, [x4]
2:  mov  w0, #2
    ret

.utbc_focus:
    mov  w0, #1
    ret
.utbc_out:
    str  wzr, [x0, #TB_FOCUSED]
    mov  w0, #0
    ret

// ------------------------------------------------------------------------------
// ui_textbox_handle_key(x0=&UI_TEXTBOX, w1=keycode, w2=shift) -> w0
// Returns: 0 = ignored, 1 = text edited, 2 = Return (blurred), 3 = Esc (blurred)
// ------------------------------------------------------------------------------
ui_textbox_handle_key:
    ldr  w3, [x0, #TB_FOCUSED]
    cbz  w3, .utbk_ign
    ldr  w3, [x0, #TB_FLAGS]
    tst  w3, #TB_FLAG_READONLY
    b.ne .utbk_ign

    cmp  w1, #9                              // Esc
    b.ne 1f
    str  wzr, [x0, #TB_FOCUSED]
    mov  w0, #3
    ret
1:  cmp  w1, #36                             // Return
    b.ne 2f
    str  wzr, [x0, #TB_FOCUSED]
    mov  w0, #2
    ret
2:  cmp  w1, #22                             // BackSpace
    b.ne 3f
    ldr  w3, [x0, #TB_LEN]
    cmp  w3, #0
    b.le .utbk_ign
    sub  w3, w3, #1
    str  w3, [x0, #TB_LEN]
    ldr  x4, [x0, #TB_BUF]
    strb wzr, [x4, w3, uxtw]
    mov  w0, #1
    ret
3:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    str  x19, [sp, #16]
    mov  x19, x0

    mov  w0, w1
    mov  w1, w2
    bl   ui_keymap_translate
    cbz  w0, .utbk_ign_pop

    ldr  w3, [x19, #TB_LEN]
    ldr  w4, [x19, #TB_CAP]
    cmp  w3, w4
    b.ge .utbk_ign_pop
    ldr  x5, [x19, #TB_BUF]
    strb w0, [x5, w3, uxtw]
    add  w3, w3, #1
    strb wzr, [x5, w3, uxtw]
    str  w3, [x19, #TB_LEN]

    mov  w0, #1
    ldr  x19, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

.utbk_ign_pop:
    ldr  x19, [sp, #16]
    ldp  x29, x30, [sp], #32
.utbk_ign:
    mov  w0, #0
    ret
