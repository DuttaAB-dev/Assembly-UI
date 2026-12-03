// ==============================================================================
// assembly-ui: OS-Independent Core State, Dispatch & Utilities
// File: src/aarch64/core/ui_core.s (Pure ARMv8 / AArch64 GNU Assembly)
// ==============================================================================
.include "src/include/ui_defs.inc"

.global ui_apply_app_desc, ui_call_on_init, ui_call_on_render, ui_request_redraw
.global ui_compute_edge_cursor, ui_handle_edge_resize, ui_headerbar_hit
.global ui_dispatch_motion, ui_dispatch_bpress, ui_dispatch_brelease
.global ui_dispatch_key, ui_dispatch_resize
.global ui_streq, ui_strlen, ui_parse_uint, ui_append_uint

.global ui_app_desc_ptr, ui_title_ptr, ui_app_id_ptr, fb_ptr
.global win_w, win_h, min_win_w, min_win_h, max_win_w, max_win_h
.global ptr_x, ptr_y, active_cursor, ui_dirty, corner_insets

.extern ui_start_resize

.section .rodata

str_def_title:  .asciz "Assembly UI"
str_def_appid:  .asciz "assembly-ui"

// 16-row rounded-corner insets (16px radius) shared by X11 SHAPE and Wayland alpha
.align 3
corner_insets:
    .hword 11, 9, 7, 6, 5, 4, 3, 3, 2, 2, 1, 1, 1, 1, 1, 0

.section .data
.align 3

ui_app_desc_ptr: .quad 0
ui_title_ptr:    .quad str_def_title
ui_app_id_ptr:   .quad str_def_appid

fb_ptr:          .quad 0

win_w:           .word UI_DEF_WIN_W
win_h:           .word UI_DEF_WIN_H
min_win_w:       .word UI_DEF_MIN_W
min_win_h:       .word UI_DEF_MIN_H
max_win_w:       .word UI_MAX_WIN_W
max_win_h:       .word UI_MAX_WIN_H

ptr_x:           .word 0
ptr_y:           .word 0
active_cursor:   .word 0
ui_dirty:        .word 1

.section .text

