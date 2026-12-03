# ==============================================================================
# assembly-ui Widget: Editable Text Box & US Keymap (src/widgets/ui_textbox.s)
# ==============================================================================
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
.align 8
tb_mask_scratch:
    .skip 132

.section .text

# ------------------------------------------------------------------------------
# ui_keymap_translate(%edi=x11_keycode, %esi=shift) -> %eax (ASCII or 0)
# ------------------------------------------------------------------------------
ui_keymap_translate:
    cmp $0, %edi
    jl 2f
    cmp $127, %edi
    jg 2f
    lea ui_keymap_normal(%rip), %rax
    test %esi, %esi
    jz 1f
    lea ui_keymap_shift(%rip), %rax
1:  movzbl (%rax, %rdi), %eax
    ret
2:  xor %eax, %eax
    ret

# ------------------------------------------------------------------------------
# ui_textbox_draw(%rdi=&UI_TEXTBOX)
# ------------------------------------------------------------------------------
ui_textbox_draw:
    push %rbp
    mov %rsp, %rbp
    push %rbx; push %r12; push %r13; push %r14; push %r15
    sub $24, %rsp
    mov %rdi, (%rsp)                     # [rsp] = &tb

    mov TB_X(%rdi), %r12d
    mov TB_Y(%rdi), %r13d
    mov TB_W(%rdi), %r14d
    mov TB_H(%rdi), %r15d

    # Choose fill & border colors
    mov $COL_CODE_BG, %r8d
    mov $COL_BTN_BORDER, %r9d
    testl $TB_FLAG_ERROR, TB_FLAGS(%rdi)
    jz 1f
    mov $COL_BAN_ERR_BG, %r8d
    mov $COL_DEST, %r9d
    jmp 2f
1:  cmpl $0, TB_FOCUSED(%rdi)
    je 2f
    testl $TB_FLAG_READONLY, TB_FLAGS(%rdi)
    jnz 2f
    mov $COL_ACCENT, %r9d
2:  mov %r12d, %edi; mov %r13d, %esi; mov %r14d, %edx; mov %r15d, %ecx
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    mov (%rsp), %rdi
    # Optional inline clear [x] button
    testl $TB_FLAG_CLEAR, TB_FLAGS(%rdi)
    jz .utb_calc_maxw

    mov $COL_CODE_BG, %r8d
    cmpl $0, TB_HOVER_CLR(%rdi)
    je 1f
    mov $COL_BTN_HOVER, %r8d
1:  mov %r12d, %edi; add %r14d, %edi; sub $36, %edi
    mov %r15d, %esi; sub $28, %esi; shr $1, %esi; add %r13d, %esi
    mov $28, %edx; mov $28, %ecx; mov %r8d, %r9d
    sub $8, %rsp; movq $7, (%rsp); call draw_squircle; add $8, %rsp

    mov %r12d, %edi; add %r14d, %edi; sub $22, %edi
    mov %r15d, %esi; shr $1, %esi; add %r13d, %esi
    call draw_close_icon

.utb_calc_maxw:
    mov (%rsp), %rdi
    mov %r14d, %eax
    sub $26, %eax
    testl $TB_FLAG_CLEAR, TB_FLAGS(%rdi)
    jz 1f
    sub $36, %eax
1:  mov %eax, 8(%rsp)                    # [rsp+8] = max_text_w

    # Scale = 2 when height >= 40 and not read-only, else scale = 1
    mov $1, %ebx                         # ebx = scale
    cmp $40, %r15d
    jl 1f
    testl $TB_FLAG_READONLY, TB_FLAGS(%rdi)
    jnz 1f
    mov $2, %ebx
1:  mov %ebx, 12(%rsp)                   # [rsp+12] = scale

    cmpl $0, TB_LEN(%rdi)
    jg .utb_has_text

    # Placeholder
    xor %r14d, %r14d                     # text_w = 0
    mov TB_PH(%rdi), %rdx
    test %rdx, %rdx
    jz .utb_caret

    mov %r12d, %edi; add $14, %edi
    mov %r15d, %esi; sub $16, %esi; shr $1, %esi; add %r13d, %esi
    mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string
    jmp .utb_caret

.utb_has_text:
    mov TB_BUF(%rdi), %rbx
    test %rbx, %rbx
    jz .utb_done

    cmpl $0, TB_MASKED(%rdi)
    je .utb_scroll

    lea tb_mask_scratch(%rip), %r8
    mov TB_LEN(%rdi), %ecx
    cmp $127, %ecx; jle 1f; mov $127, %ecx
1:  xor %edx, %edx
2:  cmp %ecx, %edx; jge 3f
    movb $'*', (%r8, %rdx)
    inc %edx; jmp 2b
3:  movb $0, (%r8, %rdx)
    mov %r8, %rbx

.utb_scroll:
    mov %rbx, %rdi
    mov 12(%rsp), %esi
    call gfx_measure_string
    mov %eax, %r14d                      # r14d = text_w
    cmp 8(%rsp), %eax
    jle .utb_draw_str
    cmpb $0, (%rbx)
    je .utb_draw_str
    inc %rbx
    jmp .utb_scroll

