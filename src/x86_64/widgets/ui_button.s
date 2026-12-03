# ==============================================================================
# assembly-ui Widget: Buttons (src/widgets/ui_button.s)
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_button_pick_fill, ui_button_draw, ui_button_draw_pill

.extern gfx_draw_button, gfx_measure_string, draw_squircle, draw_string

.section .text

# ------------------------------------------------------------------------------
# ui_button_pick_fill:
# Selects fill color based on hover_id / active_id state.
# Inputs:
#   %edi = hit_id, %esi = hover_id, %edx = active_id
#   %ecx = idle_col, %r8d = hover_col, %r9d = active_col
# Output:
#   %eax = chosen color
# ------------------------------------------------------------------------------
ui_button_pick_fill:
    cmp %edx, %edi
    jne 1f
    mov %r9d, %eax
    ret
1:  cmp %esi, %edi
    jne 2f
    mov %r8d, %eax
    ret
2:  mov %ecx, %eax
    ret

# ------------------------------------------------------------------------------
# ui_button_draw:
# Standard rounded squircle button (radius = 12px).
# Inputs:
#   %edi=x, %esi=y, %edx=w, %ecx=h, %r8=label, %r9d=fill
#   [rsp+8]=border, [rsp+16]=scale
# ------------------------------------------------------------------------------
ui_button_draw:
    jmp gfx_draw_button

# ------------------------------------------------------------------------------
# ui_button_draw_pill:
# Full pill-shaped button (radius = h / 2) with centered label.
# Inputs:
#   %edi=x, %esi=y, %edx=w, %ecx=h, %r8=label, %r9d=fill
#   16(%rbp)=border, 24(%rbp)=scale
# ------------------------------------------------------------------------------
ui_button_draw_pill:
    push %rbp
    mov %rsp, %rbp
    push %r12; push %r13; push %r14; push %r15; push %rbx

    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d
    mov %ecx, %r15d
    mov %r8, %rbx
    mov %r9d, %r8d
    mov 16(%rbp), %r9d

    mov %r15d, %eax
    shr $1, %eax
    sub $8, %rsp
    mov %rax, (%rsp)
    call draw_squircle
    add $8, %rsp

    test %rbx, %rbx
    jz .ubdp_done

    mov 24(%rbp), %esi
    test %esi, %esi
    jnz 1f
    mov $1, %esi
1:  push %rsi
    mov %rbx, %rdi
    call gfx_measure_string
    pop %rsi

    mov %r14d, %edi
    sub %eax, %edi
    shr $1, %edi
    add %r12d, %edi

    mov $16, %eax
    imul %esi, %eax
    mov %r15d, %edx
    sub %eax, %edx
    shr $1, %edx
    add %r13d, %edx

    mov %esi, %r9d
    mov %edx, %esi
    mov %rbx, %rdx
    mov $COL_TEXT_PRI, %r8d
    call draw_string

.ubdp_done:
    pop %rbx; pop %r15; pop %r14; pop %r13; pop %r12
    leave
    ret
