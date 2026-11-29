# ==============================================================================
# assembly-ui: Core Runtime, Window Lifecycle & Event Loop (src/ui_core.s)
# ==============================================================================
.include "src/ui_defs.inc"

.global ui_run, ui_quit, ui_request_redraw
.global ui_start_drag, ui_start_resize
.global ui_handle_edge_cursor, ui_handle_edge_resize, ui_headerbar_hit
.global ui_dispatch_motion, ui_dispatch_bpress, ui_dispatch_brelease
.global ui_dispatch_key, ui_dispatch_resize
.global ui_find_env, ui_streq, ui_strlen, ui_parse_uint, ui_append_uint

.global ui_initial_rsp, ui_app_desc_ptr, ui_title_ptr, ui_app_id_ptr
.global fb_ptr, sock_fd, poll_pfd, sock_addr
.global win_w, win_h, min_win_w, min_win_h, max_win_w, max_win_h
.global ptr_x, ptr_y, active_cursor, ui_dirty, ui_is_wayland, ui_force_x11
.global corner_insets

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

str_def_title:  .asciz "Assembly UI"
str_def_appid:  .asciz "assembly-ui"
str_x0_path:    .asciz "/tmp/.X11-unix/X0"

# 16-row rounded-corner insets (16px radius) shared by X11 SHAPE and Wayland alpha
.align 8
corner_insets:
    .short 11, 9, 7, 6, 5, 4, 3, 3, 2, 2, 1, 1, 1, 1, 1, 0

.section .data
.align 8

ui_initial_rsp:  .quad 0
ui_app_desc_ptr: .quad 0
ui_title_ptr:    .quad str_def_title
ui_app_id_ptr:   .quad str_def_appid

fb_ptr:          .quad 0
sock_fd:         .quad 0

win_w:           .long UI_DEF_WIN_W
win_h:           .long UI_DEF_WIN_H
min_win_w:       .long UI_DEF_MIN_W
min_win_h:       .long UI_DEF_MIN_H
max_win_w:       .long UI_MAX_WIN_W
max_win_h:       .long UI_MAX_WIN_H

ptr_x:           .long 0
ptr_y:           .long 0
active_cursor:   .long 0
ui_dirty:        .long 1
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
# Main entry routine for assembly-ui applications.
# Inputs:
#   %rdi = initial %rsp (for argc/argv/envp)
#   %rsi = pointer to ui_app_desc struct
# ------------------------------------------------------------------------------
ui_run:
    mov %rdi, ui_initial_rsp(%rip)
    mov %rsi, ui_app_desc_ptr(%rip)

    # Apply app descriptor title / app_id / geometry bounds
    test %rsi, %rsi
    jz .ur_cli

    mov APP_DESC_TITLE(%rsi), %rax
    test %rax, %rax
    jz 1f
    mov %rax, ui_title_ptr(%rip)
1:
    mov APP_DESC_APP_ID(%rsi), %rax
    test %rax, %rax
    jz 1f
    mov %rax, ui_app_id_ptr(%rip)