.utb_draw_str:
    mov (%rsp), %rdi
    mov $COL_TEXT_PRI, %r8d
    testl $TB_FLAG_READONLY, TB_FLAGS(%rdi)
    jz 1f
    mov $COL_TEXT_SEC, %r8d
1:  mov 12(%rsp), %r9d                   # scale
    mov $16, %eax; imul %r9d, %eax
    mov %r15d, %esi; sub %eax, %esi; shr $1, %esi; add %r13d, %esi
    mov %r12d, %edi; add $14, %edi
    mov %rbx, %rdx
    call draw_string

.utb_caret:
    mov (%rsp), %rdi
    cmpl $0, TB_FOCUSED(%rdi)
    je .utb_done
    testl $TB_FLAG_READONLY, TB_FLAGS(%rdi)
    jnz .utb_done

    mov %r12d, %edi; add $15, %edi; add %r14d, %edi
    mov %r13d, %esi; add $8, %esi
    mov $2, %edx; mov %r15d, %ecx; sub $16, %ecx
    cmp $8, %ecx; jge 1f; mov $8, %ecx
1:  mov $COL_ACCENT, %r8d
    call draw_rect

.utb_done:
    add $24, %rsp
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# ui_textbox_click(%rdi=&UI_TEXTBOX, %esi=mx, %edx=my) -> %eax
# Returns: 0 = outside (unfocused), 1 = focused box, 2 = inline clear clicked
# ------------------------------------------------------------------------------
ui_textbox_click:
    testl $TB_FLAG_READONLY, TB_FLAGS(%rdi)
    jz 1f
    movl $0, TB_FOCUSED(%rdi)
    xor %eax, %eax
    ret
1:  mov TB_X(%rdi), %eax
    cmp %eax, %esi; jl .utbc_out
    add TB_W(%rdi), %eax
    cmp %eax, %esi; jge .utbc_out
    mov TB_Y(%rdi), %eax
    cmp %eax, %edx; jl .utbc_out
    add TB_H(%rdi), %eax
    cmp %eax, %edx; jge .utbc_out

    movl $1, TB_FOCUSED(%rdi)
    testl $TB_FLAG_CLEAR, TB_FLAGS(%rdi)
    jz .utbc_focus

    # Check clear button rect: (x + w - 36, y + (h-28)/2, 28, 28)
    mov TB_X(%rdi), %eax; add TB_W(%rdi), %eax; sub $36, %eax
    cmp %eax, %esi; jl .utbc_focus
    add $28, %eax
    cmp %eax, %esi; jge .utbc_focus
    mov TB_H(%rdi), %ecx; sub $28, %ecx; shr $1, %ecx; add TB_Y(%rdi), %ecx
    cmp %ecx, %edx; jl .utbc_focus
    add $28, %ecx
    cmp %ecx, %edx; jge .utbc_focus

    movl $0, TB_LEN(%rdi)
    mov TB_BUF(%rdi), %rax
    test %rax, %rax; jz 2f
    movb $0, (%rax)
2:  mov $2, %eax
    ret

.utbc_focus:
    mov $1, %eax
    ret
.utbc_out:
    movl $0, TB_FOCUSED(%rdi)
    xor %eax, %eax
    ret

# ------------------------------------------------------------------------------
# ui_textbox_handle_key(%rdi=&UI_TEXTBOX, %esi=keycode, %edx=shift) -> %eax
# Returns: 0 = ignored, 1 = text edited, 2 = Return (blurred), 3 = Esc (blurred)
# ------------------------------------------------------------------------------
ui_textbox_handle_key:
    cmpl $0, TB_FOCUSED(%rdi); je .utbk_ign
    testl $TB_FLAG_READONLY, TB_FLAGS(%rdi); jnz .utbk_ign

    cmp $9, %esi                         # Esc
    jne 1f
    movl $0, TB_FOCUSED(%rdi)
    mov $3, %eax
    ret
1:  cmp $36, %esi                        # Return
    jne 2f
    movl $0, TB_FOCUSED(%rdi)
    mov $2, %eax
    ret
2:  cmp $22, %esi                        # BackSpace
    jne 3f
    cmpl $0, TB_LEN(%rdi); jle .utbk_ign
    decl TB_LEN(%rdi)
    mov TB_LEN(%rdi), %eax
    mov TB_BUF(%rdi), %rcx
    movb $0, (%rcx, %rax)
    mov $1, %eax
    ret
3:  push %rdi
    mov %esi, %edi; mov %edx, %esi
    call ui_keymap_translate
    pop %rdi
    test %al, %al; jz .utbk_ign

    mov TB_LEN(%rdi), %ecx
    cmp TB_CAP(%rdi), %ecx; jge .utbk_ign
    mov TB_BUF(%rdi), %rdx
    movb %al, (%rdx, %rcx)
    movb $0, 1(%rdx, %rcx)
    incl TB_LEN(%rdi)
    mov $1, %eax
    ret

.utbk_ign:
    xor %eax, %eax
    ret
