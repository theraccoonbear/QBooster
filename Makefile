# Build the transpiler and the runtime library; run the conformance suite.
#
#   make                build build/qbooster and build/libqbrt.a
#   make BACKEND=sdl2   the same with the SDL2 backend (needs `pkg-config sdl2`; docs/adr/1054-*.md);
#                       BACKEND=headless is the default and needs only a C compiler
#   make test           script tests (scripts/*-test.sh), then scripts/conformance.sh (qbooster -> C -> cc -> run -> diff),
#                       JOBS cases at a time (make test JOBS=N; default: the number of CPUs)
#   make rt-test        scripts/rt-test.sh (runtime C drivers vs blessed output, incl. conformance/pending/)
#   make sss-test       scripts/sss-tests.sh (SSS console tests; ratchet in conformance/sss-passing.txt)
#   make sss-audio-test scripts/sss-audio-oracle.sh (SSS's musrender and voicerender WAVs vs the qb64pe builds')
#   make WERROR=1      treat compiler warnings as errors
#   make bless          scripts/bless.sh (regenerate conformance/expected/ with qb64pe)
#   make difftest       build/difftest (random-program generator; run with scripts/difftest.sh)
#   make clean
#
# Floating point: -ffp-contract=off (no fused multiply-add), never
# -ffast-math. -fwrapv makes signed overflow wrap, which is what the C++
# qb64pe generates does in practice (LONG * LONG overflow, for example).
# On 32-bit x86 add -msse2 -mfpmath=sse so float math is not done on x87.

CC ?= cc
AR ?= ar
CSTD = -std=c99
WARN = -Wall -Wextra
FPFLAGS = -ffp-contract=off -fno-fast-math -fwrapv
OPT ?= -O2
CFLAGS ?= $(OPT)
ifdef WERROR
WARN += -Werror
endif
ALL_CFLAGS = $(CSTD) $(WARN) $(FPFLAGS) $(CFLAGS)
LDLIBS = -lm
# build/ is shared by native and scripts/dev.sh container builds: objects depend
# on $(BUILD)/cc-id, which changes (and so rebuilds them) when the compiler does.
CC_ID := $(shell $(CC) --version 2>/dev/null | head -n 1)

BUILD = build
QBOOSTER_SRC = $(wildcard compiler/src/*.c)
QBOOSTER_OBJ = $(patsubst compiler/src/%.c,$(BUILD)/obj/qbooster/%.o,$(QBOOSTER_SRC))
RT_SRC = $(wildcard runtime/core/*.c) $(wildcard runtime/gfx/*.c) $(wildcard runtime/snd/*.c) $(wildcard runtime/lib/*.c)
RT_OBJ = $(patsubst runtime/%.c,$(BUILD)/obj/rt/%.o,$(RT_SRC))

# The backend linked into build/libqbrt.a. Programs link the libraries listed
# in build/libqbrt.ldlibs, which is written with the archive.
BACKEND ?= headless
ifeq ($(BACKEND),headless)
BACKEND_OBJ = $(BUILD)/obj/rt/backends/headless/headless.o
else ifeq ($(BACKEND),sdl2)
# The sdl2 backend is the headless backend with a window layered over it: the
# headless source is compiled a second time with the layer's renames.
SDL2_CFLAGS := $(shell pkg-config --cflags sdl2 2>/dev/null)
SDL2_LIBS := $(shell pkg-config --libs sdl2 2>/dev/null)
ifeq ($(SDL2_LIBS),)
$(error BACKEND=sdl2 needs the SDL2 development files (pkg-config sdl2 found nothing); scripts/dev.sh has them)
endif
BACKEND_OBJ = $(BUILD)/obj/rt/backends/sdl2/sdl2.o $(BUILD)/obj/rt/backends/sdl2/headless.o
LDLIBS := $(SDL2_LIBS) $(LDLIBS)
else
$(error BACKEND must be headless or sdl2, not $(BACKEND))
endif

.PHONY: all test rt-test sss-test sss-audio-test bless clean print-cflags difftest FORCE

all: $(BUILD)/qbooster $(BUILD)/libqbrt.a

$(BUILD)/cc-id: FORCE
	@mkdir -p $(BUILD)
	@printf '%s\n' '$(CC_ID)' | cmp -s - $@ || printf '%s\n' '$(CC_ID)' >$@

$(BUILD)/qbooster: $(QBOOSTER_OBJ)
	$(CC) $(ALL_CFLAGS) -o $@ $^

$(BUILD)/obj/qbooster/%.o: compiler/src/%.c $(wildcard compiler/src/*.h compiler/src/*.def) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -c -o $@ $<

difftest: $(BUILD)/difftest

$(BUILD)/difftest: tools/difftest/difftest.c $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -o $@ $<

# The archive is rebuilt from scratch when the backend changes, so it never
# holds two backends.
$(BUILD)/backend-id: FORCE
	@mkdir -p $(BUILD)
	@printf '%s\n' '$(BACKEND)' | cmp -s - $@ || printf '%s\n' '$(BACKEND)' >$@

$(BUILD)/libqbrt.a: $(RT_OBJ) $(BACKEND_OBJ) $(BUILD)/backend-id
	rm -f $@
	$(AR) rcs $@ $(RT_OBJ) $(BACKEND_OBJ)
	printf '%s\n' '$(LDLIBS)' >$(BUILD)/libqbrt.ldlibs

RT_HEADERS = $(wildcard runtime/*.h runtime/*/*.h runtime/backends/*/*.h runtime/gfx/stb/*.h)

$(BUILD)/obj/rt/%.o: runtime/%.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/sdl2.o: runtime/backends/sdl2/sdl2.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(SDL2_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/headless.o: runtime/backends/headless/headless.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -DQBRT_SDL2_LAYER -include runtime/backends/sdl2/layer.h -c -o $@ $<

# The flags scripts use to compile generated programs; they link with
# build/libqbrt.a and the libraries in build/libqbrt.ldlibs.
print-cflags:
	@echo $(ALL_CFLAGS)

test: all
	scripts/adr-index.sh --check
	scripts/lock-test.sh
	scripts/merge-pr-test.sh
	scripts/bless-test.sh
	scripts/sss-tests-test.sh
	scripts/headless-output-test.sh
	scripts/conformance.sh $(if $(JOBS),-j $(JOBS))

rt-test: all
	scripts/rt-test.sh

sss-test: all
	scripts/sss-tests.sh $(if $(JOBS),-j $(JOBS))

sss-audio-test: all
	scripts/sss-audio-oracle.sh

bless:
	scripts/bless.sh

clean:
	rm -rf $(BUILD)
