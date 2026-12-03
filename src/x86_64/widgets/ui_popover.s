# ==============================================================================
# assembly-ui Widget: Chips, Badges & Popover Menus (src/widgets/ui_popover.s)
# ==============================================================================
.include "src/include/ui_defs.inc"
.include "src/include/ui_widgets.inc"

.global ui_chip_draw, ui_badge_draw, ui_popover_draw, ui_popover_hit

.extern draw_squircle, draw_string, gfx_measure_string

.section .text

# ------------------------------------------------------------------------------
# ui_chip_draw(%edi=x, %esi=y, %edx=w, %ecx=h, %r8=label, %r9d=selected)
# Draws a pill-shaped selectable filter chip (radius = h / 2).
# ------------------------------------------------------------------------------
ui_chip_draw:
    push %rbp
    mov %rsp, %rbp
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15

    mov %edi, %r12d                      # x
    mov %esi, %r13d                      # y
    mov %edx, %r14d                      # w
    mov %ecx, %r15d                      # h
    mov %r8, %rbx                        # label

    mov $COL_BTN_IDLE, %r8d
    mov $COL_BTN_BORDER, %eax
    test %r9d, %r9d
    jz 1f
    mov $COL_SEL_BG, %r8d
    mov $COL_ACCENT, %eax
1:  mov %eax, %r9d

    mov %r15d, %eax
    shr $1, %eax                         # pill radius = h / 2
    sub $8, %rsp
    mov %rax, (%rsp)
    call draw_squircle
    add $8, %rsp

    test %rbx, %rbx
    jz .ucd_ret

    mov %rbx, %rdi
    mov $1, %esi
    call gfx_measure_string

    mov %r14d, %edi
    sub %eax, %edi
    shr $1, %edi
    add %r12d, %edi                      # text_x

    mov %r15d, %esi
    sub $16, %esi
    shr $1, %esi
    add %r13d, %esi                      # text_y

    mov %rbx, %rdx
    mov $COL_TEXT_PRI, %r8d
    mov $1, %r9d
    call draw_string

.ucd_ret:
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# ui_badge_draw(%edi=x, %esi=y, %edx=w, %ecx=h, %r8=label, %r9d=bg_col, 16(%rbp)=accent_col)
# Draws a pill status badge with tinted fill, accent border, and centered text.
# ------------------------------------------------------------------------------
ui_badge_draw:
    push %rbp
    mov %rsp, %rbp
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15

    mov %edi, %r12d                      # x
    mov %esi, %r13d                      # y
    mov %edx, %r14d                      # w
    mov %ecx, %r15d                      # h
    mov %r8, %rbx                        # label

    mov %r9d, %r8d                       # fill = bg_col
    mov 16(%rbp), %r9d                   # border = accent_col
    test %r9d, %r9d
    jnz 1f
    mov $COL_BTN_BORDER, %r9d
1:
    mov %r15d, %eax
    shr $1, %eax                         # pill radius = h / 2
    sub $8, %rsp
    mov %rax, (%rsp)
    call draw_squircle
    add $8, %rsp

    test %rbx, %rbx
    jz .ubd_ret

    mov %rbx, %rdi
    mov $1, %esi
    call gfx_measure_string

    mov %r14d, %edi
    sub %eax, %edi
    shr $1, %edi
    add %r12d, %edi                      # text_x

    mov %r15d, %esi
    sub $16, %esi
    shr $1, %esi
    add %r13d, %esi                      # text_y

    mov 16(%rbp), %r8d
    test %r8d, %r8d
    jnz 2f
    mov $COL_TEXT_PRI, %r8d
2:  mov %rbx, %rdx
    mov $1, %r9d
    call draw_string

.ubd_ret:
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    leave
    ret

# ------------------------------------------------------------------------------
# ui_popover_draw(%rdi=&UI_POPOVER)
# Renders a floating popover menu card when PO_OPEN != 0.
# Layout: total_h = PO_COUNT * 32 + 12; item rect (x+6, y+8+i*32, w-12, 28).
# ------------------------------------------------------------------------------
ui_popover_draw:
    cmpl $0, PO_OPEN(%rdi)
    jne 1f
    ret
