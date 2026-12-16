# Build the transpiler and the runtime library; run the conformance suite.
#
#   make                build build/qbooster and build/libqbrt.a
#   make test           script tests (scripts/*-test.sh), then scripts/conformance.sh (qbooster -> C -> cc -> run -> diff),
#                       JOBS cases at a time (make test JOBS=N; default: the number of CPUs)
#   make rt-test        scripts/rt-test.sh (runtime C drivers vs blessed output, incl. conformance/pending/)
#   make sss-test       scripts/sss-tests.sh (SSS console tests; ratchet in conformance/sss-passing.txt)
#   make sss-audio-test scripts/sss-audio-oracle.sh (SSS's musrender and voicerender WAVs vs the qb64pe builds')
#   make sss-game       scripts/sss-game.sh (SSS's game and imgdiff built with qbooster: build/sss-game/)
#   make sss-render     scripts/sss-render.sh (SSS's render scenes vs its goldens; ratchet in
#                       conformance/sss-render-passing.txt), JOBS scenes at a time
#   make sss-playthrough scripts/sss-playthrough.sh (SSS's playthrough and tutorial runs)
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
RT_SRC = $(wildcard runtime/core/*.c) $(wildcard runtime/gfx/*.c) $(wildcard runtime/snd/*.c) $(wildcard runtime/lib/*.c) runtime/backends/headless/headless.c
RT_OBJ = $(patsubst runtime/%.c,$(BUILD)/obj/rt/%.o,$(RT_SRC))

.PHONY: all test rt-test sss-test sss-audio-test sss-game sss-render sss-playthrough bless clean print-cflags difftest FORCE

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

$(BUILD)/libqbrt.a: $(RT_OBJ)
	$(AR) rcs $@ $^

$(BUILD)/obj/rt/%.o: runtime/%.c $(wildcard runtime/*.h runtime/*/*.h runtime/backends/*/*.h runtime/gfx/stb/*.h) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -c -o $@ $<

# The flags scripts use to compile generated programs.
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

sss-game: all
	scripts/sss-game.sh

sss-render: all
	scripts/sss-render.sh $(if $(JOBS),-j $(JOBS))

sss-playthrough: all
	scripts/sss-playthrough.sh

bless:
	scripts/bless.sh

clean:
	rm -rf $(BUILD)
