# ==============================================================================
# Assembly-UI - Pure x86_64 Linux UI Framework (Wayland + X11)
# ==============================================================================
VERSION ?= 0.1.0-alpha.1
PKG_NAME := assembly-ui-v$(VERSION)-linux-x86_64

AS ?= as
LD ?= ld

FW_SRCS := src/ui_core.s src/ui_gfx.s src/ui_wayland.s src/ui_x11.s
FW_OBJS := $(FW_SRCS:.s=.o)
DEMO_BIN := demo

all: $(DEMO_BIN)

src/%.o: src/%.s src/ui_defs.inc
	$(AS) $< -o $@

src/ui_gfx.o: src/ui_gfx.s src/ui_defs.inc assets/font.bin
	$(AS) $< -o $@

examples/demo_app.o: examples/demo_app.s src/ui_defs.inc
	$(AS) $< -o $@

$(DEMO_BIN): $(FW_OBJS) examples/demo_app.o
	$(LD) $(FW_OBJS) examples/demo_app.o -o $@
	strip -s -R .comment -R .note $@

release: $(DEMO_BIN)
	mkdir -p dist
	cp $(DEMO_BIN) dist/assembly-ui-demo
	tar --exclude='*.o' -czvf dist/$(PKG_NAME).tar.gz src assets examples Makefile README.md LICENSE dist/assembly-ui-demo
	cd dist && sha256sum $(PKG_NAME).tar.gz assembly-ui-demo > SHA256SUMS.txt

dump: $(DEMO_BIN)
	./$(DEMO_BIN) --dump demo_preview.ppm

clean:
	rm -f src/*.o examples/*.o $(DEMO_BIN) *.ppm dist/*.tar.gz dist/assembly-ui-demo dist/SHA256SUMS.txt
	rmdir dist 2>/dev/null || true

.PHONY: all dump release clean
