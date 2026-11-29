# ==============================================================================
# assembly-ui Example Application: Interactive Counter & Theme Demo
# ==============================================================================
.include "src/ui_defs.inc"

.global _start

.extern ui_run, ui_quit, ui_request_redraw
.extern ui_start_drag, ui_headerbar_hit, ui_append_uint
.extern gfx_draw_window_bg, gfx_draw_headerbar, gfx_draw_button
.extern gfx_measure_string, draw_squircle, draw_string
.extern win_w, win_h, ui_is_wayland

.section .rodata

str_title:      .asciz "Assembly UI Demo"
str_appid:      .asciz "assembly-ui-demo"
str_sub:        .asciz "Pure x86_64 Wayland & X11"
str_be_wl:      .asciz "Backend: Wayland"
str_be_x11:     .asciz "Backend: X11"
str_cnt_pfx:    .asciz "Counter: "
str_btn_inc:    .asciz "+1 Count"
str_btn_rst:    .asciz "Reset"
str_btn_acc:    .asciz "Accent"
str_hint:       .asciz "Drag edges to resize | Keys: +/Space, R, Esc"

.align 8
app_desc:
    .quad str_title                      # title_ptr
    .quad str_appid                      # app_id_ptr
    .long 480                            # init_w
    .long 540                            # init_h
    .long 360                            # min_w
    .long 420                            # min_h
    .long 0                              # max_w (default 3840)
    .long 0                              # max_h (default 2160)
    .quad demo_init                      # on_init
    .quad demo_render                    # on_render
    .quad demo_motion                    # on_motion
    .quad demo_bpress                    # on_bpress
    .quad demo_brelease                  # on_brelease
    .quad demo_key                       # on_key
    .quad demo_resize                    # on_resize

.align 4
accent_palette:
    .long COL_ACCENT, COL_AMBER, 0x2EC27E
accent_hover:
    .long COL_ACC_HOV, 0xF5AE3E, 0x3FD691
accent_active:
    .long COL_ACC_ACT, 0xC67D10, 0x26A269

.section .data
.align 4

click_count:    .long 0
accent_idx:     .long 0
hover_id:       .long 0                  # 0=none, 1=menu, 2=close, 3=inc, 4=rst, 5=acc
active_id:      .long 0
hb_hover_mask:  .long 0

btn_y:          .long 340
btn_inc_x:      .long 36
btn_rst_x:      .long 176
btn_acc_x:      .long 316
btn_w:          .long 128
btn_h:          .long 54

cnt_buf:        .skip 64
size_buf:       .skip 64

.section .text

_start:
    mov %rsp, %rdi
    lea app_desc(%rip), %rsi
    jmp ui_run

demo_init:
demo_resize:
    # Responsive button row near bottom-center
    mov win_w(%rip), %eax
    sub $72, %eax                        # margins 24 + 24 + gaps 12 + 12 = 72
    xor %edx, %edx
    mov $3, %ecx
    div %ecx
    mov %eax, btn_w(%rip)

    mov $24, %ecx
    mov %ecx, btn_inc_x(%rip)
    add %eax, %ecx
    add $12, %ecx
    mov %ecx, btn_rst_x(%rip)
    add %eax, %ecx
    add $12, %ecx
    mov %ecx, btn_acc_x(%rip)

    mov win_h(%rip), %eax
    sub $130, %eax
    mov %eax, btn_y(%rip)
    ret

