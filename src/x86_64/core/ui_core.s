# ==============================================================================
# assembly-ui: OS-Independent Core State, Dispatch & Utilities
# File: src/x86_64/core/ui_core.s
# ==============================================================================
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

# 16-row rounded-corner insets (16px radius) shared by X11 SHAPE and Wayland alpha
.align 8
corner_insets:
    .short 11, 9, 7, 6, 5, 4, 3, 3, 2, 2, 1, 1, 1, 1, 1, 0

.section .data
.align 8

ui_app_desc_ptr: .quad 0
ui_title_ptr:    .quad str_def_title
ui_app_id_ptr:   .quad str_def_appid

fb_ptr:          .quad 0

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

.section .text

# ------------------------------------------------------------------------------
# ui_apply_app_desc:
# Stores %rdi (pointer to ui_app_desc struct) and applies title / app_id /
# window geometry bounds.
# ------------------------------------------------------------------------------
ui_apply_app_desc:
    mov %rdi, ui_app_desc_ptr(%rip)
    test %rdi, %rdi
    jz .uaad_done

    mov APP_DESC_TITLE(%rdi), %rax
    test %rax, %rax
    jz 1f
    mov %rax, ui_title_ptr(%rip)
1:
    mov APP_DESC_APP_ID(%rdi), %rax
    test %rax, %rax
    jz 1f
    mov %rax, ui_app_id_ptr(%rip)
1:
    mov APP_DESC_INIT_W(%rdi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, win_w(%rip)
1:
    mov APP_DESC_INIT_H(%rdi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, win_h(%rip)
1:
    mov APP_DESC_MIN_W(%rdi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, min_win_w(%rip)
1:
    mov APP_DESC_MIN_H(%rdi), %eax
    test %eax, %eax
    jle 1f
    mov %eax, min_win_h(%rip)
1:
    mov APP_DESC_MAX_W(%rdi), %eax
    test %eax, %eax
    jle 1f
    cmp $UI_MAX_WIN_W, %eax
    jle 2f
    mov $UI_MAX_WIN_W, %eax
2:  mov %eax, max_win_w(%rip)
1:
    mov APP_DESC_MAX_H(%rdi), %eax
    test %eax, %eax
    jle .uaad_done
    cmp $UI_MAX_WIN_H, %eax
    jle 2f
    mov $UI_MAX_WIN_H, %eax
2:  mov %eax, max_win_h(%rip)
.uaad_done:
    ret

# ------------------------------------------------------------------------------
# Callback trampolines
# ------------------------------------------------------------------------------
ui_call_on_init:
    mov ui_app_desc_ptr(%rip), %rax
    test %rax, %rax
    jz 1f
    mov APP_DESC_ON_INIT(%rax), %rax
    test %rax, %rax
    jz 1f
    jmp *%rax
1:  ret

ui_call_on_render:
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

ui_request_redraw:
    movl $1, ui_dirty(%rip)
    ret

# ------------------------------------------------------------------------------
# ui_compute_edge_cursor:
# Computes cursor kind (0=default, 1=ew, 2=ns, 3=nw, 4=ne, 5=sw, 6=se)
# for pointer (%edi = x, %esi = y) in %eax.
# ------------------------------------------------------------------------------
ui_compute_edge_cursor:
    push %rbx
    mov %edi, %ecx
    mov %esi, %edx
    xor %ebx, %ebx                       # 0 = default

    mov win_h(%rip), %eax
    sub $20, %eax
    cmp %eax, %edx
    jl .cec_chk_top

    cmp $20, %ecx
    jl .cec_bot_left
    mov win_w(%rip), %eax
    sub $20, %eax
    cmp %eax, %ecx
    jge .cec_bot_right
    mov $2, %ebx                         # ns
    jmp .cec_done

.cec_bot_left:
    mov $5, %ebx                         # sw
    jmp .cec_done

.cec_bot_right:
    mov $6, %ebx                         # se
    jmp .cec_done

.cec_chk_top:
    cmp $8, %edx
    jge .cec_chk_sides

    # Ignore headerbar buttons region (menu 8..44, close win_w-48..win_w-12)
    cmp $8, %ecx
    jl .cec_tl_or_edge
    cmp $44, %ecx
    jle .cec_done

    mov win_w(%rip), %eax
    sub $48, %eax
    cmp %eax, %ecx
    jl .cec_top_edge
    add $36, %eax
    cmp %eax, %ecx
    jle .cec_done

    mov $4, %ebx                         # ne
    jmp .cec_done

.cec_tl_or_edge:
    cmp $6, %ecx
    jl .cec_tl
    mov $2, %ebx
    jmp .cec_done
.cec_tl:
    mov $3, %ebx                         # nw
    jmp .cec_done

.cec_top_edge:
    mov $2, %ebx                         # ns
    jmp .cec_done

.cec_chk_sides:
    cmp $12, %ecx
    jge .cec_chk_right
    mov $1, %ebx                         # ew
    jmp .cec_done

.cec_chk_right:
    mov win_w(%rip), %eax
    sub $12, %eax
    cmp %eax, %ecx
    jl .cec_done
    mov $1, %ebx                         # ew

.cec_done:
    mov %ebx, %eax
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
# String & Integer Utilities
# ------------------------------------------------------------------------------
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
