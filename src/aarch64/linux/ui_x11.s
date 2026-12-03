// ==============================================================================
// assembly-ui: Direct X11 Wire Protocol Driver (src/aarch64/ui_x11.s)
// Pure ARMv8 (AArch64) GNU Assembly (zero Xlib/XCB, direct syscalls)
// ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/aarch64/linux/linux_defs.inc"

.global x11_load_cookie, x11_handshake, x11_init_window, x11_set_window_shape
.global x11_blit_fb, x11_start_drag, x11_start_resize, x11_set_cursor
.global handle_x11_event
.global cur_left_right, cur_top_bottom, cur_top_left, cur_top_right
.global cur_bot_left, cur_bot_right, ev_packet

.extern ui_find_env, ui_title_ptr, ui_strlen, ui_quit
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
.align 3

has_auth:         .word 0
.align 3
win_id:           .quad 0
gc_id:            .quad 0
root_id:          .quad 0

atom_wm_proto:    .word 0
atom_wm_del:      .word 0
atom_mwm:         .word 0
atom_net_type:    .word 0
atom_net_norm:    .word 0
atom_net_move:    .word 0
atom_norm_hints:  .word 0
atom_size_hints:  .word 0
shape_opcode:     .byte 0
.align 2

cursor_font_id:   .word 0
cur_left_right:   .word 0
cur_top_bottom:   .word 0
cur_top_left:     .word 0
cur_top_right:    .word 0
cur_bot_left:     .word 0
cur_bot_right:    .word 0

ev_packet:        .skip 64
auth_cookie:      .skip 16

.section .text

