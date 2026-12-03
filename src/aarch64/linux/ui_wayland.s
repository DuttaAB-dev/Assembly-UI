// ==============================================================================
// assembly-ui: Direct Wayland Wire Protocol Driver (src/aarch64/ui_wayland.s)
// Pure ARMv8 (AArch64) GNU Assembly (zero libwayland-client, direct syscalls)
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/aarch64/linux/linux_defs.inc"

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
    .byte 5, 1, 9, 8, 10, 2, 6, 4

.align 2
wl_cursor_shape_map:
    .word 1, 26, 27, 21, 20, 24, 23

.section .data
.align 3

wl_next_id:      .word 2
wl_comp_id:      .word 0
wl_shm_id:       .word 0
wl_xdg_id:       .word 0
wl_seat_id:      .word 0
wl_cur_mgr_id:   .word 0

wl_reg_comp_name:.word 0
wl_reg_comp_ver: .word 0
wl_reg_shm_name: .word 0
wl_reg_shm_ver:  .word 0
wl_reg_xdg_name: .word 0
wl_reg_xdg_ver:  .word 0
wl_reg_seat_name:.word 0
wl_reg_seat_ver: .word 0
wl_reg_cur_name: .word 0
wl_reg_cur_ver:  .word 0

wl_surf_id:      .word 0
wl_xdg_surf_id:  .word 0
wl_toplevel_id:  .word 0
wl_pointer_id:   .word 0
wl_keyboard_id:  .word 0
wl_cur_dev_id:   .word 0
wl_pool_id:      .word 0
wl_sync_id:      .word 0
wl_sync_done:    .word 0
wl_configured:   .word 0
wl_pending_w:    .word 0
wl_pending_h:    .word 0
wl_is_fullmax:   .word 0
wl_ptr_serial:   .word 0
wl_btn_serial:   .word 0
wl_shift_down:   .word 0
wl_cur_slot:     .word 0
wl_rx_len:       .word 0

.align 3
wl_shm_ptr:      .quad 0
wl_buf_ids:      .word 0, 0
wl_buf_w:        .word 0, 0
wl_buf_h:        .word 0, 0

.section .bss
.align 4
wl_rx_buf:       .skip 16384

.section .text

wl_alloc_id:
    adrp x1, wl_next_id
    ldr  w0, [x1, :lo12:wl_next_id]
    add  w2, w0, #1
    str  w2, [x1, :lo12:wl_next_id]
    ret

