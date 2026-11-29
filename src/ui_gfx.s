# ==============================================================================
# assembly-ui: Pure x86_64 2D Rasterizer, Typography & Widgets (src/ui_gfx.s)
# ==============================================================================
.include "src/ui_defs.inc"

.global gfx_clear, gfx_draw_window_bg, gfx_draw_headerbar, gfx_draw_button
.global gfx_measure_string
.global draw_rect, blend_pixel, draw_squircle, draw_glyph, draw_string
.global draw_clock_icon, draw_close_icon, font_data

.extern win_w, win_h, fb_ptr, ui_strlen

.section .rodata
.align 16
font_data:
    .incbin "assets/font.bin"

.section .text

# ------------------------------------------------------------------------------
# gfx_clear:
# Fills entire framebuffer with 32-bit color %edi.
# ------------------------------------------------------------------------------
gfx_clear:
    mov %edi, %eax
    mov fb_ptr(%rip), %rdi
    mov win_w(%rip), %ecx
    imul win_h(%rip), %ecx
    rep stosl
    ret

# ------------------------------------------------------------------------------
# gfx_draw_window_bg:
# Clears framebuffer to %edi and draws outer 16px rounded window card with
# subtle 1px border (%esi, e.g. COL_WIN_BORDER).
# ------------------------------------------------------------------------------
gfx_draw_window_bg:
    push %rbp
    mov %rsp, %rbp
    push %rbx
    push %r12
    mov %edi, %ebx                       # fill
    mov %esi, %r12d                      # border
    call gfx_clear

    xor %edi, %edi
    xor %esi, %esi
    mov win_w(%rip), %edx
    mov win_h(%rip), %ecx
    mov %ebx, %r8d
    mov %r12d, %r9d
    sub $8, %rsp
    movq $16, (%rsp)
    call draw_squircle
    add $8, %rsp

    pop %r12
    pop %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# gfx_measure_string:
# Returns pixel width of null-terminated string %rdi at scale %esi in %eax.
# ------------------------------------------------------------------------------
gfx_measure_string:
    push %rsi
    call ui_strlen
    pop %rsi
    imul $8, %eax
    imul %esi, %eax
    ret

# ------------------------------------------------------------------------------
# gfx_draw_headerbar:
# Renders a 50px Libadwaita CSD HeaderBar.
# Inputs:
#   %rdi = null-terminated title string pointer
#   %esi = show_menu_btn (0 or 1)
#   %edx = hover_mask (bit 0 = menu hovered, bit 1 = close hovered)
# ------------------------------------------------------------------------------
gfx_draw_headerbar:
    push %rbp
    mov %rsp, %rbp
    push %rbx
    push %r12
    push %r13
    mov %rdi, %r12                       # title ptr
    mov %esi, %ebx                       # show_menu_btn
    mov %edx, %r13d                      # hover_mask

    # Separator line at y = 50
    xor %edi, %edi
    mov $50, %esi
    mov win_w(%rip), %edx
    mov $1, %ecx
    mov $COL_SEP, %r8d
    call draw_rect

    # Optional menu button on left (12, 8, 36x34, r=10)
    test %ebx, %ebx
    jz .hb_title
    mov $COL_BTN_IDLE, %r8d
    test $1, %r13d
    jz 1f
    mov $COL_BTN_HOVER, %r8d
1:  mov $12, %edi
    mov $8, %esi
    mov $36, %edx
    mov $34, %ecx
    mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp
    movq $10, (%rsp)
    call draw_squircle
    add $8, %rsp

    mov $20, %edi; mov $18, %esi; mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    mov $20, %edi; mov $24, %esi; mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    mov $20, %edi; mov $30, %esi; mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect

.hb_title:
    test %r12, %r12
    jz .hb_close
    mov %r12, %rdi
    mov $1, %esi
    call gfx_measure_string
    mov win_w(%rip), %edi
    sub %eax, %edi
    shr $1, %edi
    mov $17, %esi
    mov %r12, %rdx
    mov $COL_TEXT_PRI, %r8d
    mov $1, %r9d
    call draw_string

.hb_close:
    mov win_w(%rip), %edi
    sub $48, %edi
    mov $8, %esi
    mov $36, %edx
    mov $34, %ecx
    mov $COL_BTN_IDLE, %r8d
    test $2, %r13d
    jz 1f
    mov $COL_BTN_HOVER, %r8d
