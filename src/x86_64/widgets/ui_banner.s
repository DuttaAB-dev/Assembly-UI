# ==============================================================================
# assembly-ui Widget: Notification Banner (src/widgets/ui_banner.s)
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_banner_draw, ui_banner_hit

.extern draw_squircle, draw_rect, draw_string, draw_close_icon, gfx_draw_button

.section .rodata
ubn_bgs:
    .long COL_BAN_INFO_BG, COL_BAN_OK_BG, COL_BAN_WARN_BG, COL_BAN_ERR_BG
ubn_accents:
    .long COL_ACCENT, COL_GREEN, COL_AMBER, COL_DEST

.section .text

# ------------------------------------------------------------------------------
# ui_banner_draw(%rdi=&UI_BANNER)
# ------------------------------------------------------------------------------
ui_banner_draw:
    cmpl $0, BN_VISIBLE(%rdi)
    jne 1f
    ret
1:  push %rbx; push %r12; push %r13; push %r14; push %r15
    mov %rdi, %rbx

    mov BN_KIND(%rbx), %eax
    and $3, %eax
    lea ubn_bgs(%rip), %rcx; mov (%rcx, %rax, 4), %r8d
    lea ubn_accents(%rip), %rcx; mov (%rcx, %rax, 4), %r15d

    mov BN_X(%rbx), %r12d
    mov BN_Y(%rbx), %r13d
    mov BN_W(%rbx), %r14d

    # Tinted banner background
    mov %r12d, %edi; mov %r13d, %esi; mov %r14d, %edx; mov BN_H(%rbx), %ecx
    mov %r15d, %r9d
    sub $8, %rsp; movq $8, (%rsp); call draw_squircle; add $8, %rsp

    # Left 4px severity stripe
    mov %r12d, %edi; add $4, %edi
    mov %r13d, %esi; add $7, %esi
    mov $4, %edx; mov BN_H(%rbx), %ecx; sub $14, %ecx
    cmp $4, %ecx; jge 2f; mov $4, %ecx
2:  mov %r15d, %r8d; call draw_rect

    # Message string
    mov BN_MSG(%rbx), %rdx
    test %rdx, %rdx; jz .ubn_act
    mov %r12d, %edi; add $18, %edi
    mov BN_H(%rbx), %esi; sub $16, %esi; shr $1, %esi; add %r13d, %esi
    mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

.ubn_act:
    mov BN_ACT_LBL(%rbx), %r8
    test %r8, %r8; jz .ubn_dismiss

    mov $COL_BTN_IDLE, %r9d
    testl $1, BN_HOVER_MASK(%rbx); jz 3f; mov $COL_BTN_HOVER, %r9d
3:  mov %r12d, %edi; add %r14d, %edi; sub $82, %edi
    cmpl $0, BN_DISMISSIBLE(%rbx); je 4f; sub $32, %edi
4:  mov BN_H(%rbx), %esi; sub $28, %esi; shr $1, %esi; add %r13d, %esi
    mov $74, %edx; mov $28, %ecx
    pushq $1; push %r15; call gfx_draw_button; add $16, %rsp

.ubn_dismiss:
    cmpl $0, BN_DISMISSIBLE(%rbx); je .ubn_done
    mov $COL_BTN_IDLE, %r8d
    testl $2, BN_HOVER_MASK(%rbx); jz 5f; mov $COL_DEST, %r8d
5:  mov %r12d, %edi; add %r14d, %edi; sub $34, %edi
    mov BN_H(%rbx), %esi; sub $28, %esi; shr $1, %esi; add %r13d, %esi
    mov $28, %edx; mov $28, %ecx; mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp; movq $7, (%rsp); call draw_squircle; add $8, %rsp

    mov %r12d, %edi; add %r14d, %edi; sub $20, %edi
    mov BN_H(%rbx), %esi; shr $1, %esi; add %r13d, %esi
    call draw_close_icon

.ubn_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ------------------------------------------------------------------------------
# ui_banner_hit(%rdi=&UI_BANNER, %esi=mx, %edx=my) -> %eax
# Returns: 0=none, 1=action, 2=dismiss
# ------------------------------------------------------------------------------
ui_banner_hit:
    cmpl $0, BN_VISIBLE(%rdi); je .ubnh_none

    mov BN_H(%rdi), %ecx; sub $28, %ecx; shr $1, %ecx; add BN_Y(%rdi), %ecx
    cmp %ecx, %edx; jl .ubnh_none
    add $28, %ecx
    cmp %ecx, %edx; jge .ubnh_none

    cmpl $0, BN_DISMISSIBLE(%rdi); je 1f
    mov BN_X(%rdi), %eax; add BN_W(%rdi), %eax; sub $34, %eax
    cmp %eax, %esi; jl 1f
    add $28, %eax
    cmp %eax, %esi; jge 1f
    mov $2, %eax
    ret

1:  cmpq $0, BN_ACT_LBL(%rdi); je .ubnh_none
    mov BN_X(%rdi), %eax; add BN_W(%rdi), %eax; sub $82, %eax
    cmpl $0, BN_DISMISSIBLE(%rdi); je 2f; sub $32, %eax
2:  cmp %eax, %esi; jl .ubnh_none
    add $74, %eax
    cmp %eax, %esi; jge .ubnh_none
    mov $1, %eax
    ret

.ubnh_none:
    xor %eax, %eax
    ret