x11_load_cookie:
    sub  sp, sp, #544
    stp  x29, x30, [sp]
    mov  x29, sp
    stp  x19, x20, [sp, #16]

    adrp x0, str_xauth_prefix
    add  x0, x0, :lo12:str_xauth_prefix
    mov  w1, #11
    bl   ui_find_env
    cbz  x0, .lc_done

    mov  x1, x0
    mov  x0, #AT_FDCWD
    mov  x2, #0
    mov  x3, #0
    mov  x8, #SYS_OPENAT
    svc  #0
    cmp  x0, #0
    b.lt .lc_done
    mov  x19, x0

    add  x20, sp, #32
    mov  x0, x19
    mov  x1, x20
    mov  x2, #512
    mov  x8, #SYS_READ
    svc  #0
    mov  x21, x0

    mov  x0, x19
    mov  x8, #SYS_CLOSE
    svc  #0

    cmp  x21, #32
    b.lt .lc_done

    mov  w0, #0
.lc_scan:
    cmp  w0, #400
    b.ge .lc_done
    add  x1, x20, w0, uxtw
    ldrb w2, [x1, #0]; cmp w2, #'M'; b.ne .lc_next
    ldrb w2, [x1, #1]; cmp w2, #'I'; b.ne .lc_next
    ldrb w2, [x1, #2]; cmp w2, #'T'; b.ne .lc_next
    ldrb w2, [x1, #3]; cmp w2, #'-'; b.ne .lc_next

    add  x1, x1, #20
    adrp x2, auth_cookie; add x2, x2, :lo12:auth_cookie
    mov  w3, #16
1:  ldrb w4, [x1], #1
    strb w4, [x2], #1
    subs w3, w3, #1
    b.ne 1b

    mov  w0, #1
    adrp x1, has_auth; str w0, [x1, :lo12:has_auth]
    b    .lc_done

.lc_next:
    add  w0, w0, #1
    b    .lc_scan

.lc_done:
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp]
    add  sp, sp, #544
    ret

x11_handshake:
    stp  x29, x30, [sp, #-144]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]

    add  x4, sp, #32
    mov  w0, #'l'; strb w0, [x4, #0]
    strb wzr, [x4, #1]
    mov  w0, #11;  strh w0, [x4, #2]
    strh wzr, [x4, #4]

    adrp x0, has_auth; ldr w0, [x0, :lo12:has_auth]
    cbz  w0, .hs_no_auth

    mov  w0, #18; strh w0, [x4, #6]
    mov  w0, #16; strh w0, [x4, #8]
    strh wzr, [x4, #10]

    add  x5, x4, #12
    adrp x6, str_auth_name; add x6, x6, :lo12:str_auth_name
    mov  w7, #18
1:  ldrb w8, [x6], #1
    strb w8, [x5], #1
    subs w7, w7, #1
    b.ne 1b
    strh wzr, [x5]

    add  x5, x4, #32
    adrp x6, auth_cookie; add x6, x6, :lo12:auth_cookie
    mov  w7, #16
1:  ldrb w8, [x6], #1
    strb w8, [x5], #1
    subs w7, w7, #1
    b.ne 1b

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #48; mov x8, #SYS_WRITE; svc #0
    b    .hs_read_rep

.hs_no_auth:
    strh wzr, [x4, #6]
    strh wzr, [x4, #8]
    strh wzr, [x4, #10]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #12; mov x8, #SYS_WRITE; svc #0

.hs_read_rep:
    add  x4, sp, #32
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; mov x2, #8; mov x8, #SYS_READ; svc #0
    ldrb w0, [x4, #0]
    cmp  w0, #1
    b.ne .hs_err

    ldrh w19, [x4, #6]
    lsl  x19, x19, #2                        // exact reply bytes
    add  x20, x19, #15
    and  x20, x20, #-16                      // 16-byte aligned stack alloc
    sub  sp, sp, x20

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, sp; mov x2, x19; mov x8, #SYS_READ; svc #0

    ldr  w0, [sp, #4]
    orr  w0, w0, #1
    uxtw x1, w0
    adrp x2, win_id; str x1, [x2, :lo12:win_id]
    add  w0, w0, #1; uxtw x1, w0; adrp x2, gc_id;          str x1, [x2, :lo12:gc_id]
    add  w0, w0, #1; adrp x2, cursor_font_id; str w0, [x2, :lo12:cursor_font_id]
    add  w0, w0, #1; adrp x2, cur_left_right; str w0, [x2, :lo12:cur_left_right]
    add  w0, w0, #1; adrp x2, cur_top_bottom; str w0, [x2, :lo12:cur_top_bottom]
    add  w0, w0, #1; adrp x2, cur_top_left;   str w0, [x2, :lo12:cur_top_left]
    add  w0, w0, #1; adrp x2, cur_top_right;  str w0, [x2, :lo12:cur_top_right]
    add  w0, w0, #1; adrp x2, cur_bot_left;   str w0, [x2, :lo12:cur_bot_left]
    add  w0, w0, #1; adrp x2, cur_bot_right;  str w0, [x2, :lo12:cur_bot_right]

    ldrh w1, [sp, #16]
    and  w2, w1, #3
    cbz  w2, .v_pad_done
    mov  w3, #4
    sub  w3, w3, w2
    add  w1, w1, w3
.v_pad_done:
    ldrb w2, [sp, #21]
    lsl  w2, w2, #3
    add  w1, w1, w2
    add  w1, w1, #32
    ldr  w0, [sp, w1, uxtw]
    uxtw x0, w0
    adrp x2, root_id; str x0, [x2, :lo12:root_id]

    add  sp, sp, x20
    mov  x0, #1
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #144
    ret

.hs_err:
    mov  x0, #0
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #144
    ret

x11_atom:
    stp  x29, x30, [sp, #-96]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]

    mov  x19, x0
    bl   ui_strlen
    mov  w20, w0

    add  w1, w20, #3
    and  w1, w1, #-4                         // padded_len
    lsr  w2, w1, #2
    add  w2, w2, #2                          // req_words
    lsl  w3, w2, #16
    orr  w3, w3, #16                         // InternAtom = 16

    add  x4, sp, #32
    str  w3, [x4, #0]
    strh w20, [x4, #4]
    strh wzr, [x4, #6]

    add  x5, x4, #8
    mov  w6, w20
    mov  x7, x19
1:  cbz  w6, 2f
    ldrb w8, [x7], #1
    strb w8, [x5], #1
    sub  w6, w6, #1
    b    1b
2:
    lsl  w2, w2, #2
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; uxtw x2, w2; mov x8, #SYS_WRITE; svc #0

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    add  x1, sp, #32; mov x2, #32; mov x8, #SYS_READ; svc #0

    ldr  w0, [sp, #40]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #96
    ret

x11_init_window:
    stp  x29, x30, [sp, #-224]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]

    adrp x0, str_wm_proto;      add x0, x0, :lo12:str_wm_proto;      bl x11_atom; adrp x1, atom_wm_proto;   str w0, [x1, :lo12:atom_wm_proto]
    adrp x0, str_wm_del;        add x0, x0, :lo12:str_wm_del;        bl x11_atom; adrp x1, atom_wm_del;     str w0, [x1, :lo12:atom_wm_del]
    adrp x0, str_mwm_hints;     add x0, x0, :lo12:str_mwm_hints;     bl x11_atom; adrp x1, atom_mwm;        str w0, [x1, :lo12:atom_mwm]
    adrp x0, str_net_type;      add x0, x0, :lo12:str_net_type;      bl x11_atom; adrp x1, atom_net_type;   str w0, [x1, :lo12:atom_net_type]
    adrp x0, str_net_norm;      add x0, x0, :lo12:str_net_norm;      bl x11_atom; adrp x1, atom_net_norm;   str w0, [x1, :lo12:atom_net_norm]
    adrp x0, str_net_move;      add x0, x0, :lo12:str_net_move;      bl x11_atom; adrp x1, atom_net_move;   str w0, [x1, :lo12:atom_net_move]
    adrp x0, str_wm_norm_hints; add x0, x0, :lo12:str_wm_norm_hints; bl x11_atom; adrp x1, atom_norm_hints; str w0, [x1, :lo12:atom_norm_hints]
    adrp x0, str_wm_size_hints; add x0, x0, :lo12:str_wm_size_hints; bl x11_atom; adrp x1, atom_size_hints; str w0, [x1, :lo12:atom_size_hints]

    add  x4, sp, #32
    ldr  w0, =0x0005002D; str w0, [x4, #0]
    adrp x0, cursor_font_id; ldr w0, [x0, :lo12:cursor_font_id]; str w0, [x4, #4]
    mov  w0, #6; strh w0, [x4, #8]; strh wzr, [x4, #10]
    ldr  w0, =0x73727563; str w0, [x4, #12]
    ldr  w0, =0x0000726F; str w0, [x4, #16]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #20; mov x8, #SYS_WRITE; svc #0

    adrp x0, cur_left_right; ldr w0, [x0, :lo12:cur_left_right]; mov w1, #108; bl x11_create_cursor
    adrp x0, cur_top_bottom; ldr w0, [x0, :lo12:cur_top_bottom]; mov w1, #116; bl x11_create_cursor
    adrp x0, cur_top_left;   ldr w0, [x0, :lo12:cur_top_left];   mov w1, #134; bl x11_create_cursor
    adrp x0, cur_top_right;  ldr w0, [x0, :lo12:cur_top_right];  mov w1, #136; bl x11_create_cursor
    adrp x0, cur_bot_left;   ldr w0, [x0, :lo12:cur_bot_left];   mov w1, #12;  bl x11_create_cursor
    adrp x0, cur_bot_right;  ldr w0, [x0, :lo12:cur_bot_right];  mov w1, #14;  bl x11_create_cursor

    // QueryExtension SHAPE
    add  x4, sp, #32
    ldr  w0, =0x00040062; str w0, [x4, #0]
    mov  w0, #5; strh w0, [x4, #4]; strh wzr, [x4, #6]
    ldr  w0, =0x50414853; str w0, [x4, #8]
    ldr  w0, =0x00000045; str w0, [x4, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #16; mov x8, #SYS_WRITE; svc #0
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; add x1, sp, #32; mov x2, #32; mov x8, #SYS_READ; svc #0
    ldrb w0, [sp, #40]
    cmp  w0, #1
    b.ne .no_shape_ext
    ldrb w0, [sp, #41]
    adrp x1, shape_opcode; strb w0, [x1, :lo12:shape_opcode]
.no_shape_ext:

    // CreateWindow
    add  x4, sp, #32
    ldr  w0, =0x000A0001; str w0, [x4, #0]
    adrp x0, win_id;  ldr w0, [x0, :lo12:win_id];  str w0, [x4, #4]
    adrp x0, root_id; ldr w0, [x0, :lo12:root_id]; str w0, [x4, #8]
    ldr  w0, =0x00640064; str w0, [x4, #12]
    adrp x0, win_w; ldr w0, [x0, :lo12:win_w]
    adrp x1, win_h; ldr w1, [x1, :lo12:win_h]
    orr  w0, w0, w1, lsl #16
    str  w0, [x4, #16]
    ldr  w0, =0x00010000; str w0, [x4, #20]
    str  wzr, [x4, #24]
    ldr  w0, =0x00000802; str w0, [x4, #28]
    ldr  w0, =COL_BG;     str w0, [x4, #32]
    ldr  w0, =0x0002804D; str w0, [x4, #36]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #40; mov x8, #SYS_WRITE; svc #0

    // CreateGC
    add  x4, sp, #32
    ldr  w0, =0x00040037; str w0, [x4, #0]
    adrp x0, gc_id;  ldr w0, [x0, :lo12:gc_id];  str w0, [x4, #4]
    adrp x0, win_id; ldr w0, [x0, :lo12:win_id]; str w0, [x4, #8]
    str  wzr, [x4, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #16; mov x8, #SYS_WRITE; svc #0

    // Dynamic WM_NAME
    adrp x0, ui_title_ptr; ldr x0, [x0, :lo12:ui_title_ptr]
    bl   ui_strlen
    cmp  w0, #120; b.le 1f; mov w0, #120
1:  mov  w19, w0
    add  w20, w19, #3
    and  w20, w20, #-4

    add  x4, sp, #32
    mov  w5, #38
1:  str  wzr, [x4], #4
    subs w5, w5, #1
    b.ne 1b

    add  x4, sp, #32
    lsr  w0, w20, #2
    add  w0, w0, #6
    lsl  w0, w0, #16
    add  w0, w0, #18
    str  w0, [x4, #0]
    adrp x0, win_id; ldr w0, [x0, :lo12:win_id]; str w0, [x4, #4]
    mov  w0, #39; str w0, [x4, #8]
    mov  w0, #31; str w0, [x4, #12]
    mov  w0, #8;  str w0, [x4, #16]
    str  w19, [x4, #20]

    add  x5, x4, #24
    adrp x6, ui_title_ptr; ldr x6, [x6, :lo12:ui_title_ptr]
    mov  w7, w19
1:  cbz  w7, 2f
    ldrb w8, [x6], #1
    strb w8, [x5], #1
    sub  w7, w7, #1
    b    1b
2:
    add  w2, w20, #24
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x1, x4; uxtw x2, w2; mov x8, #SYS_WRITE; svc #0

    // WM_PROTOCOLS
    add  x4, sp, #32
    ldr  w0, =0x00070012; str w0, [x4, #0]
    adrp x0, win_id;        ldr w0, [x0, :lo12:win_id];        str w0, [x4, #4]
    adrp x0, atom_wm_proto; ldr w0, [x0, :lo12:atom_wm_proto]; str w0, [x4, #8]
    mov  w0, #4;  str w0, [x4, #12]
    mov  w0, #32; str w0, [x4, #16]
    mov  w0, #1;  str w0, [x4, #20]
    adrp x0, atom_wm_del;   ldr w0, [x0, :lo12:atom_wm_del];   str w0, [x4, #24]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #28; mov x8, #SYS_WRITE; svc #0

    // WM_NORMAL_HINTS
    adrp x0, atom_norm_hints; ldr w0, [x0, :lo12:atom_norm_hints]
    cbz  w0, .skip_size_hints
    add  x4, sp, #32
    ldr  w1, =0x00180012; str w1, [x4, #0]
    adrp x1, win_id;          ldr w1, [x1, :lo12:win_id];          str w1, [x4, #4]
    str  w0, [x4, #8]
    adrp x1, atom_size_hints; ldr w1, [x1, :lo12:atom_size_hints]; str w1, [x4, #12]
    mov  w1, #32; str w1, [x4, #16]
    mov  w1, #18; str w1, [x4, #20]
    ldr  w1, =0x00000030; str w1, [x4, #24]
    str  wzr, [x4, #28]; str wzr, [x4, #32]
    adrp x1, win_w;     ldr w1, [x1, :lo12:win_w];     str w1, [x4, #36]
    adrp x1, win_h;     ldr w1, [x1, :lo12:win_h];     str w1, [x4, #40]
    adrp x1, min_win_w; ldr w1, [x1, :lo12:min_win_w]; str w1, [x4, #44]; str w1, [x4, #84]
    adrp x1, min_win_h; ldr w1, [x1, :lo12:min_win_h]; str w1, [x4, #48]; str w1, [x4, #88]
    adrp x1, max_win_w; ldr w1, [x1, :lo12:max_win_w]; str w1, [x4, #52]
    adrp x1, max_win_h; ldr w1, [x1, :lo12:max_win_h]; str w1, [x4, #56]
    mov  w1, #1; str w1, [x4, #60]; str w1, [x4, #64]
    str  wzr, [x4, #68]; str wzr, [x4, #72]; str wzr, [x4, #76]; str wzr, [x4, #80]
    str  w1, [x4, #92]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #96; mov x8, #SYS_WRITE; svc #0
.skip_size_hints:

    // _NET_WM_WINDOW_TYPE
    adrp x0, atom_net_type; ldr w0, [x0, :lo12:atom_net_type]
    cbz  w0, .skip_net_type
    add  x4, sp, #32
    ldr  w1, =0x00070012; str w1, [x4, #0]
    adrp x1, win_id;        ldr w1, [x1, :lo12:win_id];        str w1, [x4, #4]
    str  w0, [x4, #8]
    mov  w1, #4;  str w1, [x4, #12]
    mov  w1, #32; str w1, [x4, #16]
    mov  w1, #1;  str w1, [x4, #20]
    adrp x1, atom_net_norm; ldr w1, [x1, :lo12:atom_net_norm]; str w1, [x4, #24]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #28; mov x8, #SYS_WRITE; svc #0
.skip_net_type:

    // _MOTIF_WM_HINTS
    adrp x0, atom_mwm; ldr w0, [x0, :lo12:atom_mwm]
    cbz  w0, .skip_mwm
    add  x4, sp, #32
    ldr  w1, =0x000B0012; str w1, [x4, #0]
    adrp x1, win_id; ldr w1, [x1, :lo12:win_id]; str w1, [x4, #4]
    str  w0, [x4, #8]; str w0, [x4, #12]
    mov  w1, #32; str w1, [x4, #16]
    mov  w1, #5;  str w1, [x4, #20]
    mov  w1, #2;  str w1, [x4, #24]
    str  wzr, [x4, #28]; str wzr, [x4, #32]; str wzr, [x4, #36]; str wzr, [x4, #40]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #44; mov x8, #SYS_WRITE; svc #0
.skip_mwm:

    bl   x11_set_window_shape

    // MapWindow
    add  x4, sp, #32
    ldr  w0, =0x00020008; str w0, [x4, #0]
    adrp x0, win_id; ldr w0, [x0, :lo12:win_id]; str w0, [x4, #4]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #8; mov x8, #SYS_WRITE; svc #0

    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #224
    ret

x11_set_window_shape:
    adrp x0, shape_opcode; ldrb w0, [x0, :lo12:shape_opcode]
    cbz  w0, .shape_done

    stp  x29, x30, [sp, #-336]!
    mov  x29, sp

    add  x4, sp, #16
    strb w0, [x4, #0]
    mov  w1, #1; strb w1, [x4, #1]
    mov  w1, #70; strh w1, [x4, #2]
    str  wzr, [x4, #4]
    adrp x1, win_id; ldr w1, [x1, :lo12:win_id]; str w1, [x4, #8]
    strh wzr, [x4, #12]; strh wzr, [x4, #14]

    add  x5, x4, #16
    adrp x6, corner_insets; add x6, x6, :lo12:corner_insets
    adrp x7, win_w; ldr w7, [x7, :lo12:win_w]
    adrp x8, win_h; ldr w8, [x8, :lo12:win_h]

    mov  w9, #0
.sr_top:
    ldrh w10, [x6, w9, uxtw #1]
    strh w10, [x5, #0]
    strh w9,  [x5, #2]
    sub  w11, w7, w10
    sub  w11, w11, w10
    strh w11, [x5, #4]
    mov  w11, #1
    strh w11, [x5, #6]
    add  x5, x5, #8
    add  w9, w9, #1
    cmp  w9, #16
    b.lt .sr_top

    strh wzr, [x5, #0]
    mov  w11, #16; strh w11, [x5, #2]
    strh w7, [x5, #4]
    sub  w11, w8, #32; strh w11, [x5, #6]
    add  x5, x5, #8

    mov  w9, #0
.sr_bot:
    mov  w11, #15
    sub  w11, w11, w9
    ldrh w10, [x6, w11, uxtw #1]
    strh w10, [x5, #0]
    sub  w11, w8, #16
    add  w11, w11, w9
    strh w11, [x5, #2]
    sub  w11, w7, w10
    sub  w11, w11, w10
    strh w11, [x5, #4]
    mov  w11, #1
    strh w11, [x5, #6]
    add  x5, x5, #8
    add  w9, w9, #1
    cmp  w9, #16
    b.lt .sr_bot

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #280; mov x8, #SYS_WRITE; svc #0
    mov  w1, #1; strb w1, [x4, #5]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #280; mov x8, #SYS_WRITE; svc #0

    ldp  x29, x30, [sp], #336
.shape_done:
    ret

x11_blit_fb:
    stp  x29, x30, [sp, #-80]!
    mov  x29, sp
    stp  x19, x20, [sp, #16]
    stp  x21, x22, [sp, #32]

    mov  w19, #0                             // y = 0
.blit_loop:
    adrp x0, win_h; ldr w0, [x0, :lo12:win_h]
    cmp  w19, w0
    b.ge .blit_done

    adrp x1, win_w; ldr w1, [x1, :lo12:win_w]
    cmp  w1, #0
    b.le .blit_done
    ldr  w2, =60000
    udiv w20, w2, w1
    cmp  w20, #32; b.le 1f; mov w20, #32
1:  cmp  w20, #4;  b.ge 1f; mov w20, #4
1:  sub  w2, w0, w19
    cmp  w2, w20
    csel w20, w2, w20, lt                    // rows

    mul  w21, w1, w20                        // pixel count

    add  x4, sp, #48
    add  w2, w21, #6
    lsl  w2, w2, #16
    add  w2, w2, #0x0248
    str  w2, [x4, #0]
    adrp x2, win_id; ldr w2, [x2, :lo12:win_id]; str w2, [x4, #4]
    adrp x2, gc_id;  ldr w2, [x2, :lo12:gc_id];  str w2, [x4, #8]
    strh w1,  [x4, #12]
    strh w20, [x4, #14]
    strh wzr, [x4, #16]
    strh w19, [x4, #18]
    strb wzr, [x4, #20]
    mov  w2, #24; strb w2, [x4, #21]
    strh wzr, [x4, #22]

    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, x4; mov x2, #24; mov x8, #SYS_WRITE; svc #0

    adrp x1, win_w; ldr w1, [x1, :lo12:win_w]
    sxtw x2, w19
    sxtw x3, w1
    mul  x2, x2, x3
    adrp x3, fb_ptr; ldr x3, [x3, :lo12:fb_ptr]
    add  x1, x3, x2, lsl #2
    uxtw x2, w21
    lsl  x2, x2, #2
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]
    mov  x8, #SYS_WRITE
    svc  #0

    add  w19, w19, w20
    b    .blit_loop

.blit_done:
    ldp  x21, x22, [sp, #32]
    ldp  x19, x20, [sp, #16]
    ldp  x29, x30, [sp], #80
    ret

x11_start_drag:
    adrp x0, atom_net_move; ldr w0, [x0, :lo12:atom_net_move]
    cbz  w0, .drag_ret
    sub  sp, sp, #64
    ldr  w1, =0x000B0019; str w1, [sp, #0]
    adrp x1, root_id; ldr w1, [x1, :lo12:root_id]; str w1, [sp, #4]
    ldr  w1, =0x00180000; str w1, [sp, #8]
    add  x4, sp, #12
    mov  w1, #33; strb w1, [x4, #0]
    mov  w1, #32; strb w1, [x4, #1]
    strh wzr, [x4, #2]
    adrp x1, win_id; ldr w1, [x1, :lo12:win_id]; str w1, [x4, #4]
    str  w0, [x4, #8]
    adrp x1, ev_packet; add x1, x1, :lo12:ev_packet
    ldrsh w2, [x1, #20]; str w2, [x4, #12]
    ldrsh w2, [x1, #22]; str w2, [x4, #16]
    mov  w1, #8; str w1, [x4, #20]
    mov  w1, #1; str w1, [x4, #24]; str w1, [x4, #28]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, sp; mov x2, #44; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #64
.drag_ret:
    ret

x11_start_resize:
    adrp x1, atom_net_move; ldr w1, [x1, :lo12:atom_net_move]
    cbz  w1, .resize_ret
    sub  sp, sp, #64
    ldr  w2, =0x000B0019; str w2, [sp, #0]
    adrp x2, root_id; ldr w2, [x2, :lo12:root_id]; str w2, [sp, #4]
    ldr  w2, =0x00180000; str w2, [sp, #8]
    add  x4, sp, #12
    mov  w2, #33; strb w2, [x4, #0]
    mov  w2, #32; strb w2, [x4, #1]
    strh wzr, [x4, #2]
    adrp x2, win_id; ldr w2, [x2, :lo12:win_id]; str w2, [x4, #4]
    str  w1, [x4, #8]
    adrp x2, ev_packet; add x2, x2, :lo12:ev_packet
    ldrsh w3, [x2, #20]; str w3, [x4, #12]
    ldrsh w3, [x2, #22]; str w3, [x4, #16]
    str  w0, [x4, #20]
    mov  w2, #1; str w2, [x4, #24]; str w2, [x4, #28]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, sp; mov x2, #44; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #64
.resize_ret:
    ret

x11_create_cursor:
    sub  sp, sp, #48
    ldr  w2, =0x0008005E; str w2, [sp, #0]
    str  w0, [sp, #4]
    adrp x2, cursor_font_id; ldr w2, [x2, :lo12:cursor_font_id]
    str  w2, [sp, #8]; str w2, [sp, #12]
    strh w1, [sp, #16]
    add  w1, w1, #1
    strh w1, [sp, #18]
    mov  w2, #0xFFFF
    strh w2, [sp, #20]; strh w2, [sp, #22]; strh w2, [sp, #24]
    strh wzr, [sp, #26]; strh wzr, [sp, #28]; strh wzr, [sp, #30]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, sp; mov x2, #32; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #48
    ret

x11_set_cursor:
    sub  sp, sp, #16
    ldr  w1, =0x00040002; str w1, [sp, #0]
    adrp x1, win_id; ldr w1, [x1, :lo12:win_id]; str w1, [sp, #4]
    ldr  w1, =0x00004000; str w1, [sp, #8]
    str  w0, [sp, #12]
    adrp x0, sock_fd; ldr x0, [x0, :lo12:sock_fd]; mov x1, sp; mov x2, #16; mov x8, #SYS_WRITE; svc #0
    add  sp, sp, #16
    ret

handle_x11_event:
    stp  x29, x30, [sp, #-16]!
    mov  x29, sp

    adrp x4, ev_packet; add x4, x4, :lo12:ev_packet
    ldrb w0, [x4, #0]
    and  w0, w0, #0x7F

    cmp  w0, #22; b.eq .xev_configure
    cmp  w0, #12; b.eq .xev_expose
    cmp  w0, #6;  b.eq .xev_motion
    cmp  w0, #4;  b.eq .xev_bpress
    cmp  w0, #5;  b.eq .xev_brelease
    cmp  w0, #2;  b.eq .xev_key
    cmp  w0, #33; b.eq .xev_cmsg
    b    .xev_done

.xev_configure:
    ldrh w0, [x4, #20]
    ldrh w1, [x4, #22]
    adrp x2, min_win_w; ldr w2, [x2, :lo12:min_win_w]; cmp w0, w2; csel w0, w2, w0, lt
    adrp x2, max_win_w; ldr w2, [x2, :lo12:max_win_w]; cmp w0, w2; csel w0, w2, w0, gt
    adrp x2, min_win_h; ldr w2, [x2, :lo12:min_win_h]; cmp w1, w2; csel w1, w2, w1, lt
    adrp x2, max_win_h; ldr w2, [x2, :lo12:max_win_h]; cmp w1, w2; csel w1, w2, w1, gt

    adrp x2, win_w; ldr w3, [x2, :lo12:win_w]
    adrp x5, win_h; ldr w6, [x5, :lo12:win_h]
    cmp  w0, w3; b.ne .xev_cn_changed
    cmp  w1, w6; b.eq .xev_done
.xev_cn_changed:
    str  w0, [x2, :lo12:win_w]
    str  w1, [x5, :lo12:win_h]
    bl   x11_set_window_shape
    adrp x0, win_w; ldr w0, [x0, :lo12:win_w]
    adrp x1, win_h; ldr w1, [x1, :lo12:win_h]
    bl   ui_dispatch_resize
    mov  w0, #1; adrp x1, ui_dirty; str w0, [x1, :lo12:ui_dirty]
    b    .xev_done

.xev_expose:
    mov  w0, #1; adrp x1, ui_dirty; str w0, [x1, :lo12:ui_dirty]
    b    .xev_done

.xev_motion:
    ldrsh w0, [x4, #24]
    ldrsh w1, [x4, #26]
    adrp x2, ptr_x; str w0, [x2, :lo12:ptr_x]
    adrp x2, ptr_y; str w1, [x2, :lo12:ptr_y]
    bl   ui_handle_edge_cursor
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_dispatch_motion
    b    .xev_done

.xev_bpress:
    ldrb w0, [x4, #1]
    cmp  w0, #1
    b.ne .xev_done
    ldrsh w0, [x4, #24]
    ldrsh w1, [x4, #26]
    adrp x2, ptr_x; str w0, [x2, :lo12:ptr_x]
    adrp x2, ptr_y; str w1, [x2, :lo12:ptr_y]
    bl   ui_handle_edge_resize
    cbnz w0, .xev_done
    adrp x0, ptr_x; ldr w0, [x0, :lo12:ptr_x]
    adrp x1, ptr_y; ldr w1, [x1, :lo12:ptr_y]
    bl   ui_dispatch_bpress
    b    .xev_done

.xev_brelease:
    ldrb w0, [x4, #1]
    cmp  w0, #1
    b.ne .xev_done
    ldrsh w0, [x4, #24]
    ldrsh w1, [x4, #26]
    bl   ui_dispatch_brelease
    b    .xev_done

.xev_key:
    ldrb w0, [x4, #1]
    ldrh w1, [x4, #28]
    and  w1, w1, #1
    bl   ui_dispatch_key
    b    .xev_done

.xev_cmsg:
    ldr  w0, [x4, #12]
    adrp x1, atom_wm_del; ldr w1, [x1, :lo12:atom_wm_del]
    cmp  w0, w1
    b.eq ui_quit

.xev_done:
    ldp  x29, x30, [sp], #16
    ret