1:  mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp
    movq $17, (%rsp)
    call draw_squircle
    add $8, %rsp

    mov win_w(%rip), %edi
    sub $30, %edi
    mov $25, %esi
    call draw_close_icon

    pop %r13
    pop %r12
    pop %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# gfx_draw_button:
# Draws a rounded squircle button with horizontally & vertically centered label.
# Inputs:
#   %edi = x, %esi = y, %edx = w, %ecx = h
#   %r8  = label string ptr
#   %r9d = fill color
#   16(%rbp) = border color
#   24(%rbp) = scale (1 or 2)
# ------------------------------------------------------------------------------
gfx_draw_button:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %r15
    push %rbx

    mov %edi, %r12d                      # x
    mov %esi, %r13d                      # y
    mov %edx, %r14d                      # w
    mov %ecx, %r15d                      # h
    mov %r8, %rbx                        # label
    mov %r9d, %r8d                       # fill
    mov 16(%rbp), %r9d                   # border

    sub $8, %rsp
    movq $12, (%rsp)                     # radius = 12px
    call draw_squircle
    add $8, %rsp

    test %rbx, %rbx
    jz .gdb_done

    mov 24(%rbp), %esi                   # scale
    test %esi, %esi
    jnz 1f
    mov $1, %esi
1:
    push %rsi
    mov %rbx, %rdi
    call gfx_measure_string              # %eax = text_w
    pop %rsi

    mov %r14d, %edi
    sub %eax, %edi
    shr $1, %edi
    add %r12d, %edi                      # centered x

    mov $16, %eax
    imul %esi, %eax                      # text_h = 16 * scale
    mov %r15d, %edx
    sub %eax, %edx
    shr $1, %edx
    add %r13d, %edx                      # centered y

    mov %esi, %r9d                       # scale
    mov %edx, %esi
    mov %rbx, %rdx
    mov $COL_TEXT_PRI, %r8d
    call draw_string

.gdb_done:
    pop %rbx
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# draw_rect:
# Inputs: %edi = x, %esi = y, %edx = w, %ecx = h, %r8d = color
# ------------------------------------------------------------------------------
draw_rect:
    push %r12
    push %r13
    push %r14
    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d
.dr_loop:
    test %ecx, %ecx
    jle .dr_done
    cmp win_h(%rip), %r13d
    jge .dr_done
    test %r13d, %r13d
    jl .dr_skip_row
    push %rcx
    mov %r13d, %eax
    imul win_w(%rip), %eax
    add %r12d, %eax
    shl $2, %rax
    add fb_ptr(%rip), %rax
    mov %rax, %rdi
    mov %r8d, %eax
    mov %r14d, %ecx
    rep stosl
    pop %rcx
.dr_skip_row:
    inc %r13d
    dec %ecx
    jmp .dr_loop
.dr_done:
    pop %r14
    pop %r13
    pop %r12
    ret

# ------------------------------------------------------------------------------
# blend_pixel:
# Inputs: %edi = bg (0x00RRGGBB), %esi = fg (0x00RRGGBB), %edx = alpha (0..255)
# Output: %eax = blended pixel
# ------------------------------------------------------------------------------
blend_pixel:
    test %edx, %edx
    jle .bp_ret_bg
    cmp $255, %edx
    jge .bp_ret_fg

    mov %edi, %eax
    shr $16, %eax
    and $0xFF, %eax
    mov %esi, %ecx
    shr $16, %ecx
    and $0xFF, %ecx
    sub %eax, %ecx
    imul %edx, %ecx
    add $128, %ecx
    sar $8, %ecx
    add %ecx, %eax
    shl $16, %eax
    mov %eax, %r8d

    mov %edi, %eax
    shr $8, %eax
    and $0xFF, %eax
    mov %esi, %ecx
    shr $8, %ecx
    and $0xFF, %ecx
    sub %eax, %ecx
    imul %edx, %ecx
    add $128, %ecx
    sar $8, %ecx
    add %ecx, %eax
    shl $8, %eax
    or %eax, %r8d

    mov %edi, %eax
    and $0xFF, %eax
    mov %esi, %ecx
    and $0xFF, %ecx
    sub %eax, %ecx
    imul %edx, %ecx
    add $128, %ecx
    sar $8, %ecx
    add %ecx, %eax
    or %r8d, %eax
    ret

.bp_ret_bg:
    mov %edi, %eax
    ret
.bp_ret_fg:
    mov %esi, %eax
    ret

