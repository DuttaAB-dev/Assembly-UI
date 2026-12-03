# ==============================================================================
# assembly-ui: Linux x86_64 Runtime, Syscalls & Windowing Event Loop
# File: src/x86_64/linux/ui_linux.s
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/x86_64/linux/linux_defs.inc"

.global ui_run, ui_quit, ui_start_drag, ui_start_resize, ui_handle_edge_cursor
.global ui_find_env
.global ui_initial_rsp, sock_fd, poll_pfd, sock_addr, ui_is_wayland, ui_force_x11

.extern ui_apply_app_desc, ui_call_on_init, ui_call_on_render, ui_compute_edge_cursor
.extern ui_parse_uint, ui_append_uint
.extern fb_ptr, win_w, win_h, min_win_w, min_win_h, max_win_w, max_win_h
.extern active_cursor, ui_dirty
.extern wl_try_connect, wl_init, wl_recv_and_dispatch, wl_blit_fb
.extern wl_set_cursor_kind, wl_start_drag, wl_start_resize
.extern x11_load_cookie, x11_handshake, x11_init_window, x11_blit_fb
.extern x11_start_drag, x11_start_resize, x11_set_cursor, handle_x11_event
.extern cur_left_right, cur_top_bottom, cur_top_left, cur_top_right
.extern cur_bot_left, cur_bot_right, ev_packet

.section .rodata

str_fw_version:
    .ascii "assembly-ui v1.0.0 (x86_64-linux, pure assembly, direct Wayland & X11)\n"
    .equ STR_FW_VERSION_LEN, . - str_fw_version

str_fw_help:
    .ascii "assembly-ui v1.0.0 - Standalone Pure x86_64 Linux UI Framework\n"
    .ascii "Usage: <app> [OPTIONS]\n\n"
    .ascii "Framework Options:\n"
    .ascii "  -v, --version               Print framework version and exit\n"
    .ascii "  -h, --help                  Print this help message and exit\n"
    .ascii "  --x11                       Force X11 backend instead of Wayland\n"
    .ascii "  --dump <file.ppm> [w] [h]   Render headless frame dump in Netpbm PPM format\n"
    .equ STR_FW_HELP_LEN, . - str_fw_help

str_x0_path:    .asciz "/tmp/.X11-unix/X0"

.section .data
.align 8

ui_initial_rsp:  .quad 0
sock_fd:         .quad 0
ui_is_wayland:   .long 0
ui_force_x11:    .long 0

poll_pfd:
    .long 0                              # fd
    .short 1                             # POLLIN
    .short 0                             # revents

sock_addr:       .skip 128

.section .text

# ------------------------------------------------------------------------------
# ui_run:
# Main entry routine for assembly-ui Linux x86_64 applications.
# Inputs:
#   %rdi = initial %rsp (for argc/argv/envp)
#   %rsi = pointer to ui_app_desc struct
# ------------------------------------------------------------------------------
ui_run:
    mov %rdi, ui_initial_rsp(%rip)
    mov %rsi, %rdi
    call ui_apply_app_desc

.ur_cli:
    mov ui_initial_rsp(%rip), %rax
    mov (%rax), %rcx                     # argc
    cmp $2, %rcx
    jl .ur_alloc_fb

    mov 16(%rax), %rsi                   # argv[1]
    cmpb $'-', (%rsi)
    jne .ur_alloc_fb

    # -v
    cmpb $'v', 1(%rsi)
    jne .ur_chk_long_v
    cmpb $0, 2(%rsi)
    je .ur_print_version

.ur_chk_long_v:
    cmpb $'-', 1(%rsi)
    jne .ur_chk_h
    cmpb $'v', 2(%rsi)
    jne .ur_chk_long_x11
    cmpb $'e', 3(%rsi)
    jne .ur_chk_long_x11
    cmpb $'r', 4(%rsi)
    jne .ur_chk_long_x11
    cmpb $'s', 5(%rsi)
    jne .ur_chk_long_x11
    cmpb $'i', 6(%rsi)
    jne .ur_chk_long_x11
    cmpb $'o', 7(%rsi)
    jne .ur_chk_long_x11
    cmpb $'n', 8(%rsi)
    jne .ur_chk_long_x11
    cmpb $0, 9(%rsi)
    je .ur_print_version

