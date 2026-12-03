# ==============================================================================
# Assembly-UI - Pure Assembly Multi-Arch / Multi-OS UI Framework
# Supports: x86_64, aarch64 (ARMv8)
# OS Targets: linux (windows, macos, android, ios placeholders)
# ==============================================================================
VERSION ?= 0.3.0-alpha.1

HOST_ARCH := $(shell uname -m)
ARCH ?= $(HOST_ARCH)
ifeq ($(ARCH),arm64)
  ARCH := aarch64
endif

OS ?= linux

PKG_NAME := assembly-ui-v$(VERSION)-$(OS)-$(ARCH)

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
endif

AS ?= as
LD ?= ld
AR ?= ar
STRIP ?= strip

INC_DIR        := src/include
ARCH_DIR       := src/$(ARCH)
CORE_SRC_DIR   := $(ARCH_DIR)/core
GFX_SRC_DIR    := $(ARCH_DIR)/gfx
WIDGET_SRC_DIR := $(ARCH_DIR)/widgets
OS_SRC_DIR     := $(ARCH_DIR)/$(OS)

BUILD_DIR  := build/$(ARCH)/$(OS)
CORE_DIR   := $(BUILD_DIR)/core
GFX_DIR    := $(BUILD_DIR)/gfx
WIDGET_DIR := $(BUILD_DIR)/widgets
OS_DIR     := $(BUILD_DIR)/$(OS)

SHARED_INCS := $(INC_DIR)/ui_defs.inc
WIDGET_INC  := $(INC_DIR)/ui_widgets.inc
OS_INCS     := $(wildcard $(OS_SRC_DIR)/*.inc)

CORE_SRCS   := $(sort $(wildcard $(CORE_SRC_DIR)/*.s))
GFX_SRCS    := $(sort $(wildcard $(GFX_SRC_DIR)/*.s))
WIDGET_SRCS := $(sort $(wildcard $(WIDGET_SRC_DIR)/*.s))
OS_SRCS     := $(sort $(wildcard $(OS_SRC_DIR)/*.s))

CORE_OBJS   := $(patsubst $(CORE_SRC_DIR)/%.s,$(CORE_DIR)/%.o,$(CORE_SRCS))
GFX_OBJS    := $(patsubst $(GFX_SRC_DIR)/%.s,$(GFX_DIR)/%.o,$(GFX_SRCS))
WIDGET_OBJS := $(patsubst $(WIDGET_SRC_DIR)/%.s,$(WIDGET_DIR)/%.o,$(WIDGET_SRCS))
OS_OBJS     := $(patsubst $(OS_SRC_DIR)/%.s,$(OS_DIR)/%.o,$(OS_SRCS))

FW_OBJS := $(CORE_OBJS) $(GFX_OBJS) $(OS_OBJS) $(WIDGET_OBJS)
FW_LIB  := $(BUILD_DIR)/libassembly-ui.a

all: lib

lib: $(FW_LIB)
ifeq ($(ARCH),x86_64)
ifeq ($(OS),linux)
	cp $(FW_LIB) libassembly-ui.a
endif
endif

$(CORE_DIR) $(GFX_DIR) $(WIDGET_DIR) $(OS_DIR):
	mkdir -p $@

$(CORE_DIR)/%.o: $(CORE_SRC_DIR)/%.s $(SHARED_INCS) | $(CORE_DIR)
	$(AS) $< -o $@

$(GFX_DIR)/%.o: $(GFX_SRC_DIR)/%.s $(SHARED_INCS) | $(GFX_DIR)
	$(AS) $< -o $@

$(GFX_DIR)/ui_gfx.o: $(GFX_SRC_DIR)/ui_gfx.s $(SHARED_INCS) assets/font.bin | $(GFX_DIR)
	$(AS) $< -o $@

$(GFX_DIR)/ui_font_mono.o: $(GFX_SRC_DIR)/ui_font_mono.s $(SHARED_INCS) assets/font_mono.bin | $(GFX_DIR)
	$(AS) $< -o $@

$(WIDGET_DIR)/%.o: $(WIDGET_SRC_DIR)/%.s $(SHARED_INCS) $(WIDGET_INC) | $(WIDGET_DIR)
	$(AS) $< -o $@

$(OS_DIR)/%.o: $(OS_SRC_DIR)/%.s $(SHARED_INCS) $(OS_INCS) | $(OS_DIR)
	$(AS) $< -o $@

$(FW_LIB): $(FW_OBJS)
	@if [ -z "$(OS_SRCS)" ]; then echo "Error: OS '$(OS)' for ARCH '$(ARCH)' has no implementation yet in $(OS_SRC_DIR)"; exit 1; fi
	$(AR) rcs $@ $(FW_OBJS)

release: all
	mkdir -p dist
	cp $(FW_LIB) dist/libassembly-ui-$(ARCH).a
	tar --exclude='*.o' -czvf dist/$(PKG_NAME).tar.gz src assets scripts Makefile README.md LICENSE dist/libassembly-ui-$(ARCH).a
	cd dist && sha256sum $(PKG_NAME).tar.gz libassembly-ui-$(ARCH).a > SHA256SUMS.txt

clean:
	rm -rf build libassembly-ui.a *.ppm dist

.PHONY: all lib release clean