# ------------------------------------------------------------------------------
# draw_squircle:
# Inputs: %edi=x, %esi=y, %edx=w, %ecx=h, %r8d=fill, %r9d=border, 16(%rbp)=r
# ------------------------------------------------------------------------------
draw_squircle:
    push %rbp
    mov %rsp, %rbp
    sub $112, %rsp
    mov %r12, -8(%rbp)
    mov %r13, -16(%rbp)
    mov %r14, -24(%rbp)
    mov %r15, -32(%rbp)
    mov %rbx, -40(%rbp)

    mov %edi, %r12d
    mov %esi, %r13d
    mov %edx, %r14d
    mov %ecx, %r15d
    mov 16(%rbp), %ebx

    mov %r8d, -48(%rbp)
    mov %r9d, -56(%rbp)

    test %r14d, %r14d
    jle .sq_done
    test %r15d, %r15d
    jle .sq_done
    test %ebx, %ebx
    jle .sq_fallback

    mov %r14d, %eax
    shr $1, %eax
    cmp %eax, %ebx
    cmovg %eax, %ebx
    mov %r15d, %eax
    shr $1, %eax
    cmp %eax, %ebx
    cmovg %eax, %ebx

    mov %ebx, %eax
    imul %ebx, %eax
    shl $4, %eax
    mov %eax, -64(%rbp)

    lea -1(%ebx), %eax
    test %eax, %eax
    jle .sq_no_rin
    imul %eax, %eax
    shl $4, %eax
    jmp .sq_store_rin
.sq_no_rin:
    xor %eax, %eax
.sq_store_rin:
    mov %eax, -72(%rbp)

    movl $0, -80(%rbp)
.sq_row_loop:
    mov -80(%rbp), %eax
    cmp %r15d, %eax
    jge .sq_done

    mov %r13d, %edx
    add %eax, %edx
    cmp win_h(%rip), %edx
    jge .sq_row_next
    test %edx, %edx
    jl .sq_row_next

    mov $-1, %ecx
    cmp %ebx, %eax
    jge .sq_chk_by
    mov %ebx, %ecx
    sub $1, %ecx
    sub %eax, %ecx
    jmp .sq_got_qy
.sq_chk_by:
    mov %r15d, %esi
    sub %ebx, %esi
    cmp %esi, %eax
    jl .sq_got_qy
    mov %eax, %ecx
    sub %esi, %ecx
.sq_got_qy:
    mov %ecx, -88(%rbp)

    imul win_w(%rip), %edx
    add %r12d, %edx
    shl $2, %rdx
    add fb_ptr(%rip), %rdx
    mov %rdx, -104(%rbp)

    movl $0, -96(%rbp)
.sq_col_loop:
    mov -96(%rbp), %eax
    cmp %r14d, %eax
    jge .sq_row_next

    mov %r12d, %edx
    add %eax, %edx
    cmp win_w(%rip), %edx
    jge .sq_col_next
    test %edx, %edx
    jl .sq_col_next

    mov $-1, %ecx
    cmp %ebx, %eax
    jge .sq_chk_rx
    mov %ebx, %ecx
    sub $1, %ecx
    sub %eax, %ecx
    jmp .sq_got_qx
.sq_chk_rx:
    mov %r14d, %esi
    sub %ebx, %esi
    cmp %esi, %eax
    jl .sq_got_qx
    mov %eax, %ecx
    sub %esi, %ecx
.sq_got_qx:
    test %ecx, %ecx
    jl .sq_straight
    cmpl $0, -88(%rbp)
    jl .sq_straight

    lea 1(,%rcx,4), %esi
    imul %esi, %esi
    lea 3(,%rcx,4), %edi
    imul %edi, %edi

    mov -88(%rbp), %ecx
    lea 1(,%rcx,4), %edx
    imul %edx, %edx
    lea 3(,%rcx,4), %ecx
    imul %ecx, %ecx

    lea (%rsi, %rdx), %r8d
    lea (%rdi, %rdx), %r9d
    lea (%rsi, %rcx), %r10d
    lea (%rdi, %rcx), %r11d

    mov -64(%rbp), %eax
    xor %ecx, %ecx
    cmp %eax, %r8d;  jg 1f; inc %ecx
1:  cmp %eax, %r9d;  jg 2f; inc %ecx
2:  cmp %eax, %r10d; jg 3f; inc %ecx
3:  cmp %eax, %r11d; jg 4f; inc %ecx
4:
    test %ecx, %ecx
    jz .sq_col_next
    cmp $4, %ecx
    je .sq_eval_inner

    shl $6, %ecx
    mov -104(%rbp), %rax
    mov (%rax), %edi
    mov -56(%rbp), %esi
    mov %ecx, %edx
    call blend_pixel
    mov -104(%rbp), %rdx
    mov %eax, (%rdx)
    jmp .sq_col_next