.ur_chk_long_x11:
    cmpb $'x', 2(%rsi)
    jne .ur_chk_long_h
    cmpb $'1', 3(%rsi)
    jne .ur_chk_long_h
    cmpb $'1', 4(%rsi)
    jne .ur_chk_long_h
    cmpb $0, 5(%rsi)
    jne .ur_chk_long_h
    movl $1, ui_force_x11(%rip)
    jmp .ur_alloc_fb

.ur_chk_h:
    cmpb $'h', 1(%rsi)
    jne .ur_alloc_fb
    cmpb $0, 2(%rsi)
    je .ur_print_help

.ur_chk_long_h:
    cmpb $'h', 2(%rsi)
    jne .ur_alloc_fb
    cmpb $'e', 3(%rsi)
    jne .ur_alloc_fb
    cmpb $'l', 4(%rsi)
    jne .ur_alloc_fb
    cmpb $'p', 5(%rsi)
    jne .ur_alloc_fb
    cmpb $0, 6(%rsi)
    je .ur_print_help
    jmp .ur_alloc_fb

.ur_print_version:
    mov $SYS_WRITE, %rax
    mov $1, %rdi
    lea str_fw_version(%rip), %rsi
    mov $STR_FW_VERSION_LEN, %rdx
    syscall
    jmp ui_quit

.ur_print_help:
    mov $SYS_WRITE, %rax
    mov $1, %rdi
    lea str_fw_help(%rip), %rsi
    mov $STR_FW_HELP_LEN, %rdx
    syscall
    jmp ui_quit

.ur_alloc_fb:
    mov $SYS_MMAP, %rax
    xor %rdi, %rdi
    mov $UI_MAX_FB_SIZE, %rsi
    mov $3, %rdx                         # PROT_READ | PROT_WRITE
    mov $0x22, %r10                      # MAP_PRIVATE | MAP_ANONYMOUS
    mov $-1, %r8
    xor %r9, %r9
    syscall
    cmp $0, %rax
    jl .ur_exit_fail
    mov %rax, fb_ptr(%rip)

    # Check headless --dump <file.ppm> [w] [h]
    mov ui_initial_rsp(%rip), %rax
    mov (%rax), %rcx
    cmp $3, %rcx
    jl .ur_interactive

    mov 16(%rax), %rsi                   # argv[1]
    cmpb $'-', (%rsi); jne .ur_interactive
    cmpb $'-', 1(%rsi); jne .ur_interactive
    cmpb $'d', 2(%rsi); jne .ur_interactive
    cmpb $'u', 3(%rsi); jne .ur_interactive
    cmpb $'m', 4(%rsi); jne .ur_interactive
    cmpb $'p', 5(%rsi); jne .ur_interactive
    cmpb $0, 6(%rsi); jne .ur_interactive

    # Optional custom width/height in argv[3], argv[4]
    cmp $5, %rcx
    jl .ur_dump_init
    mov 32(%rax), %rdi
    call ui_parse_uint
    cmp min_win_w(%rip), %eax
    jl 1f
    cmp max_win_w(%rip), %eax
    jg 1f
    mov %eax, win_w(%rip)
1:
    mov ui_initial_rsp(%rip), %rax
    mov 40(%rax), %rdi
    call ui_parse_uint
    cmp min_win_h(%rip), %eax
    jl .ur_dump_init
    cmp max_win_h(%rip), %eax
    jg .ur_dump_init
    mov %eax, win_h(%rip)

