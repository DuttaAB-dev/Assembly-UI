// ==============================================================================
// assembly-ui: Monospace Font Atlas & Wrappers (src/aarch64/ui_font_mono.s)
// Separated from ui_gfx.o so binaries that only use sans-serif font_data
// do not statically link font_mono_data.
// ==============================================================================

.global font_mono_data
.global gfx_measure_glyph_mono, gfx_measure_string_mono
.global draw_glyph_mono, draw_string_mono

.extern gfx_measure_glyph_atlas, gfx_measure_string_atlas
.extern draw_glyph_atlas, draw_string_atlas

.section .rodata
.align 4
font_mono_data:
    .incbin "assets/font_mono.bin"

.section .text

// gfx_measure_glyph_mono(w0=glyph_id, w1=scale) -> w0=advance_px
gfx_measure_glyph_mono:
    adrp x2, font_mono_data
    add  x2, x2, :lo12:font_mono_data
    b    gfx_measure_glyph_atlas

// gfx_measure_string_mono(x0=str, w1=scale) -> w0=pixel_width
gfx_measure_string_mono:
    adrp x2, font_mono_data
    add  x2, x2, :lo12:font_mono_data
    b    gfx_measure_string_atlas

// draw_glyph_mono(w0=x, w1=y, w2=glyph_id, w3=color, w4=scale)
draw_glyph_mono:
    adrp x5, font_mono_data
    add  x5, x5, :lo12:font_mono_data
    b    draw_glyph_atlas

// draw_string_mono(w0=x, w1=y, x2=string_ptr, w3=color, w4=scale)
draw_string_mono:
    adrp x5, font_mono_data
    add  x5, x5, :lo12:font_mono_data
    b    draw_string_atlas
