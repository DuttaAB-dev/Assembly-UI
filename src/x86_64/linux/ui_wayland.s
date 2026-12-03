# ==============================================================================
# assembly-ui: Direct Wayland Wire Protocol Driver (src/ui_wayland.s)
# Zero libwayland-client, direct Linux syscalls & SCM_RIGHTS memfd SHM
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/x86_64/linux/linux_defs.inc"

.global wl_try_connect, wl_init, wl_recv_and_dispatch, wl_blit_fb
.global wl_set_cursor_kind, wl_start_drag, wl_start_resize

.extern ui_find_env, ui_streq, ui_strlen, ui_quit
.extern ui_handle_edge_cursor, ui_handle_edge_resize
.extern ui_dispatch_motion, ui_dispatch_bpress, ui_dispatch_brelease
.extern ui_dispatch_key, ui_dispatch_resize
.extern ui_title_ptr, ui_app_id_ptr
.extern sock_fd, sock_addr, fb_ptr, corner_insets
.extern win_w, win_h, min_win_w, min_win_h, max_win_w, max_win_h
.extern ptr_x, ptr_y, active_cursor, ui_dirty, ui_is_wayland

.section .rodata

str_wl_disp_env:  .ascii "WAYLAND_DISPLAY="
str_xdg_run_env:  .ascii "XDG_RUNTIME_DIR="
str_wl_shm_name:  .asciz "assembly_ui_shm"
str_wl_comp:      .asciz "wl_compositor"
str_wl_shm:       .asciz "wl_shm"
str_wl_xdg:       .asciz "xdg_wm_base"
str_wl_seat:      .asciz "wl_seat"
str_wl_cur_mgr:   .asciz "wp_cursor_shape_manager_v1"

wl_resize_edge_map:
    .byte 5, 1, 9, 8, 10, 2, 6, 4        # 0=TL..7=L -> xdg_toplevel::resize_edge

.align 4
wl_cursor_shape_map:
    .long 1, 26, 27, 21, 20, 24, 23      # default, ew, ns, nw, ne, sw, se

.section .data
.align 8

wl_next_id:      .long 2
wl_comp_id:      .long 0
wl_shm_id:       .long 0
wl_xdg_id:       .long 0
wl_seat_id:      .long 0
wl_cur_mgr_id:   .long 0

wl_reg_comp_name:.long 0
wl_reg_comp_ver: .long 0
wl_reg_shm_name: .long 0
wl_reg_shm_ver:  .long 0
wl_reg_xdg_name: .long 0
wl_reg_xdg_ver:  .long 0
wl_reg_seat_name:.long 0
wl_reg_seat_ver: .long 0
wl_reg_cur_name: .long 0
wl_reg_cur_ver:  .long 0

wl_surf_id:      .long 0
wl_xdg_surf_id:  .long 0
wl_toplevel_id:  .long 0
wl_pointer_id:   .long 0
wl_keyboard_id:  .long 0
wl_cur_dev_id:   .long 0
wl_pool_id:      .long 0
wl_sync_id:      .long 0
wl_sync_done:    .long 0
wl_configured:   .long 0
wl_pending_w:    .long 0
wl_pending_h:    .long 0
wl_is_fullmax:   .long 0
wl_ptr_serial:   .long 0
wl_btn_serial:   .long 0
wl_shift_down:   .long 0
wl_cur_slot:     .long 0
wl_rx_len:       .long 0

.align 8
wl_shm_ptr:      .quad 0
wl_buf_ids:      .long 0, 0
wl_buf_w:        .long 0, 0
wl_buf_h:        .long 0, 0

.section .bss
.align 16
wl_rx_buf:       .skip 16384

.section .text

wl_alloc_id:
    mov wl_next_id(%rip), %eax
    lea 1(%eax), %ecx
    mov %ecx, wl_next_id(%rip)
    ret

# ------------------------------------------------------------------------------
# wl_send_str_req:
# Sends a Wayland request taking a single string argument:
#   %edi = object_id, %esi = opcode, %rdx = null-terminated string ptr
# ------------------------------------------------------------------------------
wl_send_str_req:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %rbx
    sub $144, %rsp

    mov %edi, %r12d                      # obj_id
    mov %esi, %r13d                      # opcode
    mov %rdx, %r14                       # str

    mov %r14, %rdi
    call ui_strlen
    cmp $110, %eax
    jle 1f
    mov $110, %eax
1:  inc %eax                             # str_len including NUL
    mov %eax, %ebx
    lea 3(%rbx), %r8d
    and $-4, %r8d                        # padded_len

    mov %rsp, %rdi
    xor %eax, %eax
    mov $36, %ecx
    rep stosl

    lea 12(%r8), %r9d                    # total_size
    mov %r12d, 0(%rsp)
    mov %r9d, %eax
    shl $16, %eax
    or %r13d, %eax
    mov %eax, 4(%rsp)
    mov %ebx, 8(%rsp)

    lea 12(%rsp), %rdi
    mov %r14, %rsi
    lea -1(%rbx), %ecx
    rep movsb

    mov $SYS_WRITE, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov %r9d, %edx
    syscall

    add $144, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# wl_send_fd_msg:
# Sends Wayland message (%rdi=buf, %esi=len) with 1 fd (%edx=fd) via SCM_RIGHTS.
# ------------------------------------------------------------------------------
wl_send_fd_msg:
    push %rbp
    mov %rsp, %rbp
    sub $128, %rsp

    mov %rdi, 0(%rsp)
    mov %esi, %eax
    mov %rax, 8(%rsp)

    movq $20, 16(%rsp)                   # cmsg_len = 20
    movl $1, 24(%rsp)                    # SOL_SOCKET
    movl $1, 28(%rsp)                    # SCM_RIGHTS
    movl %edx, 32(%rsp)
    movl $0, 36(%rsp)

    movq $0, 48(%rsp)
    movq $0, 56(%rsp)
    mov %rsp, 64(%rsp)
    movq $1, 72(%rsp)
    lea 16(%rsp), %rax
    mov %rax, 80(%rsp)
    movq $20, 88(%rsp)
    movq $0, 96(%rsp)

    mov $SYS_SENDMSG, %rax
    mov sock_fd(%rip), %rdi
    lea 48(%rsp), %rsi
    xor %rdx, %rdx
    syscall

    leave
    ret

# ------------------------------------------------------------------------------
# wl_try_connect:
# Discovers $WAYLAND_DISPLAY & $XDG_RUNTIME_DIR and connects AF_UNIX socket.
# Returns 1 on success (sets ui_is_wayland=1), 0 otherwise.
# ------------------------------------------------------------------------------
wl_try_connect:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13

    lea str_wl_disp_env(%rip), %rdi
    mov $16, %esi
    call ui_find_env
    test %rax, %rax
    jz .wtc_fail
    cmpb $0, (%rax)
    je .wtc_fail
    mov %rax, %r12

    lea sock_addr(%rip), %rdi
    xor %eax, %eax
    mov $32, %ecx
    rep stosl

    lea sock_addr(%rip), %rdi
    movw $1, (%rdi)
    lea 2(%rdi), %rdi

    cmpb $'/', (%r12)
    je .wtc_copy_disp

    push %rdi
    lea str_xdg_run_env(%rip), %rdi
    mov $16, %esi
    call ui_find_env
    pop %rdi
    test %rax, %rax
    jz .wtc_fail
    cmpb $0, (%rax)
    je .wtc_fail
    mov %rax, %r13

    xor %ecx, %ecx
.wtc_cp_xdg:
    movb (%r13), %al
    test %al, %al
    jz .wtc_slash
    cmp $100, %ecx
    jge .wtc_fail
    movb %al, (%rdi)
    inc %r13
    inc %rdi
    inc %ecx
    jmp .wtc_cp_xdg

.wtc_slash:
    movb $'/', (%rdi)
    inc %rdi
    inc %ecx

.wtc_copy_disp:
    xor %ecx, %ecx
.wtc_cp_d:
    movb (%r12), %al
    test %al, %al
    jz .wtc_path_done
    cmp $90, %ecx
    jge .wtc_fail
    movb %al, (%rdi)
    inc %r12
    inc %rdi
    inc %ecx
    jmp .wtc_cp_d

.wtc_path_done:
    movb $0, (%rdi)

    mov $SYS_SOCKET, %rax
    mov $1, %rdi
    mov $1, %rsi
    xor %rdx, %rdx
    syscall
    cmp $0, %rax
    jl .wtc_fail
    mov %rax, sock_fd(%rip)

    mov $SYS_CONNECT, %rax
    mov sock_fd(%rip), %rdi
    lea sock_addr(%rip), %rsi
    mov $110, %rdx
    syscall
    cmp $0, %rax
    jl .wtc_close_fail

    movl $1, ui_is_wayland(%rip)
    mov $1, %rax
    pop %r13
    pop %r12
    leave
    ret

.wtc_close_fail:
    mov $SYS_CLOSE, %rax
    mov sock_fd(%rip), %rdi
    syscall
.wtc_fail:
    xor %rax, %rax
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# wl_bind_global:
# wl_registry::bind(%edi=name, %rsi=iface, %edx=version) -> %eax=new_id
# ------------------------------------------------------------------------------
wl_bind_global:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %rbx
    sub $96, %rsp

    mov %edi, %r12d
    mov %rsi, %r13
    mov %edx, %r14d

    mov %r13, %rdi
    call ui_strlen
    lea 1(%rax), %ecx
    mov %ecx, %ebx
    lea 3(%rbx), %r8d
    and $-4, %r8d

    mov %rsp, %rdi
    xor %eax, %eax
    mov $20, %ecx
    rep stosl

    lea 24(%r8), %r9d
    movl $2, 0(%rsp)
    mov %r9d, %eax
    shl $16, %eax
    mov %eax, 4(%rsp)
    mov %r12d, 8(%rsp)
    mov %ebx, 12(%rsp)

    lea 16(%rsp), %rdi
    mov %r13, %rsi
    mov %ebx, %ecx
    rep movsb

    call wl_alloc_id
    mov %eax, %r12d
    mov %r14d, 16(%rsp, %r8)
    mov %r12d, 20(%rsp, %r8)

    mov $SYS_WRITE, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov %r9d, %edx
    syscall

    mov %r12d, %eax
    add $96, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# wl_init:
# Binds globals, creates xdg_toplevel, configures title/app_id/bounds, waits
# for initial configure, and creates double-buffered wl_shm_pool.
# ------------------------------------------------------------------------------
wl_init:
    push %rbp
    mov %rsp, %rbp
    push %r12
    sub $96, %rsp

    movl $4, wl_next_id(%rip)
    movl $3, wl_sync_id(%rip)
    movl $0, wl_sync_done(%rip)
    movl $0, wl_configured(%rip)
    movl $0, wl_rx_len(%rip)

    movl $1, 0(%rsp)
    movl $0x000C0001, 4(%rsp)            # wl_display::get_registry(2)
    movl $2, 8(%rsp)
    movl $1, 12(%rsp)
    movl $0x000C0000, 16(%rsp)           # wl_display::sync(3)
    movl $3, 20(%rsp)

    mov $SYS_WRITE, %rax
    mov sock_fd(%rip), %rdi
    mov %rsp, %rsi
    mov $24, %rdx
    syscall

.wi_wait_sync:
    call wl_recv_and_dispatch
    test %rax, %rax
    jz .wi_fail
    cmpl $0, wl_sync_done(%rip)
    je .wi_wait_sync

    cmpl $0, wl_reg_comp_name(%rip); je .wi_fail
    cmpl $0, wl_reg_shm_name(%rip);  je .wi_fail
    cmpl $0, wl_reg_xdg_name(%rip);  je .wi_fail

    mov wl_reg_comp_name(%rip), %edi
    lea str_wl_comp(%rip), %rsi
    mov wl_reg_comp_ver(%rip), %edx
    cmp $4, %edx; jle 1f; mov $4, %edx
1:  call wl_bind_global
    mov %eax, wl_comp_id(%rip)

    mov wl_reg_shm_name(%rip), %edi
    lea str_wl_shm(%rip), %rsi
    mov $1, %edx
    call wl_bind_global
    mov %eax, wl_shm_id(%rip)

    mov wl_reg_xdg_name(%rip), %edi
    lea str_wl_xdg(%rip), %rsi
    mov wl_reg_xdg_ver(%rip), %edx
    cmp $2, %edx; jle 1f; mov $2, %edx
1:  call wl_bind_global
    mov %eax, wl_xdg_id(%rip)

    cmpl $0, wl_reg_seat_name(%rip)
    je .wi_chk_cur
    mov wl_reg_seat_name(%rip), %edi
    lea str_wl_seat(%rip), %rsi
    mov wl_reg_seat_ver(%rip), %edx
    cmp $5, %edx; jle 1f; mov $5, %edx
1:  call wl_bind_global
    mov %eax, wl_seat_id(%rip)

.wi_chk_cur:
    cmpl $0, wl_reg_cur_name(%rip)
    je .wi_create_surf
    mov wl_reg_cur_name(%rip), %edi
    lea str_wl_cur_mgr(%rip), %rsi
    mov $1, %edx
    call wl_bind_global
    mov %eax, wl_cur_mgr_id(%rip)