demo_render:
    push %rbp
    mov %rsp, %rbp
    push %r12
    push %r13

    mov $COL_BG, %edi
    mov $COL_WIN_BORDER, %esi
    call gfx_draw_window_bg

    lea str_title(%rip), %rdi
    mov $1, %esi
    mov hb_hover_mask(%rip), %edx
    call gfx_draw_headerbar

    # Main inset card (x=24, y=74, w=win_w-48, h=btn_y-94)
    mov $24, %edi
    mov $74, %esi
    mov win_w(%rip), %edx
    sub $48, %edx
    mov btn_y(%rip), %ecx
    sub $94, %ecx
    mov $COL_CARD_BG, %r8d
    mov $COL_CARD_BORDER, %r9d
    sub $8, %rsp
    movq $16, (%rsp)
    call draw_squircle
    add $8, %rsp

    # Subtitle centered
    lea str_sub(%rip), %rdi
    mov $1, %esi
    call gfx_measure_string
    mov win_w(%rip), %edi
    sub %eax, %edi
    shr $1, %edi
    mov $100, %esi
    lea str_sub(%rip), %rdx
    mov $COL_TEXT_SEC, %r8d
    mov $1, %r9d
    call draw_string

    # Format counter string: "Counter: <N>"
    lea cnt_buf(%rip), %rdi
    lea str_cnt_pfx(%rip), %rsi
    mov $9, %ecx
    rep movsb
    mov click_count(%rip), %eax
    call ui_append_uint
    movb $0, (%rdi)

    lea cnt_buf(%rip), %rdi
    mov $2, %esi
    call gfx_measure_string
    mov win_w(%rip), %edi
    sub %eax, %edi
    shr $1, %edi
    mov $146, %esi
    lea cnt_buf(%rip), %rdx
    mov $COL_TEXT_PRI, %r8d
    mov $2, %r9d
    call draw_string

    # Backend label
    lea str_be_x11(%rip), %r12
    cmpl $0, ui_is_wayland(%rip)
    je 1f
    lea str_be_wl(%rip), %r12
1:  mov %r12, %rdi
    mov $1, %esi
    call gfx_measure_string
    mov win_w(%rip), %edi
    sub %eax, %edi
    shr $1, %edi
    mov $204, %esi
    mov %r12, %rdx
    mov $COL_TEXT_SEC, %r8d
    mov $1, %r9d
    call draw_string

    # Window dimensions: "<W> x <H>"
    lea size_buf(%rip), %rdi
    mov win_w(%rip), %eax
    call ui_append_uint
    movb $' ', (%rdi); inc %rdi
    movb $'x', (%rdi); inc %rdi
    movb $' ', (%rdi); inc %rdi
    mov win_h(%rip), %eax
    call ui_append_uint
    movb $0, (%rdi)

    lea size_buf(%rip), %rdi
    mov $1, %esi
    call gfx_measure_string
    mov win_w(%rip), %edi
    sub %eax, %edi
    shr $1, %edi
    mov $230, %esi
    lea size_buf(%rip), %rdx
    mov $COL_TEXT_SEC, %r8d
    mov $1, %r9d
    call draw_string

    # Pick accent colors based on hover/active state of +1 button (id=3)
    mov accent_idx(%rip), %eax
    lea accent_palette(%rip), %rcx
    mov (%rcx, %rax, 4), %r9d
    cmpl $3, active_id(%rip)
    jne 1f
    lea accent_active(%rip), %rcx
    mov (%rcx, %rax, 4), %r9d
    jmp 2f
1:  cmpl $3, hover_id(%rip)
    jne 2f
    lea accent_hover(%rip), %rcx
    mov (%rcx, %rax, 4), %r9d
2:
    mov btn_inc_x(%rip), %edi
    mov btn_y(%rip), %esi
    mov btn_w(%rip), %edx
    mov btn_h(%rip), %ecx
    lea str_btn_inc(%rip), %r8
    pushq $1
    pushq $COL_BTN_BORDER
    call gfx_draw_button
    add $16, %rsp

    # Reset button (id=4)
    mov $COL_BTN_IDLE, %r9d
    cmpl $4, active_id(%rip)
    jne 1f
    mov $COL_BTN_ACTIVE, %r9d
    jmp 2f
1:  cmpl $4, hover_id(%rip)
    jne 2f
    mov $COL_BTN_HOVER, %r9d
2:
    mov btn_rst_x(%rip), %edi
    mov btn_y(%rip), %esi
    mov btn_w(%rip), %edx
    mov btn_h(%rip), %ecx
    lea str_btn_rst(%rip), %r8
    pushq $1
    pushq $COL_BTN_BORDER
    call gfx_draw_button
    add $16, %rsp

    # Accent button (id=5)
    mov $COL_BTN_IDLE, %r9d
    cmpl $5, active_id(%rip)
    jne 1f
    mov $COL_BTN_ACTIVE, %r9d
    jmp 2f
1:  cmpl $5, hover_id(%rip)
    jne 2f
    mov $COL_BTN_HOVER, %r9d