.sq_eval_inner:
    mov -56(%rbp), %eax
    cmp -48(%rbp), %eax
    je .sq_write_fill

    mov -72(%rbp), %eax
    xor %ecx, %ecx
    cmp %eax, %r8d;  jg 1f; inc %ecx
1:  cmp %eax, %r9d;  jg 2f; inc %ecx
2:  cmp %eax, %r10d; jg 3f; inc %ecx
3:  cmp %eax, %r11d; jg 4f; inc %ecx
4:
    cmp $4, %ecx
    je .sq_write_fill
    test %ecx, %ecx
    jz .sq_write_border

    shl $6, %ecx
    mov -56(%rbp), %edi
    mov -48(%rbp), %esi
    mov %ecx, %edx
    call blend_pixel
    mov -104(%rbp), %rdx
    mov %eax, (%rdx)
    jmp .sq_col_next

.sq_straight:
    mov -96(%rbp), %eax
    test %eax, %eax
    jz .sq_write_border
    mov %r14d, %edx
    dec %edx
    cmp %edx, %eax
    je .sq_write_border

    mov -80(%rbp), %eax
    test %eax, %eax
    jz .sq_write_border
    mov %r15d, %edx
    dec %edx
    cmp %edx, %eax
    je .sq_write_border

.sq_write_fill:
    mov -48(%rbp), %eax
    mov -104(%rbp), %rdx
    mov %eax, (%rdx)
    jmp .sq_col_next

.sq_write_border:
    mov -56(%rbp), %eax
    mov -104(%rbp), %rdx
    mov %eax, (%rdx)

.sq_col_next:
    addq $4, -104(%rbp)
    incl -96(%rbp)
    jmp .sq_col_loop

.sq_row_next:
    incl -80(%rbp)
    jmp .sq_row_loop

.sq_fallback:
    mov %r12d, %edi
    mov %r13d, %esi
    mov %r14d, %edx
    mov %r15d, %ecx
    mov -48(%rbp), %r8d
    call draw_rect

.sq_done:
    mov -8(%rbp), %r12
    mov -16(%rbp), %r13
    mov -24(%rbp), %r14
    mov -32(%rbp), %r15
    mov -40(%rbp), %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# draw_glyph:
# Inputs: %edi=x, %esi=y, %edx=glyph_id, %r8d=color, %r9d=scale (1, 2, or 3)
# ------------------------------------------------------------------------------
draw_glyph:
    push %rbp
    mov %rsp, %rbp
    sub $80, %rsp
    mov %r12, -8(%rbp)
    mov %r13, -16(%rbp)
    mov %r14, -24(%rbp)
    mov %r15, -32(%rbp)
    mov %rbx, -40(%rbp)

    mov %edi, %r12d
    mov %esi, %r13d
    mov %r8d, -48(%rbp)
    mov %r9d, -56(%rbp)

    sub $32, %edx
    cmp $105, %edx
    ja .dg_ret

    shl $9, %rdx
    lea font_data(%rip), %r14
    add %rdx, %r14

    cmpl $2, -56(%rbp)
    je .dg_scale2
    cmpl $3, -56(%rbp)
    je .dg_scale3

    movl $0, -80(%rbp)
.dg_s1_row_loop:
    mov -80(%rbp), %eax
    cmp $16, %eax
    jge .dg_ret

    mov %r13d, %edx
    add %eax, %edx
    cmp win_h(%rip), %edx
    jge .dg_s1_row_next
    test %edx, %edx
    jl .dg_s1_row_next

    imul win_w(%rip), %edx
    add %r12d, %edx
    shl $2, %rdx
    add fb_ptr(%rip), %rdx
    mov %rdx, -72(%rbp)

    movl $0, -64(%rbp)
