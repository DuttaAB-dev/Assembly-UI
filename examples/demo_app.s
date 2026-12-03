# ==============================================================================
# assembly-ui Example Application: Interactive Component Gallery
#
# A Libadwaita + Flutter Gallery inspired showcase of the assembly-ui
# framework: left navigation sidebar for every widget/primitive, live
# interactive stage on the right, and a collapsible x86_64 sample code drawer.
# ==============================================================================
.include "src/ui_defs.inc"

.global _start

.extern ui_run, ui_quit, ui_request_redraw
.extern ui_start_drag, ui_headerbar_hit, ui_append_uint, ui_parse_uint, ui_strlen
.extern gfx_draw_window_bg, gfx_draw_headerbar, gfx_draw_button
.extern gfx_measure_glyph, gfx_measure_string
.extern draw_rect, blend_pixel, draw_squircle, draw_glyph, draw_string
.extern draw_clock_icon, draw_close_icon
.extern win_w, win_h, ptr_x, ptr_y, ui_is_wayland, ui_initial_rsp

# Local UI palette tokens
.equ COL_SIDEBAR_SEL,   0x2E3B4E
.equ COL_CODE_BG,       0x161616
.equ COL_CODE_CMT,      0x7A7F8A
.equ COL_GREEN,         0x2EC27E
.equ COL_GREEN_HOV,     0x3FD691
.equ COL_GREEN_ACT,     0x26A269

# Hit IDs
.equ HIT_NONE,          0
.equ HIT_SIDEBAR_BASE,  100              # 100..106
.equ HIT_CODE_TOGGLE,   200
.equ HIT_POP_BASE,      300              # 300..302
.equ HIT_STAGE_BASE,    10               # 10..29

.equ NUM_COMPONENTS,    7
.equ SIDEBAR_W,         224
.equ CODE_DRAWER_H,     172

.section .rodata

str_title:      .asciz "Assembly UI Gallery"
str_appid:      .asciz "assembly-ui-demo"
str_comp_hdr:   .asciz "COMPONENTS"
str_fw_ver:     .asciz "assembly-ui v1.0.0"
str_be_wl:      .asciz "Wayland (Native)"
str_be_x11:     .asciz "X11 (Socket)"
str_show_code:  .asciz "<> Show Code"
str_hide_code:  .asciz "<> Hide Code"
str_code_hdr:   .asciz "Sample Assembly (x86_64)"
str_code_tag:   .asciz "Pure GNU as"
str_footer_kb:  .asciz "Keys: 1-7 Select  |  Up/Down Navigate  |  C Toggle Code  |  R Reset  |  Esc Quit"

# Popover menu labels
str_pop_code:   .asciz "Toggle Sample Code (C)"
str_pop_reset:  .asciz "Reset Demo State (R)"
str_pop_quit:   .asciz "Quit Gallery (Esc)"

# Sidebar & component titles / API signatures
str_nav_0:      .asciz "Buttons"
str_nav_1:      .asciz "Squircles"
str_nav_2:      .asciz "Typography"
str_nav_3:      .asciz "HeaderBar"
str_nav_4:      .asciz "Primitives"
str_nav_5:      .asciz "Palette"
str_nav_6:      .asciz "Events"

str_ico_aa:     .asciz "Aa"
str_ico_ev:     .asciz ">_"

str_title_0:    .asciz "Buttons"
str_title_1:    .asciz "Squircles & Cards"
str_title_2:    .asciz "Typography & Glyphs"
str_title_3:    .asciz "HeaderBar & Window"
str_title_4:    .asciz "Icons & Primitives"
str_title_5:    .asciz "Adwaita Color Palette"
str_title_6:    .asciz "Events & Input"

str_sig_0:      .asciz "gfx_draw_button(x, y, w, h, label, fill, border, scale)"
str_sig_1:      .asciz "draw_squircle(x, y, w, h, fill, border, radius)  [2x2 SSAA]"
str_sig_2:      .asciz "draw_string(x, y, str, color, scale)  /  gfx_measure_string"
str_sig_3:      .asciz "gfx_draw_headerbar(title, show_menu, hover)  /  ui_headerbar_hit"
str_sig_4:      .asciz "draw_rect / blend_pixel / draw_clock_icon / draw_close_icon"
str_sig_5:      .asciz "Libadwaita Dark Theme tokens (COL_*) from src/ui_defs.inc"
str_sig_6:      .asciz "ui_app_desc callbacks: on_motion, on_bpress, on_key, on_resize"

# Demo 0 (Buttons) strings
str_b0_lbl:     .asciz "Primary"
str_b1_lbl:     .asciz "Default"
str_b2_lbl:     .asciz "Delete"
str_b3_lbl:     .asciz "Amber"
str_b_none:     .asciz "None"
str_b_stat_p1:  .asciz "Last pressed: "
str_b_stat_p2:  .asciz "  |  Total clicks: "
str_b_scale1:   .asciz "Scale: 1x"
str_b_scale2:   .asciz "Scale: 2x"
str_b_brd_on:   .asciz "Border: On"
str_b_brd_off:  .asciz "Border: Off"
str_b_theme:    .asciz "Accent"
str_b_reset:    .asciz "Reset"
str_b_states:   .asciz "Button State Comparison (Idle / Hover / Active):"
str_b_st_idle:  .asciz "Idle"
str_b_st_hov:   .asciz "Hovered"
str_b_st_act:   .asciz "Pressed"

# Demo 1 (Squircles) strings
str_sq_r_pfx:   .asciz "r = "
str_sq_r_sfx:   .asciz " px  (2x2 SSAA)"
str_sq_r_zero:  .asciz "r = 0 px  (draw_rect fallback)"
str_sq_rad_m:   .asciz "Radius -"
str_sq_rad_p:   .asciz "Radius +"
str_sq_f0:      .asciz "Fill: Card"
str_sq_f1:      .asciz "Fill: Accent"
str_sq_f2:      .asciz "Fill: Amber"
str_sq_f3:      .asciz "Fill: Dark"
str_sq_b0:      .asciz "Brd: Subtle"
str_sq_b1:      .asciz "Brd: Bright"
str_sq_b2:      .asciz "Brd: Accent"
str_sq_b3:      .asciz "Brd: None"
str_sq_cmp:     .asciz "Corner Radius Comparison:"
str_sq_c0:      .asciz "r = 0"
str_sq_c1:      .asciz "r = 8"
str_sq_c2:      .asciz "r = 16"
str_sq_c3:      .asciz "r = 28"

# Demo 2 (Typography) strings
str_ty_s0:      .asciz "Hello, Assembly-UI!"
str_ty_s1:      .asciz "0123456789  +-*/="
str_ty_s2:      .asciz "Wayland + X11 Pure"
str_ty_s3:      .asciz "x86_64 GNU Assembly"
str_ty_m_sc:    .asciz "Scale: "
str_ty_m_w:     .asciz "x   Width: "
str_ty_m_px:    .asciz " px   Len: "
str_ty_b_sc1:   .asciz "Scale: 1x"
str_ty_b_sc2:   .asciz "Scale: 2x"
str_ty_b_sc3:   .asciz "Scale: 3x"
str_ty_c0:      .asciz "Color: White"
str_ty_c1:      .asciz "Color: Muted"
str_ty_c2:      .asciz "Color: Blue"
str_ty_c3:      .asciz "Color: Amber"
str_ty_next:    .asciz "Next Text"
str_ty_gly_lbl: .asciz "Custom UI glyphs (127..136):"
str_ty_sc_cmp:  .asciz "Scale 1 (16px)"
str_ty_sc2_cmp: .asciz "Scale 2 (32px)"

# Demo 3 (HeaderBar) strings
str_hb_t0:      .asciz "My Assembly App"
str_hb_t1:      .asciz "System Monitor"
str_hb_t2:      .asciz "Preferences"
str_hb_h0:      .asciz "Click or hover mini bar -> HB_HIT_NONE (0)"
str_hb_h1:      .asciz "Hit test result -> HB_HIT_MENU (1)"
str_hb_h2:      .asciz "Hit test result -> HB_HIT_CLOSE (2)"
str_hb_h3:      .asciz "Hit test result -> HB_HIT_DRAG (3)"
str_hb_m_on:    .asciz "Menu Btn: Shown"
str_hb_m_off:   .asciz "Menu Btn: Hidden"
str_hb_cyc:     .asciz "Cycle Title"
str_hb_rst:     .asciz "Clear Hit"
str_hb_host_wl: .asciz "Host Session: Native Wayland (wl_compositor + wl_shm + xdg_toplevel)"
str_hb_host_x11:.asciz "Host Session: Direct X11 Socket (/tmp/.X11-unix/X0 + SHAPE)"
str_hb_geom:    .asciz "Host Window Geometry: "

# Demo 4 (Primitives) strings
str_pr_mix_hdr: .asciz "blend_pixel Mixer"
str_pr_alp_pfx: .asciz "Alpha: "
str_pr_alp_mid: .asciz "/255 -> 0x"
str_pr_ico_hdr: .asciz "Vector & Rect Icons"
str_pr_i0:      .asciz "draw_clock_icon"
str_pr_i1:      .asciz "draw_close_icon"
str_pr_i2:      .asciz "draw_rect (menu)"
str_pr_i3:      .asciz "draw_rect (bars)"
str_pr_sel_pfx: .asciz "Selected: "
str_pr_am:      .asciz "Alpha -"
str_pr_ap:      .asciz "Alpha +"
str_pr_swap:    .asciz "Swap FG/BG"
str_pr_ramp:    .asciz "Alpha Blend Ramp (0..255 via blend_pixel):"

# Demo 5 (Palette) strings
str_pal_n0:     .asciz "COL_BG"
str_pal_n1:     .asciz "COL_CARD_BG"
str_pal_n2:     .asciz "COL_BTN_IDLE"
str_pal_n3:     .asciz "COL_BTN_HOVER"
str_pal_n4:     .asciz "COL_ACCENT"
str_pal_n5:     .asciz "COL_DEST"
str_pal_n6:     .asciz "COL_AMBER"
str_pal_n7:     .asciz "COL_POPOVER_BG"
str_pal_s0:     .asciz "BG"
str_pal_s1:     .asciz "Card"
str_pal_s2:     .asciz "Idle"
str_pal_s3:     .asciz "Hover"
str_pal_s4:     .asciz "Accent"
str_pal_s5:     .asciz "Dest"
str_pal_s6:     .asciz "Amber"
str_pal_s7:     .asciz "Popover"
str_pal_hex:    .asciz "   Hex: 0x"
str_pal_pri:    .asciz "Primary Text (#FFFFFF)"
str_pal_sec:    .asciz "Secondary (#8E8E93)"
str_pal_hier:   .asciz "Surface Layering (COL_BG -> COL_CARD_BG -> COL_BTN_IDLE -> COL_ACCENT):"
str_pal_card:   .asciz "Card Surface"
str_pal_btn:    .asciz "Button"
str_pal_act:    .asciz "Accent"

