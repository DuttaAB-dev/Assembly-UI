# ==============================================================================
# assembly-ui: Direct X11 Wire Protocol Driver (src/ui_x11.s)
# Zero Xlib/XCB, direct binary X11 over AF_UNIX + SHAPE + EWMH + CSD
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/x86_64/linux/linux_defs.inc"

.global x11_load_cookie, x11_handshake, x11_init_window, x11_set_window_shape
.global x11_blit_fb, x11_start_drag, x11_start_resize, x11_set_cursor
.global handle_x11_event
.global cur_left_right, cur_top_bottom, cur_top_left, cur_top_right
.global cur_bot_left, cur_bot_right, ev_packet

.extern ui_initial_rsp, ui_title_ptr, ui_strlen, ui_quit
.extern ui_handle_edge_cursor, ui_handle_edge_resize
.extern ui_dispatch_motion, ui_dispatch_bpress, ui_dispatch_brelease
.extern ui_dispatch_key, ui_dispatch_resize
.extern sock_fd, fb_ptr, corner_insets
.extern win_w, win_h, min_win_w, min_win_h, max_win_w, max_win_h
.extern ptr_x, ptr_y, ui_dirty

.section .rodata

str_auth_name:    .asciz "MIT-MAGIC-COOKIE-1"
str_wm_proto:     .asciz "WM_PROTOCOLS"
str_wm_del:       .asciz "WM_DELETE_WINDOW"
str_mwm_hints:    .asciz "_MOTIF_WM_HINTS"
str_net_type:     .asciz "_NET_WM_WINDOW_TYPE"
str_net_norm:     .asciz "_NET_WM_WINDOW_TYPE_NORMAL"
str_net_move:     .asciz "_NET_WM_MOVERESIZE"
str_wm_norm_hints:.asciz "WM_NORMAL_HINTS"
str_wm_size_hints:.asciz "WM_SIZE_HINTS"
str_xauth_prefix: .ascii "XAUTHORITY="

.section .data
.align 8

has_auth:         .long 0
win_id:           .quad 0
gc_id:            .quad 0
root_id:          .quad 0

atom_wm_proto:    .long 0
atom_wm_del:      .long 0
atom_mwm:         .long 0
atom_net_type:    .long 0
atom_net_norm:    .long 0
atom_net_move:    .long 0
atom_norm_hints:  .long 0
atom_size_hints:  .long 0
shape_opcode:     .byte 0

cursor_font_id:   .long 0
cur_left_right:   .long 0
cur_top_bottom:   .long 0
cur_top_left:     .long 0
cur_top_right:    .long 0
cur_bot_left:     .long 0
cur_bot_right:    .long 0

ev_packet:        .skip 64
auth_cookie:      .skip 16

.section .text

x11_load_cookie:
    push %rbp
    mov %rsp, %rbp
    sub $512, %rsp

    mov ui_initial_rsp(%rip), %rax
    mov (%rax), %rcx
    lea 16(%rax, %rcx, 8), %rsi
.lc_env:
    mov (%rsi), %rdi
    test %rdi, %rdi
    jz .lc_done
    push %rsi
    push %rdi
    lea str_xauth_prefix(%rip), %rsi
    mov $11, %rcx
    repe cmpsb
    pop %rdi
    pop %rsi
    je .lc_found_env
    add $8, %rsi
    jmp .lc_env

.lc_found_env:
    lea 11(%rdi), %rdi
    mov $SYS_OPEN, %rax
    xor %rsi, %rsi
    xor %rdx, %rdx
    syscall
    cmp $0, %rax
    jl .lc_done
    mov %rax, %r12

    mov $SYS_READ, %rax
    mov %r12, %rdi
    mov %rsp, %rsi
    mov $512, %rdx
    syscall
    push %rax

    mov $SYS_CLOSE, %rax
    mov %r12, %rdi
    syscall
    pop %rax
    cmp $32, %rax
    jl .lc_done

    mov %rsp, %rdi
    xor %rcx, %rcx
.lc_scan:
    cmp $400, %rcx
    jge .lc_done
    cmpb $'M', (%rdi, %rcx);  jne .lc_next
    cmpb $'I', 1(%rdi, %rcx); jne .lc_next
    cmpb $'T', 2(%rdi, %rcx); jne .lc_next
    cmpb $'-', 3(%rdi, %rcx); jne .lc_next

    lea 20(%rdi, %rcx), %rsi
    lea auth_cookie(%rip), %rdi
    mov $16, %rcx
    rep movsb
    movl $1, has_auth(%rip)
    jmp .lc_done