1:  mov PO_COUNT(%rdi), %eax
    test %eax, %eax
    jg 2f
    ret
2:
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15

    mov %rdi, %r12                       # r12 = &UI_POPOVER
    mov PO_X(%r12), %r13d                # x
    mov PO_Y(%r12), %r14d                # y
    mov PO_W(%r12), %r15d                # w

    # Popover container height = count * 32 + 12
    mov PO_COUNT(%r12), %ecx
    imul $32, %ecx, %ecx
    add $12, %ecx

    mov %r13d, %edi
    mov %r14d, %esi
    mov %r15d, %edx
    mov $COL_POPOVER_BG, %r8d
    mov $COL_POPOVER_BRD, %r9d
    sub $8, %rsp
    movq $12, (%rsp)
    call draw_squircle
    add $8, %rsp

    xor %ebx, %ebx                       # item index
.upd_loop:
    cmp PO_COUNT(%r12), %ebx
    jge .upd_done

    # Item background: selected -> COL_SEL_BG, hovered -> COL_POPOVER_HOV, idle -> COL_POPOVER_BG
    mov $COL_POPOVER_BG, %r8d
    cmp PO_HOVER(%r12), %ebx
    jne 1f
    mov $COL_POPOVER_HOV, %r8d
1:  cmp PO_SEL(%r12), %ebx
    jne 2f
    mov $COL_SEL_BG, %r8d
2:  mov %r8d, %r9d

    mov %r13d, %edi
    add $6, %edi                         # item_x = x + 6
    imul $32, %ebx, %esi
    add %r14d, %esi
    add $8, %esi                         # item_y = y + 8 + i*32
    mov %r15d, %edx
    sub $12, %edx                        # item_w = w - 12
    mov $28, %ecx
    sub $8, %rsp
    movq $7, (%rsp)
    call draw_squircle
    add $8, %rsp

    # Item label
    mov PO_ITEMS(%r12), %rax
    test %rax, %rax
    jz .upd_next
    mov (%rax, %rbx, 8), %rdx
    test %rdx, %rdx
    jz .upd_next

    mov %r13d, %edi
    add $16, %edi                        # text_x = x + 16
    imul $32, %ebx, %esi
    add %r14d, %esi
    add $14, %esi                        # text_y = y + 14 + i*32

    mov $COL_TEXT_PRI, %r8d
    cmp PO_DANGER_IDX(%r12), %ebx
    jne 3f
    mov $0xF66151, %r8d                  # Adwaita destructive action tint
3:  mov $1, %r9d
    call draw_string

.upd_next:
    inc %ebx
    jmp .upd_loop

.upd_done:
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    ret

# ------------------------------------------------------------------------------
# ui_popover_hit(%rdi=&UI_POPOVER, %esi=mx, %edx=my) -> %eax
# Returns item index (0..PO_COUNT-1) if PO_OPEN != 0 and hit, else -1.
# ------------------------------------------------------------------------------
ui_popover_hit:
    cmpl $0, PO_OPEN(%rdi)
    je .uph_none

    mov PO_COUNT(%rdi), %r8d
    test %r8d, %r8d
    jle .uph_none

    # Check horizontal bounds [PO_X + 6, PO_X + PO_W - 6)
    mov PO_X(%rdi), %eax
    add $6, %eax
    cmp %eax, %esi
    jl .uph_none
    mov PO_X(%rdi), %eax
    add PO_W(%rdi), %eax
    sub $6, %eax
    cmp %eax, %esi
    jge .uph_none

    xor %ecx, %ecx
.uph_loop:
    cmp %r8d, %ecx
    jge .uph_none

    imul $32, %ecx, %eax
    add PO_Y(%rdi), %eax
    add $8, %eax
    cmp %eax, %edx
    jl .uph_next
    add $28, %eax
    cmp %eax, %edx
    jge .uph_next

    mov %ecx, %eax
    ret

.uph_next:
    inc %ecx
    jmp .uph_loop

.uph_none:
    mov $-1, %eax
    ret