# Demo 6 (Events) strings
str_ev_hint:    .asciz "Move & click inside sandbox  |  Press any key"
str_ev_ptr:     .asciz "Pointer: ("
str_ev_comma:   .asciz ", "
str_ev_rpar:    .asciz ")  "
str_ev_dn:      .asciz "Pressed  "
str_ev_up:      .asciz "Released "
str_ev_clk:     .asciz "  Clicks: "
str_ev_key:     .asciz "Last keycode: "
str_ev_shf:     .asciz "  Shift: "
str_ev_win:     .asciz "  Window: "
str_ev_x:       .asciz "x"
str_ev_cb1:     .asciz "Lifecycle Hooks:  on_init  |  on_render  |  on_resize"
str_ev_cb2:     .asciz "Input Hooks:      on_motion  |  on_bpress  |  on_brelease  |  on_key"

# Sample Assembly Code Snippets (6 lines per component)
c0_l0: .asciz "mov $COL_ACCENT, %r9d        # button fill color"
c0_l1: .asciz "lea str_label(%rip), %r8     # null-terminated label"
c0_l2: .asciz "mov $40, %edi; mov $180, %esi # x, y position"
c0_l3: .asciz "mov $140, %edx; mov $46, %ecx # w, h dimensions"
c0_l4: .asciz "pushq $1                     # font scale (1 or 2)"
c0_l5: .asciz "pushq $COL_BTN_BORDER        # border color; call gfx_draw_button"

c1_l0: .asciz "mov $24, %edi; mov $74, %esi # x, y top-left"
c1_l1: .asciz "mov $320, %edx; mov $120, %ecx # width, height"
c1_l2: .asciz "mov $COL_CARD_BG, %r8d       # interior fill (0x1E1E1E)"
c1_l3: .asciz "mov $COL_CARD_BORDER, %r9d   # 1px SSAA border color"
c1_l4: .asciz "sub $8, %rsp; movq $16, (%rsp) # corner radius = 16px"
c1_l5: .asciz "call draw_squircle           # 2x2 subpixel antialiased"

c2_l0: .asciz "lea str_hello(%rip), %rdi    # string pointer"
c2_l1: .asciz "mov $2, %esi                 # scale: 1 (16px), 2 (32px), 3 (48px)"
c2_l2: .asciz "call gfx_measure_string      # %eax = pixel width"
c2_l3: .asciz "mov $40, %edi; mov $120, %esi # target x, y"
c2_l4: .asciz "lea str_hello(%rip), %rdx    # text pointer"
c2_l5: .asciz "mov $COL_TEXT_PRI, %r8d; mov $2, %r9d; call draw_string"

c3_l0: .asciz "mov $COL_BG, %edi; mov $COL_WIN_BORDER, %esi"
c3_l1: .asciz "call gfx_draw_window_bg      # 16px rounded CSD window"
c3_l2: .asciz "lea str_title(%rip), %rdi    # centered title string"
c3_l3: .asciz "mov $1, %esi                 # show_menu_btn = 1"
c3_l4: .asciz "mov hb_hover(%rip), %edx     # bit0=menu, bit1=close"
c3_l5: .asciz "call gfx_draw_headerbar      # hit-test via ui_headerbar_hit"

c4_l0: .asciz "mov $0x1E1E1E, %edi          # bg pixel (0x00RRGGBB)"
c4_l1: .asciz "mov $0x3584E4, %esi          # fg pixel (COL_ACCENT)"
c4_l2: .asciz "mov $128, %edx               # alpha 0..255"
c4_l3: .asciz "call blend_pixel             # %eax = blended pixel"
c4_l4: .asciz "mov $100, %edi; mov $100, %esi # center_x, center_y"
c4_l5: .asciz "call draw_clock_icon         # or draw_close_icon / draw_rect"

c5_l0: .asciz ".include \"src/ui_defs.inc\"   # Adwaita Dark color tokens"
c5_l1: .asciz "# COL_BG=0x242424  COL_CARD_BG=0x1E1E1E  COL_SEP=0x303030"
c5_l2: .asciz "# COL_BTN_IDLE=0x323232      COL_BTN_HOVER=0x3D3D3D"
c5_l3: .asciz "# COL_ACCENT=0x3584E4        COL_DEST=0xE01B24"
c5_l4: .asciz "# COL_AMBER=0xED9A1E         COL_POPOVER_BG=0x2A2A2A"
c5_l5: .asciz "mov $COL_ACCENT, %edi        # pass directly to draw_* / gfx_*"

c6_l0: .asciz "_start:"
c6_l1: .asciz "    mov %rsp, %rdi           # initial stack (argc/argv/envp)"
c6_l2: .asciz "    lea app_desc(%rip), %rsi # ui_app_desc callback table"
c6_l3: .asciz "    jmp ui_run               # auto Wayland -> X11 + --dump"
c6_l4: .asciz "# Callbacks: on_motion(x,y), on_bpress(x,y), on_brelease(x,y)"
c6_l5: .asciz "#            on_key(keycode, shift), on_resize(w, h)"

.align 8
app_desc:
    .quad str_title                      # title_ptr
    .quad str_appid                      # app_id_ptr
    .long 920                            # init_w
    .long 660                            # init_h
    .long 760                            # min_w
    .long 540                            # min_h
    .long 0                              # max_w (default 3840)
    .long 0                              # max_h (default 2160)
    .quad demo_init                      # on_init
    .quad demo_render                    # on_render
    .quad demo_motion                    # on_motion
    .quad demo_bpress                    # on_bpress
    .quad demo_brelease                  # on_brelease
    .quad demo_key                       # on_key
    .quad demo_resize                    # on_resize

nav_labels:
    .quad str_nav_0, str_nav_1, str_nav_2, str_nav_3, str_nav_4, str_nav_5, str_nav_6
comp_titles:
    .quad str_title_0, str_title_1, str_title_2, str_title_3, str_title_4, str_title_5, str_title_6
comp_sigs:
    .quad str_sig_0, str_sig_1, str_sig_2, str_sig_3, str_sig_4, str_sig_5, str_sig_6

code_snippets:
    .quad c0_l0, c0_l1, c0_l2, c0_l3, c0_l4, c0_l5
    .quad c1_l0, c1_l1, c1_l2, c1_l3, c1_l4, c1_l5
    .quad c2_l0, c2_l1, c2_l2, c2_l3, c2_l4, c2_l5
    .quad c3_l0, c3_l1, c3_l2, c3_l3, c3_l4, c3_l5
    .quad c4_l0, c4_l1, c4_l2, c4_l3, c4_l4, c4_l5
    .quad c5_l0, c5_l1, c5_l2, c5_l3, c5_l4, c5_l5
    .quad c6_l0, c6_l1, c6_l2, c6_l3, c6_l4, c6_l5

btn_labels:
    .quad str_b0_lbl, str_b1_lbl, str_b2_lbl, str_b3_lbl

sq_radii:
    .long 0, 4, 8, 12, 16, 24, 32, 44
sq_fills:
    .long 0x161616, COL_ACCENT, COL_AMBER, 0x2A2A2A
sq_borders:
    .long COL_CARD_BORDER, 0x666666, COL_ACCENT, 0
sq_fill_names:
    .quad str_sq_f0, str_sq_f1, str_sq_f2, str_sq_f3
sq_brd_names:
    .quad str_sq_b0, str_sq_b1, str_sq_b2, str_sq_b3
sq_cmp_radii:
    .long 0, 8, 16, 28
sq_cmp_names:
    .quad str_sq_c0, str_sq_c1, str_sq_c2, str_sq_c3

ty_samples:
    .quad str_ty_s0, str_ty_s1, str_ty_s2, str_ty_s3
ty_colors:
    .long COL_TEXT_PRI, COL_TEXT_SEC, COL_ACCENT, COL_AMBER
ty_color_names:
    .quad str_ty_c0, str_ty_c1, str_ty_c2, str_ty_c3
ty_scale_names:
    .quad str_ty_b_sc1, str_ty_b_sc2, str_ty_b_sc3

hb_titles:
    .quad str_hb_t0, str_hb_t1, str_hb_t2
hb_hit_strs:
    .quad str_hb_h0, str_hb_h1, str_hb_h2, str_hb_h3

pr_icon_names:
    .quad str_pr_i0, str_pr_i1, str_pr_i2, str_pr_i3
pr_mix_pairs:
    .long COL_CARD_BG, COL_ACCENT, COL_AMBER, COL_DEST, 0x161616, COL_GREEN

pal_colors:
    .long COL_BG, COL_CARD_BG, COL_BTN_IDLE, COL_BTN_HOVER
    .long COL_ACCENT, COL_DEST, COL_AMBER, COL_POPOVER_BG
pal_names:
    .quad str_pal_n0, str_pal_n1, str_pal_n2, str_pal_n3
    .quad str_pal_n4, str_pal_n5, str_pal_n6, str_pal_n7
pal_shorts:
    .quad str_pal_s0, str_pal_s1, str_pal_s2, str_pal_s3
    .quad str_pal_s4, str_pal_s5, str_pal_s6, str_pal_s7

accent_palette:
    .long COL_ACCENT, COL_AMBER, COL_GREEN
accent_hover:
    .long COL_ACC_HOV, 0xF5AE3E, COL_GREEN_HOV
accent_active:
    .long COL_ACC_ACT, 0xC67D10, COL_GREEN_ACT

hex_digits:
    .ascii "0123456789ABCDEF"

.section .data
.align 8

active_tab:     .long 0                  # 0..6
show_code:      .long 0                  # 0 or 1
menu_open:      .long 0                  # 0 or 1
hover_id:       .long 0
active_id:      .long 0
hb_hover_mask:  .long 0

# Stage geometry
stage_x:        .long 244
stage_y:        .long 126
stage_w:        .long 652
stage_h:        .long 510
code_y:         .long 464

# Demo 0 (Buttons) state
btn_clicks:     .long 0
btn_last_idx:   .long -1
btn_scale_opt:  .long 1                  # 1 or 2
btn_border_on:  .long 1
btn_accent_idx: .long 0

# Demo 1 (Squircles) state
sq_rad_idx:     .long 4                  # default 16px
sq_fill_idx:    .long 0
sq_brd_idx:     .long 0

# Demo 2 (Typography) state
ty_scale_idx:   .long 1                  # 0->1x, 1->2x, 2->3x
ty_color_idx:   .long 0
ty_sample_idx:  .long 0

# Demo 3 (HeaderBar) state
hb_demo_menu:   .long 1
hb_demo_title:  .long 0
hb_demo_hit:    .long 0

# Demo 4 (Primitives) state
pr_alpha:       .long 128
pr_pair_idx:    .long 0
pr_icon_sel:    .long 0

# Demo 5 (Palette) state
pal_sel:        .long 4                  # default COL_ACCENT

# Demo 6 (Events) state
ev_box_x:       .long 0
ev_box_y:       .long 0
ev_box_w:       .long 0
ev_box_h:       .long 0
ev_ptr_in:      .long 0
ev_ptr_x:       .long 0
ev_ptr_y:       .long 0
ev_btn_down:    .long 0
ev_clicks:      .long 0
ev_last_key:    .long 0
ev_last_shift:  .long 0

# Hit-test rectangle registry: up to 32 entries x 24 bytes
hit_count:      .long 0
.align 8
hit_rects:      .skip 32 * 24

txt_buf:        .skip 128

.section .text

# ------------------------------------------------------------------------------
# Entry Point & Init
# ------------------------------------------------------------------------------
_start:
    mov %rsp, %rdi
    lea app_desc(%rip), %rsi
    jmp ui_run

