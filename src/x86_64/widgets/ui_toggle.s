# ==============================================================================
# assembly-ui Widget: Switches, Checkboxes & Radio Buttons (src/widgets/ui_toggle.s)
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_switch_draw, ui_checkbox_draw, ui_radio_draw

.extern draw_squircle, draw_string

.section .rodata
str_ui_chk_mark: .asciz "x"

.section .text

# ------------------------------------------------------------------------------
# ui_switch_draw(%edi=x, %esi=y, %edx=on_off, %ecx=accent_col_or_0)
# Draws a 46x24 Adwaita pill switch with 18x18 sliding circular knob.
# ------------------------------------------------------------------------------
ui_switch_draw:
    push %r12; push %r13; push %r14
    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d

    mov $COL_ACCENT, %r8d
    test %ecx, %ecx; jz 1f; mov %ecx, %r8d
1:  test %r14d, %r14d; jnz 2f
    mov $COL_BTN_HOVER, %r8d
2:  mov %r8d, %r9d
    mov %r12d, %edi; mov %r13d, %esi; mov $46, %edx; mov $24, %ecx
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov %r12d, %edi; add $3, %edi
    test %r14d, %r14d; jz 3f; add $22, %edi
3:  mov %r13d, %esi; add $3, %esi
    mov $18, %edx; mov $18, %ecx
    mov $COL_TEXT_PRI, %r8d; mov $COL_TEXT_PRI, %r9d
    sub $8, %rsp; movq $9, (%rsp); call draw_squircle; add $8, %rsp

    pop %r14; pop %r13; pop %r12
    ret

# ------------------------------------------------------------------------------
# ui_checkbox_draw(%edi=x, %esi=y, %edx=checked, %rcx=label_or_0, %r8d=accent_or_0)
# Draws a 20x20 rounded checkbox + optional label at x+28.
# ------------------------------------------------------------------------------
ui_checkbox_draw:
    push %r12; push %r13; push %r14; push %r15
    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d
    mov %rcx, %r15

    mov $COL_BG, %rax
    mov $COL_TEXT_SEC, %r9d
    test %r14d, %r14d; jz 2f
    mov $COL_ACCENT, %rax
    test %r8d, %r8d; jz 1f; mov %r8d, %eax
1:  mov %eax, %r9d
2:  mov %r12d, %edi; mov %r13d, %esi; mov $20, %edx; mov $20, %ecx; mov %eax, %r8d
    sub $8, %rsp; movq $5, (%rsp); call draw_squircle; add $8, %rsp

    test %r14d, %r14d; jz 3f
    mov %r12d, %edi; add $6, %edi; mov %r13d, %esi; add $2, %esi
    lea str_ui_chk_mark(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

3:  test %r15, %r15; jz .ucd_done
    mov %r12d, %edi; add $28, %edi; mov %r13d, %esi; add $2, %esi
    mov %r15, %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

.ucd_done:
    pop %r15; pop %r14; pop %r13; pop %r12
    ret

# ------------------------------------------------------------------------------
# ui_radio_draw(%edi=x, %esi=y, %edx=selected, %rcx=label_or_0, %r8d=accent_or_0)
# Draws a 20x20 circular radio button + optional label at x+28.
# ------------------------------------------------------------------------------
ui_radio_draw:
    push %r12; push %r13; push %r14; push %r15
    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d
    mov %rcx, %r15

    mov $COL_BG, %rax
    mov $COL_TEXT_SEC, %r9d
    test %r14d, %r14d; jz 2f
    mov $COL_ACCENT, %rax
    test %r8d, %r8d; jz 1f; mov %r8d, %eax
1:  mov %eax, %r9d
2:  mov %r12d, %edi; mov %r13d, %esi; mov $20, %edx; mov $20, %ecx; mov %eax, %r8d
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    test %r14d, %r14d; jz 3f
    mov %r12d, %edi; add $6, %edi; mov %r13d, %esi; add $6, %esi
    mov $8, %edx; mov $8, %ecx; mov $COL_TEXT_PRI, %r8d; mov $COL_TEXT_PRI, %r9d
    sub $8, %rsp; movq $4, (%rsp); call draw_squircle; add $8, %rsp

3:  test %r15, %r15; jz .urd_done
    mov %r12d, %edi; add $28, %edi; mov %r13d, %esi; add $2, %esi
    mov %r15, %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

.urd_done:
    pop %r15; pop %r14; pop %r13; pop %r12
    ret