1:
    mov APP_DESC_INIT_W(%rsi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, win_w(%rip)
1:
    mov APP_DESC_INIT_H(%rsi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, win_h(%rip)
1:
    mov APP_DESC_MIN_W(%rsi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, min_win_w(%rip)
1:
    mov APP_DESC_MIN_H(%rsi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, min_win_h(%rip)
1:
    mov APP_DESC_MAX_W(%rsi), %eax
    test %eax, %eax
    jle 1f
    cmp $UI_MAX_WIN_W, %eax
    jle 2f
    mov $UI_MAX_WIN_W, %eax
2:  mov %eax, max_win_w(%rip)
1:
    mov APP_DESC_MAX_H(%rsi), %eax
    test %eax, %eax
    jle 1f
    cmp $UI_MAX_WIN_H, %eax
    jle 2f
    mov $UI_MAX_WIN_H, %eax
2:  mov %eax, max_win_h(%rip)
1:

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
    call .ur_call_on_init
    call .ur_call_on_render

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
    call .ur_call_on_init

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

    call .ur_call_on_render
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
# Internal callback trampolines
# ------------------------------------------------------------------------------
.ur_call_on_init:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_INIT(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

.ur_call_on_render:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_RENDER(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

ui_dispatch_motion:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_MOTION(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

ui_dispatch_bpress:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_BPRESS(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

ui_dispatch_brelease:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_BREL(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

ui_dispatch_key:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_KEY(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

ui_dispatch_resize:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_RESIZE(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

# ------------------------------------------------------------------------------
# Public Helpers
# ------------------------------------------------------------------------------
ui_request_redraw:
    movl $1, ui_dirty(%rip)
    ret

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
# Updates cursor shape when pointer (%edi = x, %esi = y) nears window edges.
# ------------------------------------------------------------------------------
ui_handle_edge_cursor:
    push %rbx
    mov %edi, %ecx
    mov %esi, %edx
    xor %ebx, %ebx                       # 0 = default

    mov win_h(%rip), %eax
    sub $20, %eax
    cmp %eax, %edx
    jl .hec_chk_top

    cmp $20, %ecx
    jl .hec_bot_left
    mov win_w(%rip), %eax
    sub $20, %eax
    cmp %eax, %ecx
    jge .hec_bot_right
    mov $2, %ebx                         # ns
    jmp .hec_apply

.hec_bot_left:
    mov $5, %ebx                         # sw
    jmp .hec_apply

.hec_bot_right:
    mov $6, %ebx                         # se
    jmp .hec_apply

.hec_chk_top:
    cmp $8, %edx
    jge .hec_chk_sides

    # Ignore headerbar buttons region (menu 8..44, close win_w-48..win_w-12)
    cmp $8, %ecx
    jl .hec_tl_or_edge
    cmp $44, %ecx
    jle .hec_apply

    mov win_w(%rip), %eax
    sub $48, %eax
    cmp %eax, %ecx
    jl .hec_top_edge
    add $36, %eax
    cmp %eax, %ecx
    jle .hec_apply

    mov $4, %ebx                         # ne
    jmp .hec_apply

.hec_tl_or_edge:
    cmp $6, %ecx
    jl .hec_tl
    mov $2, %ebx
    jmp .hec_apply
.hec_tl:
    mov $3, %ebx                         # nw
    jmp .hec_apply

.hec_top_edge:
    mov $2, %ebx                         # ns
    jmp .hec_apply

.hec_chk_sides:
    cmp $12, %ecx
    jge .hec_chk_right
    mov $1, %ebx                         # ew
    jmp .hec_apply

.hec_chk_right:
    mov win_w(%rip), %eax
    sub $12, %eax
    cmp %eax, %ecx
    jl .hec_apply
    mov $1, %ebx                         # ew

.hec_apply:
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
# ui_handle_edge_resize:
# Checks click (%edi = x, %esi = y) against border/corner zones.
# Starts compositor resize and returns %eax = 1 if handled, or 0 otherwise.
# ------------------------------------------------------------------------------
ui_handle_edge_resize:
    mov %edi, %ecx
    mov %esi, %edx

    cmp $20, %ecx
    jge .her_not_left
    cmp $20, %edx
    jl .her_tl
    mov win_h(%rip), %eax
    sub $20, %eax
    cmp %eax, %edx
    jge .her_bl
    cmp $12, %ecx
    jl .her_left
    xor %eax, %eax
    ret

.her_tl:
    mov $0, %edi
    call ui_start_resize
    mov $1, %eax
    ret
.her_bl:
    mov $6, %edi
    call ui_start_resize
    mov $1, %eax
    ret
.her_left:
    mov $7, %edi
    call ui_start_resize
    mov $1, %eax
    ret

.her_not_left:
    mov win_w(%rip), %eax
    sub $20, %eax
    cmp %eax, %ecx
    jl .her_not_right
    cmp $20, %edx
    jl .her_tr
    mov win_h(%rip), %eax
    sub $20, %eax
    cmp %eax, %edx
    jge .her_br
    mov win_w(%rip), %eax
    sub $12, %eax
    cmp %eax, %ecx
    jge .her_right
    xor %eax, %eax
    ret

.her_tr:
    mov $2, %edi
    call ui_start_resize
    mov $1, %eax
    ret
.her_br:
    mov $4, %edi
    call ui_start_resize
    mov $1, %eax
    ret
.her_right:
    mov $3, %edi
    call ui_start_resize
    mov $1, %eax
    ret

.her_not_right:
    cmp $8, %edx
    jl .her_top
    mov win_h(%rip), %eax
    sub $12, %eax
    cmp %eax, %edx
    jge .her_bottom
    xor %eax, %eax
    ret

.her_top:
    mov $1, %edi
    call ui_start_resize
    mov $1, %eax
    ret
.her_bottom:
    mov $5, %edi
    call ui_start_resize
    mov $1, %eax
    ret

# ------------------------------------------------------------------------------
# ui_headerbar_hit:
# Hit-tests standard 50px CSD headerbar at (%edi=x, %esi=y, %edx=has_menu).
# Returns %eax: HB_HIT_NONE(0), HB_HIT_MENU(1), HB_HIT_CLOSE(2), HB_HIT_DRAG(3).
# ------------------------------------------------------------------------------
ui_headerbar_hit:
    cmp $50, %esi
    jge .hb_none

    test %edx, %edx
    jz .hb_chk_close
    cmp $12, %edi; jl .hb_chk_close
    cmp $48, %edi; jg .hb_chk_close
    cmp $8, %esi;  jl .hb_chk_close
    cmp $42, %esi; jg .hb_chk_close
    mov $HB_HIT_MENU, %eax
    ret

.hb_chk_close:
    mov win_w(%rip), %eax
    sub $48, %eax
    cmp %eax, %edi
    jl .hb_drag
    add $36, %eax
    cmp %eax, %edi
    jg .hb_drag
    cmp $8, %esi;  jl .hb_drag
    cmp $42, %esi; jg .hb_drag
    mov $HB_HIT_CLOSE, %eax
    ret

.hb_drag:
    mov $HB_HIT_DRAG, %eax
    ret

.hb_none:
    xor %eax, %eax
    ret

# ------------------------------------------------------------------------------
# String & Environment Utilities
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

ui_streq:
.usq_cmp:
    movb (%rdi), %al
    movb (%rsi), %cl
    cmp %cl, %al
    jne .usq_ne
    test %al, %al
    jz .usq_eq
    inc %rdi
    inc %rsi
    jmp .usq_cmp
.usq_eq:
    mov $1, %eax
    ret
.usq_ne:
    xor %eax, %eax
    ret

ui_strlen:
    xor %eax, %eax
.usl_loop:
    cmpb $0, (%rdi, %rax)
    je .usl_done
    inc %eax
    jmp .usl_loop
.usl_done:
    ret

ui_parse_uint:
    xor %eax, %eax
.upu_loop:
    movzbq (%rdi), %rdx
    test %dl, %dl
    jz .upu_done
    cmp $'0', %dl; jl .upu_done
    cmp $'9', %dl; jg .upu_done
    imul $10, %eax, %eax
    sub $'0', %edx
    add %edx, %eax
    inc %rdi
    jmp .upu_loop
.upu_done:
    ret

ui_append_uint:
    push %rbx
    push %rcx
    push %rdx
    sub $16, %rsp
    mov %rsp, %rcx
.uau_div:
    xor %edx, %edx
    mov $10, %ebx
    div %ebx
    add $'0', %dl
    movb %dl, (%rcx)
    inc %rcx
    test %eax, %eax
    jnz .uau_div
.uau_rev:
    dec %rcx
    movb (%rcx), %al
    movb %al, (%rdi)
    inc %rdi
    cmp %rsp, %rcx
    jg .uau_rev
    add $16, %rsp
    pop %rdx
    pop %rcx
    pop %rbx
    ret
