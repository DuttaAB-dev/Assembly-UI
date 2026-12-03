# ==============================================================================
# Assembly-UI - Pure Assembly Linux UI Framework (Wayland + X11)
# Supports: x86_64, aarch64 (ARMv8)
# ==============================================================================
VERSION ?= 0.2.0-alpha.1

HOST_ARCH := $(shell uname -m)
ARCH ?= $(HOST_ARCH)
ifeq ($(ARCH),arm64)
  ARCH := aarch64
endif

PKG_NAME := assembly-ui-v$(VERSION)-linux-$(ARCH)

ifeq ($(ARCH),aarch64)
  ifneq ($(HOST_ARCH),aarch64)
    ifeq ($(origin AS),default)
      AS := aarch64-linux-gnu-as
    endif
    ifeq ($(origin LD),default)
      LD := aarch64-linux-gnu-ld
    endif
    ifeq ($(origin AR),default)
      AR := aarch64-linux-gnu-ar
    endif
    STRIP ?= aarch64-linux-gnu-strip
  endif
  SRC_DIR := src/aarch64
  DEMO_SRC := examples/aarch64/demo_app.s
else
  SRC_DIR := src
  DEMO_SRC := examples/demo_app.s
endif

AS ?= as
LD ?= ld
AR ?= ar
STRIP ?= strip

BUILD_DIR := build/$(ARCH)
FW_SRCS := $(SRC_DIR)/ui_core.s $(SRC_DIR)/ui_gfx.s $(SRC_DIR)/ui_wayland.s $(SRC_DIR)/ui_x11.s
FW_OBJS := $(patsubst $(SRC_DIR)/%.s,$(BUILD_DIR)/%.o,$(FW_SRCS))
FW_LIB  := $(BUILD_DIR)/libassembly-ui.a
DEMO_BIN := demo

all: lib $(if $(wildcard $(DEMO_SRC)),$(DEMO_BIN))

lib: $(FW_LIB)
ifeq ($(ARCH),x86_64)
	cp $(FW_LIB) libassembly-ui.a
endif

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/%.o: $(SRC_DIR)/%.s $(SRC_DIR)/ui_defs.inc | $(BUILD_DIR)
	$(AS) $< -o $@

$(BUILD_DIR)/ui_gfx.o: $(SRC_DIR)/ui_gfx.s $(SRC_DIR)/ui_defs.inc assets/font.bin | $(BUILD_DIR)
	$(AS) $< -o $@

$(FW_LIB): $(FW_OBJS)
	$(AR) rcs $@ $(FW_OBJS)

$(BUILD_DIR)/demo_app.o: $(DEMO_SRC) $(SRC_DIR)/ui_defs.inc | $(BUILD_DIR)
	$(AS) $< -o $@

$(DEMO_BIN): $(FW_LIB) $(BUILD_DIR)/demo_app.o
	$(LD) $(BUILD_DIR)/demo_app.o $(FW_LIB) -o $@
	$(STRIP) -s -R .comment -R .note $@

release: all
	mkdir -p dist
	cp $(DEMO_BIN) dist/assembly-ui-demo
	tar --exclude='*.o' -czvf dist/$(PKG_NAME).tar.gz src assets examples Makefile README.md LICENSE dist/assembly-ui-demo
	cd dist && sha256sum $(PKG_NAME).tar.gz assembly-ui-demo > SHA256SUMS.txt

dump: $(DEMO_BIN)
	./$(DEMO_BIN) --dump demo_preview.ppm

clean:
	rm -rf build src/*.o examples/*.o libassembly-ui.a $(DEMO_BIN) *.ppm dist

.PHONY: all lib dump release clean
