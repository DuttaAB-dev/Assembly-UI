// ==============================================================================
// assembly-ui: Linux AArch64 Runtime, Syscalls & Windowing Event Loop
// File: src/aarch64/linux/ui_linux.s (Pure ARMv8 / AArch64 GNU Assembly)
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/aarch64/linux/linux_defs.inc"

.global ui_run, ui_quit, ui_start_drag, ui_start_resize, ui_handle_edge_cursor
.global ui_find_env
.global ui_initial_rsp, sock_fd, poll_pfd, sock_addr, ui_is_wayland, ui_force_x11

.extern ui_apply_app_desc, ui_call_on_init, ui_call_on_render, ui_compute_edge_cursor
.extern ui_streq, ui_parse_uint, ui_append_uint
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
    .ascii "assembly-ui v1.0.0 (aarch64-linux, pure assembly, direct Wayland & X11)\n"
    .equ STR_FW_VERSION_LEN, . - str_fw_version

str_fw_help:
    .ascii "assembly-ui v1.0.0 - Standalone Pure ARMv8 Linux UI Framework\n"
    .ascii "Usage: <app> [OPTIONS]\n\n"
    .ascii "Framework Options:\n"
    .ascii "  -v, --version               Print framework version and exit\n"
    .ascii "  -h, --help                  Print this help message and exit\n"
    .ascii "  --x11                       Force X11 backend instead of Wayland\n"
    .ascii "  --dump <file.ppm> [w] [h]   Render headless frame dump in Netpbm PPM format\n"
    .equ STR_FW_HELP_LEN, . - str_fw_help

str_x0_path:    .asciz "/tmp/.X11-unix/X0"
str_opt_ver:    .asciz "--version"
str_opt_v:      .asciz "-v"
str_opt_help:   .asciz "--help"
str_opt_h:      .asciz "-h"
str_opt_x11:    .asciz "--x11"
str_opt_dump:   .asciz "--dump"

.align 3
poll_timespec:
    .quad 0                                  // tv_sec = 0
    .quad 20000000                           // tv_nsec = 20ms

.section .data
.align 3

ui_initial_rsp:  .quad 0
sock_fd:         .quad 0
ui_is_wayland:   .word 0
ui_force_x11:    .word 0

poll_pfd:
    .word 0                                  // fd
    .hword 1                                 // POLLIN
    .hword 0                                 // revents

sock_addr:       .skip 128

.section .text

// ------------------------------------------------------------------------------
// ui_run:
// Main entry routine for assembly-ui Linux AArch64 applications.
// Inputs:
//   x0 = initial sp (for argc/argv/envp)
//   x1 = pointer to ui_app_desc struct
// ------------------------------------------------------------------------------
ui_run:
    adrp x2, ui_initial_rsp
    str  x0, [x2, :lo12:ui_initial_rsp]
    mov  x0, x1
    bl   ui_apply_app_desc