.dg_s1_col_loop:
    mov -64(%rbp), %eax
    cmp $8, %eax
    jge .dg_s1_row_next

    mov %r12d, %edx
    add %eax, %edx
    cmp win_w(%rip), %edx
    jge .dg_s1_col_next
    test %edx, %edx
    jl .dg_s1_col_next

    mov -80(%rbp), %ecx
    shl $5, %ecx
    mov -64(%rbp), %edx
    shl $1, %edx
    add %edx, %ecx

    movzbl (%r14, %rcx), %eax
    movzbl 1(%r14, %rcx), %edx; add %edx, %eax
    movzbl 16(%r14, %rcx), %edx; add %edx, %eax
    movzbl 17(%r14, %rcx), %edx; add %edx, %eax
    add $2, %eax
    shr $2, %eax

    test %eax, %eax
    jz .dg_s1_col_next
    cmp $255, %eax
    je .dg_s1_solid

    mov -72(%rbp), %rdx
    mov (%rdx), %edi
    mov -48(%rbp), %esi
    mov %eax, %edx
    call blend_pixel
    mov -72(%rbp), %rdx
    mov %eax, (%rdx)
    jmp .dg_s1_col_next

.dg_s1_solid:
    mov -48(%rbp), %eax
    mov -72(%rbp), %rdx
    mov %eax, (%rdx)

.dg_s1_col_next:
    addq $4, -72(%rbp)
    incl -64(%rbp)
    jmp .dg_s1_col_loop

.dg_s1_row_next:
    incl -80(%rbp)
    jmp .dg_s1_row_loop

.dg_scale2:
    movl $0, -80(%rbp)
.dg_s2_row_loop:
    mov -80(%rbp), %eax
    cmp $32, %eax
    jge .dg_ret

    mov %r13d, %edx
    add %eax, %edx
    cmp win_h(%rip), %edx
    jge .dg_s2_row_next
    test %edx, %edx
    jl .dg_s2_row_next

    imul win_w(%rip), %edx
    add %r12d, %edx
    shl $2, %rdx
    add fb_ptr(%rip), %rdx
    mov %rdx, -72(%rbp)

    movl $0, -64(%rbp)
.dg_s2_col_loop:
    mov -64(%rbp), %eax
    cmp $16, %eax
    jge .dg_s2_row_next

    mov %r12d, %edx
    add %eax, %edx
    cmp win_w(%rip), %edx
    jge .dg_s2_col_next
    test %edx, %edx
    jl .dg_s2_col_next

    mov -80(%rbp), %ecx
    shl $4, %ecx
    add -64(%rbp), %ecx
    movzbq (%r14, %rcx), %rax

    test %eax, %eax
    jz .dg_s2_col_next
    cmp $255, %eax
    je .dg_s2_solid

    mov -72(%rbp), %rdx
    mov (%rdx), %edi
    mov -48(%rbp), %esi
    mov %eax, %edx
    call blend_pixel
    mov -72(%rbp), %rdx
    mov %eax, (%rdx)
    jmp .dg_s2_col_next

.dg_s2_solid:
    mov -48(%rbp), %eax
    mov -72(%rbp), %rdx
    mov %eax, (%rdx)

.dg_s2_col_next:
    addq $4, -72(%rbp)
    incl -64(%rbp)
    jmp .dg_s2_col_loop

.dg_s2_row_next:
    incl -80(%rbp)
    jmp .dg_s2_row_loop

.dg_scale3:
    movl $0, -80(%rbp)
.dg_s3_row_loop:
    mov -80(%rbp), %eax
    cmp $48, %eax
    jge .dg_ret

    mov %r13d, %edx
    add %eax, %edx
    cmp win_h(%rip), %edx
    jge .dg_s3_row_next
    test %edx, %edx
    jl .dg_s3_row_next

    imul win_w(%rip), %edx
    add %r12d, %edx
    shl $2, %rdx
    add fb_ptr(%rip), %rdx
    mov %rdx, -72(%rbp)

    movl $0, -64(%rbp)
.dg_s3_col_loop:
    mov -64(%rbp), %eax
    cmp $24, %eax
    jge .dg_s3_row_next

    mov %r12d, %edx
    add %eax, %edx
    cmp win_w(%rip), %edx
    jge .dg_s3_col_next
    test %edx, %edx
    jl .dg_s3_col_next

    mov -80(%rbp), %eax
    shl $1, %eax
    xor %edx, %edx
    mov $3, %ecx
    div %ecx
    shl $4, %eax

    mov -64(%rbp), %ecx
    shl $1, %ecx
    mov %eax, -44(%rbp)
    mov %ecx, %eax
    xor %edx, %edx
    mov $3, %ecx
    div %ecx
    add -44(%rbp), %eax

    movzbq (%r14, %rax), %rax
    test %eax, %eax
    jz .dg_s3_col_next
    cmp $255, %eax
    je .dg_s3_solid

    mov -72(%rbp), %rdx
    mov (%rdx), %edi
    mov -48(%rbp), %esi
    mov %eax, %edx
    call blend_pixel
    mov -72(%rbp), %rdx
    mov %eax, (%rdx)
    jmp .dg_s3_col_next