.ur_dump_init:
    call ui_call_on_init
    call ui_call_on_render

    # Open output PPM path argv[2]
    mov ui_initial_rsp(%rip), %rax
    mov 24(%rax), %rdi
    mov $SYS_OPEN, %rax
    mov $0x241, %rsi                     # O_WRONLY | O_CREAT | O_TRUNC
    mov $0666, %rdx
    syscall
    cmp $0, %rax
    jl .ur_exit_fail
    mov %rax, %r12                       # fd

    # Write "P6\n<w> <h>\n255\n"
    sub $64, %rsp
    mov %rsp, %rdi
    movb $'P', (%rdi)
    movb $'6', 1(%rdi)
    movb $'\n', 2(%rdi)
    add $3, %rdi
    mov win_w(%rip), %eax
    call ui_append_uint
    movb $' ', (%rdi)
    inc %rdi
    mov win_h(%rip), %eax
    call ui_append_uint
    movb $'\n', (%rdi)
    movb $'2', 1(%rdi)
    movb $'5', 2(%rdi)
    movb $'5', 3(%rdi)
    movb $'\n', 4(%rdi)
    add $5, %rdi

    mov %rdi, %rdx
    sub %rsp, %rdx
    mov $SYS_WRITE, %rax
    mov %r12, %rdi
    mov %rsp, %rsi
    syscall
    add $64, %rsp

    # Convert BGRA framebuffer to packed RGB24 stream in 4KB chunks
    sub $4096, %rsp
    mov win_w(%rip), %r13d
    imul win_h(%rip), %r13d              # total pixels
    mov fb_ptr(%rip), %rbx
.ur_ppm_loop:
    test %r13d, %r13d
    jle .ur_ppm_done
    mov %rsp, %rdi
    xor %ecx, %ecx                       # bytes in chunk
.ur_ppm_px:
    test %r13d, %r13d
    jle .ur_ppm_flush
    cmp $4092, %ecx
    jge .ur_ppm_flush
    mov (%rbx), %eax
    mov %eax, %edx
    shr $16, %edx
    movb %dl, (%rdi)                     # R
    mov %eax, %edx
    shr $8, %edx
    movb %dl, 1(%rdi)                    # G
    movb %al, 2(%rdi)                    # B
    add $3, %rdi
    add $3, %ecx
    add $4, %rbx
    dec %r13d
    jmp .ur_ppm_px
.ur_ppm_flush:
    mov $SYS_WRITE, %rax
    mov %r12, %rdi
    mov %rsp, %rsi
    mov %ecx, %edx
    syscall
    jmp .ur_ppm_loop

.ur_ppm_done:
    add $4096, %rsp
    mov $SYS_CLOSE, %rax
    mov %r12, %rdi
    syscall
    jmp ui_quit

.ur_interactive:
    call ui_call_on_init

    cmpl $0, ui_force_x11(%rip)
    jne .ur_try_x11

    call wl_try_connect
    test %rax, %rax
    jz .ur_try_x11

    call wl_init
    test %rax, %rax
    jnz .ur_loop

    mov $SYS_CLOSE, %rax
    mov sock_fd(%rip), %rdi
    syscall
    movl $0, ui_is_wayland(%rip)

.ur_try_x11:
    call x11_load_cookie

    mov $SYS_SOCKET, %rax
    mov $1, %rdi                         # AF_UNIX
    mov $1, %rsi                         # SOCK_STREAM
    xor %rdx, %rdx
    syscall
    cmp $0, %rax
    jl .ur_exit_fail
    mov %rax, sock_fd(%rip)

    lea sock_addr(%rip), %rdi
    movw $1, (%rdi)
    lea 2(%rdi), %rdi
    lea str_x0_path(%rip), %rsi
    mov $18, %rcx
    rep movsb

    mov $SYS_CONNECT, %rax
    mov sock_fd(%rip), %rdi
    lea sock_addr(%rip), %rsi
    mov $110, %rdx
    syscall
    cmp $0, %rax
    jl .ur_exit_fail

    call x11_handshake
    test %rax, %rax
    jz .ur_exit_fail

    call x11_init_window

