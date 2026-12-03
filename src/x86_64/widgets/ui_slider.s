# ==============================================================================
# assembly-ui Widget: Sliders & Progress Bars (src/widgets/ui_slider.s)
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_slider_draw, ui_slider_scrub_x, ui_progressbar_draw

.extern draw_squircle

.section .text

# ------------------------------------------------------------------------------
# ui_slider_draw(%rdi=&UI_SLIDER)
# ------------------------------------------------------------------------------
ui_slider_draw:
    push %rbx; push %r12; push %r13; push %r14; push %r15
    mov %rdi, %rbx

    mov SL_X(%rbx), %r12d
    mov SL_W(%rbx), %r13d
    mov SL_H(%rbx), %r14d; sub $10, %r14d; shr $1, %r14d; add SL_Y(%rbx), %r14d

    mov $COL_ACCENT, %r15d
    mov SL_COLOR(%rbx), %eax
    test %eax, %eax; jz 1f; mov %eax, %r15d
1:
    # Track background
    mov %r12d, %edi; mov %r14d, %esi; mov %r13d, %edx; mov $10, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $5, (%rsp); call draw_squircle; add $8, %rsp

    # Filled span
    xor %eax, %eax
    mov SL_MAX(%rbx), %ecx
    test %ecx, %ecx; jle 2f
    mov %r13d, %eax; imul SL_VAL(%rbx), %eax
    xor %edx, %edx; div %ecx
2:  mov %eax, %ebx                       # ebx = fill_w (reuse rbx)
    cmp $10, %ebx; jl 3f
    mov %r12d, %edi; mov %r14d, %esi; mov %ebx, %edx; mov $10, %ecx
    mov %r15d, %r8d; mov %r15d, %r9d
    sub $8, %rsp; movq $5, (%rsp); call draw_squircle; add $8, %rsp

3:  # Circular 22x22 knob
    mov %r12d, %edi; add %ebx, %edi; sub $11, %edi
    mov %r14d, %esi; sub $6, %esi
    mov $22, %edx; mov $22, %ecx; mov $COL_TEXT_PRI, %r8d; mov %r15d, %r9d
    sub $8, %rsp; movq $11, (%rsp); call draw_squircle; add $8, %rsp

    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ------------------------------------------------------------------------------
# ui_slider_scrub_x(%rdi=&UI_SLIDER, %esi=mouse_x) -> %eax=new_val
# ------------------------------------------------------------------------------
ui_slider_scrub_x:
    mov SL_MAX(%rdi), %r8d
    test %r8d, %r8d; jg 1f; xor %eax, %eax; ret
1:  mov %esi, %eax; sub SL_X(%rdi), %eax
    test %eax, %eax; jns 2f; xor %eax, %eax
2:  mov SL_W(%rdi), %ecx
    test %ecx, %ecx; jg 3f; xor %eax, %eax; ret
3:  cmp %ecx, %eax; jle 4f; mov %ecx, %eax
4:  imul %r8d, %eax
    mov %ecx, %edx; shr $1, %edx; add %edx, %eax
    xor %edx, %edx; div %ecx
    cmp %r8d, %eax; jle 5f; mov %r8d, %eax
5:  mov %eax, SL_VAL(%rdi)
    ret

# ------------------------------------------------------------------------------
# ui_progressbar_draw(%edi=x, %esi=y, %edx=w, %ecx=h, %r8d=val, %r9d=max, 16(%rbp)=color)
# ------------------------------------------------------------------------------
ui_progressbar_draw:
    push %rbp; mov %rsp, %rbp
    push %r12; push %r13; push %r14; push %r15; push %rbx

    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d
    mov %ecx, %r15d
    mov %r8d, %ebx                       # val
    push %r9                             # max on stack

    mov %r15d, %eax; shr $1, %eax        # radius = h / 2
    push %rax
    mov %r12d, %edi; mov %r13d, %esi; mov %r14d, %edx; mov %r15d, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; mov %rax, (%rsp); call draw_squircle; add $8, %rsp
    pop %r10                             # radius
    pop %rcx                             # max

    test %ecx, %ecx; jle .upbd_done
    mov %r14d, %eax; imul %ebx, %eax
    xor %edx, %edx; div %ecx
    cmp %r15d, %eax; jl .upbd_done       # only fill when >= h for clean pill ends

    mov $COL_ACCENT, %r8d
    mov 16(%rbp), %r9d
    test %r9d, %r9d; jz 1f; mov %r9d, %r8d
1:  mov %r8d, %r9d
    mov %r12d, %edi; mov %r13d, %esi; mov %eax, %edx; mov %r15d, %ecx
    sub $8, %rsp; mov %r10, (%rsp); call draw_squircle; add $8, %rsp

.upbd_done:
    pop %rbx; pop %r15; pop %r14; pop %r13; pop %r12
    leave
    ret