.ur_cli:
    adrp x0, ui_initial_rsp
    ldr  x19, [x0, :lo12:ui_initial_rsp]
    ldr  x20, [x19]                          // argc
    cmp  x20, #2
    b.lt .ur_alloc_fb

    ldr  x21, [x19, #16]                     // argv[1]

    mov  x0, x21
    adrp x1, str_opt_v
    add  x1, x1, :lo12:str_opt_v
    bl   ui_streq
    cbnz w0, .ur_print_version

    mov  x0, x21
    adrp x1, str_opt_ver
    add  x1, x1, :lo12:str_opt_ver
    bl   ui_streq
    cbnz w0, .ur_print_version

    mov  x0, x21
    adrp x1, str_opt_h
    add  x1, x1, :lo12:str_opt_h
    bl   ui_streq
    cbnz w0, .ur_print_help

    mov  x0, x21
    adrp x1, str_opt_help
    add  x1, x1, :lo12:str_opt_help
    bl   ui_streq
    cbnz w0, .ur_print_help

    mov  x0, x21
    adrp x1, str_opt_x11
    add  x1, x1, :lo12:str_opt_x11
    bl   ui_streq
    cbz  w0, .ur_alloc_fb
    mov  w2, #1
    adrp x3, ui_force_x11
    str  w2, [x3, :lo12:ui_force_x11]
    b    .ur_alloc_fb

.ur_print_version:
    mov  x0, #1
    adrp x1, str_fw_version
    add  x1, x1, :lo12:str_fw_version
    ldr  x2, =STR_FW_VERSION_LEN
    mov  x8, #SYS_WRITE
    svc  #0
    b    ui_quit

.ur_print_help:
    mov  x0, #1
    adrp x1, str_fw_help
    add  x1, x1, :lo12:str_fw_help
    ldr  x2, =STR_FW_HELP_LEN
    mov  x8, #SYS_WRITE
    svc  #0
    b    ui_quit

.ur_alloc_fb:
    mov  x0, #0
    ldr  x1, =UI_MAX_FB_SIZE
    mov  x2, #3                              // PROT_READ | PROT_WRITE
    mov  x3, #0x22                           // MAP_PRIVATE | MAP_ANONYMOUS
    mov  x4, #-1
    mov  x5, #0
    mov  x8, #SYS_MMAP
    svc  #0
    cmp  x0, #0
    b.lt .ur_exit_fail
    adrp x1, fb_ptr
    str  x0, [x1, :lo12:fb_ptr]

    // Check headless --dump <file.ppm> [w] [h]
    adrp x0, ui_initial_rsp
    ldr  x19, [x0, :lo12:ui_initial_rsp]
    ldr  x20, [x19]                          // argc
    cmp  x20, #3
    b.lt .ur_interactive

    ldr  x0, [x19, #16]                      // argv[1]
    adrp x1, str_opt_dump
    add  x1, x1, :lo12:str_opt_dump
    bl   ui_streq
    cbz  w0, .ur_interactive

    cmp  x20, #5
    b.lt .ur_dump_init

    ldr  x0, [x19, #32]                      // argv[3] = width
    bl   ui_parse_uint
    adrp x1, min_win_w
    ldr  w1, [x1, :lo12:min_win_w]
    cmp  w0, w1
    b.lt 1f
    adrp x1, max_win_w
    ldr  w1, [x1, :lo12:max_win_w]
    cmp  w0, w1
    b.gt 1f
    adrp x1, win_w
    str  w0, [x1, :lo12:win_w]
1:
    ldr  x0, [x19, #40]                      // argv[4] = height
    bl   ui_parse_uint
    adrp x1, min_win_h
    ldr  w1, [x1, :lo12:min_win_h]
    cmp  w0, w1
    b.lt .ur_dump_init
    adrp x1, max_win_h
    ldr  w1, [x1, :lo12:max_win_h]
    cmp  w0, w1
    b.gt .ur_dump_init
    adrp x1, win_h
    str  w0, [x1, :lo12:win_h]

.ur_dump_init:
    bl   ui_call_on_init
    bl   ui_call_on_render

    // openat(AT_FDCWD, argv[2], O_WRONLY|O_CREAT|O_TRUNC, 0666)
    mov  x0, #AT_FDCWD
    ldr  x1, [x19, #24]                      // argv[2]
    ldr  x2, =0x241
    ldr  x3, =0666
    mov  x8, #SYS_OPENAT
    svc  #0
    cmp  x0, #0
    b.lt .ur_exit_fail
    mov  x20, x0                             // x20 = fd

    // Write "P6\n<w> <h>\n255\n"
    sub  sp, sp, #64
    mov  x0, sp
    mov  w1, #'P'
    strb w1, [x0], #1
    mov  w1, #'6'
    strb w1, [x0], #1
    mov  w1, #'\n'
    strb w1, [x0], #1

    adrp x2, win_w
    ldr  w1, [x2, :lo12:win_w]
    bl   ui_append_uint
    mov  w1, #' '
    strb w1, [x0], #1
    adrp x2, win_h
    ldr  w1, [x2, :lo12:win_h]
    bl   ui_append_uint
    mov  w1, #'\n'
    strb w1, [x0], #1
    mov  w1, #'2'
    strb w1, [x0], #1
    mov  w1, #'5'
    strb w1, [x0], #1
    mov  w1, #'5'
    strb w1, [x0], #1
    mov  w1, #'\n'
    strb w1, [x0], #1

    mov  x1, sp
    sub  x2, x0, x1
    mov  x0, x20
    mov  x8, #SYS_WRITE
    svc  #0
    add  sp, sp, #64

    // Convert 32-bit 0x00RRGGBB pixels to packed RGB24 in 4KB stack chunks
    sub  sp, sp, #4096
    adrp x1, win_w
    ldr  w1, [x1, :lo12:win_w]
    adrp x2, win_h
    ldr  w2, [x2, :lo12:win_h]
    mul  w21, w1, w2                         // total pixels
    adrp x2, fb_ptr
    ldr  x22, [x2, :lo12:fb_ptr]

.ur_ppm_loop:
    cmp  w21, #0
    b.le .ur_ppm_done
    mov  x0, sp
    mov  w23, #0                             // bytes in chunk
.ur_ppm_px:
    cmp  w21, #0
    b.le .ur_ppm_flush
    cmp  w23, #4092
    b.ge .ur_ppm_flush
    ldr  w1, [x22], #4
    lsr  w2, w1, #16
    strb w2, [x0], #1                        // R
    lsr  w2, w1, #8
    strb w2, [x0], #1                        // G
    strb w1, [x0], #1                        // B
    add  w23, w23, #3
    sub  w21, w21, #1
    b    .ur_ppm_px

.ur_ppm_flush:
    mov  x0, x20
    mov  x1, sp
    uxtw x2, w23
    mov  x8, #SYS_WRITE
    svc  #0
    b    .ur_ppm_loop

.ur_ppm_done:
    add  sp, sp, #4096
    mov  x0, x20
    mov  x8, #SYS_CLOSE
    svc  #0
    b    ui_quit

.ur_interactive:
    bl   ui_call_on_init

    adrp x0, ui_force_x11
    ldr  w0, [x0, :lo12:ui_force_x11]
    cbnz w0, .ur_try_x11

    bl   wl_try_connect
    cbz  x0, .ur_try_x11

    bl   wl_init
    cbnz x0, .ur_loop

    adrp x0, sock_fd
    ldr  x0, [x0, :lo12:sock_fd]
    mov  x8, #SYS_CLOSE
    svc  #0
    adrp x0, ui_is_wayland
    str  wzr, [x0, :lo12:ui_is_wayland]

.ur_try_x11:
    bl   x11_load_cookie

    mov  x0, #1                              // AF_UNIX
    mov  x1, #1                              // SOCK_STREAM
    mov  x2, #0
    mov  x8, #SYS_SOCKET
    svc  #0
    cmp  x0, #0
    b.lt .ur_exit_fail
    adrp x1, sock_fd
    str  x0, [x1, :lo12:sock_fd]
    mov  x19, x0

    adrp x0, sock_addr
    add  x0, x0, :lo12:sock_addr
    mov  w1, #1
    strh w1, [x0]
    add  x0, x0, #2
    adrp x1, str_x0_path
    add  x1, x1, :lo12:str_x0_path
    mov  w2, #18
1:  ldrb w3, [x1], #1
    strb w3, [x0], #1
    subs w2, w2, #1
    b.ne 1b

    mov  x0, x19
    adrp x1, sock_addr
    add  x1, x1, :lo12:sock_addr
    mov  x2, #110
    mov  x8, #SYS_CONNECT
    svc  #0
    cmp  x0, #0
    b.lt .ur_exit_fail

    bl   x11_handshake
    cbz  x0, .ur_exit_fail

    bl   x11_init_window

.ur_loop:
    adrp x0, ui_dirty
    ldr  w0, [x0, :lo12:ui_dirty]
    cbz  w0, .ur_wait_event

    bl   ui_call_on_render
    adrp x0, ui_is_wayland
    ldr  w0, [x0, :lo12:ui_is_wayland]
    cbnz w0, .ur_wl_blit
    bl   x11_blit_fb
    b    .ur_blit_done
.ur_wl_blit:
    bl   wl_blit_fb
.ur_blit_done:
    adrp x0, ui_dirty
    str  wzr, [x0, :lo12:ui_dirty]

.ur_wait_event:
    adrp x0, sock_fd
    ldr  x1, [x0, :lo12:sock_fd]
    adrp x0, poll_pfd
    add  x0, x0, :lo12:poll_pfd
    str  w1, [x0]
    mov  x1, #1
    adrp x2, poll_timespec
    add  x2, x2, :lo12:poll_timespec
    mov  x3, #0
    mov  x4, #8
    mov  x8, #SYS_PPOLL
    svc  #0
    cmp  x0, #0
    b.lt ui_quit
    b.eq .ur_loop

    adrp x0, ui_is_wayland
    ldr  w0, [x0, :lo12:ui_is_wayland]
    cbnz w0, .ur_read_wl

    adrp x0, sock_fd
    ldr  x0, [x0, :lo12:sock_fd]
    adrp x1, ev_packet
    add  x1, x1, :lo12:ev_packet
    mov  x2, #32
    mov  x8, #SYS_READ
    svc  #0
    cmp  x0, #32
    b.ne ui_quit

    bl   handle_x11_event
    b    .ur_loop

.ur_read_wl:
    bl   wl_recv_and_dispatch
    cbz  x0, ui_quit
    b    .ur_loop

// ------------------------------------------------------------------------------
// Linux Process & Window Backend Dispatch Helpers
// ------------------------------------------------------------------------------
ui_quit:
    mov  x0, #0
    mov  x8, #SYS_EXIT
    svc  #0

.ur_exit_fail:
    mov  x0, #1
    mov  x8, #SYS_EXIT
    svc  #0

ui_start_drag:
    adrp x8, ui_is_wayland
    ldr  w8, [x8, :lo12:ui_is_wayland]
    cbnz w8, wl_start_drag
    b    x11_start_drag

ui_start_resize:
    adrp x8, ui_is_wayland
    ldr  w8, [x8, :lo12:ui_is_wayland]
    cbnz w8, wl_start_resize
    b    x11_start_resize

// ------------------------------------------------------------------------------
// ui_handle_edge_cursor:
// Updates Wayland/X11 cursor shape when pointer (w0 = x, w1 = y) nears edges.
// ------------------------------------------------------------------------------
ui_handle_edge_cursor:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    str  x19, [sp, #16]

    bl   ui_compute_edge_cursor
    mov  w19, w0

    adrp x4, active_cursor
    ldr  w5, [x4, :lo12:active_cursor]
    cmp  w5, w19
    b.eq .hec_done
    str  w19, [x4, :lo12:active_cursor]

    adrp x4, ui_is_wayland
    ldr  w4, [x4, :lo12:ui_is_wayland]
    cbnz w4, .hec_wl

    mov  w0, #0
    cmp  w19, #1; b.ne 1f; adrp x4, cur_left_right; ldr w0, [x4, :lo12:cur_left_right]; b .hec_x11
1:  cmp  w19, #2; b.ne 1f; adrp x4, cur_top_bottom; ldr w0, [x4, :lo12:cur_top_bottom]; b .hec_x11
1:  cmp  w19, #3; b.ne 1f; adrp x4, cur_top_left;   ldr w0, [x4, :lo12:cur_top_left];   b .hec_x11
1:  cmp  w19, #4; b.ne 1f; adrp x4, cur_top_right;  ldr w0, [x4, :lo12:cur_top_right];  b .hec_x11
1:  cmp  w19, #5; b.ne 1f; adrp x4, cur_bot_left;   ldr w0, [x4, :lo12:cur_bot_left];   b .hec_x11
1:  cmp  w19, #6; b.ne .hec_x11; adrp x4, cur_bot_right; ldr w0, [x4, :lo12:cur_bot_right]
.hec_x11:
    bl   x11_set_cursor
    b    .hec_done

.hec_wl:
    mov  w0, w19
    bl   wl_set_cursor_kind

.hec_done:
    ldr  x19, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

// ------------------------------------------------------------------------------
// ui_find_env(x0=prefix_ptr, w1=prefix_len) -> x0=value_ptr or 0
// ------------------------------------------------------------------------------
ui_find_env:
    adrp x2, ui_initial_rsp
    ldr  x2, [x2, :lo12:ui_initial_rsp]
    cbz  x2, .ufe_none
    ldr  x3, [x2]                          // argc
    add  x4, x2, #16
    add  x4, x4, x3, lsl #3                  // envp
.ufe_loop:
    ldr  x5, [x4], #8
    cbz  x5, .ufe_none
    mov  w6, #0
.ufe_cmp:
    cmp  w6, w1
    b.ge .ufe_found
    ldrb w7, [x5, x6]
    ldrb w9, [x0, x6]
    cmp  w7, w9
    b.ne .ufe_loop
    add  w6, w6, #1
    b    .ufe_cmp
.ufe_found:
    uxtw x1, w1
    add  x0, x5, x1
    ret
.ufe_none:
    mov  x0, #0
    ret