.wi_create_surf:
    call wl_alloc_id
    mov %eax, wl_surf_id(%rip)
    mov wl_comp_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x000C0000, 4(%rsp)            # create_surface
    mov %eax, 8(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $12, %rdx; syscall

    call wl_alloc_id
    mov %eax, wl_xdg_surf_id(%rip)
    mov wl_xdg_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x00100002, 4(%rsp)            # get_xdg_surface
    mov %eax, 8(%rsp)
    mov wl_surf_id(%rip), %ecx
    mov %ecx, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall

    call wl_alloc_id
    mov %eax, wl_toplevel_id(%rip)
    mov wl_xdg_surf_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x000C0001, 4(%rsp)            # get_toplevel
    mov %eax, 8(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $12, %rdx; syscall

    # Dynamic title & app_id
    mov wl_toplevel_id(%rip), %edi
    mov $2, %esi                         # set_title
    mov ui_title_ptr(%rip), %rdx
    call wl_send_str_req

    mov wl_toplevel_id(%rip), %edi
    mov $3, %esi                         # set_app_id
    mov ui_app_id_ptr(%rip), %rdx
    call wl_send_str_req

    # set_min_size (op 8)
    mov wl_toplevel_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00100008, 4(%rsp)
    mov min_win_w(%rip), %eax; mov %eax, 8(%rsp)
    mov min_win_h(%rip), %eax; mov %eax, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall

    # set_max_size (op 7)
    mov wl_toplevel_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00100007, 4(%rsp)
    mov max_win_w(%rip), %eax; mov %eax, 8(%rsp)
    mov max_win_h(%rip), %eax; mov %eax, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall

    # Initial wl_surface::commit()
    mov wl_surf_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00080006, 4(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $8, %rdx; syscall

.wi_wait_cfg:
    call wl_recv_and_dispatch
    test %rax, %rax
    jz .wi_fail
    cmpl $0, wl_configured(%rip)
    je .wi_wait_cfg

    mov $SYS_MEMFD_CREATE, %rax
    lea str_wl_shm_name(%rip), %rdi
    mov $1, %rsi
    syscall
    cmp $0, %rax
    jl .wi_fail
    mov %eax, %r12d

    mov $SYS_FTRUNCATE, %rax
    mov %r12d, %edi
    mov $(2 * UI_MAX_FB_SIZE), %rsi
    syscall
    cmp $0, %rax
    jl .wi_close_shm_fail

    mov $SYS_MMAP, %rax
    xor %rdi, %rdi
    mov $(2 * UI_MAX_FB_SIZE), %rsi
    mov $3, %rdx
    mov $1, %r10
    mov %r12d, %r8d
    xor %r9, %r9
    syscall
    cmp $0, %rax
    jl .wi_close_shm_fail
    mov %rax, wl_shm_ptr(%rip)

    call wl_alloc_id
    mov %eax, wl_pool_id(%rip)
    mov wl_shm_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x00100000, 4(%rsp)            # wl_shm::create_pool
    mov %eax, 8(%rsp)
    movl $(2 * UI_MAX_FB_SIZE), 12(%rsp)
    mov %rsp, %rdi
    mov $16, %esi
    mov %r12d, %edx
    call wl_send_fd_msg

    mov $SYS_CLOSE, %rax
    mov %r12d, %edi
    syscall

    mov $1, %rax
    add $96, %rsp
    pop %r12
    leave
    ret

.wi_close_shm_fail:
    mov $SYS_CLOSE, %rax
    mov %r12d, %edi
    syscall
.wi_fail:
    xor %rax, %rax
    add $96, %rsp
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# wl_recv_and_dispatch:
# Reads wire messages via SYS_RECVMSG, closes SCM_RIGHTS fds, dispatches events.
# ------------------------------------------------------------------------------
wl_recv_and_dispatch:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %rbx
    sub $192, %rsp

    mov wl_rx_len(%rip), %eax
    mov $16384, %ecx
    sub %eax, %ecx
    jle .wrd_dispatch

    lea wl_rx_buf(%rip), %rdi
    add %rax, %rdi
    mov %rdi, 0(%rsp)
    mov %rcx, 8(%rsp)

    movq $0, 112(%rsp)
    movq $0, 120(%rsp)
    mov %rsp, 128(%rsp)
    movq $1, 136(%rsp)
    lea 16(%rsp), %rax
    mov %rax, 144(%rsp)
    movq $96, 152(%rsp)
    movq $0, 160(%rsp)

    mov $SYS_RECVMSG, %rax
    mov sock_fd(%rip), %rdi
    lea 112(%rsp), %rsi
    xor %rdx, %rdx
    syscall
    cmp $0, %rax
    jle .wrd_eof

    add %eax, wl_rx_len(%rip)

    # Close any incoming fds (e.g. wl_keyboard::keymap)
    mov 152(%rsp), %r13
    xor %rbx, %rbx
.wrd_cmsg_loop:
    lea 16(%rbx), %rax
    cmp %r13, %rax
    jg .wrd_dispatch
    lea 16(%rsp, %rbx), %r14
    mov 0(%r14), %rcx
    cmp $16, %rcx
    jl .wrd_dispatch
    cmpl $1, 8(%r14)
    jne .wrd_cmsg_next
    cmpl $1, 12(%r14)
    jne .wrd_cmsg_next

    mov $16, %r12
.wrd_fd_loop:
    lea 4(%r12), %rax
    cmp %rcx, %rax
    jg .wrd_cmsg_next
    mov (%r14, %r12), %edi
    push %rcx
    mov $SYS_CLOSE, %rax
    syscall
    pop %rcx
    add $4, %r12
    jmp .wrd_fd_loop

.wrd_cmsg_next:
    add $7, %rcx
    and $-8, %rcx
    add %rcx, %rbx
    jmp .wrd_cmsg_loop

.wrd_dispatch:
    xor %r12d, %r12d
.wrd_msg_loop:
    lea 8(%r12), %eax
    cmp wl_rx_len(%rip), %eax
    jg .wrd_shift

    lea wl_rx_buf(%rip), %rdx
    add %r12, %rdx
    mov (%rdx), %edi
    mov 4(%rdx), %eax
    mov %eax, %esi
    and $0xFFFF, %esi
    shr $16, %eax
    cmp $8, %eax
    jl .wrd_shift
    lea (%r12, %rax), %ecx
    cmp wl_rx_len(%rip), %ecx
    jg .wrd_shift

    mov %eax, %r13d
    call wl_dispatch_msg
    add %r13d, %r12d
    jmp .wrd_msg_loop

.wrd_shift:
    mov wl_rx_len(%rip), %ecx
    sub %r12d, %ecx
    mov %ecx, wl_rx_len(%rip)
    test %ecx, %ecx
    jle .wrd_ok
    test %r12d, %r12d
    jz .wrd_ok
    lea wl_rx_buf(%rip), %rdi
    lea (%rdi, %r12), %rsi
    rep movsb

.wrd_ok:
    mov $1, %rax
    add $192, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

.wrd_eof:
    xor %rax, %rax
    add $192, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# wl_dispatch_msg:
# %edi = obj_id, %esi = opcode, %rdx = msg_ptr
# ------------------------------------------------------------------------------
wl_dispatch_msg:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %rbx
    sub $48, %rsp

    mov %edi, %r12d
    mov %esi, %r13d
    mov %rdx, %r8

    # wl_display (1)
    cmp $1, %r12d
    jne .wd_chk_reg
    test %r13d, %r13d
    jne .wd_done
    mov $SYS_EXIT, %rax
    mov $1, %rdi
    syscall

.wd_chk_reg:
    cmp $2, %r12d
    jne .wd_chk_sync
    test %r13d, %r13d
    jne .wd_done

    mov 8(%r8), %eax
    mov 12(%r8), %ecx
    lea 3(%rcx), %edx
    and $-4, %edx
    mov 16(%r8, %rdx), %ecx
    mov %eax, -36(%rbp)                  # name
    mov %ecx, -40(%rbp)                  # version
    lea 16(%r8), %r9
    mov %r9, -48(%rbp)                   # iface ptr

    mov %r9, %rdi; lea str_wl_comp(%rip), %rsi; call ui_streq
    test %eax, %eax; jnz .wd_got_comp
    mov -48(%rbp), %rdi; lea str_wl_shm(%rip), %rsi; call ui_streq
    test %eax, %eax; jnz .wd_got_shm
    mov -48(%rbp), %rdi; lea str_wl_xdg(%rip), %rsi; call ui_streq
    test %eax, %eax; jnz .wd_got_xdg
    mov -48(%rbp), %rdi; lea str_wl_seat(%rip), %rsi; call ui_streq
    test %eax, %eax; jnz .wd_got_seat
    mov -48(%rbp), %rdi; lea str_wl_cur_mgr(%rip), %rsi; call ui_streq
    test %eax, %eax; jnz .wd_got_cur
    jmp .wd_done

.wd_got_comp:
    mov -36(%rbp), %eax; mov %eax, wl_reg_comp_name(%rip)
    mov -40(%rbp), %eax; mov %eax, wl_reg_comp_ver(%rip)
    jmp .wd_done
.wd_got_shm:
    mov -36(%rbp), %eax; mov %eax, wl_reg_shm_name(%rip)
    mov -40(%rbp), %eax; mov %eax, wl_reg_shm_ver(%rip)
    jmp .wd_done
.wd_got_xdg:
    mov -36(%rbp), %eax; mov %eax, wl_reg_xdg_name(%rip)
    mov -40(%rbp), %eax; mov %eax, wl_reg_xdg_ver(%rip)
    jmp .wd_done
.wd_got_seat:
    mov -36(%rbp), %eax; mov %eax, wl_reg_seat_name(%rip)
    mov -40(%rbp), %eax; mov %eax, wl_reg_seat_ver(%rip)
    jmp .wd_done
.wd_got_cur:
    mov -36(%rbp), %eax; mov %eax, wl_reg_cur_name(%rip)
    mov -40(%rbp), %eax; mov %eax, wl_reg_cur_ver(%rip)
    jmp .wd_done

.wd_chk_sync:
    cmp wl_sync_id(%rip), %r12d
    jne .wd_chk_xdg
    test %r13d, %r13d
    jne .wd_done
    movl $1, wl_sync_done(%rip)
    jmp .wd_done

.wd_chk_xdg:
    cmp wl_xdg_id(%rip), %r12d
    jne .wd_chk_xdg_surf
    test %r13d, %r13d
    jne .wd_done
    mov wl_xdg_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x000C0003, 4(%rsp)            # pong
    mov 8(%r8), %eax
    mov %eax, 8(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $12, %rdx; syscall
    jmp .wd_done

.wd_chk_xdg_surf:
    cmp wl_xdg_surf_id(%rip), %r12d
    jne .wd_chk_toplevel
    test %r13d, %r13d
    jne .wd_done
    mov 8(%r8), %r9d                     # serial

    mov wl_pending_w(%rip), %eax
    mov wl_pending_h(%rip), %edx
    test %eax, %eax; jle .wxs_ack
    test %edx, %edx; jle .wxs_ack

    cmp min_win_w(%rip), %eax; jge 1f; mov min_win_w(%rip), %eax
1:  cmp max_win_w(%rip), %eax; jle 1f; mov max_win_w(%rip), %eax
1:  cmp min_win_h(%rip), %edx; jge 1f; mov min_win_h(%rip), %edx
1:  cmp max_win_h(%rip), %edx; jle 1f; mov max_win_h(%rip), %edx
1:
    cmp win_w(%rip), %eax
    jne .wxs_size_chg
    cmp win_h(%rip), %edx
    je .wxs_ack
.wxs_size_chg:
    mov %eax, win_w(%rip)
    mov %edx, win_h(%rip)
    push %r9
    mov %eax, %edi
    mov %edx, %esi
    call ui_dispatch_resize
    pop %r9

.wxs_ack:
    movl $0, wl_pending_w(%rip)
    movl $0, wl_pending_h(%rip)

    mov wl_xdg_surf_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00180003, 4(%rsp)            # set_window_geometry
    movl $0, 8(%rsp); movl $0, 12(%rsp)
    mov win_w(%rip), %eax; mov %eax, 16(%rsp)
    mov win_h(%rip), %eax; mov %eax, 20(%rsp)
    push %r9
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; lea 8(%rsp), %rsi; mov $24, %rdx; syscall
    pop %r9

    mov wl_xdg_surf_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x000C0004, 4(%rsp)            # ack_configure
    mov %r9d, 8(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $12, %rdx; syscall

    movl $1, wl_configured(%rip)
    movl $1, ui_dirty(%rip)
    jmp .wd_done

.wd_chk_toplevel:
    cmp wl_toplevel_id(%rip), %r12d
    jne .wd_chk_seat
    cmp $1, %r13d
    je ui_quit
    test %r13d, %r13d
    jne .wd_done

    mov 8(%r8), %eax
    mov %eax, wl_pending_w(%rip)
    mov 12(%r8), %eax
    mov %eax, wl_pending_h(%rip)

    mov 16(%r8), %ecx
    shr $2, %ecx
    xor %edx, %edx
    xor %r9d, %r9d
.wt_st_loop:
    cmp %ecx, %r9d
    jge .wt_st_done
    mov 20(%r8, %r9, 4), %eax
    cmp $1, %eax; je .wt_st_hit
    cmp $2, %eax; je .wt_st_hit
    inc %r9d
    jmp .wt_st_loop
.wt_st_hit:
    mov $1, %edx
.wt_st_done:
    cmp wl_is_fullmax(%rip), %edx
    je .wd_done
    mov %edx, wl_is_fullmax(%rip)
    movl $1, ui_dirty(%rip)
    jmp .wd_done

.wd_chk_seat:
    cmp wl_seat_id(%rip), %r12d
    jne .wd_chk_ptr
    test %r13d, %r13d
    jne .wd_done
    mov 8(%r8), %r9d

    test $1, %r9d
    jz .ws_chk_kbd
    cmpl $0, wl_pointer_id(%rip)
    jne .ws_chk_kbd

    call wl_alloc_id
    mov %eax, wl_pointer_id(%rip)
    mov wl_seat_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x000C0000, 4(%rsp)            # get_pointer
    mov %eax, 8(%rsp)
    push %r9
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; lea 8(%rsp), %rsi; mov $12, %rdx; syscall
    pop %r9

    cmpl $0, wl_cur_mgr_id(%rip)
    je .ws_chk_kbd
    call wl_alloc_id
    mov %eax, wl_cur_dev_id(%rip)
    mov wl_cur_mgr_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x00100001, 4(%rsp)            # wp_cursor_shape_manager_v1::get_pointer
    mov %eax, 8(%rsp)
    mov wl_pointer_id(%rip), %ecx
    mov %ecx, 12(%rsp)
    push %r9
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; lea 8(%rsp), %rsi; mov $16, %rdx; syscall
    pop %r9

.ws_chk_kbd:
    test $2, %r9d
    jz .wd_done
    cmpl $0, wl_keyboard_id(%rip)
    jne .wd_done

    call wl_alloc_id
    mov %eax, wl_keyboard_id(%rip)
    mov wl_seat_id(%rip), %ecx
    mov %ecx, 0(%rsp)
    movl $0x000C0001, 4(%rsp)            # get_keyboard
    mov %eax, 8(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $12, %rdx; syscall
    jmp .wd_done

.wd_chk_ptr:
    cmp wl_pointer_id(%rip), %r12d
    jne .wd_chk_kbd
    test %r13d, %r13d; je .wp_enter
    cmp $1, %r13d;    je .wp_leave
    cmp $2, %r13d;    je .wp_motion
    cmp $3, %r13d;    je .wp_button
    jmp .wd_done

.wp_enter:
    mov 8(%r8), %eax
    mov %eax, wl_ptr_serial(%rip)
    movl $-1, active_cursor(%rip)
    mov 16(%r8), %ecx
    sar $8, %ecx
    mov 20(%r8), %edx
    sar $8, %edx
    mov %ecx, ptr_x(%rip)
    mov %edx, ptr_y(%rip)
    mov %ecx, %edi
    mov %edx, %esi
    call ui_handle_edge_cursor
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_dispatch_motion
    jmp .wd_done

.wp_leave:
    movl $-1, active_cursor(%rip)
    mov $-1, %edi
    mov $-1, %esi
    call ui_dispatch_motion
    jmp .wd_done

.wp_motion:
    mov 12(%r8), %ecx
    sar $8, %ecx
    mov 16(%r8), %edx
    sar $8, %edx
    mov %ecx, ptr_x(%rip)
    mov %edx, ptr_y(%rip)
    mov %ecx, %edi
    mov %edx, %esi
    call ui_handle_edge_cursor
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_dispatch_motion
    jmp .wd_done

.wp_button:
    mov 8(%r8), %eax
    mov %eax, wl_btn_serial(%rip)
    cmpl $272, 16(%r8)                   # BTN_LEFT
    jne .wd_done
    cmpl $1, 20(%r8)
    jne .wp_brel
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_handle_edge_resize
    test %eax, %eax
    jnz .wd_done
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_dispatch_bpress
    jmp .wd_done
.wp_brel:
    mov ptr_x(%rip), %edi
    mov ptr_y(%rip), %esi
    call ui_dispatch_brelease
    jmp .wd_done

.wd_chk_kbd:
    cmp wl_keyboard_id(%rip), %r12d
    jne .wd_done
    cmp $4, %r13d; je .wk_mods
    cmp $3, %r13d; jne .wd_done

    mov 20(%r8), %eax
    cmp $1, %eax; je .wk_pressed
    cmp $2, %eax; jne .wd_done
.wk_pressed:
    mov 16(%r8), %edi
    add $8, %edi                         # Linux X11 keycode = evdev + 8
    mov wl_shift_down(%rip), %esi
    call ui_dispatch_key
    jmp .wd_done

.wk_mods:
    mov 12(%r8), %eax
    and $1, %eax
    mov %eax, wl_shift_down(%rip)

.wd_done:
    add $48, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret

# ------------------------------------------------------------------------------
# wl_set_cursor_kind / wl_start_drag / wl_start_resize
# ------------------------------------------------------------------------------
wl_set_cursor_kind:
    cmpl $0, wl_cur_dev_id(%rip)
    je .wsc_ret
    sub $32, %rsp
    lea wl_cursor_shape_map(%rip), %rax
    mov (%rax, %rdi, 4), %ecx
    mov wl_cur_dev_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00100001, 4(%rsp)
    mov wl_ptr_serial(%rip), %eax
    mov %eax, 8(%rsp)
    mov %ecx, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall
    add $32, %rsp
.wsc_ret:
    ret

wl_start_drag:
    cmpl $0, wl_seat_id(%rip)
    je .wsd_ret
    sub $32, %rsp
    mov wl_toplevel_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00100005, 4(%rsp)            # xdg_toplevel::move
    mov wl_seat_id(%rip), %eax; mov %eax, 8(%rsp)
    mov wl_btn_serial(%rip), %eax; mov %eax, 12(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $16, %rdx; syscall
    add $32, %rsp
.wsd_ret:
    ret

wl_start_resize:
    cmpl $0, wl_seat_id(%rip)
    je .wsr_ret
    sub $32, %rsp
    lea wl_resize_edge_map(%rip), %rax
    movzbq (%rax, %rdi), %rcx
    mov wl_toplevel_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00140006, 4(%rsp)            # xdg_toplevel::resize
    mov wl_seat_id(%rip), %eax; mov %eax, 8(%rsp)
    mov wl_btn_serial(%rip), %eax; mov %eax, 12(%rsp)
    mov %ecx, 16(%rsp)
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $20, %rdx; syscall
    add $32, %rsp
.wsr_ret:
    ret

# ------------------------------------------------------------------------------
# wl_blit_fb:
# Copies fb_ptr to double-buffered wl_shm_pool with ARGB8888 alpha masking.
# ------------------------------------------------------------------------------
wl_blit_fb:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13
    push %r14
    push %rbx
    sub $64, %rsp

    mov wl_cur_slot(%rip), %r12d
    xor $1, %r12d
    mov %r12d, wl_cur_slot(%rip)

    xor %r13, %r13
    test %r12d, %r12d
    jz 1f
    mov $UI_MAX_FB_SIZE, %r13d
1:
    lea wl_buf_ids(%rip), %rax
    mov (%rax, %r12, 4), %ebx
    test %ebx, %ebx
    jz .wb_need_buf
    lea wl_buf_w(%rip), %rax
    mov (%rax, %r12, 4), %ecx
    cmp win_w(%rip), %ecx
    jne .wb_destroy_old
    lea wl_buf_h(%rip), %rax
    mov (%rax, %r12, 4), %ecx
    cmp win_h(%rip), %ecx
    je .wb_copy_pixels

.wb_destroy_old:
    mov %ebx, 0(%rsp)
    movl $0x00080000, 4(%rsp)            # wl_buffer::destroy
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $8, %rdx; syscall

.wb_need_buf:
    call wl_alloc_id
    mov %eax, %ebx
    lea wl_buf_ids(%rip), %rcx
    mov %ebx, (%rcx, %r12, 4)
    lea wl_buf_w(%rip), %rcx
    mov win_w(%rip), %eax
    mov %eax, (%rcx, %r12, 4)
    lea wl_buf_h(%rip), %rcx
    mov win_h(%rip), %eax
    mov %eax, (%rcx, %r12, 4)

    mov wl_pool_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00200000, 4(%rsp)            # create_buffer
    mov %ebx, 8(%rsp)
    mov %r13d, 12(%rsp)
    mov win_w(%rip), %eax
    mov %eax, 16(%rsp)
    mov win_h(%rip), %ecx
    mov %ecx, 20(%rsp)
    shl $2, %eax
    mov %eax, 24(%rsp)
    movl $0, 28(%rsp)                    # ARGB8888
    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $32, %rdx; syscall

.wb_copy_pixels:
    mov wl_shm_ptr(%rip), %r14
    add %r13, %r14
    mov fb_ptr(%rip), %rsi
    mov %r14, %rdi
    mov win_w(%rip), %ecx
    imul win_h(%rip), %ecx
.wb_px_loop:
    mov (%rsi), %eax
    or $0xFF000000, %eax
    mov %eax, (%rdi)
    add $4, %rsi
    add $4, %rdi
    dec %ecx
    jnz .wb_px_loop

    cmpl $0, wl_is_fullmax(%rip)
    jne .wb_commit

    lea corner_insets(%rip), %rsi
    xor %r8d, %r8d
.wb_top_mask:
    movzwl (%rsi, %r8, 2), %ecx
    test %ecx, %ecx
    jle .wb_top_next
    mov %r8d, %eax
    imul win_w(%rip), %eax
    shl $2, %rax
    add %r14, %rax
    mov %rax, %rdi
    push %rcx
    xor %eax, %eax
    rep stosl
    pop %rcx
    mov %r8d, %eax
    imul win_w(%rip), %eax
    add win_w(%rip), %eax
    sub %ecx, %eax
    shl $2, %rax
    add %r14, %rax
    mov %rax, %rdi
    xor %eax, %eax
    rep stosl
.wb_top_next:
    inc %r8d
    cmp $16, %r8d
    jl .wb_top_mask

    xor %r8d, %r8d
.wb_bot_mask:
    mov $15, %eax
    sub %r8d, %eax
    movzwl (%rsi, %rax, 2), %ecx
    test %ecx, %ecx
    jle .wb_bot_next
    mov win_h(%rip), %edx
    sub $16, %edx
    add %r8d, %edx
    mov %edx, %eax
    imul win_w(%rip), %eax
    shl $2, %rax
    add %r14, %rax
    mov %rax, %rdi
    push %rcx
    xor %eax, %eax
    rep stosl
    pop %rcx
    mov %edx, %eax
    imul win_w(%rip), %eax
    add win_w(%rip), %eax
    sub %ecx, %eax
    shl $2, %rax
    add %r14, %rax
    mov %rax, %rdi
    xor %eax, %eax
    rep stosl
.wb_bot_next:
    inc %r8d
    cmp $16, %r8d
    jl .wb_bot_mask

.wb_commit:
    mov wl_surf_id(%rip), %eax
    mov %eax, 0(%rsp)
    movl $0x00140001, 4(%rsp)            # attach
    mov %ebx, 8(%rsp)
    movl $0, 12(%rsp); movl $0, 16(%rsp)

    mov %eax, 20(%rsp)
    movl $0x00180009, 24(%rsp)           # damage_buffer
    movl $0, 28(%rsp); movl $0, 32(%rsp)
    mov win_w(%rip), %ecx; mov %ecx, 36(%rsp)
    mov win_h(%rip), %ecx; mov %ecx, 40(%rsp)

    mov %eax, 44(%rsp)
    movl $0x00080006, 48(%rsp)           # commit

    mov $SYS_WRITE, %rax; mov sock_fd(%rip), %rdi; mov %rsp, %rsi; mov $52, %rdx; syscall

    add $64, %rsp
    pop %rbx
    pop %r14
    pop %r13
    pop %r12
    leave
    ret