2:
    mov btn_acc_x(%rip), %edi
    mov btn_y(%rip), %esi
    mov btn_w(%rip), %edx
    mov btn_h(%rip), %ecx
    lea str_btn_acc(%rip), %r8
    pushq $1
    pushq $COL_BTN_BORDER
    call gfx_draw_button
    add $16, %rsp

    # Footer hint
    lea str_hint(%rip), %rdi
    mov $1, %esi
    call gfx_measure_string
    mov win_w(%rip), %edi
    sub %eax, %edi
    shr $1, %edi
    mov win_h(%rip), %esi
    sub $44, %esi
    lea str_hint(%rip), %rdx
    mov $COL_TEXT_SEC, %r8d
    mov $1, %r9d
    call draw_string

    pop %r13
    pop %r12
    leave
    ret

# Hit-test helper: returns 0..5 for hover_id/button
demo_hit_test:
    push %rdi
    push %rsi
    mov $1, %edx
    call ui_headerbar_hit
    pop %rsi
    pop %rdi
    cmp $HB_HIT_MENU, %eax;  je .dh_menu
    cmp $HB_HIT_CLOSE, %eax; je .dh_close

    mov btn_y(%rip), %eax
    cmp %eax, %esi; jl .dh_none
    add btn_h(%rip), %eax
    cmp %eax, %esi; jg .dh_none

    mov btn_inc_x(%rip), %eax
    cmp %eax, %edi; jl .dh_chk_rst
    add btn_w(%rip), %eax
    cmp %eax, %edi; jg .dh_chk_rst
    mov $3, %eax
    ret

.dh_chk_rst:
    mov btn_rst_x(%rip), %eax
    cmp %eax, %edi; jl .dh_chk_acc
    add btn_w(%rip), %eax
    cmp %eax, %edi; jg .dh_chk_acc
    mov $4, %eax
    ret

.dh_chk_acc:
    mov btn_acc_x(%rip), %eax
    cmp %eax, %edi; jl .dh_none
    add btn_w(%rip), %eax
    cmp %eax, %edi; jg .dh_none
    mov $5, %eax
    ret

.dh_menu:  mov $1, %eax; ret
.dh_close: mov $2, %eax; ret
.dh_none:  xor %eax, %eax; ret

demo_motion:
    call demo_hit_test
    cmp hover_id(%rip), %eax
    je .dm_done
    mov %eax, hover_id(%rip)
    movl $0, hb_hover_mask(%rip)
    cmp $1, %eax; jne 1f; movl $1, hb_hover_mask(%rip); jmp 2f
1:  cmp $2, %eax; jne 2f; movl $2, hb_hover_mask(%rip)
2:  call ui_request_redraw
.dm_done:
    ret

demo_bpress:
    push %rdi
    push %rsi
    mov $1, %edx
    call ui_headerbar_hit
    pop %rsi
    pop %rdi
    cmp $HB_HIT_CLOSE, %eax
    je ui_quit
    cmp $HB_HIT_DRAG, %eax
    je .db_drag

    call demo_hit_test
    mov %eax, active_id(%rip)
    cmp $1, %eax; je .db_acc
    cmp $3, %eax; je .db_inc
    cmp $4, %eax; je .db_rst
    cmp $5, %eax; je .db_acc
    jmp .db_redraw

.db_drag:
    jmp ui_start_drag

.db_inc:
    incl click_count(%rip)
    jmp .db_redraw
.db_rst:
    movl $0, click_count(%rip)
    jmp .db_redraw
.db_acc:
    mov accent_idx(%rip), %eax
    inc %eax
    cmp $3, %eax
    jl 1f
    xor %eax, %eax
1:  mov %eax, accent_idx(%rip)
.db_redraw:
    jmp ui_request_redraw

demo_brelease:
    cmpl $0, active_id(%rip)
    je 1f
    movl $0, active_id(%rip)
    jmp ui_request_redraw
1:  ret

demo_key:
    # %edi = X11 keycode (evdev + 8), %esi = shift
    cmp $9, %edi;  je ui_quit            # Esc
    cmp $24, %edi; je ui_quit            # Q
    cmp $65, %edi; je .dk_inc            # Space
    cmp $111, %edi; je .dk_inc           # Up
    cmp $86, %edi; je .dk_inc            # Numpad +
    cmp $21, %edi; jne 1f                # '=' / '+'
    test %esi, %esi
    jnz .dk_inc
1:
    cmp $27, %edi; je .dk_rst            # R
    ret
.dk_inc:
    incl click_count(%rip)
    jmp ui_request_redraw
.dk_rst:
    movl $0, click_count(%rip)
    jmp ui_request_redraw