.lc_next:
    inc %rcx
    jmp .lc_scan
.lc_done:
    leave
    ret

x11_handshake:
    sub $128, %rsp
    mov %rsp, %rdi

    movb $'l', (%rdi)
    movb $0, 1(%rdi)
    movw $11, 2(%rdi)
    movw $0, 4(%rdi)

    mov has_auth(%rip), %eax
    test %eax, %eax
    jz .hs_no_auth

    movw $18, 6(%rdi)
    movw $16, 8(%rdi)
    movw $0, 10(%rdi)

    lea 12(%rsp), %rdi
    lea str_auth_name(%rip), %rsi
    mov $18, %rcx
    rep movsb
    movw $0, (%rdi)

    lea 32(%rsp), %rdi
    lea auth_cookie(%rip), %rsi
    mov $16, %rcx
    rep movsb

    mov $SYS_WRITE, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov $48, %rdx
    syscall
    jmp .hs_read_rep

.hs_no_auth:
    movw $0, 6(%rdi)
    movw $0, 8(%rdi)
    movw $0, 10(%rdi)
    mov $SYS_WRITE, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov $12, %rdx
    syscall

.hs_read_rep:
    mov $SYS_READ, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov $8, %rdx
    syscall
    cmpb $1, (%rsp)
    jne .hs_err

    movzwq 6(%rsp), %r12
    shl $2, %r12

    sub %r12, %rsp
    mov $SYS_READ, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov %r12, %rdx
    syscall

    mov 4(%rsp), %eax
    or $1, %eax
    mov %rax, win_id(%rip)
    add $1, %eax; mov %rax, gc_id(%rip)
    add $1, %eax; mov %eax, cursor_font_id(%rip)
    add $1, %eax; mov %eax, cur_left_right(%rip)
    add $1, %eax; mov %eax, cur_top_bottom(%rip)
    add $1, %eax; mov %eax, cur_top_left(%rip)
    add $1, %eax; mov %eax, cur_top_right(%rip)
    add $1, %eax; mov %eax, cur_bot_left(%rip)
    add $1, %eax; mov %eax, cur_bot_right(%rip)

    movzwq 16(%rsp), %rcx
    mov %rcx, %rdx
    and $3, %rdx
    jz .v_pad_done
    mov $4, %rax
    sub %rdx, %rax
    add %rax, %rcx
.v_pad_done:
    movzbq 21(%rsp), %rax
    shl $3, %rax
    add %rax, %rcx
    add $32, %rcx
    mov (%rsp, %rcx), %eax
    mov %rax, root_id(%rip)

    add %r12, %rsp
    add $128, %rsp
    mov $1, %rax
    ret

.hs_err:
    add $128, %rsp
    xor %rax, %rax
    ret

x11_atom:
    push %rbp
    mov %rsp, %rbp
    sub $64, %rsp

    xor %rcx, %rcx
.al_loop:
    cmpb $0, (%rdi, %rcx)
    jz .al_done
    inc %rcx
    jmp .al_loop
.al_done:
    mov %rcx, %rdx
    add $3, %rdx
    and $~3, %rdx
    mov %rdx, %rax
    shr $2, %rax
    add $2, %rax
    shl $16, %rax
    or $16, %rax

    mov %rax, (%rsp)
    mov %cx, 4(%rsp)
    movw $0, 6(%rsp)

    lea 8(%rsp), %rsi
    push %rcx
    push %rdi
    mov %rdi, %rax
    mov %rsi, %rdi
    mov %rax, %rsi
    rep movsb
    pop %rdi
    pop %rcx

    mov %rdx, %r8
    shr $2, %r8
    add $2, %r8
    shl $2, %r8

    mov $SYS_WRITE, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov %r8, %rdx
    syscall

    mov $SYS_READ, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov $32, %rdx
    syscall

    mov 8(%rsp), %eax
    leave
    ret