demo_init:
    # Optional headless preview args: --dump <file> <w> <h> [tab 0..6] [c|m]
    mov ui_initial_rsp(%rip), %rax
    test %rax, %rax
    jz .di_done
    mov (%rax), %rcx
    cmp $6, %rcx
    jl .di_done
    mov 48(%rax), %rdi                   # argv[5]
    call ui_parse_uint
    cmp $NUM_COMPONENTS, %eax
    jge 1f
    mov %eax, active_tab(%rip)
1:  mov ui_initial_rsp(%rip), %rax
    mov (%rax), %rcx
    cmp $7, %rcx
    jl .di_done
    mov 56(%rax), %rdi                   # argv[6]
    cmpb $'c', (%rdi); jne 2f
    movl $1, show_code(%rip); jmp .di_done
2:  cmpb $'m', (%rdi); jne .di_done
    movl $1, menu_open(%rip)
.di_done:
demo_resize:
    jmp rebuild_layout

# ------------------------------------------------------------------------------
# String & Hex Helpers
# ------------------------------------------------------------------------------
append_cstr:
    movzbl (%rsi), %eax
    test %al, %al
    jz 1f
    movb %al, (%rdi)
    inc %rdi
    inc %rsi
    jmp append_cstr
1:  movb $0, (%rdi)
    ret

append_hex6:
    push %rbx
    lea hex_digits(%rip), %rbx
    mov $20, %ecx
1:  mov %eax, %edx
    shr %cl, %edx
    and $0xF, %edx
    movzbl (%rbx, %rdx), %edx
    movb %dl, (%rdi)
    inc %rdi
    sub $4, %ecx
    jns 1b
    movb $0, (%rdi)
    pop %rbx
    ret

# ------------------------------------------------------------------------------
# Hit-Test Registry
# ------------------------------------------------------------------------------
add_hit_rect:
    mov hit_count(%rip), %eax
    cmp $32, %eax
    jge .ahr_done
    imul $24, %eax, %r9d
    lea hit_rects(%rip), %r10
    add %r9, %r10
    mov %edi, (%r10)
    mov %esi, 4(%r10)
    mov %edx, 8(%r10)
    mov %ecx, 12(%r10)
    mov %r8d, 16(%r10)
    incl hit_count(%rip)
.ahr_done:
    ret

lookup_hit_rect:
    mov hit_count(%rip), %ecx
    dec %ecx
.lhr_loop:
    test %ecx, %ecx
    jl .lhr_none
    imul $24, %ecx, %eax
    lea hit_rects(%rip), %r8
    add %rax, %r8

    mov (%r8), %edx
    cmp %edx, %edi; jl .lhr_next
    add 8(%r8), %edx
    cmp %edx, %edi; jge .lhr_next

    mov 4(%r8), %edx
    cmp %edx, %esi; jl .lhr_next
    add 12(%r8), %edx
    cmp %edx, %esi; jge .lhr_next

    mov 16(%r8), %eax
    ret
.lhr_next:
    dec %ecx
    jmp .lhr_loop
.lhr_none:
    xor %eax, %eax
    ret

# ------------------------------------------------------------------------------
# rebuild_layout
# ------------------------------------------------------------------------------
rebuild_layout:
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15

    movl $0, hit_count(%rip)

    movl $244, stage_x(%rip)
    movl $126, stage_y(%rip)
    mov win_w(%rip), %eax
    sub $268, %eax
    mov %eax, stage_w(%rip)

    cmpl $0, show_code(%rip)
    jne .rl_with_code
    mov win_h(%rip), %eax
    sub $150, %eax
    mov %eax, stage_h(%rip)
    jmp .rl_reg_sidebar
.rl_with_code:
    mov win_h(%rip), %eax
    sub $20, %eax
    sub $CODE_DRAWER_H, %eax
    mov %eax, code_y(%rip)
    sub $138, %eax
    mov %eax, stage_h(%rip)

.rl_reg_sidebar:
    xor %ebx, %ebx
.rl_sb_loop:
    cmp $NUM_COMPONENTS, %ebx
    jge .rl_reg_code_btn
    mov $12, %edi
    imul $44, %ebx, %esi
    add $94, %esi
    mov $200, %edx
    mov $38, %ecx
    mov $HIT_SIDEBAR_BASE, %r8d
    add %ebx, %r8d
    call add_hit_rect
    inc %ebx
    jmp .rl_sb_loop

.rl_reg_code_btn:
    mov win_w(%rip), %edi; sub $146, %edi
    mov $68, %esi; mov $122, %edx; mov $34, %ecx
    mov $HIT_CODE_TOGGLE, %r8d
    call add_hit_rect

    mov active_tab(%rip), %eax
    cmp $0, %eax; je .rl_tab0
    cmp $1, %eax; je .rl_tab1
    cmp $2, %eax; je .rl_tab2
    cmp $3, %eax; je .rl_tab3
    cmp $4, %eax; je .rl_tab4
    cmp $5, %eax; je .rl_tab5
    cmp $6, %eax; je .rl_tab6
    jmp .rl_reg_popover

.rl_tab0:
    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $52, %r14d
    xor %ebx, %ebx
1:  cmp $4, %ebx; jge 2f
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $46, %ecx
    mov $HIT_STAGE_BASE, %r8d; add %ebx, %r8d
    call add_hit_rect
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b
2:
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $124, %r14d
    xor %ebx, %ebx
1:  cmp $4, %ebx; jge .rl_reg_popover
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    mov $HIT_STAGE_BASE + 4, %r8d; add %ebx, %r8d
    call add_hit_rect
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rl_tab1:
.rl_tab2:
    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $142, %r14d
    xor %ebx, %ebx
1:  cmp $4, %ebx; jge .rl_reg_popover
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    mov $HIT_STAGE_BASE, %r8d; add %ebx, %r8d
    call add_hit_rect
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rl_tab3:
    mov stage_x(%rip), %r12d; add $24, %r12d
    mov stage_y(%rip), %r13d; add $16, %r13d
    mov stage_w(%rip), %r14d; sub $48, %r14d

    mov %r12d, %edi; mov %r13d, %esi; mov %r14d, %edx; mov $50, %ecx
    mov $HIT_STAGE_BASE + 2, %r8d; call add_hit_rect

    cmpl $0, hb_demo_menu(%rip); je 1f
    mov %r12d, %edi; add $12, %edi; mov %r13d, %esi; add $8, %esi
    mov $36, %edx; mov $34, %ecx; mov $HIT_STAGE_BASE, %r8d
    call add_hit_rect
1:
    mov %r12d, %edi; add %r14d, %edi; sub $48, %edi
    mov %r13d, %esi; add $8, %esi
    mov $36, %edx; mov $34, %ecx; mov $HIT_STAGE_BASE + 1, %r8d
    call add_hit_rect

    mov stage_w(%rip), %eax; sub $64, %eax
    xor %edx, %edx; mov $3, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $150, %r14d
    xor %ebx, %ebx
1:  cmp $3, %ebx; jge .rl_reg_popover
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    mov $HIT_STAGE_BASE + 3, %r8d; add %ebx, %r8d
    call add_hit_rect
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rl_tab4:
    mov stage_w(%rip), %eax; sub $52, %eax; shr $1, %eax
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $32, %r13d; add %r12d, %r13d
    mov %r12d, %eax; sub $10, %eax; shr $1, %eax
    mov %eax, %r14d

    xor %ebx, %ebx
1:  cmp $4, %ebx; jge 2f
    mov %ebx, %eax; and $1, %eax
    mov %r14d, %edx; add $10, %edx; imul %edx, %eax
    add %r13d, %eax; mov %eax, %edi

    mov %ebx, %esi; shr $1, %esi; imul $48, %esi
    add stage_y(%rip), %esi; add $42, %esi

    mov %r14d, %edx; mov $40, %ecx
    mov $HIT_STAGE_BASE + 3, %r8d; add %ebx, %r8d
    call add_hit_rect
    inc %ebx; jmp 1b
2:
    mov stage_w(%rip), %eax; sub $64, %eax
    xor %edx, %edx; mov $3, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $150, %r14d
    xor %ebx, %ebx
1:  cmp $3, %ebx; jge .rl_reg_popover
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    mov $HIT_STAGE_BASE, %r8d; add %ebx, %r8d
    call add_hit_rect
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rl_tab5:
    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d
    xor %ebx, %ebx
1:  cmp $8, %ebx; jge .rl_reg_popover
    mov %ebx, %eax; and $3, %eax
    mov %r12d, %edx; add $12, %edx; imul %edx, %eax
    add stage_x(%rip), %eax; add $20, %eax; mov %eax, %edi

    mov %ebx, %esi; shr $2, %esi; imul $52, %esi
    add stage_y(%rip), %esi; add $18, %esi

    mov %r12d, %edx; mov $42, %ecx
    mov $HIT_STAGE_BASE, %r8d; add %ebx, %r8d
    call add_hit_rect
    inc %ebx; jmp 1b

.rl_tab6:
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $18, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $114, %ecx
    mov %edi, ev_box_x(%rip); mov %esi, ev_box_y(%rip)
    mov %edx, ev_box_w(%rip); mov %ecx, ev_box_h(%rip)
    mov $HIT_STAGE_BASE, %r8d
    call add_hit_rect

.rl_reg_popover:
    cmpl $0, menu_open(%rip); je .rl_done
    xor %ebx, %ebx
1:  cmp $3, %ebx; jge .rl_done
    mov $18, %edi
    imul $38, %ebx, %esi; add $62, %esi
    mov $204, %edx; mov $34, %ecx
    mov $HIT_POP_BASE, %r8d; add %ebx, %r8d
    call add_hit_rect
    inc %ebx; jmp 1b

.rl_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ------------------------------------------------------------------------------
# pick_button_fill(%edi=hit_id, %esi=idle, %edx=hover, %ecx=active) -> %eax
# ------------------------------------------------------------------------------
pick_button_fill:
    cmp active_id(%rip), %edi; jne 1f; mov %ecx, %eax; ret
1:  cmp hover_id(%rip), %edi; jne 2f; mov %edx, %eax; ret
2:  mov %esi, %eax; ret

# ------------------------------------------------------------------------------
# draw_nav_icon(%edi=tab_idx 0..6, %esi=y_top, %edx=is_selected)
# Renders handcrafted miniature framework icons at x=22..36 for sidebar items.
# ------------------------------------------------------------------------------
draw_nav_icon:
    push %rbx; push %r12; push %r13
    mov %edi, %ebx
    mov %esi, %r12d
    mov %edx, %r13d

    cmp $0, %ebx; jne .dni_1
    # 0: Buttons -> mini accent pill
    mov $22, %edi; mov %r12d, %esi; add $13, %esi
    mov $16, %edx; mov $12, %ecx
    mov $COL_ACCENT, %r8d; mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp; movq $4, (%rsp); call draw_squircle; add $8, %rsp
    jmp .dni_done

.dni_1:
    cmp $1, %ebx; jne .dni_2
    # 1: Squircles -> hollow rounded box
    mov $23, %edi; mov %r12d, %esi; add $12, %esi
    mov $14, %edx; mov $14, %ecx
    mov $COL_CARD_BG, %r8d
    mov $COL_TEXT_SEC, %r9d; test %r13d, %r13d; jz 1f; mov $COL_ACCENT, %r9d
