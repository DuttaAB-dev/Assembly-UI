# ==============================================================================
# assembly-ui Widget: Vertical Scrollbar (src/widgets/ui_scrollbar.s)
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_scrollbar_draw, ui_scrollbar_scrub_y, ui_scrollbar_hit

.extern draw_squircle

.section .text

# Internal helper: ui_sb_calc_thumb(%rdi=&sb) -> %eax=thumb_h, %edx=thumb_y, %ecx=max_off
ui_sb_calc_thumb:
    mov SB_H(%rdi), %r8d
    mov SB_TOTAL(%rdi), %r9d
    mov SB_VISIBLE(%rdi), %r10d
    mov %r9d, %ecx; sub %r10d, %ecx
    test %ecx, %ecx; jg 1f
    xor %ecx, %ecx
    mov %r8d, %eax
    mov SB_Y(%rdi), %edx
    ret
1:  mov %r8d, %eax; imul %r10d, %eax
    xor %edx, %edx; div %r9d
    cmp $20, %eax; jge 2f; mov $20, %eax
2:  cmp %r8d, %eax; jle 3f; mov %r8d, %eax
3:  mov %eax, %r10d                      # r10d = thumb_h
    mov %r8d, %eax; sub %r10d, %eax      # travel = h - thumb_h
    imul SB_OFFSET(%rdi), %eax
    xor %edx, %edx; div %ecx
    add SB_Y(%rdi), %eax
    mov %eax, %edx                       # thumb_y
    mov %r10d, %eax                      # thumb_h
    ret

# ------------------------------------------------------------------------------
# ui_scrollbar_draw(%rdi=&UI_SCROLLBAR)
# ------------------------------------------------------------------------------
ui_scrollbar_draw:
    push %rbx; push %r12; push %r13; push %r14
    mov %rdi, %rbx

    # Radius = w / 2
    mov SB_W(%rbx), %r14d; shr $1, %r14d

    mov SB_X(%rbx), %edi; mov SB_Y(%rbx), %esi
    mov SB_W(%rbx), %edx; mov SB_H(%rbx), %ecx
    mov $COL_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; mov %r14, (%rsp); call draw_squircle; add $8, %rsp

    mov %rbx, %rdi
    call ui_sb_calc_thumb
    mov %eax, %r12d                      # thumb_h
    mov %edx, %r13d                      # thumb_y

    mov $COL_TEXT_SEC, %r8d
    cmpl $0, SB_ACTIVE(%rbx); je 1f; mov $COL_ACCENT, %r8d
1:  mov SB_X(%rbx), %edi; mov %r13d, %esi
    mov SB_W(%rbx), %edx; mov %r12d, %ecx
    mov %r8d, %r9d
    sub $8, %rsp; mov %r14, (%rsp); call draw_squircle; add $8, %rsp

    pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ------------------------------------------------------------------------------
# ui_scrollbar_scrub_y(%rdi=&UI_SCROLLBAR, %esi=mouse_y) -> %eax=new_offset
# ------------------------------------------------------------------------------
ui_scrollbar_scrub_y:
    push %rsi; push %rdi
    call ui_sb_calc_thumb                # eax=thumb_h, ecx=max_off
    pop %rdi; pop %rsi

    test %ecx, %ecx; jg 1f
    movl $0, SB_OFFSET(%rdi); xor %eax, %eax; ret

1:  mov %eax, %r8d; shr $1, %r8d         # thumb_h / 2
    mov SB_H(%rdi), %r9d; sub %eax, %r9d # travel = h - thumb_h
    test %r9d, %r9d; jg 2f
    movl $0, SB_OFFSET(%rdi); xor %eax, %eax; ret

2:  mov %esi, %edx; sub SB_Y(%rdi), %edx; sub %r8d, %edx
    test %edx, %edx; jns 3f; xor %edx, %edx
3:  cmp %r9d, %edx; jle 4f; mov %r9d, %edx
4:  mov %edx, %eax; imul %ecx, %eax
    mov %r9d, %r8d; shr $1, %r8d; add %r8d, %eax
    xor %edx, %edx; div %r9d
    cmp %ecx, %eax; jle 5f; mov %ecx, %eax
5:  mov %eax, SB_OFFSET(%rdi)
    ret

# ------------------------------------------------------------------------------
# ui_scrollbar_hit(%rdi=&UI_SCROLLBAR, %esi=mx, %edx=my) -> %eax (0/1)
# ------------------------------------------------------------------------------
ui_scrollbar_hit:
    mov SB_X(%rdi), %eax; sub $4, %eax
    cmp %eax, %esi; jl 1f
    add SB_W(%rdi), %eax; add $8, %eax
    cmp %eax, %esi; jge 1f
    mov SB_Y(%rdi), %eax
    cmp %eax, %edx; jl 1f
    add SB_H(%rdi), %eax
    cmp %eax, %edx; jge 1f
    mov $1, %eax; ret
1:  xor %eax, %eax; ret