.ur_loop:
    mov ui_dirty(%rip), %eax
    test %eax, %eax
    jz .ur_wait_event

    call ui_call_on_render
    cmpl $0, ui_is_wayland(%rip)
    jne .ur_wl_blit
    call x11_blit_fb
    jmp .ur_blit_done
.ur_wl_blit:
    call wl_blit_fb
.ur_blit_done:
    movl $0, ui_dirty(%rip)

.ur_wait_event:
    mov sock_fd(%rip), %rax
    mov %eax, poll_pfd(%rip)
    mov $SYS_POLL, %rax
    lea poll_pfd(%rip), %rdi
    mov $1, %rsi
    mov $20, %rdx
    syscall
    cmp $0, %rax
    jl ui_quit
    jz .ur_loop

    cmpl $0, ui_is_wayland(%rip)
    jne .ur_read_wl

    mov $SYS_READ, %rax
    mov sock_fd(%rip), %rdi
    lea ev_packet(%rip), %rsi
    mov $32, %rdx
    syscall
    cmp $32, %rax
    jne ui_quit

    call handle_x11_event
    jmp .ur_loop

.ur_read_wl:
    call wl_recv_and_dispatch
    test %rax, %rax
    jz ui_quit
    jmp .ur_loop

# ------------------------------------------------------------------------------
# Linux Process & Window Backend Dispatch Helpers
# ------------------------------------------------------------------------------
ui_quit:
    mov $SYS_EXIT, %rax
    xor %rdi, %rdi
    syscall

.ur_exit_fail:
    mov $SYS_EXIT, %rax
    mov $1, %rdi
    syscall

ui_start_drag:
    cmpl $0, ui_is_wayland(%rip)
    jne wl_start_drag
    jmp x11_start_drag

ui_start_resize:
    cmpl $0, ui_is_wayland(%rip)
    jne wl_start_resize
    jmp x11_start_resize

# ------------------------------------------------------------------------------
# ui_handle_edge_cursor:
# Updates Wayland/X11 cursor shape when pointer (%edi = x, %esi = y) nears edges.
# ------------------------------------------------------------------------------
ui_handle_edge_cursor:
    push %rbx
    call ui_compute_edge_cursor
    mov %eax, %ebx
    cmp active_cursor(%rip), %ebx
    je .hec_done
    mov %ebx, active_cursor(%rip)
    cmpl $0, ui_is_wayland(%rip)
    jne .hec_wl

    xor %edi, %edi
    test %ebx, %ebx
    jz .hec_x11_call
    cmp $1, %ebx; cmove cur_left_right(%rip), %edi
    cmp $2, %ebx; cmove cur_top_bottom(%rip), %edi
    cmp $3, %ebx; cmove cur_top_left(%rip), %edi
    cmp $4, %ebx; cmove cur_top_right(%rip), %edi
    cmp $5, %ebx; cmove cur_bot_left(%rip), %edi
    cmp $6, %ebx; cmove cur_bot_right(%rip), %edi
.hec_x11_call:
    call x11_set_cursor
    jmp .hec_done

.hec_wl:
    mov %ebx, %edi
    call wl_set_cursor_kind

.hec_done:
    pop %rbx
    ret

# ------------------------------------------------------------------------------
# ui_find_env:
# Looks up environment variable prefix %rdi (length %esi) from Linux envp stack.
# ------------------------------------------------------------------------------
ui_find_env:
    push %rbx
    mov ui_initial_rsp(%rip), %rax
    test %rax, %rax
    jz .ufe_none
    mov (%rax), %rcx
    lea 16(%rax, %rcx, 8), %rbx
    mov %rdi, %r8
    mov %esi, %r9d
.ufe_loop:
    mov (%rbx), %rdi
    test %rdi, %rdi
    jz .ufe_none
    mov %r8, %rsi
    mov %r9d, %ecx
    repe cmpsb
    je .ufe_found
    add $8, %rbx
    jmp .ufe_loop
.ufe_found:
    mov (%rbx), %rax
    add %r9, %rax
    pop %rbx
    ret
.ufe_none:
    xor %rax, %rax
    pop %rbx
    ret