1:  sub $8, %rsp; movq $5, (%rsp); call draw_squircle; add $8, %rsp
    jmp .dni_done

.dni_2:
    cmp $2, %ebx; jne .dni_3
    # 2: Typography -> "Aa"
    mov $22, %edi; mov %r12d, %esi; add $11, %esi
    lea str_ico_aa(%rip), %rdx
    mov $COL_TEXT_SEC, %r8d; test %r13d, %r13d; jz 1f; mov $COL_ACCENT, %r8d
1:  mov $1, %r9d; call draw_string
    jmp .dni_done

.dni_3:
    cmp $3, %ebx; jne .dni_4
    # 3: HeaderBar -> 3 horizontal bars
    mov $COL_TEXT_SEC, %r8d; test %r13d, %r13d; jz 1f; mov $COL_ACCENT, %r8d
1:  push %r8
    mov $23, %edi; mov %r12d, %esi; add $13, %esi; mov $14, %edx; mov $2, %ecx; call draw_rect
    mov $23, %edi; mov %r12d, %esi; add $18, %esi; mov $14, %edx; mov $2, %ecx; mov (%rsp), %r8d; call draw_rect
    mov $23, %edi; mov %r12d, %esi; add $23, %esi; mov $14, %edx; mov $2, %ecx; pop %r8; call draw_rect
    jmp .dni_done

.dni_4:
    cmp $4, %ebx; jne .dni_5
    # 4: Primitives -> overlapping squares
    mov $22, %edi; mov %r12d, %esi; add $12, %esi
    mov $10, %edx; mov $10, %ecx; mov $COL_TEXT_SEC, %r8d; call draw_rect
    mov $27, %edi; mov %r12d, %esi; add $17, %esi
    mov $10, %edx; mov $10, %ecx; mov $COL_ACCENT, %r8d; call draw_rect
    jmp .dni_done

.dni_5:
    cmp $5, %ebx; jne .dni_6
    # 5: Palette -> 2x2 Libadwaita color dots
    mov $23, %edi; mov %r12d, %esi; add $12, %esi; mov $6, %edx; mov $6, %ecx; mov $COL_ACCENT, %r8d; call draw_rect
    mov $31, %edi; mov %r12d, %esi; add $12, %esi; mov $6, %edx; mov $6, %ecx; mov $COL_DEST, %r8d; call draw_rect
    mov $23, %edi; mov %r12d, %esi; add $20, %esi; mov $6, %edx; mov $6, %ecx; mov $COL_AMBER, %r8d; call draw_rect
    mov $31, %edi; mov %r12d, %esi; add $20, %esi; mov $6, %edx; mov $6, %ecx; mov $COL_GREEN, %r8d; call draw_rect
    jmp .dni_done

.dni_6:
    # 6: Events -> ">_"
    mov $22, %edi; mov %r12d, %esi; add $11, %esi
    lea str_ico_ev(%rip), %rdx
    mov $COL_TEXT_SEC, %r8d; test %r13d, %r13d; jz 1f; mov $COL_ACCENT, %r8d
1:  mov $1, %r9d; call draw_string

.dni_done:
    pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Main Render Routine
# ==============================================================================
demo_render:
    push %rbp
    mov %rsp, %rbp
    push %rbx; push %r12; push %r13; push %r14; push %r15

    call rebuild_layout

    mov $COL_BG, %edi; mov $COL_WIN_BORDER, %esi
    call gfx_draw_window_bg

    lea str_title(%rip), %rdi
    mov $1, %esi
    mov hb_hover_mask(%rip), %edx
    call gfx_draw_headerbar

    # Sidebar separator
    mov $SIDEBAR_W, %edi; mov $51, %esi; mov $1, %edx
    mov win_h(%rip), %ecx; sub $52, %ecx
    mov $COL_SEP, %r8d
    call draw_rect

    mov $20, %edi; mov $68, %esi
    lea str_comp_hdr(%rip), %rdx
    mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    # Sidebar items
    xor %ebx, %ebx
.dr_sb_loop:
    cmp $NUM_COMPONENTS, %ebx
    jge .dr_sb_footer

    imul $44, %ebx, %r12d
    add $94, %r12d

    mov $COL_BG, %r8d; mov $COL_BG, %r9d
    mov $HIT_SIDEBAR_BASE, %eax; add %ebx, %eax
    xor %r13d, %r13d
    cmp active_tab(%rip), %ebx; jne 1f
    mov $COL_SIDEBAR_SEL, %r8d; mov $COL_ACCENT, %r9d; mov $1, %r13d; jmp 2f
1:  cmp hover_id(%rip), %eax; jne 2f
    mov $COL_BTN_IDLE, %r8d; mov $COL_BTN_BORDER, %r9d
2:
    mov $12, %edi; mov %r12d, %esi; mov $200, %edx; mov $38, %ecx
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    mov %ebx, %edi; mov %r12d, %esi; mov %r13d, %edx
    call draw_nav_icon

    mov $46, %edi; mov %r12d, %esi; add $11, %esi
    lea nav_labels(%rip), %rax; mov (%rax, %rbx, 8), %rdx
    mov $0xD0D0D5, %r8d; test %r13d, %r13d; jz 3f; mov $COL_TEXT_PRI, %r8d
3:  mov $1, %r9d
    call draw_string

    inc %ebx
    jmp .dr_sb_loop