// ------------------------------------------------------------------------------
// ui_apply_app_desc:
// Stores x0 (pointer to ui_app_desc struct) and applies title / app_id /
// window geometry bounds.
// ------------------------------------------------------------------------------
ui_apply_app_desc:
    adrp x2, ui_app_desc_ptr
    str  x0, [x2, :lo12:ui_app_desc_ptr]

    cbz  x0, .uaad_done

    ldr  x2, [x0, #APP_DESC_TITLE]
    cbz  x2, 1f
    adrp x3, ui_title_ptr
    str  x2, [x3, :lo12:ui_title_ptr]
1:
    ldr  x2, [x0, #APP_DESC_APP_ID]
    cbz  x2, 1f
    adrp x3, ui_app_id_ptr
    str  x2, [x3, :lo12:ui_app_id_ptr]
1:
    ldr  w2, [x0, #APP_DESC_INIT_W]
    cmp  w2, #0
    b.le 1f
    adrp x3, win_w
    str  w2, [x3, :lo12:win_w]
1:
    ldr  w2, [x0, #APP_DESC_INIT_H]
    cmp  w2, #0
    b.le 1f
    adrp x3, win_h
    str  w2, [x3, :lo12:win_h]
1:
    ldr  w2, [x0, #APP_DESC_MIN_W]
    cmp  w2, #0
    b.le 1f
    adrp x3, min_win_w
    str  w2, [x3, :lo12:min_win_w]
1:
    ldr  w2, [x0, #APP_DESC_MIN_H]
    cmp  w2, #0
    b.le 1f
    adrp x3, min_win_h
    str  w2, [x3, :lo12:min_win_h]
1:
    ldr  w2, [x0, #APP_DESC_MAX_W]
    cmp  w2, #0
    b.le 1f
    ldr  w4, =UI_MAX_WIN_W
    cmp  w2, w4
    csel w2, w2, w4, le
    adrp x3, max_win_w
    str  w2, [x3, :lo12:max_win_w]
1:
    ldr  w2, [x0, #APP_DESC_MAX_H]
    cmp  w2, #0
    b.le .uaad_done
    ldr  w4, =UI_MAX_WIN_H
    cmp  w2, w4
    csel w2, w2, w4, le
    adrp x3, max_win_h
    str  w2, [x3, :lo12:max_win_h]
.uaad_done:
    ret

// ------------------------------------------------------------------------------
// Callback trampolines
// ------------------------------------------------------------------------------
ui_call_on_init:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_INIT]
    cbz  x8, 1f
    br   x8
1:  ret

ui_call_on_render:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_RENDER]
    cbz  x8, 1f
    br   x8
1:  ret

ui_dispatch_motion:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_MOTION]
    cbz  x8, 1f
    br   x8
1:  ret

ui_dispatch_bpress:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_BPRESS]
    cbz  x8, 1f
    br   x8
1:  ret

ui_dispatch_brelease:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_BREL]
    cbz  x8, 1f
    br   x8
1:  ret

ui_dispatch_key:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_KEY]
    cbz  x8, 1f
    br   x8
1:  ret

ui_dispatch_resize:
    adrp x8, ui_app_desc_ptr
    ldr  x8, [x8, :lo12:ui_app_desc_ptr]
    cbz  x8, 1f
    ldr  x8, [x8, #APP_DESC_ON_RESIZE]
    cbz  x8, 1f
    br   x8
1:  ret

ui_request_redraw:
    mov  w0, #1
    adrp x1, ui_dirty
    str  w0, [x1, :lo12:ui_dirty]
    ret

// ------------------------------------------------------------------------------
// ui_compute_edge_cursor:
// Computes cursor kind (0=default, 1=ew, 2=ns, 3=nw, 4=ne, 5=sw, 6=se)
// for pointer (w0 = x, w1 = y) in w0.
// ------------------------------------------------------------------------------
ui_compute_edge_cursor:
    mov  w2, w0                              // x
    mov  w3, w1                              // y
    mov  w0, #0                              // 0 = default

    adrp x4, win_h
    ldr  w4, [x4, :lo12:win_h]
    adrp x5, win_w
    ldr  w5, [x5, :lo12:win_w]

    sub  w6, w4, #20
    cmp  w3, w6
    b.lt .cec_chk_top

    cmp  w2, #20
    b.lt .cec_bot_left
    sub  w6, w5, #20
    cmp  w2, w6
    b.ge .cec_bot_right
    mov  w0, #2                              // ns
    ret

.cec_bot_left:
    mov  w0, #5                              // sw
    ret

.cec_bot_right:
    mov  w0, #6                              // se
    ret

.cec_chk_top:
    cmp  w3, #8
    b.ge .cec_chk_sides

    cmp  w2, #8
    b.lt .cec_tl_or_edge
    cmp  w2, #44
    b.le .cec_done

    sub  w6, w5, #48
    cmp  w2, w6
    b.lt .cec_top_edge
    add  w6, w6, #36
    cmp  w2, w6
    b.le .cec_done

    mov  w0, #4                              // ne
    ret

.cec_tl_or_edge:
    cmp  w2, #6
    b.lt .cec_tl
    mov  w0, #2
    ret
.cec_tl:
    mov  w0, #3                              // nw
    ret

.cec_top_edge:
    mov  w0, #2                              // ns
    ret

.cec_chk_sides:
    cmp  w2, #12
    b.lt .cec_ew
    sub  w6, w5, #12
    cmp  w2, w6
    b.lt .cec_done
.cec_ew:
    mov  w0, #1                              // ew
.cec_done:
    ret

// ------------------------------------------------------------------------------
// ui_handle_edge_resize:
// Checks click (w0 = x, w1 = y) against border/corner zones.
// Starts compositor resize and returns w0 = 1 if handled, or 0 otherwise.
// ------------------------------------------------------------------------------
ui_handle_edge_resize:
    stp  x29, x30, [sp, #-16]!
    mov  x29, sp

    adrp x4, win_w
    ldr  w4, [x4, :lo12:win_w]
    adrp x5, win_h
    ldr  w5, [x5, :lo12:win_h]

    cmp  w0, #20
    b.ge .her_not_left
    cmp  w1, #20
    b.lt .her_tl
    sub  w6, w5, #20
    cmp  w1, w6
    b.ge .her_bl
    cmp  w0, #12
    b.lt .her_left
    mov  w0, #0
    ldp  x29, x30, [sp], #16
    ret

.her_tl:
    mov  w0, #0
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret
.her_bl:
    mov  w0, #6
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret
.her_left:
    mov  w0, #7
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret

.her_not_left:
    sub  w6, w4, #20
    cmp  w0, w6
    b.lt .her_not_right
    cmp  w1, #20
    b.lt .her_tr
    sub  w6, w5, #20
    cmp  w1, w6
    b.ge .her_br
    sub  w6, w4, #12
    cmp  w0, w6
    b.ge .her_right
    mov  w0, #0
    ldp  x29, x30, [sp], #16
    ret

.her_tr:
    mov  w0, #2
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret
.her_br:
    mov  w0, #4
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret
.her_right:
    mov  w0, #3
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret

.her_not_right:
    cmp  w1, #8
    b.lt .her_top
    sub  w6, w5, #12
    cmp  w1, w6
    b.ge .her_bottom
    mov  w0, #0
    ldp  x29, x30, [sp], #16
    ret

.her_top:
    mov  w0, #1
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret
.her_bottom:
    mov  w0, #5
    bl   ui_start_resize
    mov  w0, #1
    ldp  x29, x30, [sp], #16
    ret

// ------------------------------------------------------------------------------
// ui_headerbar_hit:
// Hit-tests standard 50px CSD headerbar at (w0=x, w1=y, w2=has_menu).
// Returns w0: HB_HIT_NONE(0), HB_HIT_MENU(1), HB_HIT_CLOSE(2), HB_HIT_DRAG(3).
// ------------------------------------------------------------------------------
ui_headerbar_hit:
    cmp  w1, #50
    b.ge .hb_none

    cbz  w2, .hb_chk_close
    cmp  w0, #12; b.lt .hb_chk_close
    cmp  w0, #48; b.gt .hb_chk_close
    cmp  w1, #8;  b.lt .hb_chk_close
    cmp  w1, #42; b.gt .hb_chk_close
    mov  w0, #HB_HIT_MENU
    ret

.hb_chk_close:
    adrp x3, win_w
    ldr  w3, [x3, :lo12:win_w]
    sub  w3, w3, #48
    cmp  w0, w3
    b.lt .hb_drag
    add  w3, w3, #36
    cmp  w0, w3
    b.gt .hb_drag
    cmp  w1, #8;  b.lt .hb_drag
    cmp  w1, #42; b.gt .hb_drag
    mov  w0, #HB_HIT_CLOSE
    ret

.hb_drag:
    mov  w0, #HB_HIT_DRAG
    ret

.hb_none:
    mov  w0, #HB_HIT_NONE
    ret

// ------------------------------------------------------------------------------
// String & Integer Utilities
// ------------------------------------------------------------------------------
// ui_streq(x0=s1, x1=s2) -> w0=1 if equal else 0
ui_streq:
1:  ldrb w2, [x0], #1
    ldrb w3, [x1], #1
    cmp  w2, w3
    b.ne 2f
    cbnz w2, 1b
    mov  w0, #1
    ret
2:  mov  w0, #0
    ret

// ui_strlen(x0=s) -> w0=len
ui_strlen:
    mov  w1, #0
1:  ldrb w2, [x0, x1]
    cbz  w2, 2f
    add  w1, w1, #1
    b    1b
2:  mov  w0, w1
    ret

// ui_parse_uint(x0=s) -> w0=val
ui_parse_uint:
    mov  w1, #0
    mov  w3, #10
1:  ldrb w2, [x0], #1
    cbz  w2, 2f
    cmp  w2, #'0'
    b.lt 2f
    cmp  w2, #'9'
    b.gt 2f
    mul  w1, w1, w3
    sub  w2, w2, #'0'
    add  w1, w1, w2
    b    1b
2:  mov  w0, w1
    ret

// ui_append_uint(x0=dst, w1=val) -> x0=updated dst
ui_append_uint:
    sub  sp, sp, #32
    mov  x2, sp
    mov  w3, #10
.uau_div:
    udiv w4, w1, w3
    msub w5, w4, w3, w1
    add  w5, w5, #'0'
    strb w5, [x2], #1
    mov  w1, w4
    cbnz w1, .uau_div
.uau_rev:
    sub  x2, x2, #1
    ldrb w5, [x2]
    strb w5, [x0], #1
    mov  x3, sp
    cmp  x2, x3
    b.gt .uau_rev
    add  sp, sp, #32
    ret
