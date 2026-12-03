# ==============================================================================
# assembly-ui: Monospace Font Atlas & Wrappers (src/ui_font_mono.s)
# Separated from ui_gfx.o so binaries that only use sans-serif font_data
# do not statically link font_mono_data.
# ==============================================================================

.global font_mono_data
.global gfx_measure_glyph_mono, gfx_measure_string_mono
.global draw_glyph_mono, draw_string_mono

.extern gfx_measure_glyph_atlas, gfx_measure_string_atlas
.extern draw_glyph_atlas, draw_string_atlas

.section .rodata
.align 16
font_mono_data:
    .incbin "assets/font_mono.bin"

.section .text

# Inputs: %edi=glyph_id, %esi=scale -> %eax=advance_px
gfx_measure_glyph_mono:
    lea font_mono_data(%rip), %rdx
    jmp gfx_measure_glyph_atlas

# Inputs: %rdi=string_ptr, %esi=scale -> %eax=pixel_width
gfx_measure_string_mono:
    lea font_mono_data(%rip), %rdx
    jmp gfx_measure_string_atlas

# Inputs: %edi=x, %esi=y, %edx=glyph_id, %r8d=color, %r9d=scale
draw_glyph_mono:
    lea font_mono_data(%rip), %r10
    jmp draw_glyph_atlas

# Inputs: %edi=x, %esi=y, %rdx=string_ptr, %r8d=color, %r9d=scale
draw_string_mono:
    lea font_mono_data(%rip), %r10
    jmp draw_string_atlas