x11_init_window:
    push %rbp
    mov %rsp, %rbp
    sub $192, %rsp

    lea str_wm_proto(%rip), %rdi;      call x11_atom; mov %eax, atom_wm_proto(%rip)
    lea str_wm_del(%rip), %rdi;        call x11_atom; mov %eax, atom_wm_del(%rip)
    lea str_mwm_hints(%rip), %rdi;     call x11_atom; mov %eax, atom_mwm(%rip)
    lea str_net_type(%rip), %rdi;      call x11_atom; mov %eax, atom_net_type(%rip)
    lea str_net_norm(%rip), %rdi;      call x11_atom; mov %eax, atom_net_norm(%rip)
    lea str_net_move(%rip), %rdi;      call x11_atom; mov %eax, atom_net_move(%rip)
    lea str_wm_norm_hints(%rip), %rdi; call x11_atom; mov %eax, atom_norm_hints(%rip)
    lea str_wm_size_hints(%rip), %rdi; call x11_atom; mov %eax, atom_size_hints(%rip)

    # Open standard cursor font
    movl $0x0005002D, (%rsp)
    mov cursor_font_id(%rip), %eax; mov %eax, 4(%rsp)
    movw $6, 8(%rsp); movw $0, 10(%rsp)
    movl $0x73727563, 12(%rsp)
    movl $0x0000726F, 16(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $20, %rdx; syscall

    mov cur_left_right(%rip), %edi; mov $108, %esi; call x11_create_cursor
    mov cur_top_bottom(%rip), %edi; mov $116, %esi; call x11_create_cursor
    mov cur_top_left(%rip), %edi;   mov $134, %esi; call x11_create_cursor
    mov cur_top_right(%rip), %edi;  mov $136, %esi; call x11_create_cursor
    mov cur_bot_left(%rip), %edi;   mov $12, %esi;  call x11_create_cursor
    mov cur_bot_right(%rip), %edi;  mov $14, %esi;  call x11_create_cursor

    # Query SHAPE extension once
    movl $0x00040062, (%rsp)
    movw $5, 4(%rsp); movw $0, 6(%rsp)
    movl $0x50414853, 8(%rsp)
    movl $0x00000045, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall
    mov $SYS_READ, %rax;  mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $32, %rdx; syscall
    cmpb $1, 8(%rsp)
    jne .no_shape_ext
    movzbq 9(%rsp), %rax
    movb %al, shape_opcode(%rip)
.no_shape_ext:

    # CreateWindow
    movl $0x000A0001, (%rsp)
    mov win_id(%rip), %eax; mov %eax, 4(%rsp)
    mov root_id(%rip), %eax; mov %eax, 8(%rsp)
    movl $0x00640064, 12(%rsp)
    mov win_h(%rip), %edx; shl $16, %edx; or win_w(%rip), %edx
    mov %edx, 16(%rsp)
    movl $0x00010000, 20(%rsp)
    movl $0, 24(%rsp)
    movl $0x00000802, 28(%rsp)
    movl $COL_BG, 32(%rsp)
    movl $0x0002804D, 36(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $40, %rdx; syscall

    # CreateGC
    movl $0x00040037, (%rsp)
    mov gc_id(%rip), %eax; mov %eax, 4(%rsp)
    mov win_id(%rip), %eax; mov %eax, 8(%rsp)
    movl $0, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall

    # Dynamic ChangeProperty WM_NAME from ui_title_ptr
    mov ui_title_ptr(%rip), %rdi
    call ui_strlen
    cmp $120, %eax
    jle 1f
    mov $120, %eax
1:  mov %eax, %r8d                       # data_len
    lea 3(%r8), %r9d
    and $-4, %r9d                        # padded_len
    mov %r9d, %ecx
    shr $2, %ecx
    add $6, %ecx                         # req_words
    shl $16, %ecx
    or $18, %ecx

    # Zero stack area for ChangeProperty
    mov %rsp, %rdi
    xor %eax, %eax
    push %rcx
    mov $38, %ecx
    rep stosl
    pop %rcx

    mov %ecx, (%rsp)
    mov win_id(%rip), %eax; mov %eax, 4(%rsp)
    movl $39, 8(%rsp)                    # XA_WM_NAME
    movl $31, 12(%rsp)                   # XA_STRING
    movl $8, 16(%rsp)                    # format = 8
    mov %r8d, 20(%rsp)

    lea 24(%rsp), %rdi
    mov ui_title_ptr(%rip), %rsi
    mov %r8d, %ecx
    rep movsb

    lea 24(%r9), %edx
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; syscall

    # WM_PROTOCOLS = [WM_DELETE_WINDOW]
    movl $0x00070012, (%rsp)
    mov win_id(%rip), %eax; mov %eax, 4(%rsp)
    mov atom_wm_proto(%rip), %eax; mov %eax, 8(%rsp)
    movl $4, 12(%rsp); movl $32, 16(%rsp); movl $1, 20(%rsp)
    mov atom_wm_del(%rip), %eax; mov %eax, 24(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $28, %rdx; syscall

    # WM_NORMAL_HINTS
    mov atom_norm_hints(%rip), %eax
    test %eax, %eax
    jz .skip_size_hints
    movl $0x00180012, (%rsp)
    mov win_id(%rip), %edx; mov %edx, 4(%rsp)
    mov %eax, 8(%rsp)
    mov atom_size_hints(%rip), %eax; mov %eax, 12(%rsp)
    movl $32, 16(%rsp); movl $18, 20(%rsp)
    movl $0x00000030, 24(%rsp)
    movl $0, 28(%rsp); movl $0, 32(%rsp)
    mov win_w(%rip), %eax; mov %eax, 36(%rsp)
    mov win_h(%rip), %eax; mov %eax, 40(%rsp)
    mov min_win_w(%rip), %eax; mov %eax, 44(%rsp); mov %eax, 84(%rsp)
    mov min_win_h(%rip), %eax; mov %eax, 48(%rsp); mov %eax, 88(%rsp)
    mov max_win_w(%rip), %eax; mov %eax, 52(%rsp)
    mov max_win_h(%rip), %eax; mov %eax, 56(%rsp)
    movl $1, 60(%rsp); movl $1, 64(%rsp)
    movl $0, 68(%rsp); movl $0, 72(%rsp); movl $0, 76(%rsp); movl $0, 80(%rsp)
    movl $1, 92(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $96, %rdx; syscall
.skip_size_hints:

    # _NET_WM_WINDOW_TYPE = _NET_WM_WINDOW_TYPE_NORMAL
    mov atom_net_type(%rip), %eax
    test %eax, %eax
    jz .skip_net_type
    movl $0x00070012, (%rsp)
    mov win_id(%rip), %edx; mov %edx, 4(%rsp)
    mov %eax, 8(%rsp)
    movl $4, 12(%rsp); movl $32, 16(%rsp); movl $1, 20(%rsp)
    mov atom_net_norm(%rip), %eax; mov %eax, 24(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $28, %rdx; syscall
.skip_net_type:

    # _MOTIF_WM_HINTS (CSD)
    mov atom_mwm(%rip), %eax
    test %eax, %eax
    jz .skip_mwm
    movl $0x000B0012, (%rsp)
    mov win_id(%rip), %edx; mov %edx, 4(%rsp)
    mov %eax, 8(%rsp); mov %eax, 12(%rsp)
    movl $32, 16(%rsp); movl $5, 20(%rsp)
    movl $2, 24(%rsp); movl $0, 28(%rsp); movl $0, 32(%rsp); movl $0, 36(%rsp); movl $0, 40(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $44, %rdx; syscall
.skip_mwm:

    call x11_set_window_shape

    # MapWindow
    movl $0x00020008, (%rsp)
    mov win_id(%rip), %eax; mov %eax, 4(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $8, %rdx; syscall

    leave
    ret

x11_set_window_shape:
    movzbq shape_opcode(%rip), %r10
    test %r10, %r10
    jz .shape_done

    push %rbp
    mov %rsp, %rbp
    sub $320, %rsp

    movb %r10b, (%rsp)
    movb $1, 1(%rsp)
    movw $70, 2(%rsp)
    movb $0, 4(%rsp); movb $0, 5(%rsp); movb $0, 6(%rsp); movb $0, 7(%rsp)
    mov win_id(%rip), %eax; mov %eax, 8(%rsp)
    movw $0, 12(%rsp); movw $0, 14(%rsp)

    lea 16(%rsp), %rdi
    lea corner_insets(%rip), %rsi
    xor %rcx, %rcx
.sr_top_loop:
    movzwl (%rsi, %rcx, 2), %eax
    movw %ax, (%rdi)
    movw %cx, 2(%rdi)
    mov win_w(%rip), %edx
    sub %eax, %edx
    sub %eax, %edx
    movw %dx, 4(%rdi)
    movw $1, 6(%rdi)
    add $8, %rdi
    inc %rcx
    cmp $16, %rcx
    jl .sr_top_loop

    movw $0, (%rdi); movw $16, 2(%rdi)
    mov win_w(%rip), %ax; movw %ax, 4(%rdi)
    mov win_h(%rip), %ax; sub $32, %ax; movw %ax, 6(%rdi)
    add $8, %rdi

    xor %rcx, %rcx
.sr_bot_loop:
    mov $15, %rax
    sub %rcx, %rax
    movzwl (%rsi, %rax, 2), %eax
    movw %ax, (%rdi)
    mov win_h(%rip), %edx
    sub $16, %edx
    add %ecx, %edx
    movw %dx, 2(%rdi)
    mov win_w(%rip), %edx
    sub %eax, %edx
    sub %eax, %edx
    movw %dx, 4(%rdi)
    movw $1, 6(%rdi)
    add $8, %rdi
    inc %rcx
    cmp $16, %rcx
    jl .sr_bot_loop

    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $280, %rdx; syscall
    movb $1, 5(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $280, %rdx; syscall

    leave
.shape_done:
    ret

x11_blit_fb:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %rbx
    sub $48, %rsp

    xor %r12d, %r12d
.blit_loop:
    cmp win_h(%rip), %r12d
    jge .blit_done

    mov $60000, %eax
    xor %edx, %edx
    mov win_w(%rip), %ecx
    test %ecx, %ecx
    jle .blit_done
    div %ecx
    cmp $32, %eax; jle 1f; mov $32, %eax
1:  cmp $4, %eax;  jge 1f; mov $4, %eax
1:  mov %eax, %r13d

    mov win_h(%rip), %eax
    sub %r12d, %eax
    cmp %r13d, %eax
    cmovl %eax, %r13d

    mov win_w(%rip), %eax
    imul %r13d, %eax
    mov %eax, %ebx

    lea 6(%rbx), %eax
    shl $16, %eax
    or $0x0248, %eax
    mov %eax, (%rsp)
    mov win_id(%rip), %eax; mov %eax, 4(%rsp)
    mov gc_id(%rip), %eax;  mov %eax, 8(%rsp)
    mov win_w(%rip), %ax;   movw %ax, 12(%rsp)
    movw %r13w, 14(%rsp)
    movw $0, 16(%rsp); movw %r12w, 18(%rsp)
    movb $0, 20(%rsp); movb $24, 21(%rsp); movw $0, 22(%rsp)

    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $24, %rdx; syscall

    mov %r12d, %eax
    imul win_w(%rip), %eax
    shl $2, %rax
    add fb_ptr(%rip), %rax
    mov %rax, %rsi

    mov %ebx, %eax
    shl $2, %rax
    mov %rax, %rdx
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; syscall

    add %r13d, %r12d
    jmp .blit_loop

.blit_done:
    add $48, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

x11_start_drag:
    mov atom_net_move(%rip), %eax
    test %eax, %eax
    jz .drag_ret
    sub $64, %rsp
    movl $0x000B0019, (%rsp)
    mov root_id(%rip), %eax; mov %eax, 4(%rsp)
    movl $0x00180000, 8(%rsp)
    lea 12(%rsp), %rdi
    movb $33, (%rdi); movb $32, 1(%rdi); movw $0, 2(%rdi)
    mov win_id(%rip), %eax; mov %eax, 4(%rdi)
    mov atom_net_move(%rip), %eax; mov %eax, 8(%rdi)
    movswl ev_packet+20(%rip), %eax; mov %eax, 12(%rdi)
    movswl ev_packet+22(%rip), %eax; mov %eax, 16(%rdi)
    movl $8, 20(%rdi); movl $1, 24(%rdi); movl $1, 28(%rdi)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $44, %rdx; syscall
    add $64, %rsp
.drag_ret:
    ret

x11_start_resize:
    mov atom_net_move(%rip), %eax
    test %eax, %eax
    jz .resize_ret
    sub $64, %rsp
    movl $0x000B0019, (%rsp)
    mov root_id(%rip), %eax; mov %eax, 4(%rsp)
    movl $0x00180000, 8(%rsp)
    lea 12(%rsp), %rsi
    movb $33, (%rsi); movb $32, 1(%rsi); movw $0, 2(%rsi)
    mov win_id(%rip), %eax; mov %eax, 4(%rsi)
    mov atom_net_move(%rip), %eax; mov %eax, 8(%rsi)
    movswl ev_packet+20(%rip), %eax; mov %eax, 12(%rsi)
    movswl ev_packet+22(%rip), %eax; mov %eax, 16(%rsi)
    mov %edi, 20(%rsi)
    movl $1, 24(%rsi); movl $1, 28(%rsi)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $44, %rdx; syscall
    add $64, %rsp
.resize_ret:
    ret

x11_create_cursor:
    sub $48, %rsp
    movl $0x0008005E, (%rsp)
    mov %edi, 4(%rsp)
    mov cursor_font_id(%rip), %eax
    mov %eax, 8(%rsp); mov %eax, 12(%rsp)
    movw %si, 16(%rsp)
    inc %si
    movw %si, 18(%rsp)
    movw $0xFFFF, 20(%rsp); movw $0xFFFF, 22(%rsp); movw $0xFFFF, 24(%rsp)
    movw $0x0000, 26(%rsp); movw $0x0000, 28(%rsp); movw $0x0000, 30(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $32, %rdx; syscall
    add $48, %rsp
    ret

x11_set_cursor:
    sub $32, %rsp
    movl $0x00040002, (%rsp)
    mov win_id(%rip), %eax; mov %eax, 4(%rsp)
    movl $0x00004000, 8(%rsp)
    mov %edi, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall
    add $32, %rsp
    ret

handle_x11_event:
    push %rbp
    mov %rsp, %rbp

    movzbq ev_packet(%rip), %rax
    and $0x7F, %rax

    cmp $22, %rax; je .xev_configure
    cmp $12, %rax; je .xev_expose
    cmp $6, %rax;  je .xev_motion
    cmp $4, %rax;  je .xev_bpress
    cmp $5, %rax;  je .xev_brelease
    cmp $2, %rax;  je .xev_key
    cmp $33, %rax; je .xev_cmsg
    jmp .xev_done

.xev_configure:
    movzwl ev_packet+20(%rip), %eax
    movzwl ev_packet+22(%rip), %edx
    cmp min_win_w(%rip), %eax; jge 1f; mov min_win_w(%rip), %eax
1:  cmp max_win_w(%rip), %eax; jle 1f; mov max_win_w(%rip), %eax
1:  cmp min_win_h(%rip), %edx; jge 1f; mov min_win_h(%rip), %edx
1:  cmp max_win_h(%rip), %edx; jle 1f; mov max_win_h(%rip), %edx
1:
    cmp win_w(%rip), %eax
    jne .xev_cn_changed
    cmp win_h(%rip), %edx
    je .xev_done
.xev_cn_changed:
    mov %eax, win_w(%rip)
    mov %edx, win_h(%rip)
    call x11_set_window_shape
    mov win_w(%rip), %edi
    mov win_h(%rip), %esi
    call ui_dispatch_resize
    movl $1, ui_dirty(%rip)
    jmp .xev_done

.xev_expose:
    movl $1, ui_dirty(%rip)
    jmp .xev_done

.xev_motion:
    movswl ev_packet+24(%rip), %ecx
    movswl ev_packet+26(%rip), %edx
    mov %ecx, ptr_x(%rip)
    mov %edx, ptr_y(%rip)
    mov %ecx, %edi
    mov %edx, %esi
    call ui_handle_edge_cursor
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_dispatch_motion
    jmp .xev_done

.xev_bpress:
    movzbq ev_packet+1(%rip), %rax
    cmp $1, %rax
    jne .xev_done
    movswl ev_packet+24(%rip), %ecx
    movswl ev_packet+26(%rip), %edx
    mov %ecx, ptr_x(%rip)
    mov %edx, ptr_y(%rip)
    mov %ecx, %edi
    mov %edx, %esi
    call ui_handle_edge_resize
    test %eax, %eax
    jnz .xev_done
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_dispatch_bpress
    jmp .xev_done

.xev_brelease:
    movzbq ev_packet+1(%rip), %rax
    cmp $1, %rax
    jne .xev_done
    movswl ev_packet+24(%rip), %edi
    movswl ev_packet+26(%rip), %esi
    call ui_dispatch_brelease
    jmp .xev_done

.xev_key:
    movzbq ev_packet+1(%rip), %rdi
    movzwl ev_packet+28(%rip), %esi
    and $1, %esi                         # ShiftMask (bit 0)
    call ui_dispatch_key
    jmp .xev_done

.xev_cmsg:
    mov ev_packet+12(%rip), %eax
    cmp atom_wm_del(%rip), %eax
    je ui_quit

.xev_done:
    leave
    ret