.dr_sb_footer:
    mov $12, %edi; mov win_h(%rip), %esi; sub $68, %esi
    mov $200, %edx; mov $52, %ecx
    mov $COL_CARD_BG, %r8d; mov $COL_CARD_BORDER, %r9d
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    mov $24, %edi; mov win_h(%rip), %esi; sub $58, %esi
    lea str_fw_ver(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov $24, %edi; mov win_h(%rip), %esi; sub $38, %esi
    lea str_be_x11(%rip), %rdx
    cmpl $0, ui_is_wayland(%rip); je 1f; lea str_be_wl(%rip), %rdx
1:  mov $COL_ACCENT, %r8d; mov $1, %r9d
    call draw_string

    # Detail Header + Code Toggle
    mov active_tab(%rip), %ebx
    mov stage_x(%rip), %edi; mov $64, %esi
    lea comp_titles(%rip), %rax; mov (%rax, %rbx, 8), %rdx
    mov $COL_TEXT_PRI, %r8d; mov $2, %r9d
    call draw_string

    mov stage_x(%rip), %edi; mov $100, %esi
    lea comp_sigs(%rip), %rax; mov (%rax, %rbx, 8), %rdx
    mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    lea str_show_code(%rip), %r12
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    mov $COL_BTN_BORDER, %r13d
    cmpl $0, show_code(%rip); je 1f
    lea str_hide_code(%rip), %r12
    mov $COL_ACCENT, %esi; mov $COL_ACC_HOV, %edx; mov $COL_ACC_ACT, %ecx
    mov $COL_ACCENT, %r13d
1:  mov $HIT_CODE_TOGGLE, %edi; call pick_button_fill; mov %eax, %r9d
    mov win_w(%rip), %edi; sub $146, %edi
    mov $68, %esi; mov $122, %edx; mov $34, %ecx
    mov %r12, %r8
    pushq $1; push %r13; call gfx_draw_button; add $16, %rsp

    # Main Demo Stage Card
    mov stage_x(%rip), %edi; mov stage_y(%rip), %esi
    mov stage_w(%rip), %edx; mov stage_h(%rip), %ecx
    mov $COL_CARD_BG, %r8d; mov $COL_CARD_BORDER, %r9d
    sub $8, %rsp; movq $16, (%rsp); call draw_squircle; add $8, %rsp

    mov active_tab(%rip), %eax
    cmp $0, %eax; jne 1f; call render_tab_buttons;    jmp .dr_stage_footer
1:  cmp $1, %eax; jne 2f; call render_tab_squircles;  jmp .dr_stage_footer
2:  cmp $2, %eax; jne 3f; call render_tab_typography; jmp .dr_stage_footer
3:  cmp $3, %eax; jne 4f; call render_tab_headerbar;  jmp .dr_stage_footer
4:  cmp $4, %eax; jne 5f; call render_tab_primitives; jmp .dr_stage_footer
5:  cmp $5, %eax; jne 6f; call render_tab_palette;    jmp .dr_stage_footer
6:  call render_tab_events

.dr_stage_footer:
    # Subtle keyboard shortcut footer inside stage when code drawer is collapsed
    cmpl $0, show_code(%rip)
    jne .dr_code
    cmpl $320, stage_h(%rip)
    jl .dr_code

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add stage_h(%rip), %esi; sub $46, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $1, %ecx; mov $COL_SEP, %r8d
    call draw_rect

    lea str_footer_kb(%rip), %rdi; mov $1, %esi; call gfx_measure_string
    mov stage_w(%rip), %edi; sub %eax, %edi; shr $1, %edi; add stage_x(%rip), %edi
    mov stage_y(%rip), %esi; add stage_h(%rip), %esi; sub $30, %esi
    lea str_footer_kb(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

.dr_code:
    cmpl $0, show_code(%rip)
    je .dr_popover

    mov stage_x(%rip), %edi; mov code_y(%rip), %esi
    mov stage_w(%rip), %edx; mov $CODE_DRAWER_H, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_POPOVER_BRD, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $16, %edi
    mov code_y(%rip), %esi; add $10, %esi
    lea str_code_hdr(%rip), %rdx; mov $COL_AMBER, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add stage_w(%rip), %edi; sub $96, %edi
    mov code_y(%rip), %esi; add $10, %esi
    lea str_code_tag(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add $12, %edi
    mov code_y(%rip), %esi; add $32, %esi
    mov stage_w(%rip), %edx; sub $24, %edx
    mov $1, %ecx; mov $COL_SEP, %r8d
    call draw_rect

    mov active_tab(%rip), %eax; imul $6, %eax, %r12d
    xor %ebx, %ebx
.dr_code_lines:
    cmp $6, %ebx; jge .dr_popover
    lea code_snippets(%rip), %rax
    mov %r12d, %ecx; add %ebx, %ecx
    mov (%rax, %rcx, 8), %rdx

    mov stage_x(%rip), %edi; add $16, %edi
    imul $20, %ebx, %esi; add code_y(%rip), %esi; add $42, %esi
    mov $0xE5E9F0, %r8d
    cmpb $'#', (%rdx); jne 1f; mov $COL_CODE_CMT, %r8d
1:  mov $1, %r9d
    call draw_string
    inc %ebx; jmp .dr_code_lines

.dr_popover:
    cmpl $0, menu_open(%rip); je .dr_done

    mov $12, %edi; mov $54, %esi; mov $216, %edx; mov $126, %ecx
    mov $COL_POPOVER_BG, %r8d; mov $COL_POPOVER_BRD, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    xor %ebx, %ebx
.dr_pop_loop:
    cmp $3, %ebx; jge .dr_done
    mov $HIT_POP_BASE, %edi; add %ebx, %edi
    mov $COL_POPOVER_BG, %esi; mov $COL_POPOVER_HOV, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r8d; mov %eax, %r9d
    mov $18, %edi; imul $38, %ebx, %esi; add $62, %esi
    mov $204, %edx; mov $34, %ecx
    sub $8, %rsp; movq $8, (%rsp); call draw_squircle; add $8, %rsp

    mov $28, %edi; imul $38, %ebx, %esi; add $71, %esi
    lea str_pop_code(%rip), %rdx
    cmp $1, %ebx; jne 1f; lea str_pop_reset(%rip), %rdx; jmp 2f
1:  cmp $2, %ebx; jne 2f; lea str_pop_quit(%rip), %rdx
2:  mov $COL_TEXT_PRI, %r8d
    cmp $2, %ebx; jne 3f; mov $0xF66151, %r8d
3:  mov $1, %r9d
    call draw_string
    inc %ebx; jmp .dr_pop_loop

.dr_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    leave
    ret

# ==============================================================================
# Tab 0: Buttons (gfx_draw_button)
# ==============================================================================
render_tab_buttons:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    lea txt_buf(%rip), %rdi
    lea str_b_stat_p1(%rip), %rsi; call append_cstr
    mov btn_last_idx(%rip), %eax
    cmp $0, %eax; jl 1f
    lea btn_labels(%rip), %rcx; mov (%rcx, %rax, 8), %rsi; jmp 2f
1:  lea str_b_none(%rip), %rsi
2:  call append_cstr
    lea str_b_stat_p2(%rip), %rsi; call append_cstr
    mov btn_clicks(%rip), %eax; call ui_append_uint
    movb $0, (%rdi)

    lea txt_buf(%rip), %rdi; mov $1, %esi; call gfx_measure_string
    mov stage_w(%rip), %edi; sub %eax, %edi; shr $1, %edi; add stage_x(%rip), %edi
    mov stage_y(%rip), %esi; add $22, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $52, %r14d

    # Button 0: Suggested Accent
    mov btn_accent_idx(%rip), %eax
    lea accent_palette(%rip), %rcx; mov (%rcx, %rax, 4), %esi
    lea accent_hover(%rip), %rcx;   mov (%rcx, %rax, 4), %edx
    lea accent_active(%rip), %rcx;  mov (%rcx, %rax, 4), %ecx
    mov $HIT_STAGE_BASE, %edi; call pick_button_fill
    mov %eax, %r9d; mov %eax, %r15d
    cmpl $0, btn_border_on(%rip); je 1f; mov $COL_BTN_BORDER, %r15d
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $46, %ecx
    lea str_b0_lbl(%rip), %r8
    mov btn_scale_opt(%rip), %eax
    push %rax; push %r15; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    # Button 1: Default
    mov $HIT_STAGE_BASE + 1, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d; mov %eax, %r15d
    cmpl $0, btn_border_on(%rip); je 1f; mov $COL_BTN_BORDER, %r15d
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $46, %ecx
    lea str_b1_lbl(%rip), %r8
    mov btn_scale_opt(%rip), %eax
    push %rax; push %r15; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    # Button 2: Destructive
    mov $HIT_STAGE_BASE + 2, %edi
    mov $COL_DEST, %esi; mov $COL_DEST_HOV, %edx; mov $COL_DEST_ACT, %ecx
    call pick_button_fill; mov %eax, %r9d; mov %eax, %r15d
    cmpl $0, btn_border_on(%rip); je 1f; mov $COL_BTN_BORDER, %r15d
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $46, %ecx
    lea str_b2_lbl(%rip), %r8
    mov btn_scale_opt(%rip), %eax
    push %rax; push %r15; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    # Button 3: Amber
    mov $HIT_STAGE_BASE + 3, %edi
    mov $COL_AMBER, %esi; mov $0xF5AE3E, %edx; mov $0xC67D10, %ecx
    call pick_button_fill; mov %eax, %r9d; mov %eax, %r15d
    cmpl $0, btn_border_on(%rip); je 1f; mov $COL_BTN_BORDER, %r15d
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $46, %ecx
    lea str_b3_lbl(%rip), %r8
    mov btn_scale_opt(%rip), %eax
    push %rax; push %r15; call gfx_draw_button; add $16, %rsp

    # Property controls row (y = stage_y + 124)
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $124, %r14d

    mov $HIT_STAGE_BASE + 4, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    lea str_b_scale1(%rip), %r8
    cmpl $2, btn_scale_opt(%rip); jne 1f; lea str_b_scale2(%rip), %r8
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    mov $HIT_STAGE_BASE + 5, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    lea str_b_brd_off(%rip), %r8
    cmpl $0, btn_border_on(%rip); je 1f; lea str_b_brd_on(%rip), %r8
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    mov $HIT_STAGE_BASE + 6, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    lea str_b_theme(%rip), %r8
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    mov $HIT_STAGE_BASE + 7, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    lea str_b_reset(%rip), %r8
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp

    # Secondary strip when stage is tall: State Comparison card
    cmpl $290, stage_h(%rip)
    jl .rtb_done

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $188, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $114, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $34, %edi
    mov stage_y(%rip), %esi; add $202, %esi
    lea str_b_states(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_w(%rip), %eax; sub $92, %eax
    xor %edx, %edx; mov $3, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $34, %r13d
    mov stage_y(%rip), %r14d; add $232, %r14d
    mov btn_accent_idx(%rip), %ebx

    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $44, %ecx
    lea str_b_st_idle(%rip), %r8
    lea accent_palette(%rip), %rax; mov (%rax, %rbx, 4), %r9d
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $44, %ecx
    lea str_b_st_hov(%rip), %r8
    lea accent_hover(%rip), %rax; mov (%rax, %rbx, 4), %r9d
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d

    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $44, %ecx
    lea str_b_st_act(%rip), %r8
    lea accent_active(%rip), %rax; mov (%rax, %rbx, 4), %r9d
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp

.rtb_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Tab 1: Squircles & Cards (draw_squircle)
# ==============================================================================
render_tab_squircles:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    mov stage_w(%rip), %r12d; sub $60, %r12d
    cmp $380, %r12d; jle 1f; mov $380, %r12d
1:  mov stage_w(%rip), %edi; sub %r12d, %edi; shr $1, %edi; add stage_x(%rip), %edi
    mov %edi, %r13d
    mov stage_y(%rip), %r14d; add $18, %r14d

    mov sq_fill_idx(%rip), %eax; lea sq_fills(%rip), %rcx; mov (%rcx, %rax, 4), %r8d
    mov sq_brd_idx(%rip), %eax; lea sq_borders(%rip), %rcx; mov (%rcx, %rax, 4), %r9d
    test %r9d, %r9d; jnz 1f; mov %r8d, %r9d
1:  mov sq_rad_idx(%rip), %eax; lea sq_radii(%rip), %rcx; mov (%rcx, %rax, 4), %ebx

    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $106, %ecx
    sub $8, %rsp; mov %rbx, (%rsp); call draw_squircle; add $8, %rsp

    test %ebx, %ebx; jnz 1f
    lea txt_buf(%rip), %rdi; lea str_sq_r_zero(%rip), %rsi; call append_cstr; jmp 2f
1:  lea txt_buf(%rip), %rdi; lea str_sq_r_pfx(%rip), %rsi; call append_cstr
    mov %ebx, %eax; call ui_append_uint
    lea str_sq_r_sfx(%rip), %rsi; call append_cstr
2:  lea txt_buf(%rip), %rdi; mov $1, %esi; call gfx_measure_string
    mov stage_w(%rip), %edi; sub %eax, %edi; shr $1, %edi; add stage_x(%rip), %edi
    mov %r14d, %esi; add $45, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $142, %r14d

    xor %ebx, %ebx
.rts_ctrl:
    cmp $4, %ebx; jge .rts_cmp
    mov $HIT_STAGE_BASE, %edi; add %ebx, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    cmp $0, %ebx; jne 1f; lea str_sq_rad_m(%rip), %r8; jmp 4f
1:  cmp $1, %ebx; jne 2f; lea str_sq_rad_p(%rip), %r8; jmp 4f
2:  cmp $2, %ebx; jne 3f
    mov sq_fill_idx(%rip), %eax; lea sq_fill_names(%rip), %rcx; mov (%rcx, %rax, 8), %r8; jmp 4f
3:  mov sq_brd_idx(%rip), %eax; lea sq_brd_names(%rip), %rcx; mov (%rcx, %rax, 8), %r8
4:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp .rts_ctrl

.rts_cmp:
    cmpl $290, stage_h(%rip)
    jl .rts_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $204, %esi
    lea str_sq_cmp(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $232, %r14d
    xor %ebx, %ebx
1:  cmp $4, %ebx; jge .rts_done
    lea sq_cmp_radii(%rip), %rax; mov (%rax, %rbx, 4), %r15d
    mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $72, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_ACCENT, %r9d
    sub $8, %rsp; mov %r15, (%rsp); call draw_squircle; add $8, %rsp

    lea sq_cmp_names(%rip), %rax; mov (%rax, %rbx, 8), %rdx
    push %rdx
    mov %rdx, %rdi; mov $1, %esi; call gfx_measure_string
    mov %r12d, %edi; sub %eax, %edi; shr $1, %edi; add %r13d, %edi
    mov %r14d, %esi; add $28, %esi
    pop %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rts_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Tab 2: Typography & Glyphs (draw_string, draw_glyph, gfx_measure_string)
# ==============================================================================
render_tab_typography:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $18, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $82, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov ty_sample_idx(%rip), %eax; lea ty_samples(%rip), %rcx; mov (%rcx, %rax, 8), %r12
    mov ty_scale_idx(%rip), %r13d; inc %r13d
    mov ty_color_idx(%rip), %eax; lea ty_colors(%rip), %rcx; mov (%rcx, %rax, 4), %r14d

    mov %r12, %rdi; mov %r13d, %esi; call gfx_measure_string
    mov %eax, %r15d
    mov stage_w(%rip), %edi; sub %eax, %edi; shr $1, %edi; add stage_x(%rip), %edi
    mov $16, %eax; imul %r13d, %eax
    mov $82, %esi; sub %eax, %esi; shr $1, %esi; add stage_y(%rip), %esi; add $18, %esi
    mov %r12, %rdx; mov %r14d, %r8d; mov %r13d, %r9d
    call draw_string

    lea txt_buf(%rip), %rdi
    lea str_ty_m_sc(%rip), %rsi; call append_cstr
    mov %r13d, %eax; call ui_append_uint
    lea str_ty_m_w(%rip), %rsi; call append_cstr
    mov %r15d, %eax; call ui_append_uint
    lea str_ty_m_px(%rip), %rsi; call append_cstr
    push %rdi
    mov %r12, %rdi; call ui_strlen
    pop %rdi
    call ui_append_uint
    movb $0, (%rdi)

    lea txt_buf(%rip), %rdi; mov $1, %esi; call gfx_measure_string
    mov stage_w(%rip), %edi; sub %eax, %edi; shr $1, %edi; add stage_x(%rip), %edi
    mov stage_y(%rip), %esi; add $112, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $142, %r14d

    xor %ebx, %ebx
.rty_ctrl:
    cmp $4, %ebx; jge .rty_glyphs
    mov $HIT_STAGE_BASE, %edi; add %ebx, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d

    cmp $0, %ebx; jne 1f
    mov ty_scale_idx(%rip), %eax; lea ty_scale_names(%rip), %rcx; mov (%rcx, %rax, 8), %r8; jmp 4f
1:  cmp $1, %ebx; jne 2f
    mov ty_color_idx(%rip), %eax; lea ty_color_names(%rip), %rcx; mov (%rcx, %rax, 8), %r8; jmp 4f
2:  cmp $2, %ebx; jne 3f
    lea str_ty_next(%rip), %r8; jmp 4f
3:  lea str_b_reset(%rip), %r8
4:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp .rty_ctrl

.rty_glyphs:
    cmpl $250, stage_h(%rip); jl .rty_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $198, %esi
    lea str_ty_gly_lbl(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov $127, %ebx
    mov stage_x(%rip), %r12d; add $24, %r12d
1:  cmp $136, %ebx; jg 2f
    mov %r12d, %edi; mov stage_y(%rip), %esi; add $224, %esi
    mov %ebx, %edx; mov $COL_TEXT_PRI, %r8d; mov $2, %r9d
    call draw_glyph
    add $42, %r12d
    inc %ebx; jmp 1b
2:
    cmpl $340, stage_h(%rip); jl .rty_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $274, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $62, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $36, %edi
    mov stage_y(%rip), %esi; add $297, %esi
    lea str_ty_sc_cmp(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add $190, %edi
    mov stage_y(%rip), %esi; add $289, %esi
    lea str_ty_sc2_cmp(%rip), %rdx; mov $COL_ACCENT, %r8d; mov $2, %r9d
    call draw_string

.rty_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Tab 3: HeaderBar & Window (gfx_draw_headerbar, ui_headerbar_hit)
# ==============================================================================
render_tab_headerbar:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    mov stage_x(%rip), %r12d; add $24, %r12d
    mov stage_y(%rip), %r13d; add $16, %r13d
    mov stage_w(%rip), %r14d; sub $48, %r14d

    mov %r12d, %edi; mov %r13d, %esi; mov %r14d, %edx; mov $116, %ecx
    mov $COL_BG, %r8d; mov $COL_WIN_BORDER, %r9d
    sub $8, %rsp; movq $16, (%rsp); call draw_squircle; add $8, %rsp

    mov %r12d, %edi; inc %edi; mov %r13d, %esi; add $50, %esi
    mov %r14d, %edx; sub $2, %edx; mov $1, %ecx; mov $COL_SEP, %r8d
    call draw_rect

    cmpl $0, hb_demo_menu(%rip); je .rth_title
    mov $COL_BTN_IDLE, %r8d
    cmpl $HIT_STAGE_BASE, hover_id(%rip); jne 1f; mov $COL_BTN_HOVER, %r8d
1:  mov %r12d, %edi; add $12, %edi; mov %r13d, %esi; add $8, %esi
    mov $36, %edx; mov $34, %ecx; mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    mov %r12d, %edi; add $20, %edi; mov %r13d, %esi; add $18, %esi; mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    mov %r12d, %edi; add $20, %edi; mov %r13d, %esi; add $24, %esi; mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    mov %r12d, %edi; add $20, %edi; mov %r13d, %esi; add $30, %esi; mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect

.rth_title:
    mov hb_demo_title(%rip), %eax; lea hb_titles(%rip), %rcx; mov (%rcx, %rax, 8), %r15
    mov %r15, %rdi; mov $1, %esi; call gfx_measure_string
    mov %r14d, %edi; sub %eax, %edi; shr $1, %edi; add %r12d, %edi
    mov %r13d, %esi; add $17, %esi
    mov %r15, %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov $COL_BTN_IDLE, %r8d
    cmpl $HIT_STAGE_BASE + 1, hover_id(%rip); jne 1f; mov $COL_DEST, %r8d
1:  mov %r12d, %edi; add %r14d, %edi; sub $48, %edi
    mov %r13d, %esi; add $8, %esi
    mov $36, %edx; mov $34, %ecx; mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp; movq $17, (%rsp); call draw_squircle; add $8, %rsp

    mov %r12d, %edi; add %r14d, %edi; sub $30, %edi
    mov %r13d, %esi; add $25, %esi
    call draw_close_icon

    mov hb_demo_hit(%rip), %eax; lea hb_hit_strs(%rip), %rcx; mov (%rcx, %rax, 8), %r15
    mov %r15, %rdi; mov $1, %esi; call gfx_measure_string
    mov %r14d, %edi; sub %eax, %edi; shr $1, %edi; add %r12d, %edi
    mov %r13d, %esi; add $76, %esi
    mov %r15, %rdx; mov $COL_ACCENT, %r8d; mov $1, %r9d
    call draw_string

    mov stage_w(%rip), %eax; sub $64, %eax
    xor %edx, %edx; mov $3, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $150, %r14d

    xor %ebx, %ebx
1:  cmp $3, %ebx; jge .rth_host
    mov $HIT_STAGE_BASE + 3, %edi; add %ebx, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    cmp $0, %ebx; jne 2f
    lea str_hb_m_off(%rip), %r8
    cmpl $0, hb_demo_menu(%rip); je 4f
    lea str_hb_m_on(%rip), %r8; jmp 4f
2:  cmp $1, %ebx; jne 3f; lea str_hb_cyc(%rip), %r8; jmp 4f
3:  lea str_hb_rst(%rip), %r8
4:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rth_host:
    cmpl $290, stage_h(%rip); jl .rth_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $208, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $78, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    lea str_hb_host_x11(%rip), %rdx
    cmpl $0, ui_is_wayland(%rip); je 1f; lea str_hb_host_wl(%rip), %rdx
1:  mov stage_x(%rip), %edi; add $34, %edi
    mov stage_y(%rip), %esi; add $224, %esi
    mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    lea txt_buf(%rip), %rdi; lea str_hb_geom(%rip), %rsi; call append_cstr
    mov win_w(%rip), %eax; call ui_append_uint
    lea str_ev_x(%rip), %rsi; call append_cstr
    mov win_h(%rip), %eax; call ui_append_uint
    movb $0, (%rdi)

    mov stage_x(%rip), %edi; add $34, %edi
    mov stage_y(%rip), %esi; add $250, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

.rth_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Tab 4: Icons & Primitives (draw_rect, blend_pixel, clock/close icons)
# ==============================================================================
render_tab_primitives:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    mov stage_w(%rip), %eax; sub $52, %eax; shr $1, %eax
    mov %eax, %r12d

    # Left: blend_pixel mixer
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $16, %esi
    mov %r12d, %edx; mov $118, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $32, %edi
    mov stage_y(%rip), %esi; add $26, %esi
    lea str_pr_mix_hdr(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov pr_pair_idx(%rip), %eax; shl $3, %eax
    lea pr_mix_pairs(%rip), %rcx
    mov (%rcx, %rax), %r13d
    mov 4(%rcx, %rax), %r14d

    mov %r13d, %edi; mov %r14d, %esi; mov pr_alpha(%rip), %edx
    call blend_pixel
    mov %eax, %r15d

    mov stage_x(%rip), %edi; add $32, %edi; mov stage_y(%rip), %esi; add $52, %esi
    mov $44, %edx; mov $42, %ecx; mov %r13d, %r8d; mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp; movq $8, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $84, %edi; mov stage_y(%rip), %esi; add $52, %esi
    mov $44, %edx; mov $42, %ecx; mov %r14d, %r8d; mov $COL_BTN_BORDER, %r9d
    sub $8, %rsp; movq $8, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $140, %edi; mov stage_y(%rip), %esi; add $52, %esi
    mov %r12d, %edx; sub $134, %edx; cmp $44, %edx; jge 1f; mov $44, %edx
1:  mov $42, %ecx; mov %r15d, %r8d; mov $COL_TEXT_PRI, %r9d
    sub $8, %rsp; movq $8, (%rsp); call draw_squircle; add $8, %rsp

    lea txt_buf(%rip), %rdi
    lea str_pr_alp_pfx(%rip), %rsi; call append_cstr
    mov pr_alpha(%rip), %eax; call ui_append_uint
    lea str_pr_alp_mid(%rip), %rsi; call append_cstr
    mov %r15d, %eax; call append_hex6

    mov stage_x(%rip), %edi; add $32, %edi; mov stage_y(%rip), %esi; add $106, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    # Right: Vector & Rect Icons
    mov stage_x(%rip), %r13d; add $32, %r13d; add %r12d, %r13d
    mov %r13d, %edi; mov stage_y(%rip), %esi; add $16, %esi
    lea str_pr_ico_hdr(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov %r12d, %eax; sub $10, %eax; shr $1, %eax
    mov %eax, %r14d

    xor %ebx, %ebx
.rtp_tiles:
    cmp $4, %ebx; jge .rtp_ctrl
    mov %ebx, %eax; and $1, %eax
    mov %r14d, %edx; add $10, %edx; imul %edx, %eax
    add %r13d, %eax; mov %eax, %r15d

    mov %ebx, %esi; shr $1, %esi; imul $48, %esi
    add stage_y(%rip), %esi; add $42, %esi
    push %rsi

    mov $HIT_STAGE_BASE + 3, %edi; add %ebx, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r8d
    mov $COL_BTN_BORDER, %r9d
    cmp pr_icon_sel(%rip), %ebx; jne 1f; mov $COL_ACCENT, %r9d
1:  mov %r15d, %edi; mov (%rsp), %esi; mov %r14d, %edx; mov $40, %ecx
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    pop %rsi
    mov %r14d, %edi; shr $1, %edi; add %r15d, %edi
    add $20, %esi
    cmp $0, %ebx; jne 1f; call draw_clock_icon; jmp .rtp_next_tile
1:  cmp $1, %ebx; jne 2f; call draw_close_icon; jmp .rtp_next_tile
2:  cmp $2, %ebx; jne 3f
    sub $10, %edi; sub $7, %esi
    push %rdi; push %rsi
    mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    mov 8(%rsp), %edi; mov (%rsp), %esi; add $6, %esi
    mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    pop %rsi; pop %rdi; add $12, %esi
    mov $20, %edx; mov $2, %ecx; mov $COL_TEXT_PRI, %r8d; call draw_rect
    jmp .rtp_next_tile
3:
    sub $12, %edi; sub $7, %esi
    push %rdi; push %rsi
    mov $24, %edx; mov $4, %ecx; mov $COL_ACCENT, %r8d; call draw_rect
    mov 8(%rsp), %edi; mov (%rsp), %esi; add $6, %esi
    mov $18, %edx; mov $4, %ecx; mov $COL_AMBER, %r8d; call draw_rect
    pop %rsi; pop %rdi; add $12, %esi
    mov $12, %edx; mov $4, %ecx; mov $COL_DEST, %r8d; call draw_rect

.rtp_next_tile:
    inc %ebx; jmp .rtp_tiles

.rtp_ctrl:
    mov stage_w(%rip), %eax; sub $64, %eax
    xor %edx, %edx; mov $3, %ecx; div %ecx
    mov %eax, %r12d
    mov stage_x(%rip), %r13d; add $20, %r13d
    mov stage_y(%rip), %r14d; add $150, %r14d

    xor %ebx, %ebx
1:  cmp $3, %ebx; jge .rtp_sel_lbl
    mov $HIT_STAGE_BASE, %edi; add %ebx, %edi
    mov $COL_BTN_IDLE, %esi; mov $COL_BTN_HOVER, %edx; mov $COL_BTN_ACTIVE, %ecx
    call pick_button_fill; mov %eax, %r9d
    cmp $0, %ebx; jne 2f; lea str_pr_am(%rip), %r8; jmp 4f
2:  cmp $1, %ebx; jne 3f; lea str_pr_ap(%rip), %r8; jmp 4f
3:  lea str_pr_swap(%rip), %r8
4:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $36, %ecx
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp
    add %r12d, %r13d; add $12, %r13d
    inc %ebx; jmp 1b

.rtp_sel_lbl:
    cmpl $236, stage_h(%rip); jl .rtp_done
    lea txt_buf(%rip), %rdi
    lea str_pr_sel_pfx(%rip), %rsi; call append_cstr
    mov pr_icon_sel(%rip), %eax; lea pr_icon_names(%rip), %rcx
    mov (%rcx, %rax, 8), %rsi; call append_cstr
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $202, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    cmpl $310, stage_h(%rip); jl .rtp_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $236, %esi
    lea str_pr_ramp(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    # Frame behind 9-step alpha ramp so alpha=0 is clearly visible
    mov stage_x(%rip), %edi; add $19, %edi
    mov stage_y(%rip), %esi; add $261, %esi
    mov stage_w(%rip), %eax; sub $40, %eax; xor %edx, %edx; mov $9, %ecx; div %ecx
    imul $9, %eax, %edx; add $2, %edx
    mov $36, %ecx; mov $COL_SEP, %r8d
    call draw_rect

    # 9-step alpha ramp using blend_pixel
    mov stage_w(%rip), %eax; sub $40, %eax
    xor %edx, %edx; mov $9, %ecx; div %ecx
    mov %eax, %r12d                      # step_w
    mov pr_pair_idx(%rip), %eax; shl $3, %eax
    lea pr_mix_pairs(%rip), %rcx
    mov (%rcx, %rax), %r13d
    mov 4(%rcx, %rax), %r14d

    xor %ebx, %ebx
1:  cmp $9, %ebx; jge .rtp_done
    imul $32, %ebx, %edx; cmp $255, %edx; jle 2f; mov $255, %edx
2:  mov %r13d, %edi; mov %r14d, %esi; call blend_pixel
    mov %eax, %r8d
    mov %ebx, %edi; imul %r12d, %edi; add stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $262, %esi
    mov %r12d, %edx; mov $34, %ecx
    call draw_rect
    inc %ebx; jmp 1b

.rtp_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Tab 5: Color Palette (COL_* tokens)
# ==============================================================================
render_tab_palette:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    mov stage_w(%rip), %eax; sub $76, %eax
    xor %edx, %edx; mov $4, %ecx; div %ecx
    mov %eax, %r12d

    xor %ebx, %ebx
.rpal_loop:
    cmp $8, %ebx; jge .rpal_insp

    mov %ebx, %eax; and $3, %eax
    mov %r12d, %edx; add $12, %edx; imul %edx, %eax
    add stage_x(%rip), %eax; add $20, %eax; mov %eax, %r13d

    mov %ebx, %esi; shr $2, %esi; imul $52, %esi
    add stage_y(%rip), %esi; add $18, %esi; mov %esi, %r14d

    lea pal_colors(%rip), %rax; mov (%rax, %rbx, 4), %r8d
    mov $COL_BTN_BORDER, %r9d
    cmp pal_sel(%rip), %ebx; jne 1f; mov $COL_TEXT_PRI, %r9d
1:  mov %r13d, %edi; mov %r14d, %esi; mov %r12d, %edx; mov $42, %ecx
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    # Short token label inside swatch
    lea pal_shorts(%rip), %rax; mov (%rax, %rbx, 8), %r15
    mov %r15, %rdi; mov $1, %esi; call gfx_measure_string
    mov %r12d, %edi; sub %eax, %edi; shr $1, %edi; add %r13d, %edi
    mov %r14d, %esi; add $13, %esi
    mov %r15, %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    inc %ebx; jmp .rpal_loop

.rpal_insp:
    mov pal_sel(%rip), %ebx
    lea pal_colors(%rip), %rax; mov (%rax, %rbx, 4), %r13d

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $128, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $64, %ecx
    mov %r13d, %r8d; mov $COL_TEXT_SEC, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    lea txt_buf(%rip), %rdi
    lea pal_names(%rip), %rax; mov (%rax, %rbx, 8), %rsi; call append_cstr
    lea str_pal_hex(%rip), %rsi; call append_cstr
    mov %r13d, %eax; call append_hex6

    mov stage_x(%rip), %edi; add $36, %edi; mov stage_y(%rip), %esi; add $140, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add $36, %edi; mov stage_y(%rip), %esi; add $164, %esi
    lea str_pal_pri(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add $224, %edi; mov stage_y(%rip), %esi; add $164, %esi
    lea str_pal_sec(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    cmpl $290, stage_h(%rip); jl .rpal_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $210, %esi
    lea str_pal_hier(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $236, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $74, %ecx
    mov $COL_BG, %r8d; mov $COL_WIN_BORDER, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $34, %edi
    mov stage_y(%rip), %esi; add $248, %esi
    mov stage_w(%rip), %edx; sub $68, %edx
    mov $50, %ecx
    mov $COL_CARD_BG, %r8d; mov $COL_CARD_BORDER, %r9d
    sub $8, %rsp; movq $10, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $48, %edi
    mov stage_y(%rip), %esi; add $265, %esi
    lea str_pal_card(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add stage_w(%rip), %edi; sub $244, %edi
    mov stage_y(%rip), %esi; add $256, %esi
    mov $94, %edx; mov $34, %ecx
    lea str_pal_btn(%rip), %r8; mov $COL_BTN_IDLE, %r9d
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp

    mov stage_x(%rip), %edi; add stage_w(%rip), %edi; sub $140, %edi
    mov stage_y(%rip), %esi; add $256, %esi
    mov $94, %edx; mov $34, %ecx
    lea str_pal_act(%rip), %r8; mov $COL_ACCENT, %r9d
    pushq $1; pushq $COL_BTN_BORDER; call gfx_draw_button; add $16, %rsp

.rpal_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Tab 6: Events & Input (on_motion, on_bpress, on_key, on_resize)
# ==============================================================================
render_tab_events:
    push %rbx; push %r12; push %r13; push %r14; push %r15

    mov ev_box_x(%rip), %edi; mov ev_box_y(%rip), %esi
    mov ev_box_w(%rip), %edx; mov ev_box_h(%rip), %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    cmpl $0, ev_ptr_in(%rip); je 1f; mov $COL_ACCENT, %r9d
1:  sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    lea str_ev_hint(%rip), %rdi; mov $1, %esi; call gfx_measure_string
    mov ev_box_w(%rip), %edi; sub %eax, %edi; shr $1, %edi; add ev_box_x(%rip), %edi
    mov ev_box_y(%rip), %esi; add $48, %esi
    lea str_ev_hint(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    cmpl $0, ev_ptr_in(%rip); je .rev_telemetry

    mov ev_box_x(%rip), %edi; add $2, %edi
    mov ev_ptr_y(%rip), %esi
    mov ev_box_w(%rip), %edx; sub $4, %edx
    mov $1, %ecx; mov $COL_SEP, %r8d
    call draw_rect

    mov ev_ptr_x(%rip), %edi
    mov ev_box_y(%rip), %esi; add $2, %esi
    mov $1, %edx
    mov ev_box_h(%rip), %ecx; sub $4, %ecx
    mov $COL_SEP, %r8d
    call draw_rect

    mov $COL_ACCENT, %r8d
    cmpl $0, ev_btn_down(%rip); je 1f; mov $COL_AMBER, %r8d
1:  mov ev_ptr_x(%rip), %edi; sub $7, %edi
    mov ev_ptr_y(%rip), %esi; sub $7, %esi
    mov $14, %edx; mov $14, %ecx; mov $COL_TEXT_PRI, %r9d
    sub $8, %rsp; movq $7, (%rsp); call draw_squircle; add $8, %rsp

.rev_telemetry:
    lea txt_buf(%rip), %rdi
    lea str_ev_ptr(%rip), %rsi; call append_cstr
    mov ev_ptr_x(%rip), %eax; call ui_append_uint
    lea str_ev_comma(%rip), %rsi; call append_cstr
    mov ev_ptr_y(%rip), %eax; call ui_append_uint
    lea str_ev_rpar(%rip), %rsi; call append_cstr
    lea str_ev_up(%rip), %rsi
    cmpl $0, ev_btn_down(%rip); je 1f; lea str_ev_dn(%rip), %rsi
1:  call append_cstr
    lea str_ev_clk(%rip), %rsi; call append_cstr
    mov ev_clicks(%rip), %eax; call ui_append_uint
    movb $0, (%rdi)

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $146, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    lea txt_buf(%rip), %rdi
    lea str_ev_key(%rip), %rsi; call append_cstr
    mov ev_last_key(%rip), %eax; call ui_append_uint
    lea str_ev_shf(%rip), %rsi; call append_cstr
    mov ev_last_shift(%rip), %eax; call ui_append_uint
    lea str_ev_win(%rip), %rsi; call append_cstr
    mov win_w(%rip), %eax; call ui_append_uint
    lea str_ev_x(%rip), %rsi; call append_cstr
    mov win_h(%rip), %eax; call ui_append_uint
    movb $0, (%rdi)

    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $172, %esi
    lea txt_buf(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

    cmpl $290, stage_h(%rip); jl .rev_done
    mov stage_x(%rip), %edi; add $20, %edi
    mov stage_y(%rip), %esi; add $208, %esi
    mov stage_w(%rip), %edx; sub $40, %edx
    mov $74, %ecx
    mov $COL_CODE_BG, %r8d; mov $COL_SEP, %r9d
    sub $8, %rsp; movq $12, (%rsp); call draw_squircle; add $8, %rsp

    mov stage_x(%rip), %edi; add $34, %edi
    mov stage_y(%rip), %esi; add $222, %esi
    lea str_ev_cb1(%rip), %rdx; mov $COL_TEXT_PRI, %r8d; mov $1, %r9d
    call draw_string

    mov stage_x(%rip), %edi; add $34, %edi
    mov stage_y(%rip), %esi; add $248, %esi
    lea str_ev_cb2(%rip), %rdx; mov $COL_TEXT_SEC, %r8d; mov $1, %r9d
    call draw_string

.rev_done:
    pop %r15; pop %r14; pop %r13; pop %r12; pop %rbx
    ret

# ==============================================================================
# Event Handlers
# ==============================================================================
demo_motion:
    push %rbx; push %r12; push %r13
    mov %edi, %r12d; mov %esi, %r13d
    xor %ebx, %ebx

    mov $1, %edx
    call ui_headerbar_hit
    xor %ecx, %ecx
    cmp $HB_HIT_MENU, %eax;  jne 1f; mov $1, %ecx; jmp 2f
1:  cmp $HB_HIT_CLOSE, %eax; jne 2f; mov $2, %ecx
2:  cmp hb_hover_mask(%rip), %ecx; je 3f
    mov %ecx, hb_hover_mask(%rip); mov $1, %ebx
3:
    mov %r12d, %edi; mov %r13d, %esi
    call lookup_hit_rect
    cmp hover_id(%rip), %eax; je 4f
    mov %eax, hover_id(%rip); mov $1, %ebx
4:
    cmpl $3, active_tab(%rip); jne 5f
    cmp $HIT_STAGE_BASE, %eax; jl 5f
    cmp $HIT_STAGE_BASE + 2, %eax; jg 5f
    sub $HIT_STAGE_BASE - 1, %eax
    cmp hb_demo_hit(%rip), %eax; je 5f
    mov %eax, hb_demo_hit(%rip); mov $1, %ebx
5:
    cmpl $6, active_tab(%rip); jne .dm_finish
    mov $0, %ecx
    cmp $HIT_STAGE_BASE, %eax; jne 6f
    mov $1, %ecx
    mov %r12d, ev_ptr_x(%rip); mov %r13d, ev_ptr_y(%rip); mov $1, %ebx
6:  cmp ev_ptr_in(%rip), %ecx; je .dm_finish
    mov %ecx, ev_ptr_in(%rip); mov $1, %ebx

.dm_finish:
    test %ebx, %ebx; jz 1f
    call ui_request_redraw
1:  pop %r13; pop %r12; pop %rbx
    ret

demo_bpress:
    push %rbx; push %r12; push %r13
    mov %edi, %r12d; mov %esi, %r13d

    mov $1, %edx
    call ui_headerbar_hit
    cmp $HB_HIT_CLOSE, %eax; je .dbp_quit
    cmp $HB_HIT_DRAG, %eax;  je .dbp_drag
    cmp $HB_HIT_MENU, %eax;  jne .dbp_body

    xorl $1, menu_open(%rip)
    pop %r13; pop %r12; pop %rbx
    jmp ui_request_redraw

.dbp_quit:
    pop %r13; pop %r12; pop %rbx
    jmp ui_quit

.dbp_drag:
    pop %r13; pop %r12; pop %rbx
    jmp ui_start_drag

.dbp_body:
    mov %r12d, %edi; mov %r13d, %esi
    call lookup_hit_rect
    mov %eax, active_id(%rip)

    cmpl $0, menu_open(%rip); je .dbp_dispatch
    cmp $HIT_POP_BASE, %eax; jl .dbp_close_pop
    cmp $HIT_POP_BASE + 2, %eax; jle .dbp_dispatch
.dbp_close_pop:
    movl $0, menu_open(%rip)
    pop %r13; pop %r12; pop %rbx
    jmp ui_request_redraw

.dbp_dispatch:
    test %eax, %eax; jz .dbp_done

    cmp $HIT_POP_BASE, %eax; jne 1f
    xorl $1, show_code(%rip); movl $0, menu_open(%rip); jmp .dbp_redraw
1:  cmp $HIT_POP_BASE + 1, %eax; jne 2f
    movl $0, menu_open(%rip); call reset_demo_state; jmp .dbp_redraw
2:  cmp $HIT_POP_BASE + 2, %eax; je .dbp_quit

    cmp $HIT_CODE_TOGGLE, %eax; jne 3f
    xorl $1, show_code(%rip); jmp .dbp_redraw
3:
    cmp $HIT_SIDEBAR_BASE, %eax; jl .dbp_stage
    cmp $HIT_SIDEBAR_BASE + NUM_COMPONENTS - 1, %eax; jg .dbp_stage
    sub $HIT_SIDEBAR_BASE, %eax
    mov %eax, active_tab(%rip)
    jmp .dbp_redraw

.dbp_stage:
    mov active_tab(%rip), %ecx
    cmp $0, %ecx; je .act_tab0
    cmp $1, %ecx; je .act_tab1
    cmp $2, %ecx; je .act_tab2
    cmp $3, %ecx; je .act_tab3
    cmp $4, %ecx; je .act_tab4
    cmp $5, %ecx; je .act_tab5
    cmp $6, %ecx; je .act_tab6
    jmp .dbp_redraw

.act_tab0:
    sub $HIT_STAGE_BASE, %eax
    cmp $4, %eax; jge 1f
    mov %eax, btn_last_idx(%rip); incl btn_clicks(%rip); jmp .dbp_redraw
1:  cmp $4, %eax; jne 2f
    mov $3, %edx; sub btn_scale_opt(%rip), %edx; mov %edx, btn_scale_opt(%rip); jmp .dbp_redraw
2:  cmp $5, %eax; jne 3f
    xorl $1, btn_border_on(%rip); jmp .dbp_redraw
3:  cmp $6, %eax; jne 4f
    mov btn_accent_idx(%rip), %edx; inc %edx; cmp $3, %edx; jl 5f; xor %edx, %edx
5:  mov %edx, btn_accent_idx(%rip); jmp .dbp_redraw
4:  movl $0, btn_clicks(%rip); movl $-1, btn_last_idx(%rip); jmp .dbp_redraw

.act_tab1:
    sub $HIT_STAGE_BASE, %eax
    cmp $0, %eax; jne 1f
    cmpl $0, sq_rad_idx(%rip); jle .dbp_redraw; decl sq_rad_idx(%rip); jmp .dbp_redraw
1:  cmp $1, %eax; jne 2f
    cmpl $7, sq_rad_idx(%rip); jge .dbp_redraw; incl sq_rad_idx(%rip); jmp .dbp_redraw
2:  cmp $2, %eax; jne 3f
    mov sq_fill_idx(%rip), %edx; inc %edx; and $3, %edx; mov %edx, sq_fill_idx(%rip); jmp .dbp_redraw
3:  mov sq_brd_idx(%rip), %edx; inc %edx; and $3, %edx; mov %edx, sq_brd_idx(%rip); jmp .dbp_redraw

.act_tab2:
    sub $HIT_STAGE_BASE, %eax
    cmp $0, %eax; jne 1f
    mov ty_scale_idx(%rip), %edx; inc %edx; cmp $3, %edx; jl 4f; xor %edx, %edx
4:  mov %edx, ty_scale_idx(%rip); jmp .dbp_redraw
1:  cmp $1, %eax; jne 2f
    mov ty_color_idx(%rip), %edx; inc %edx; and $3, %edx; mov %edx, ty_color_idx(%rip); jmp .dbp_redraw
2:  cmp $2, %eax; jne 3f
    mov ty_sample_idx(%rip), %edx; inc %edx; and $3, %edx; mov %edx, ty_sample_idx(%rip); jmp .dbp_redraw
3:  movl $1, ty_scale_idx(%rip); movl $0, ty_color_idx(%rip); movl $0, ty_sample_idx(%rip); jmp .dbp_redraw

.act_tab3:
    sub $HIT_STAGE_BASE, %eax
    cmp $2, %eax; jg 1f
    inc %eax; mov %eax, hb_demo_hit(%rip); jmp .dbp_redraw
1:  cmp $3, %eax; jne 2f
    xorl $1, hb_demo_menu(%rip); jmp .dbp_redraw
2:  cmp $4, %eax; jne 3f
    mov hb_demo_title(%rip), %edx; inc %edx; cmp $3, %edx; jl 4f; xor %edx, %edx
4:  mov %edx, hb_demo_title(%rip); jmp .dbp_redraw
3:  movl $0, hb_demo_hit(%rip); jmp .dbp_redraw

.act_tab4:
    sub $HIT_STAGE_BASE, %eax
    cmp $0, %eax; jne 1f
    mov pr_alpha(%rip), %edx; sub $32, %edx; cmp $0, %edx; jge 4f; xor %edx, %edx
4:  mov %edx, pr_alpha(%rip); jmp .dbp_redraw
1:  cmp $1, %eax; jne 2f
    mov pr_alpha(%rip), %edx; add $32, %edx; cmp $255, %edx; jle 4f; mov $255, %edx
4:  mov %edx, pr_alpha(%rip); jmp .dbp_redraw
2:  cmp $2, %eax; jne 3f
    mov pr_pair_idx(%rip), %edx; inc %edx; cmp $3, %edx; jl 4f; xor %edx, %edx
4:  mov %edx, pr_pair_idx(%rip); jmp .dbp_redraw
3:  sub $3, %eax; mov %eax, pr_icon_sel(%rip); jmp .dbp_redraw

.act_tab5:
    sub $HIT_STAGE_BASE, %eax
    mov %eax, pal_sel(%rip)
    jmp .dbp_redraw

.act_tab6:
    movl $1, ev_btn_down(%rip); incl ev_clicks(%rip)
    mov %r12d, ev_ptr_x(%rip); mov %r13d, ev_ptr_y(%rip)

.dbp_redraw:
    pop %r13; pop %r12; pop %rbx
    jmp ui_request_redraw
.dbp_done:
    pop %r13; pop %r12; pop %rbx
    ret

demo_brelease:
    xor %eax, %eax
    cmpl $0, active_id(%rip); je 1f
    movl $0, active_id(%rip); mov $1, %eax
1:  cmpl $0, ev_btn_down(%rip); je 2f
    movl $0, ev_btn_down(%rip); mov $1, %eax
2:  test %eax, %eax; jz 3f
    jmp ui_request_redraw
3:  ret

demo_key:
    mov %edi, ev_last_key(%rip)
    mov %esi, ev_last_shift(%rip)

    cmp $9, %edi; jne 1f
    cmpl $0, menu_open(%rip); je ui_quit
    movl $0, menu_open(%rip); jmp ui_request_redraw
1:  cmp $24, %edi; je ui_quit
    cmp $54, %edi; jne 2f
    xorl $1, show_code(%rip); jmp ui_request_redraw
2:  cmp $27, %edi; jne 3f
    call reset_demo_state; jmp ui_request_redraw
3:  cmp $111, %edi; jne 4f
    mov active_tab(%rip), %eax; dec %eax; jns 5f; mov $NUM_COMPONENTS - 1, %eax
5:  mov %eax, active_tab(%rip); jmp ui_request_redraw
4:  cmp $116, %edi; jne 6f
    mov active_tab(%rip), %eax; inc %eax; cmp $NUM_COMPONENTS, %eax; jl 5f; xor %eax, %eax
5:  mov %eax, active_tab(%rip); jmp ui_request_redraw
6:  cmp $10, %edi; jl 7f
    cmp $16, %edi; jg 7f
    sub $10, %edi; mov %edi, active_tab(%rip)
    jmp ui_request_redraw
7:  cmpl $6, active_tab(%rip); jne 8f
    jmp ui_request_redraw
8:  ret

reset_demo_state:
    movl $0, btn_clicks(%rip)
    movl $-1, btn_last_idx(%rip)
    movl $1, btn_scale_opt(%rip)
    movl $1, btn_border_on(%rip)
    movl $0, btn_accent_idx(%rip)
    movl $4, sq_rad_idx(%rip)
    movl $0, sq_fill_idx(%rip)
    movl $0, sq_brd_idx(%rip)
    movl $1, ty_scale_idx(%rip)
    movl $0, ty_color_idx(%rip)
    movl $0, ty_sample_idx(%rip)
    movl $1, hb_demo_menu(%rip)
    movl $0, hb_demo_title(%rip)
    movl $0, hb_demo_hit(%rip)
    movl $128, pr_alpha(%rip)
    movl $0, pr_pair_idx(%rip)
    movl $0, pr_icon_sel(%rip)
    movl $4, pal_sel(%rip)
    movl $0, ev_clicks(%rip)
    ret