.dg_s3_solid:
    mov -48(%rbp), %eax
    mov -72(%rbp), %rdx
    mov %eax, (%rdx)

.dg_s3_col_next:
    addq $4, -72(%rbp)
    incl -64(%rbp)
    jmp .dg_s3_col_loop

.dg_s3_row_next:
    incl -80(%rbp)
    jmp .dg_s3_row_loop

.dg_ret:
    mov -8(%rbp), %r12
    mov -16(%rbp), %r13
    mov -24(%rbp), %r14
    mov -32(%rbp), %r15
    mov -40(%rbp), %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# draw_string:
# Inputs: %edi=x, %esi=y, %rdx=string_ptr, %r8d=color, %r9d=scale
# ------------------------------------------------------------------------------
draw_string:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %r15
    push %rbx

    mov %edi, %r12d
    mov %esi, %r13d
    mov %rdx, %r14
    mov %r8d, %ebx
    mov %r9d, %r15d

.ds_loop:
    movzbq (%r14), %rdx
    test %dl, %dl
    jz .ds_done

    mov %r12d, %edi
    mov %r13d, %esi
    mov %ebx, %r8d
    mov %r15d, %r9d
    call draw_glyph

    mov $8, %eax
    imul %r15d, %eax
    add %eax, %r12d
    inc %r14
    jmp .ds_loop

.ds_done:
    pop %rbx
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# draw_clock_icon & draw_close_icon
# Inputs: %edi = center_x, %esi = center_y
# ------------------------------------------------------------------------------
draw_clock_icon:
    push %rbp
    mov %rsp, %rbp
    sub $32, %rsp
    mov %edi, -12(%rbp)
    mov %esi, -16(%rbp)

    movl $-9, -4(%rbp)
.dci_y_loop:
    cmpl $10, -4(%rbp)
    jge .dci_hands
    movl $-9, -8(%rbp)
.dci_x_loop:
    cmpl $10, -8(%rbp)
    jge .dci_y_next

    mov -8(%rbp), %eax
    imul %eax, %eax
    mov -4(%rbp), %edx
    imul %edx, %edx
    add %edx, %eax
    cmp $42, %eax
    jl .dci_x_next
    cmp $72, %eax
    jg .dci_x_next

    mov -16(%rbp), %eax
    add -4(%rbp), %eax
    imul win_w(%rip), %eax
    add -12(%rbp), %eax
    add -8(%rbp), %eax
    shl $2, %rax
    add fb_ptr(%rip), %rax
    movl $COL_TEXT_PRI, (%rax)

.dci_x_next:
    incl -8(%rbp)
    jmp .dci_x_loop
.dci_y_next:
    incl -4(%rbp)
    jmp .dci_y_loop

.dci_hands:
    mov -12(%rbp), %edi; dec %edi
    mov -16(%rbp), %esi; sub $6, %esi
    mov $2, %edx; mov $7, %ecx; mov $COL_TEXT_PRI, %r8d
    call draw_rect

    mov -12(%rbp), %edi
    mov -16(%rbp), %esi; dec %esi
    mov $6, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d
    call draw_rect
    leave
    ret

draw_close_icon:
    push %rbp
    mov %rsp, %rbp
    sub $32, %rsp
    mov %edi, -8(%rbp)
    mov %esi, -12(%rbp)
    movl $-5, -4(%rbp)
.dcr_loop:
    cmpl $6, -4(%rbp)
    jge .dcr_done
    mov -4(%rbp), %edx

    mov -12(%rbp), %eax
    add %edx, %eax
    imul win_w(%rip), %eax
    add -8(%rbp), %eax
    add %edx, %eax
    shl $2, %rax
    add fb_ptr(%rip), %rax
    movl $COL_TEXT_PRI, (%rax)
    movl $COL_TEXT_PRI, 4(%rax)

    mov -12(%rbp), %eax
    sub %edx, %eax
    imul win_w(%rip), %eax
    add -8(%rbp), %eax
    add %edx, %eax
    shl $2, %rax
    add fb_ptr(%rip), %rax
    movl $COL_TEXT_PRI, (%rax)
    movl $COL_TEXT_PRI, 4(%rax)

    incl -4(%rbp)
    jmp .dcr_loop
.dcr_done:
    leave
    ret