// wl_send_str_req(w0=obj_id, w1=opcode, x2=str_ptr)
wl_send_str_req:
    stp  x29, x30, [sp, #-192]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  w19, w0
    mov  w20, w1
    mov  x21, x2

    mov  x0, x21
    bl   ui_strlen
    cmp  w0, #110
    b.le 1f
    mov  w0, #110
1:  add  w22, w0, #1                         // str_len including NUL
    add  w3, w22, #3
    and  w3, w3, #-4                         // padded_len

    // Zero payload buffer at sp+48 (144 bytes)
    add  x4, sp, #48
    mov  w5, #36
1:  str  wzr, [x4], #4
    subs w5, w5, #1
    b.ne 1b

    add  x4, sp, #48
    add  w5, w3, #12                         // total_size
    str  w19, [x4, #0]
    orr  w6, w20, w5, lsl #16
    str  w6, [x4, #4]
    str  w22, [x4, #8]

    add  x6, x4, #12
    sub  w7, w22, #1
1:  cbz  w7, 2f
    ldrb w8, [x21], #1
    strb w8, [x6], #1
    sub  w7, w7, #1
    b    1b
2:
    adrp x0, sock_fd
    ldr  x0, [x0, :lo12:sock_fd]
    mov  x1, x4
    uxtw x2, w5
    mov  x8, #SYS_WRITE
    svc  #0

    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #192
    ret

// wl_send_fd_msg(x0=buf, w1=len, w2=fd)
wl_send_fd_msg:
    stp  x29, x30, [sp, #-128]!
    mov  x29, sp

    add  x3, sp, #16
    // iovec at sp+16 (16 bytes)
    str  x0, [x3, #0]
    uxtw x4, w1
    str  x4, [x3, #8]

    // cmsghdr at sp+32 (24 bytes)
    mov  x4, #20
    str  x4, [x3, #16]                       // cmsg_len = 20
    mov  w4, #1
    str  w4, [x3, #24]                       // SOL_SOCKET
    str  w4, [x3, #28]                       // SCM_RIGHTS
    str  w2, [x3, #32]                       // fd
    str  wzr, [x3, #36]

    // msghdr at sp+64 (56 bytes)
    add  x4, sp, #64
    str  xzr, [x4, #0]                       // msg_name
    str  xzr, [x4, #8]                       // msg_namelen + pad
    str  x3, [x4, #16]                       // msg_iov
    mov  x5, #1
    str  x5, [x4, #24]                       // msg_iovlen
    add  x5, sp, #32
    str  x5, [x4, #32]                       // msg_control
    mov  x5, #20
    str  x5, [x4, #40]                       // msg_controllen
    str  xzr, [x4, #48]                      // msg_flags + pad

    adrp x0, sock_fd
    ldr  x0, [x0, :lo12:sock_fd]
    mov  x1, x4
    mov  x2, #0
    mov  x8, #SYS_SENDMSG
    svc  #0

    ldp  x29, x30, [sp], #128
    ret

// wl_try_connect() -> x0=1 on success, 0 on failure
wl_try_connect:
    stp  x29, x30, [sp, #-32]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]

    adrp x0, str_wl_disp_env
    add  x0, x0, :lo12:str_wl_disp_env
    mov  w1, #16
    bl   ui_find_env
    cbz  x0, .wtc_fail
    ldrb w1, [x0]
    cbz  w1, .wtc_fail
    mov  x19, x0                             // WAYLAND_DISPLAY

    adrp x0, sock_addr
    add  x0, x0, :lo12:sock_addr
    mov  w1, #32
1:  str  wzr, [x0], #4
    subs w1, w1, #1
    b.ne 1b

    adrp x20, sock_addr
    add  x20, x20, :lo12:sock_addr
    mov  w1, #1
    strh w1, [x20]
    add  x20, x20, #2

    ldrb w1, [x19]
    cmp  w1, #'/'
    b.eq .wtc_copy_disp

    adrp x0, str_xdg_run_env
    add  x0, x0, :lo12:str_xdg_run_env
    mov  w1, #16
    bl   ui_find_env
    cbz  x0, .wtc_fail
    ldrb w1, [x0]
    cbz  w1, .wtc_fail

    mov  w2, #0
.wtc_cp_xdg:
    ldrb w3, [x0], #1
    cbz  w3, .wtc_slash
    cmp  w2, #100
    b.ge .wtc_fail
    strb w3, [x20], #1
    add  w2, w2, #1
    b    .wtc_cp_xdg

.wtc_slash:
    mov  w3, #'/'
    strb w3, [x20], #1

.wtc_copy_disp:
    mov  w2, #0
.wtc_cp_d:
    ldrb w3, [x19], #1
    cbz  w3, .wtc_path_done
    cmp  w2, #90
    b.ge .wtc_fail
    strb w3, [x20], #1
    add  w2, w2, #1
    b    .wtc_cp_d

.wtc_path_done:
    strb wzr, [x20]

    mov  x0, #1                              // AF_UNIX
    mov  x1, #1                              // SOCK_STREAM
    mov  x2, #0
    mov  x8, #SYS_SOCKET
    svc  #0
    cmp  x0, #0
    b.lt .wtc_fail
    adrp x1, sock_fd
    str  x0, [x1, :lo12:sock_fd]
    mov  x19, x0

    mov  x0, x19
    adrp x1, sock_addr
    add  x1, x1, :lo12:sock_addr
    mov  x2, #110
    mov  x8, #SYS_CONNECT
    svc  #0
    cmp  x0, #0
    b.lt .wtc_close_fail

    mov  w0, #1
    adrp x1, ui_is_wayland
    str  w0, [x1, :lo12:ui_is_wayland]
    mov  x0, #1
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

.wtc_close_fail:
    mov  x0, x19
    mov  x8, #SYS_CLOSE
    svc  #0
.wtc_fail:
    mov  x0, #0
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #32
    ret

// wl_bind_global(w0=name, x1=iface_str, w2=version) -> w0=new_id
wl_bind_global:
    stp  x29, x30, [sp, #-144]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  w19, w0                             // name
    mov  x20, x1                             // iface_str
    mov  w21, w2                             // version

    mov  x0, x20
    bl   ui_strlen
    add  w22, w0, #1                         // str_len
    add  w3, w22, #3
    and  w3, w3, #-4                         // padded_len

    add  x4, sp, #48
    mov  w5, #24
1:  str  wzr, [x4], #4
    subs w5, w5, #1
    b.ne 1b

    add  x4, sp, #48
    add  w5, w3, #24                         // total_size
    mov  w6, #2                              // wl_registry
    str  w6, [x4, #0]
    lsl  w6, w5, #16
    str  w6, [x4, #4]
    str  w19, [x4, #8]
    str  w22, [x4, #12]

    add  x6, x4, #16
    mov  w7, w22
    mov  x8, x20
1:  cbz  w7, 2f
    ldrb w9, [x8], #1
    strb w9, [x6], #1
    sub  w7, w7, #1
    b    1b
2:
    str  w3, [sp, #40]                       // save padded_len across call
    str  w5, [sp, #44]                       // save total_size
    bl   wl_alloc_id
    mov  w19, w0                             // new_id
    ldr  w3, [sp, #40]
    ldr  w5, [sp, #44]

    add  x4, sp, #48
    add  x6, x4, w3, uxtw
    str  w21, [x6, #16]
    str  w19, [x6, #20]

    adrp x0, sock_fd
    ldr  x0, [x0, :lo12:sock_fd]
    mov  x1, x4
    uxtw x2, w5
    mov  x8, #SYS_WRITE
    svc  #0

    mov  w0, w19
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #144
    ret

// wl_init() -> x0=1 on success, 0 on failure
wl_init:
    stp  x29, x30, [sp, #-128]!
    mov  x29, sp
    str  x19, [sp, #16]

    mov  w0, #4
    adrp x1, wl_next_id; str w0, [x1, :lo12:wl_next_id]
    mov  w0, #3
    adrp x1, wl_sync_id; str w0, [x1, :lo12:wl_sync_id]
    adrp x1, wl_sync_done;  str wzr, [x1, :lo12:wl_sync_done]
    adrp x1, wl_configured; str wzr, [x1, :lo12:wl_configured]
    adrp x1, wl_rx_len;     str wzr, [x1, :lo12:wl_rx_len]

    add  x4, sp, #32
    mov  w0, #1;  str w0, [x4, #0]
    ldr  w0, =0x000C0001; str w0, [x4, #4]
    mov  w0, #2;  str w0, [x4, #8]
    mov  w0, #1;  str w0, [x4, #12]
    ldr  w0, =0x000C0000; str w0, [x4, #16]
    mov  w0, #3;  str w0, [x4, #20]

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4
    mov  x2, #24
    mov  x8, #SYS_WRITE
    svc  #0

.wi_wait_sync:
    bl   wl_recv_and_dispatch
    cbz  x0, .wi_fail
    adrp x1, wl_sync_done
    ldr  w1, [x1, :lo12:wl_sync_done]
    cbz  w1, .wi_wait_sync

    adrp x1, wl_reg_comp_name; ldr w0, [x1, :lo12:wl_reg_comp_name]; cbz w0, .wi_fail
    adrp x1, wl_reg_shm_name;  ldr w0, [x1, :lo12:wl_reg_shm_name];  cbz w0, .wi_fail
    adrp x1, wl_reg_xdg_name;  ldr w0, [x1, :lo12:wl_reg_xdg_name];  cbz w0, .wi_fail

    adrp x1, wl_reg_comp_name; ldr w0, [x1, :lo12:wl_reg_comp_name]
    adrp x1, str_wl_comp; add x1, x1, :lo12:str_wl_comp
    adrp x2, wl_reg_comp_ver; ldr w2, [x2, :lo12:wl_reg_comp_ver]
    cmp  w2, #4; b.le 1f; mov w2, #4
1:  bl   wl_bind_global
    adrp x1, wl_comp_id; str w0, [x1, :lo12:wl_comp_id]

    adrp x1, wl_reg_shm_name; ldr w0, [x1, :lo12:wl_reg_shm_name]
    adrp x1, str_wl_shm; add x1, x1, :lo12:str_wl_shm
    mov  w2, #1
    bl   wl_bind_global
    adrp x1, wl_shm_id; str w0, [x1, :lo12:wl_shm_id]

    adrp x1, wl_reg_xdg_name; ldr w0, [x1, :lo12:wl_reg_xdg_name]
    adrp x1, str_wl_xdg; add x1, x1, :lo12:str_wl_xdg
    adrp x2, wl_reg_xdg_ver; ldr w2, [x2, :lo12:wl_reg_xdg_ver]
    cmp  w2, #2; b.le 1f; mov w2, #2
1:  bl   wl_bind_global
    adrp x1, wl_xdg_id; str w0, [x1, :lo12:wl_xdg_id]

    adrp x1, wl_reg_seat_name; ldr w0, [x1, :lo12:wl_reg_seat_name]
    cbz  w0, .wi_chk_cur
    adrp x1, str_wl_seat; add x1, x1, :lo12:str_wl_seat
    adrp x2, wl_reg_seat_ver; ldr w2, [x2, :lo12:wl_reg_seat_ver]
    cmp  w2, #5; b.le 1f; mov w2, #5
1:  bl   wl_bind_global
    adrp x1, wl_seat_id; str w0, [x1, :lo12:wl_seat_id]

.wi_chk_cur:
    adrp x1, wl_reg_cur_name; ldr w0, [x1, :lo12:wl_reg_cur_name]
    cbz  w0, .wi_create_surf
    adrp x1, str_wl_cur_mgr; add x1, x1, :lo12:str_wl_cur_mgr
    mov  w2, #1
    bl   wl_bind_global
    adrp x1, wl_cur_mgr_id; str w0, [x1, :lo12:wl_cur_mgr_id]

.wi_create_surf:
    bl   wl_alloc_id
    adrp x1, wl_surf_id; str w0, [x1, :lo12:wl_surf_id]
    add  x4, sp, #32
    adrp x2, wl_comp_id; ldr w2, [x2, :lo12:wl_comp_id]
    str  w2, [x4, #0]
    ldr  w2, =0x000C0000; str w2, [x4, #4]
    str  w0, [x4, #8]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0

    bl   wl_alloc_id
    adrp x1, wl_xdg_surf_id; str w0, [x1, :lo12:wl_xdg_surf_id]
    add  x4, sp, #32
    adrp x2, wl_xdg_id; ldr w2, [x2, :lo12:wl_xdg_id]
    str  w2, [x4, #0]
    ldr  w2, =0x00100002; str w2, [x4, #4]
    str  w0, [x4, #8]
    adrp x2, wl_surf_id; ldr w2, [x2, :lo12:wl_surf_id]
    str  w2, [x4, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #16; mov x8, #SYS_WRITE; svc #0

    bl   wl_alloc_id
    adrp x1, wl_toplevel_id; str w0, [x1, :lo12:wl_toplevel_id]
    add  x4, sp, #32
    adrp x2, wl_xdg_surf_id; ldr w2, [x2, :lo12:wl_xdg_surf_id]
    str  w2, [x4, #0]
    ldr  w2, =0x000C0001; str w2, [x4, #4]
    str  w0, [x4, #8]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0

    adrp x0, wl_toplevel_id; ldr w0, [x0, :lo12:wl_toplevel_id]
    mov  w1, #2
    adrp x2, ui_title_ptr; ldr x2, [x2, :lo12:ui_title_ptr]
    bl   wl_send_str_req

    adrp x0, wl_toplevel_id; ldr w0, [x0, :lo12:wl_toplevel_id]
    mov  w1, #3
    adrp x2, ui_app_id_ptr; ldr x2, [x2, :lo12:ui_app_id_ptr]
    bl   wl_send_str_req

    add  x4, sp, #32
    adrp x0, wl_toplevel_id; ldr w0, [x0, :lo12:wl_toplevel_id]
    str  w0, [x4, #0]
    ldr  w0, =0x00100008; str w0, [x4, #4]
    adrp x0, min_win_w; ldr w0, [x0, :lo12:min_win_w]; str w0, [x4, #8]
    adrp x0, min_win_h; ldr w0, [x0, :lo12:min_win_h]; str w0, [x4, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #16; mov x8, #SYS_WRITE; svc #0

    add  x4, sp, #32
    adrp x0, wl_toplevel_id; ldr w0, [x0, :lo12:wl_toplevel_id]
    str  w0, [x4, #0]
    ldr  w0, =0x00100007; str w0, [x4, #4]
    adrp x0, max_win_w; ldr w0, [x0, :lo12:max_win_w]; str w0, [x4, #8]
    adrp x0, max_win_h; ldr w0, [x0, :lo12:max_win_h]; str w0, [x4, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #16; mov x8, #SYS_WRITE; svc #0

    add  x4, sp, #32
    adrp x0, wl_surf_id; ldr w0, [x0, :lo12:wl_surf_id]
    str  w0, [x4, #0]
    ldr  w0, =0x00080006; str w0, [x4, #4]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #8; mov x8, #SYS_WRITE; svc #0

.wi_wait_cfg:
    bl   wl_recv_and_dispatch
    cbz  x0, .wi_fail
    adrp x1, wl_configured
    ldr  w1, [x1, :lo12:wl_configured]
    cbz  w1, .wi_wait_cfg

    adrp x0, str_wl_shm_name
    add  x0, x0, :lo12:str_wl_shm_name
    mov  x1, #1
    mov  x8, #SYS_MEMFD_CREATE
    svc  #0
    cmp  x0, #0
    b.lt .wi_fail
    mov  w19, w0

    mov  w0, w19
    ldr  x1, =(2 * UI_MAX_FB_SIZE)
    mov  x8, #SYS_FTRUNCATE
    svc  #0
    cmp  x0, #0
    b.lt .wi_close_shm_fail

    mov  x0, #0
    ldr  x1, =(2 * UI_MAX_FB_SIZE)
    mov  x2, #3
    mov  x3, #1
    sxtw x4, w19
    mov  x5, #0
    mov  x8, #SYS_MMAP
    svc  #0
    cmp  x0, #0
    b.lt .wi_close_shm_fail
    adrp x1, wl_shm_ptr
    str  x0, [x1, :lo12:wl_shm_ptr]

    bl   wl_alloc_id
    adrp x1, wl_pool_id; str w0, [x1, :lo12:wl_pool_id]
    add  x4, sp, #32
    adrp x2, wl_shm_id; ldr w2, [x2, :lo12:wl_shm_id]
    str  w2, [x4, #0]
    ldr  w2, =0x00100000; str w2, [x4, #4]
    str  w0, [x4, #8]
    ldr  w2, =(2 * UI_MAX_FB_SIZE)
    str  w2, [x4, #12]
    mov  x0, x4
    mov  w1, #16
    mov  w2, w19
    bl   wl_send_fd_msg

    mov  w0, w19
    mov  x8, #SYS_CLOSE
    svc  #0

    mov  x0, #1
    ldr  x19, [sp, #16]
    ldp  x29, x30, [sp], #128
    ret

.wi_close_shm_fail:
    mov  w0, w19
    mov  x8, #SYS_CLOSE
    svc  #0
.wi_fail:
    mov  x0, #0
    ldr  x19, [sp, #16]
    ldp  x29, x30, [sp], #128
    ret

// wl_recv_and_dispatch() -> x0=1 on success, 0 on EOF/error
wl_recv_and_dispatch:
    stp  x29, x30, [sp, #-224]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    // iov at sp+48, cmsg buf at sp+64 (96 bytes), msghdr at sp+160 (56 bytes)
    adrp x0, wl_rx_len
    ldr  w0, [x0, :lo12:wl_rx_len]
    mov  w1, #16384
    sub  w1, w1, w0
    cmp  w1, #0
    b.le .wrd_dispatch

    adrp x2, wl_rx_buf
    add  x2, x2, :lo12:wl_rx_buf
    add  x2, x2, w0, uxtw
    str  x2, [sp, #48]
    uxtw x1, w1
    str  x1, [sp, #56]

    add  x3, sp, #160
    str  xzr, [x3, #0]
    str  xzr, [x3, #8]
    add  x4, sp, #48
    str  x4, [x3, #16]
    mov  x4, #1
    str  x4, [x3, #24]
    add  x4, sp, #64
    str  x4, [x3, #32]
    mov  x4, #96
    str  x4, [x3, #40]
    str  xzr, [x3, #48]

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x3
    mov  x2, #0
    mov  x8, #SYS_RECVMSG
    svc  #0
    cmp  x0, #0
    b.le .wrd_eof

    adrp x1, wl_rx_len
    ldr  w2, [x1, :lo12:wl_rx_len]
    add  w2, w2, w0
    str  w2, [x1, :lo12:wl_rx_len]

    // Close any incoming SCM_RIGHTS fds
    ldr  x19, [sp, #200]                     // msg_controllen (sp+160+40)
    mov  x20, #0                             // offset
.wrd_cmsg_loop:
    add  x0, x20, #16
    cmp  x0, x19
    b.gt .wrd_dispatch
    add  x21, sp, #64
    add  x21, x21, x20
    ldr  x22, [x21, #0]                      // cmsg_len
    cmp  x22, #16
    b.lt .wrd_dispatch
    ldr  w0, [x21, #8]
    cmp  w0, #1
    b.ne .wrd_cmsg_next
    ldr  w0, [x21, #12]
    cmp  w0, #1
    b.ne .wrd_cmsg_next

    mov  x4, #16
.wrd_fd_loop:
    add  x5, x4, #4
    cmp  x5, x22
    b.gt .wrd_cmsg_next
    ldr  w0, [x21, x4]
    str  x4, [sp, #40]                       // scratch save
    mov  x8, #SYS_CLOSE
    svc  #0
    ldr  x4, [sp, #40]
    add  x4, x4, #4
    b    .wrd_fd_loop

.wrd_cmsg_next:
    add  x22, x22, #7
    and  x22, x22, #-8
    add  x20, x20, x22
    b    .wrd_cmsg_loop

.wrd_dispatch:
    mov  w19, #0                             // offset
.wrd_msg_loop:
    add  w0, w19, #8
    adrp x1, wl_rx_len
    ldr  w1, [x1, :lo12:wl_rx_len]
    cmp  w0, w1
    b.gt .wrd_shift

    adrp x2, wl_rx_buf
    add  x2, x2, :lo12:wl_rx_buf
    add  x2, x2, w19, uxtw
    ldr  w0, [x2, #0]                        // obj_id
    ldr  w3, [x2, #4]
    and  w1, w3, #0xFFFF                     // opcode
    lsr  w20, w3, #16                        // msg_len
    cmp  w20, #8
    b.lt .wrd_shift
    add  w4, w19, w20
    adrp x5, wl_rx_len
    ldr  w5, [x5, :lo12:wl_rx_len]
    cmp  w4, w5
    b.gt .wrd_shift

    bl   wl_dispatch_msg
    add  w19, w19, w20
    b    .wrd_msg_loop

.wrd_shift:
    adrp x0, wl_rx_len
    ldr  w1, [x0, :lo12:wl_rx_len]
    sub  w1, w1, w19
    str  w1, [x0, :lo12:wl_rx_len]
    cmp  w1, #0
    b.le .wrd_ok
    cbz  w19, .wrd_ok
    adrp x2, wl_rx_buf
    add  x2, x2, :lo12:wl_rx_buf
    add  x3, x2, w19, uxtw
1:  ldrb w4, [x3], #1
    strb w4, [x2], #1
    subs w1, w1, #1
    b.ne 1b

.wrd_ok:
    mov  x0, #1
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #224
    ret

.wrd_eof:
    mov  x0, #0
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #224
    ret

// wl_dispatch_msg(w0=obj_id, w1=opcode, x2=msg_ptr)
wl_dispatch_msg:
    stp  x29, x30, [sp, #-96]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  w19, w0                             // obj_id
    mov  w20, w1                             // opcode
    mov  x21, x2                             // msg_ptr

    cmp  w19, #1
    b.ne .wd_chk_reg
    cbnz w20, .wd_done
    mov  x0, #1
    mov  x8, #SYS_EXIT
    svc  #0

.wd_chk_reg:
    cmp  w19, #2
    b.ne .wd_chk_sync
    cbnz w20, .wd_done

    ldr  w3, [x21, #8]                       // name
    ldr  w4, [x21, #12]                      // str_len
    add  w4, w4, #3
    and  w4, w4, #-4
    add  x5, x21, #16
    ldr  w4, [x5, w4, uxtw]                  // version
    str  w3, [sp, #48]
    str  w4, [sp, #52]
    mov  x22, x5                             // iface ptr

    mov x0, x22; adrp x1, str_wl_comp;    add x1, x1, :lo12:str_wl_comp;    bl ui_streq; cbnz w0, .wd_got_comp
    mov x0, x22; adrp x1, str_wl_shm;     add x1, x1, :lo12:str_wl_shm;     bl ui_streq; cbnz w0, .wd_got_shm
    mov x0, x22; adrp x1, str_wl_xdg;     add x1, x1, :lo12:str_wl_xdg;     bl ui_streq; cbnz w0, .wd_got_xdg
    mov x0, x22; adrp x1, str_wl_seat;    add x1, x1, :lo12:str_wl_seat;    bl ui_streq; cbnz w0, .wd_got_seat
    mov x0, x22; adrp x1, str_wl_cur_mgr; add x1, x1, :lo12:str_wl_cur_mgr; bl ui_streq; cbnz w0, .wd_got_cur
    b   .wd_done

.wd_got_comp:
    ldr w0, [sp, #48]; adrp x1, wl_reg_comp_name; str w0, [x1, :lo12:wl_reg_comp_name]
    ldr w0, [sp, #52]; adrp x1, wl_reg_comp_ver;  str w0, [x1, :lo12:wl_reg_comp_ver]
    b   .wd_done
.wd_got_shm:
    ldr w0, [sp, #48]; adrp x1, wl_reg_shm_name;  str w0, [x1, :lo12:wl_reg_shm_name]
    ldr w0, [sp, #52]; adrp x1, wl_reg_shm_ver;   str w0, [x1, :lo12:wl_reg_shm_ver]
    b   .wd_done
.wd_got_xdg:
    ldr w0, [sp, #48]; adrp x1, wl_reg_xdg_name;  str w0, [x1, :lo12:wl_reg_xdg_name]
    ldr w0, [sp, #52]; adrp x1, wl_reg_xdg_ver;   str w0, [x1, :lo12:wl_reg_xdg_ver]
    b   .wd_done
.wd_got_seat:
    ldr w0, [sp, #48]; adrp x1, wl_reg_seat_name; str w0, [x1, :lo12:wl_reg_seat_name]
    ldr w0, [sp, #52]; adrp x1, wl_reg_seat_ver;  str w0, [x1, :lo12:wl_reg_seat_ver]
    b   .wd_done
.wd_got_cur:
    ldr w0, [sp, #48]; adrp x1, wl_reg_cur_name;  str w0, [x1, :lo12:wl_reg_cur_name]
    ldr w0, [sp, #52]; adrp x1, wl_reg_cur_ver;   str w0, [x1, :lo12:wl_reg_cur_ver]
    b   .wd_done

.wd_chk_sync:
    adrp x0, wl_sync_id; ldr w0, [x0, :lo12:wl_sync_id]
    cmp  w19, w0
    b.ne .wd_chk_xdg
    cbnz w20, .wd_done
    mov  w0, #1
    adrp x1, wl_sync_done; str w0, [x1, :lo12:wl_sync_done]
    b    .wd_done

.wd_chk_xdg:
    adrp x0, wl_xdg_id; ldr w0, [x0, :lo12:wl_xdg_id]
    cmp  w19, w0
    b.ne .wd_chk_xdg_surf
    cbnz w20, .wd_done
    add  x4, sp, #64
    str  w0, [x4, #0]
    ldr  w1, =0x000C0003; str w1, [x4, #4]
    ldr  w1, [x21, #8]; str w1, [x4, #8]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0
    b    .wd_done

.wd_chk_xdg_surf:
    adrp x0, wl_xdg_surf_id; ldr w0, [x0, :lo12:wl_xdg_surf_id]
    cmp  w19, w0
    b.ne .wd_chk_toplevel
    cbnz w20, .wd_done
    ldr  w22, [x21, #8]                      // serial

    adrp x0, wl_pending_w; ldr w0, [x0, :lo12:wl_pending_w]
    adrp x1, wl_pending_h; ldr w1, [x1, :lo12:wl_pending_h]
    cmp  w0, #0; b.le .wxs_ack
    cmp  w1, #0; b.le .wxs_ack

    adrp x2, min_win_w; ldr w2, [x2, :lo12:min_win_w]; cmp w0, w2; csel w0, w2, w0, lt
    adrp x2, max_win_w; ldr w2, [x2, :lo12:max_win_w]; cmp w0, w2; csel w0, w2, w0, gt
    adrp x2, min_win_h; ldr w2, [x2, :lo12:min_win_h]; cmp w1, w2; csel w1, w2, w1, lt
    adrp x2, max_win_h; ldr w2, [x2, :lo12:max_win_h]; cmp w1, w2; csel w1, w2, w1, gt

    adrp x2, win_w; ldr w3, [x2, :lo12:win_w]
    adrp x4, win_h; ldr w5, [x4, :lo12:win_h]
    cmp  w0, w3; b.ne .wxs_size_chg
    cmp  w1, w5; b.eq .wxs_ack
.wxs_size_chg:
    str  w0, [x2, :lo12:win_w]
    str  w1, [x4, :lo12:win_h]
    bl   ui_dispatch_resize

.wxs_ack:
    adrp x0, wl_pending_w; str wzr, [x0, :lo12:wl_pending_w]
    adrp x0, wl_pending_h; str wzr, [x0, :lo12:wl_pending_h]

    add  x4, sp, #64
    adrp x0, wl_xdg_surf_id; ldr w0, [x0, :lo12:wl_xdg_surf_id]
    str  w0, [x4, #0]
    ldr  w1, =0x00180003; str w1, [x4, #4]
    str  wzr, [x4, #8]; str wzr, [x4, #12]
    adrp x1, win_w; ldr w1, [x1, :lo12:win_w]; str w1, [x4, #16]
    adrp x1, win_h; ldr w1, [x1, :lo12:win_h]; str w1, [x4, #20]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #24; mov x8, #SYS_WRITE; svc #0

    add  x4, sp, #64
    adrp x0, wl_xdg_surf_id; ldr w0, [x0, :lo12:wl_xdg_surf_id]
    str  w0, [x4, #0]
    ldr  w1, =0x000C0004; str w1, [x4, #4]
    str  w22, [x4, #8]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0

    mov  w0, #1
    adrp x1, wl_configured; str w0, [x1, :lo12:wl_configured]
    adrp x1, ui_dirty;      str w0, [x1, :lo12:ui_dirty]
    b    .wd_done

.wd_chk_toplevel:
    adrp x0, wl_toplevel_id; ldr w0, [x0, :lo12:wl_toplevel_id]
    cmp  w19, w0
    b.ne .wd_chk_seat
    cmp  w20, #1
    b.eq ui_quit
    cbnz w20, .wd_done

    ldr  w0, [x21, #8];  adrp x1, wl_pending_w; str w0, [x1, :lo12:wl_pending_w]
    ldr  w0, [x21, #12]; adrp x1, wl_pending_h; str w0, [x1, :lo12:wl_pending_h]

    ldr  w0, [x21, #16]
    lsr  w0, w0, #2
    mov  w1, #0
    mov  w2, #0
.wt_st_loop:
    cmp  w2, w0
    b.ge .wt_st_done
    add  x3, x21, #20
    ldr  w4, [x3, w2, uxtw #2]
    cmp  w4, #1; b.eq .wt_st_hit
    cmp  w4, #2; b.eq .wt_st_hit
    add  w2, w2, #1
    b    .wt_st_loop
.wt_st_hit:
    mov  w1, #1
.wt_st_done:
    adrp x3, wl_is_fullmax; ldr w4, [x3, :lo12:wl_is_fullmax]
    cmp  w4, w1
    b.eq .wd_done
    str  w1, [x3, :lo12:wl_is_fullmax]
    mov  w0, #1
    adrp x2, ui_dirty; str w0, [x2, :lo12:ui_dirty]
    b    .wd_done

.wd_chk_seat:
    adrp x0, wl_seat_id; ldr w0, [x0, :lo12:wl_seat_id]
    cmp  w19, w0
    b.ne .wd_chk_ptr
    cbnz w20, .wd_done
    ldr  w22, [x21, #8]

    tst  w22, #1
    b.eq .ws_chk_kbd
    adrp x0, wl_pointer_id; ldr w0, [x0, :lo12:wl_pointer_id]
    cbnz w0, .ws_chk_kbd

    bl   wl_alloc_id
    adrp x1, wl_pointer_id; str w0, [x1, :lo12:wl_pointer_id]
    add  x4, sp, #64
    adrp x1, wl_seat_id; ldr w1, [x1, :lo12:wl_seat_id]
    str  w1, [x4, #0]
    ldr  w1, =0x000C0000; str w1, [x4, #4]
    str  w0, [x4, #8]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0

    adrp x0, wl_cur_mgr_id; ldr w0, [x0, :lo12:wl_cur_mgr_id]
    cbz  w0, .ws_chk_kbd
    bl   wl_alloc_id
    adrp x1, wl_cur_dev_id; str w0, [x1, :lo12:wl_cur_dev_id]
    add  x4, sp, #64
    adrp x1, wl_cur_mgr_id; ldr w1, [x1, :lo12:wl_cur_mgr_id]
    str  w1, [x4, #0]
    ldr  w1, =0x00100001; str w1, [x4, #4]
    str  w0, [x4, #8]
    adrp x1, wl_pointer_id; ldr w1, [x1, :lo12:wl_pointer_id]
    str  w1, [x4, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #16; mov x8, #SYS_WRITE; svc #0

.ws_chk_kbd:
    tst  w22, #2
    b.eq .wd_done
    adrp x0, wl_keyboard_id; ldr w0, [x0, :lo12:wl_keyboard_id]
    cbnz w0, .wd_done

    bl   wl_alloc_id
    adrp x1, wl_keyboard_id; str w0, [x1, :lo12:wl_keyboard_id]
    add  x4, sp, #64
    adrp x1, wl_seat_id; ldr w1, [x1, :lo12:wl_seat_id]
    str  w1, [x4, #0]
    ldr  w1, =0x000C0001; str w1, [x4, #4]
    str  w0, [x4, #8]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0
    b    .wd_done

.wd_chk_ptr:
    adrp x0, wl_pointer_id; ldr w0, [x0, :lo12:wl_pointer_id]
    cmp  w19, w0
    b.ne .wd_chk_kbd
    cbz  w20, .wp_enter
    cmp  w20, #1; b.eq .wp_leave
    cmp  w20, #2; b.eq .wp_motion
    cmp  w20, #3; b.eq .wp_button
    b    .wd_done

.wp_enter:
    ldr  w0, [x21, #8]; adrp x1, wl_ptr_serial; str w0, [x1, :lo12:wl_ptr_serial]
    mov  w0, #-1;       adrp x1, active_cursor; str w0, [x1, :lo12:active_cursor]
    ldr  w0, [x21, #16]; asr w0, w0, #8
    ldr  w1, [x21, #20]; asr w1, w1, #8
    adrp x2, ptr_x; str w0, [x2, :lo12:ptr_x]
    adrp x2, ptr_y; str w1, [x2, :lo12:ptr_y]
    bl   ui_handle_edge_cursor
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_dispatch_motion
    b    .wd_done

.wp_leave:
    mov  w0, #-1; adrp x1, active_cursor; str w0, [x1, :lo12:active_cursor]
    mov  w0, #-1
    mov  w1, #-1
    bl   ui_dispatch_motion
    b    .wd_done

.wp_motion:
    ldr  w0, [x21, #12]; asr w0, w0, #8
    ldr  w1, [x21, #16]; asr w1, w1, #8
    adrp x2, ptr_x; str w0, [x2, :lo12:ptr_x]
    adrp x2, ptr_y; str w1, [x2, :lo12:ptr_y]
    bl   ui_handle_edge_cursor
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_dispatch_motion
    b    .wd_done

.wp_button:
    ldr  w0, [x21, #8]; adrp x1, wl_btn_serial; str w0, [x1, :lo12:wl_btn_serial]
    ldr  w0, [x21, #16]
    cmp  w0, #272                            // BTN_LEFT
    b.ne .wd_done
    ldr  w0, [x21, #20]
    cmp  w0, #1
    b.ne .wp_brel
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_handle_edge_resize
    cbnz w0, .wd_done
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_dispatch_bpress
    b    .wd_done
.wp_brel:
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_dispatch_brelease
    b    .wd_done

.wd_chk_kbd:
    adrp x0, wl_keyboard_id; ldr w0, [x0, :lo12:wl_keyboard_id]
    cmp  w19, w0
    b.ne .wd_done
    cmp  w20, #4; b.eq .wk_mods
    cmp  w20, #3; b.ne .wd_done

    ldr  w0, [x21, #20]
    cmp  w0, #1; b.eq .wk_pressed
    cmp  w0, #2; b.ne .wd_done
.wk_pressed:
    ldr  w0, [x21, #16]
    add  w0, w0, #8
    adrp x1, wl_shift_down; ldr w1, [x1, :lo12:wl_shift_down]
    bl   ui_dispatch_key
    b    .wd_done

.wk_mods:
    ldr  w0, [x21, #12]
    and  w0, w0, #1
    adrp x1, wl_shift_down; str w0, [x1, :lo12:wl_shift_down]

.wd_done:
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #96
    ret

wl_set_cursor_kind:
    adrp x1, wl_cur_dev_id; ldr w1, [x1, :lo12:wl_cur_dev_id]
    cbz  w1, 1f
    sub  sp, sp, #32
    adrp x2, wl_cursor_shape_map
    add  x2, x2, :lo12:wl_cursor_shape_map
    ldr  w3, [x2, w0, uxtw #2]
    str  w1, [sp, #0]
    ldr  w2, =0x00100001; str w2, [sp, #4]
    adrp x2, wl_ptr_serial; ldr w2, [x2, :lo12:wl_ptr_serial]
    str  w2, [sp, #8]
    str  w3, [sp, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, sp; mov x2, #16; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #32
1:  ret

wl_start_drag:
    adrp x1, wl_seat_id; ldr w1, [x1, :lo12:wl_seat_id]
    cbz  w1, 1f
    sub  sp, sp, #32
    adrp x2, wl_toplevel_id; ldr w2, [x2, :lo12:wl_toplevel_id]
    str  w2, [sp, #0]
    ldr  w2, =0x00100005; str w2, [sp, #4]
    str  w1, [sp, #8]
    adrp x2, wl_btn_serial; ldr w2, [x2, :lo12:wl_btn_serial]
    str  w2, [sp, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, sp; mov x2, #16; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #32
1:  ret

wl_start_resize:
    adrp x1, wl_seat_id; ldr w1, [x1, :lo12:wl_seat_id]
    cbz  w1, 1f
    sub  sp, sp, #32
    adrp x2, wl_resize_edge_map
    add  x2, x2, :lo12:wl_resize_edge_map
    ldrb w3, [x2, w0, uxtw]
    adrp x2, wl_toplevel_id; ldr w2, [x2, :lo12:wl_toplevel_id]
    str  w2, [sp, #0]
    ldr  w2, =0x00140006; str w2, [sp, #4]
    str  w1, [sp, #8]
    adrp x2, wl_btn_serial; ldr w2, [x2, :lo12:wl_btn_serial]
    str  w2, [sp, #12]
    str  w3, [sp, #16]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, sp; mov x2, #20; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #32
1:  ret

wl_blit_fb:
    stp  x29, x30, [sp, #-96]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    adrp x0, wl_cur_slot
    ldr  w19, [x0, :lo12:wl_cur_slot]
    eor  w19, w19, #1
    str  w19, [x0, :lo12:wl_cur_slot]

    mov  x20, #0
    cbz  w19, 1f
    ldr  x20, =UI_MAX_FB_SIZE
1:
    adrp x0, wl_buf_ids; add x0, x0, :lo12:wl_buf_ids
    ldr  w21, [x0, w19, uxtw #2]
    cbz  w21, .wb_need_buf

    adrp x1, wl_buf_w; add x1, x1, :lo12:wl_buf_w
    ldr  w2, [x1, w19, uxtw #2]
    adrp x3, win_w; ldr w3, [x3, :lo12:win_w]
    cmp  w2, w3
    b.ne .wb_destroy_old

    adrp x1, wl_buf_h; add x1, x1, :lo12:wl_buf_h
    ldr  w2, [x1, w19, uxtw #2]
    adrp x3, win_h; ldr w3, [x3, :lo12:win_h]
    cmp  w2, w3
    b.eq .wb_copy_pixels

.wb_destroy_old:
    add  x4, sp, #48
    str  w21, [x4, #0]
    ldr  w0, =0x00080000; str w0, [x4, #4]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #8; mov x8, #SYS_WRITE; svc #0

.wb_need_buf:
    bl   wl_alloc_id
    mov  w21, w0
    adrp x0, wl_buf_ids; add x0, x0, :lo12:wl_buf_ids
    str  w21, [x0, w19, uxtw #2]
    adrp x1, win_w; ldr w1, [x1, :lo12:win_w]
    adrp x2, wl_buf_w; add x2, x2, :lo12:wl_buf_w
    str  w1, [x2, w19, uxtw #2]
    adrp x3, win_h; ldr w3, [x3, :lo12:win_h]
    adrp x4, wl_buf_h; add x4, x4, :lo12:wl_buf_h
    str  w3, [x4, w19, uxtw #2]

    add  x4, sp, #48
    adrp x0, wl_pool_id; ldr w0, [x0, :lo12:wl_pool_id]
    str  w0, [x4, #0]
    ldr  w0, =0x00200000; str w0, [x4, #4]
    str  w21, [x4, #8]
    str  w20, [x4, #12]
    str  w1, [x4, #16]
    str  w3, [x4, #20]
    lsl  w1, w1, #2
    str  w1, [x4, #24]
    str  wzr, [x4, #28]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #32; mov x8, #SYS_WRITE; svc #0

.wb_copy_pixels:
    adrp x0, wl_shm_ptr; ldr x22, [x0, :lo12:wl_shm_ptr]
    add  x22, x22, x20
    adrp x0, fb_ptr; ldr x1, [x0, :lo12:fb_ptr]
    mov  x2, x22
    adrp x3, win_w; ldr w3, [x3, :lo12:win_w]
    adrp x4, win_h; ldr w4, [x4, :lo12:win_h]
    mul  w5, w3, w4
    ldr  w6, =0xFF000000
.wb_px_loop:
    cbz  w5, .wb_px_done
    ldr  w7, [x1], #4
    orr  w7, w7, w6
    str  w7, [x2], #4
    sub  w5, w5, #1
    b    .wb_px_loop
.wb_px_done:
    adrp x0, wl_is_fullmax; ldr w0, [x0, :lo12:wl_is_fullmax]
    cbnz w0, .wb_commit

    adrp x5, corner_insets; add x5, x5, :lo12:corner_insets
    uxtw x3, w3                              // win_w
    mov  w6, #0
.wb_top_mask:
    ldrh w7, [x5, w6, uxtw #1]
    cmp  w7, #0
    b.le .wb_top_next
    uxtw x8, w6
    mul  x8, x8, x3
    add  x9, x22, x8, lsl #2
    mov  w10, w7
1:  str  wzr, [x9], #4
    subs w10, w10, #1
    b.ne 1b

    add  x8, x8, x3
    sub  x8, x8, w7, uxtw
    add  x9, x22, x8, lsl #2
    mov  w10, w7
1:  str  wzr, [x9], #4
    subs w10, w10, #1
    b.ne 1b
.wb_top_next:
    add  w6, w6, #1
    cmp  w6, #16
    b.lt .wb_top_mask

    mov  w6, #0
.wb_bot_mask:
    mov  w11, #15
    sub  w11, w11, w6
    ldrh w7, [x5, w11, uxtw #1]
    cmp  w7, #0
    b.le .wb_bot_next
    sub  w12, w4, #16
    add  w12, w12, w6
    uxtw x8, w12
    mul  x8, x8, x3
    add  x9, x22, x8, lsl #2
    mov  w10, w7
1:  str  wzr, [x9], #4
    subs w10, w10, #1
    b.ne 1b

    add  x8, x8, x3
    sub  x8, x8, w7, uxtw
    add  x9, x22, x8, lsl #2
    mov  w10, w7
1:  str  wzr, [x9], #4
    subs w10, w10, #1
    b.ne 1b
.wb_bot_next:
    add  w6, w6, #1
    cmp  w6, #16
    b.lt .wb_bot_mask

.wb_commit:
    add  x4, sp, #32
    adrp x0, wl_surf_id; ldr w0, [x0, :lo12:wl_surf_id]
    str  w0, [x4, #0]
    ldr  w1, =0x00140001; str w1, [x4, #4]
    str  w21, [x4, #8]
    str  wzr, [x4, #12]
    str  wzr, [x4, #16]

    str  w0, [x4, #20]
    ldr  w1, =0x00180009; str w1, [x4, #24]
    str  wzr, [x4, #28]
    str  wzr, [x4, #32]
    adrp x1, win_w; ldr w1, [x1, :lo12:win_w]; str w1, [x4, #36]
    adrp x1, win_h; ldr w1, [x1, :lo12:win_h]; str w1, [x4, #40]

    str  w0, [x4, #44]
    ldr  w1, =0x00080006; str w1, [x4, #48]

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #52; mov x8, #SYS_WRITE; svc #0

    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #96
    ret
