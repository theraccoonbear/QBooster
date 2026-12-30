# Build the transpiler and the runtime library; run the conformance suite.
#
#   make                build build/qbooster and build/libqbrt.a
#   make BACKEND=sdl2   the same with the SDL2 backend (needs `pkg-config sdl2`; docs/adr/1054-*.md);
#                       BACKEND=headless is the default and needs only a C compiler
#   make BACKEND=libretro BUILD=build/libretro   the runtime for libretro cores, position-independent
#                       (docs/adr/1069-*.md); a core is linked per program by scripts/libretro-core.sh
#   make libretro-test  scripts/libretro-test.sh (a core in a test frontend against the headless backend)
#   make HTTP=curl      also build build/libqbrt-curl.a (HTTP through libcurl; see HTTP below)
#   make HTTP=winhttp   Windows (MinGW-w64): build/libqbrt-winhttp.a, HTTP through WinHTTP
#   make HTTP=none      programs link build/libqbrt.a: no HTTP (the default except on native Linux,
#                       where HTTP=mbedtls builds build/libqbrt-mbedtls.a: HTTP and HTTPS over the
#                       vendored Mbed TLS, ADR-1505)
#   make print-libs     what a generated program links (the runtime archive and, for
#                       BACKEND=sdl2 or HTTP=curl, SDL2 and libcurl)
#   make test           script tests (scripts/*-test.sh), then scripts/conformance.sh (qbooster -> C -> cc -> run -> diff),
#                       JOBS cases at a time (make test JOBS=N; default: the number of CPUs), then again with
#                       --split (every program with a SUB or FUNCTION split into parts compiled apart; ADR-1309)
#   make test PART=scripts|cases|split  one part of make test: the script tests, the conformance run, or the
#                       --split run; the three together are make test (CI runs them as jobs side by side; ADR-1355)
#   make rt-test        scripts/rt-test.sh (runtime C drivers vs blessed output, incl. conformance/pending/)
#   make sss-test       scripts/sss-tests.sh (SSS console tests; ratchet in conformance/sss-passing.txt)
#   make qb64pe-test    scripts/qb64pe-tests.sh (QB64-PE 4.5.0's tests/compile_tests vs qb64pe's output;
#                       ratchet in conformance/qb64pe-tests-passing.txt; docs/adr/1374-*.md), JOBS at a time
#   make sss-audio-test scripts/sss-audio-oracle.sh (SSS's musrender and voicerender WAVs vs the qb64pe builds')
#   make sound-test     scripts/sound-oracle.sh (the frames SOUND and PLAY queue vs the qb64pe builds'; ADR-1339)
#                       and scripts/sound-live-test.sh (they are heard whatever the program does; ADR-1622)
#   make oracle-test    scripts/oracle-programs.sh (the oracle programs of oracle-programs.ref vs their
#                       qb64pe builds' transcripts; ratchet in conformance/oracle-passing.txt; ADR-1345)
#   make sss-determinism scripts/sss-determinism.sh (SSS's playthrough flat out vs --realtime, qbooster build)
#   make sss-game       scripts/sss-game.sh (SSS's game and imgdiff built with qbooster: build/sss-game/)
#   make sss-render     scripts/sss-render.sh (SSS's render scenes vs its goldens; ratchet in
#                       conformance/sss-render-passing.txt), JOBS scenes at a time;
#                       RENDER_PART=K/N: part K of N
#   make sss-playthrough scripts/sss-playthrough.sh (SSS's playthrough and tutorial runs)
#   make sss-bench      scripts/sss-bench.sh (SSS's frame-time bench, qbooster build vs the qb64pe
#                       builds; dev container only; RUNS=N runs each, default 5; CPU=LIST pins; a measurement)
#   make sss-play       scripts/sss-play.sh (SSS built with BACKEND=sdl2 in the dev container,
#                       then played in a window on this host: build/sss-play/)
#   make EXEC=host ...  run every program the test targets run host-driven (exports
#                       QBRT_EXEC=host: a program thread stepped by the desktop host loop;
#                       docs/adr/1062-*.md); EXEC=straight (the default) runs them straight through
#   make TARGET=wasm [WASM=jspi|asyncify] all|test|rt-test  the runtime and programs for wasm32
#                       with emcc, run under node, host-driven (docs/adr/1064-*.md; in the dev image's
#                       emscripten stage: QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make ...);
#                       with TARGET=wasm, test also runs scripts/browser-keys-test.sh,
#                       scripts/browser-touch-keys-test.sh, scripts/browser-keyboard-test.sh and
#                       scripts/browser-files-test.sh
#   make TARGET=wasm BACKEND=browser [WASM=...]  the runtime for a web page (docs/adr/1066-*.md;
#                       files kept across visits and HTTP through fetch: docs/adr/1067-*.md)
#   make TARGET=wasm web     SSS for the browser in build/web (scripts/sss-web.sh --build-only)
#   make TARGET=wasm web-test  input cases and SSS in headless Chrome, both builds (scripts/web-test.sh);
#                       WEB_WASM=jspi|asyncify: one of them
#   make TARGET=wasm web-kit   what a compiler in the page needs to build programs, in build/web-kit
#                       (scripts/web-kit.sh; docs/adr/1728-*.md)
#   make TARGET=wasm web-kit-test  the kit against what emcc makes for real programs (scripts/web-kit-test.sh)
#   make TARGET=wasm web-run   the page that compiles and runs BASIC by itself, in build/web-run-pages, after
#                       scripts/fetch-web-clang.sh (docs/adr/1731-*.md); scripts/web-run.sh also serves it
#   make TARGET=wasm web-run-test  that page in headless Chrome (scripts/web-run-test.sh)
#   make TARGET=wasm web-ide   the IDE's page, in build/web-ide; what is published of it: docs/adr/1767-*.md
#                       (docs/adr/1711-*.md); scripts/web-ide.sh builds and serves it
#   make TARGET=wasm web-ide-test  that page in headless Chrome (scripts/web-ide-test.sh)
#   make sss-web        scripts/sss-web.sh: build/web built in the emscripten stage, served on 127.0.0.1:8066
#   make TARGET=ios IOS_SDL2=PREFIX [IOS_SDK=iphonesimulator|iphoneos]  the runtime for an iOS app
#                       (sdl2 backend, Xcode's clang; macOS only; docs/adr/1073-*.md); apps are
#                       linked by scripts/ios-build.sh
#   make TARGET=switch  the runtime for a libretro core linked into RetroArch for the Nintendo
#                       Switch (libretro backend, devkitA64; docs/adr/1382-*.md); the core and
#                       the .nro are built by scripts/switch-nro.sh
#   make TARGET=switch BACKEND=sdl2  the runtime for a native Switch homebrew app (sdl2
#                       backend over devkitPro's switch-sdl2, devkitA64; docs/adr/1383-*.md); apps
#                       are linked and packaged by scripts/switch-app.sh
#   make TARGET=switch-linux all|test  the runtime and programs built with the Switch's compiler,
#                       flags and newlib (libm, printf), linked as static aarch64 Linux executables
#                       that run under qemu-aarch64 (binfmt_misc) or on an aarch64 Linux host; build
#                       and test in QBOOSTER_DEV_TARGET=switch scripts/dev.sh (docs/adr/1414-*.md)
#   make TARGET=vita    the runtime for a libretro core linked into RetroArch for the PS Vita
#                       (libretro backend, vitasdk; docs/adr/1430-*.md); the core and the .vpk
#                       are built by scripts/vita-vpk.sh
#   make TARGET=vita BACKEND=sdl2  the runtime for a native Vita app (sdl2 backend over
#                       vitasdk's SDL2, vitasdk; docs/adr/1442-*.md); apps are linked and
#                       packaged as a .vpk by scripts/vita-app.sh
#   make TARGET=vita-linux all|test  programs built with vitasdk's compiler, flags and newlib as
#                       static 32-bit ARM Linux executables (headless backend,
#                       runtime/backends/vita-linux; docs/adr/1430-*.md), run by build/qemu/qemu-arm
#                       (scripts/fetch-qemu.sh); in vitasdk's image: QBOOSTER_DEV_TARGET=vita
#                       scripts/dev.sh make TARGET=vita-linux test
#   make TARGET=wiiu    the runtime for a libretro core linked into RetroArch's Wii U port
#                       (libretro backend, devkitPPC; docs/adr/1431-*.md); the core and the
#                       .rpx are built by scripts/wiiu-rpx.sh
#   make TARGET=wiiu-linux all|test  programs built with devkitPPC, the Wii U's flags and newlib as
#                       static 32-bit big-endian PowerPC Linux executables (headless backend,
#                       runtime/backends/wiiu-linux; docs/adr/1431-*.md), run by build/qemu/qemu-ppc
#                       (scripts/fetch-qemu.sh tools/wiiu/qemu-ppc.ref); in devkitPPC's image:
#                       QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh make TARGET=wiiu-linux test
#   make print-cc, print-target  the compiler for generated programs; native, wasm-jspi, wasm-asyncify,
#                       ios-iphonesimulator, ios-iphoneos, switch, switch-sdl2, switch-linux, vita, vita-sdl2,
#                       vita-linux, wiiu or wiiu-linux
#   make WATCHDOG=1 test|sss-test  translate with qbooster --watchdog (back-edge checks)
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
# Windows with MinGW-w64 (docs/adr/1344-*.md): the printf family is MinGW-w64's
# own, which takes the x87 long double (UCRT's takes a long double as a double),
# and programs link statically, so they run with no MinGW DLL beside them.
ifneq ($(findstring -w64-,$(shell $(CC) -dumpmachine 2>/dev/null)),)
ALL_CFLAGS += -D__USE_MINGW_ANSI_STDIO=1
WIN_LIBS = -static
endif
LDLIBS = -lm
# build/ is shared by native and scripts/dev.sh container builds: objects depend
# on $(BUILD)/cc-id, which changes (and so rebuilds them) when the compiler does.
CC_ID := $(shell $(CC) --version 2>/dev/null | head -n 1)

BUILD = build
QBOOSTER_SRC = $(wildcard compiler/src/*.c)
QBOOSTER_OBJ = $(patsubst compiler/src/%.c,$(BUILD)/obj/qbooster/%.o,$(QBOOSTER_SRC))
RT_SRC = $(wildcard runtime/core/*.c) $(wildcard runtime/gfx/*.c) $(wildcard runtime/snd/*.c) $(wildcard runtime/lib/*.c)
RT_OBJ = $(patsubst runtime/%.c,$(BUILD)/obj/rt/%.o,$(RT_SRC))

# The target the runtime and programs are built for: native (the default), wasm
# (below) or ios. TARGET=ios builds the runtime for an iOS app with the sdl2
# backend and Xcode's clang (docs/adr/1073-*.md): IOS_SDK=iphonesimulator (the
# default) or iphoneos, IOS_ARCH (arm64), IOS_MIN (the deployment target), and
# IOS_SDL2, the prefix of an SDL2 built for that SDK by scripts/ios-sdl2.sh. Only
# the runtime is built (build/ios/SDK/libqbrt.a); build/qbooster stays native
# (plain make) and scripts/ios-build.sh links programs into app bundles. The
# entry is runtime/backends/sdl2/ios_main.c (SDL_main) in place of qbrt_entry.c.
TARGET ?= native
ifeq ($(TARGET),ios)
IOS_SDK ?= iphonesimulator
IOS_ARCH ?= arm64
IOS_MIN ?= 14.0
ifeq ($(IOS_SDK),iphonesimulator)
IOS_TRIPLE = $(IOS_ARCH)-apple-ios$(IOS_MIN)-simulator
else ifeq ($(IOS_SDK),iphoneos)
IOS_TRIPLE = $(IOS_ARCH)-apple-ios$(IOS_MIN)
else
$(error IOS_SDK must be iphonesimulator or iphoneos, not '$(IOS_SDK)')
endif
ifeq ($(if $(IOS_SDL2),$(wildcard $(IOS_SDL2)/bin/sdl2-config)),)
$(error TARGET=ios needs IOS_SDL2, the prefix of an SDL2 built for $(IOS_SDK) by scripts/ios-sdl2.sh)
endif
ifneq ($(origin BACKEND),undefined)
ifneq ($(BACKEND),sdl2)
$(error TARGET=ios has the sdl2 backend only, not BACKEND=$(BACKEND))
endif
endif
BACKEND = sdl2
CC = xcrun -sdk $(IOS_SDK) clang -target $(IOS_TRIPLE)
AR = xcrun -sdk $(IOS_SDK) ar
CC_ID := $(shell $(CC) --version 2>/dev/null | head -n 1) $(IOS_TRIPLE)
BUILD = build/ios/$(IOS_SDK)
SDL2_CONFIG = $(IOS_SDL2)/bin/sdl2-config
SDL2_MAIN = $(IOS_SDL2)/lib/libSDL2main.a
ifneq ($(filter-out none mbedtls,$(HTTP)),)
$(error TARGET=ios has HTTP=mbedtls (the default) and HTTP=none, not HTTP=$(HTTP))
endif
RT_OBJ = $(patsubst runtime/%.c,$(BUILD)/obj/rt/%.o,$(filter-out runtime/core/qbrt_entry.c,$(RT_SRC)) \
	runtime/backends/sdl2/ios_main.c)
endif

# TARGET=switch builds the runtime for a libretro core statically linked into
# RetroArch for the Nintendo Switch (docs/adr/1382-*.md): the libretro backend,
# devkitA64 from $(DEVKITPRO) (the pinned devkitpro/devkita64 image:
# QBOOSTER_DEV_TARGET=switch scripts/dev.sh), the CPU flags of libnx's
# switch_rules and RetroArch's Makefile.libnx. Only the runtime is built
# (build/switch/libqbrt.a); scripts/switch-nro.sh builds the core and the .nro.
# TARGET=switch BACKEND=sdl2 builds the runtime for a native homebrew app
# instead (docs/adr/1383-*.md): the sdl2 backend over devkitPro's switch-sdl2
# (its sdl2-config), the entry runtime/backends/sdl2/switch_main.c in place of
# qbrt_entry.c, into build/switch-sdl2/libqbrt.a; scripts/switch-app.sh links
# and packages a program.
ifeq ($(TARGET),switch)
ifeq ($(strip $(DEVKITPRO)),)
$(error TARGET=switch needs DEVKITPRO; QBOOSTER_DEV_TARGET=switch scripts/dev.sh has it)
endif
ifeq ($(origin BACKEND),undefined)
BACKEND = libretro
else ifeq ($(filter $(BACKEND),libretro sdl2),)
$(error TARGET=switch has the libretro and sdl2 backends only, not BACKEND=$(BACKEND))
endif
ifneq ($(HTTP),)
ifneq ($(HTTP),none)
$(error TARGET=switch has no HTTP (HTTP=$(HTTP)))
endif
endif
CC = $(DEVKITPRO)/devkitA64/bin/aarch64-none-elf-gcc
AR = $(DEVKITPRO)/devkitA64/bin/aarch64-none-elf-gcc-ar
CC_ID := $(shell $(CC) --version 2>/dev/null | head -n 1) switch
ifeq ($(BACKEND),sdl2)
BUILD = build/switch-sdl2
SDL2_CONFIG = $(DEVKITPRO)/portlibs/switch/bin/sdl2-config
RT_OBJ = $(patsubst runtime/%.c,$(BUILD)/obj/rt/%.o,$(filter-out runtime/core/qbrt_entry.c,$(RT_SRC)) \
	runtime/backends/sdl2/switch_main.c runtime/backends/sdl2/native_main.c)
else
BUILD = build/switch
endif
ALL_CFLAGS += -march=armv8-a+crc+crypto -mtune=cortex-a57 -mtp=soft -fPIE -ffunction-sections -D__SWITCH__
endif

# TARGET=vita builds the runtime for the PS Vita (docs/adr/1430-*.md) with
# vitasdk's arm-vita-eabi-gcc from $(VITASDK) (the pinned vitasdk image:
# QBOOSTER_DEV_TARGET=vita scripts/dev.sh) and the CPU flags of RetroArch's
# Makefile.vita. The libretro backend (the default) is for a core statically
# linked into RetroArch (build/vita/libqbrt.a; scripts/vita-vpk.sh builds the
# core and the .vpk). TARGET=vita BACKEND=sdl2 builds the runtime for a native
# app instead (docs/adr/1442-*.md): the sdl2 backend over vitasdk's SDL2 (its
# sdl2-config), the entry runtime/backends/sdl2/vita_main.c in place of
# qbrt_entry.c, into build/vita-sdl2/libqbrt.a; scripts/vita-app.sh links and
# packages a program. Neither is position-independent. Only the runtime is built.
ifeq ($(TARGET),vita)
ifeq ($(strip $(VITASDK)),)
$(error TARGET=vita needs VITASDK; QBOOSTER_DEV_TARGET=vita scripts/dev.sh has it)
endif
ifeq ($(origin BACKEND),undefined)
BACKEND = libretro
else ifeq ($(filter $(BACKEND),libretro sdl2),)
$(error TARGET=vita has the libretro and sdl2 backends only, not BACKEND=$(BACKEND))
endif
ifneq ($(HTTP),)
ifneq ($(HTTP),none)
$(error TARGET=vita has no HTTP (HTTP=$(HTTP)))
endif
endif
CC = $(VITASDK)/bin/arm-vita-eabi-gcc
AR = $(VITASDK)/bin/arm-vita-eabi-gcc-ar
CC_ID := $(shell $(CC) --version 2>/dev/null | head -n 1) vita
ifeq ($(BACKEND),sdl2)
BUILD = build/vita-sdl2
SDL2_CONFIG = $(VITASDK)/arm-vita-eabi/bin/sdl2-config
RT_OBJ = $(patsubst runtime/%.c,$(BUILD)/obj/rt/%.o,$(filter-out runtime/core/qbrt_entry.c,$(RT_SRC)) \
	runtime/backends/sdl2/vita_main.c runtime/backends/sdl2/native_main.c)
else
BUILD = build/vita
endif
ALL_CFLAGS += -march=armv7-a -mfpu=neon -mfloat-abi=hard -mword-relocations -DVITA
endif

# TARGET=wiiu builds the runtime for a libretro core statically linked into
# RetroArch's Wii U port (docs/adr/1431-*.md): the libretro backend, devkitPPC
# from $(DEVKITPPC) (the pinned devkitpro/devkitppc image:
# QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh) with the CPU flags of RetroArch's
# Makefile.wiiu, and QBRT_WIIU_OS for the calls into Cafe OS that RetroArch's
# own import stubs give. Only the runtime is built (build/wiiu/libqbrt.a);
# scripts/wiiu-rpx.sh builds the core and the .rpx.
ifeq ($(TARGET),wiiu)
ifeq ($(strip $(DEVKITPPC)),)
$(error TARGET=wiiu needs DEVKITPPC; QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh has it)
endif
ifneq ($(origin BACKEND),undefined)
ifneq ($(BACKEND),libretro)
$(error TARGET=wiiu has the libretro backend only, not BACKEND=$(BACKEND))
endif
endif
ifneq ($(HTTP),)
ifneq ($(HTTP),none)
$(error TARGET=wiiu has no HTTP (HTTP=$(HTTP)))
endif
endif
BACKEND = libretro
CC = $(DEVKITPPC)/bin/powerpc-eabi-gcc
AR = $(DEVKITPPC)/bin/powerpc-eabi-gcc-ar
CC_ID := $(shell $(CC) --version 2>/dev/null | head -n 1) wiiu
BUILD = build/wiiu
ALL_CFLAGS += -mcpu=750 -meabi -mhard-float -ffunction-sections -fdata-sections -D__WIIU__ -DQBRT_WIIU_OS
endif

# The backend linked into the runtime archives (docs/adr/1054-*.md).
BACKEND ?= headless
ifeq ($(BACKEND),headless)
BACKEND_OBJ = $(BUILD)/obj/rt/backends/headless/headless.o
else ifeq ($(BACKEND),sdl2)
# The sdl2 backend is the headless backend with a window layered over it: the
# headless source is compiled a second time with the layer's renames.
ifdef SDL2_CONFIG
# an SDL2 built for another target: its sdl2-config, and every library it
# needs (but -lpthread and -lm, which RT_LIBS adds), after its main if it has one
SDL2_CFLAGS := $(shell $(SDL2_CONFIG) --cflags 2>/dev/null)
SDL2_LIBS := $(SDL2_MAIN) $(filter-out -lpthread -lm,$(shell $(SDL2_CONFIG) --static-libs 2>/dev/null))
else
SDL2_CFLAGS := $(shell pkg-config --cflags sdl2 2>/dev/null)
SDL2_LIBS := $(shell pkg-config --libs sdl2 2>/dev/null)
endif
ifeq ($(SDL2_LIBS),)
$(error BACKEND=sdl2 needs the SDL2 development files (pkg-config sdl2 found nothing); scripts/dev.sh has them)
endif
# program.c is the program's side and is compiled without SDL's headers;
# sdl2.c, pads.c and touch.c, the host side, make every SDL call (docs/adr/1222-*.md).
# SDL2_HOST_CFLAGS is added to the host side only (scripts/host-test.sh --sdl2
# instruments it to check which thread runs it).
BACKEND_OBJ = $(BUILD)/obj/rt/backends/sdl2/sdl2.o $(BUILD)/obj/rt/backends/sdl2/pads.o $(BUILD)/obj/rt/backends/sdl2/touch.o $(BUILD)/obj/rt/backends/sdl2/program.o $(BUILD)/obj/rt/backends/sdl2/dialogs.o $(BUILD)/obj/rt/backends/sdl2/headless.o
else ifeq ($(BACKEND),browser)
ifneq ($(TARGET),wasm)
$(error BACKEND=browser needs TARGET=wasm)
endif
else ifeq ($(BACKEND),libretro)
# The libretro backend is the headless backend with a libretro core layered
# over it, compiled position-independent for a shared library. Its archive is
# for cores only (scripts/libretro-core.sh), not for executables. A Vita
# executable is not position-independent: vita-elf-create refuses the GOT's
# relocations.
ifneq ($(TARGET),vita)
ALL_CFLAGS += -fPIC
endif
BACKEND_OBJ = $(BUILD)/obj/rt/backends/libretro/libretro.o $(BUILD)/obj/rt/backends/libretro/headless.o
ifeq ($(TARGET),wiiu)
# RetroArch's Wii U port compiles and links without PIC (its elf2rpl turns the
# relocations of absolute code into the RPX's); wiiu.c gives newlib its threads,
# locks and sleeps over Cafe OS (docs/adr/1431-*.md)
ALL_CFLAGS := $(filter-out -fPIC,$(ALL_CFLAGS))
BACKEND_OBJ += $(BUILD)/obj/rt/backends/libretro/wiiu.o
endif
else
$(error BACKEND must be headless, sdl2, libretro or browser, not $(BACKEND))
endif

# The execution mode of the programs the test targets run (docs/adr/1062-*.md).
ifneq ($(EXEC),)
ifeq ($(filter $(EXEC),straight host),)
$(error EXEC must be straight or host, not '$(EXEC)')
endif
export QBRT_EXEC := $(EXEC)
endif

# HTTP for programs (platform.h section 5, docs/adr/1059-*.md, 1505-*.md).
# HTTP=mbedtls, the default on native Linux, builds build/libqbrt-mbedtls.a: HTTP
# and HTTPS over sockets and the vendored Mbed TLS, with no library beyond the C
# library's. HTTP=curl, the default on macOS (docs/adr/1509-*.md), builds
# build/libqbrt-curl.a with HTTP through libcurl, which needs libcurl's headers to
# build and -lcurl to link (make HTTP=curl print-libs); on macOS that is the SDK's,
# /usr/lib/libcurl.4.dylib at run time. HTTP=winhttp, the default on Windows
# (MinGW-w64), builds build/libqbrt-winhttp.a. HTTP=none, the default elsewhere and
# for every TARGET but native, has none and needs no library.
ifeq ($(TARGET),native)
ifeq ($(shell uname -s),Linux)
HTTP ?= mbedtls
else ifeq ($(shell uname -s),Darwin)
HTTP ?= curl
else ifneq ($(WIN_LIBS),)
HTTP ?= winhttp
endif
endif
ifeq ($(TARGET),ios)
HTTP ?= mbedtls
endif
HTTP ?= none
HTTP_NONE_OBJ = $(BUILD)/obj/rt/backends/http/qbrt_http_none.o
HTTP_CURL_OBJ = $(BUILD)/obj/rt/backends/http/qbrt_http_curl.o
HTTP_WINHTTP_OBJ = $(BUILD)/obj/rt/backends/http/qbrt_http_winhttp.o
HTTP_STRERROR_OBJ = $(BUILD)/obj/rt/backends/http/qbrt_http_strerror.o
# The program-thread mechanism of host-driven execution (docs/adr/1062-*.md),
# in every archive: POSIX threads, so programs link -lpthread.
THREAD_OBJ = $(BUILD)/obj/rt/backends/thread/qbrt_thread.o
RT_LIB = $(BUILD)/libqbrt.a
RT_LIBS = $(SDL2_LIBS) -lpthread -lm $(WIN_LIBS)
ifeq ($(HTTP),curl)
ifeq ($(shell uname -s),Darwin)
# the SDK's libcurl, not a Homebrew one that pkg-config may find (docs/adr/1509-*.md)
CURL_CFLAGS :=
CURL_LIBS := -lcurl
else
CURL_CFLAGS := $(shell pkg-config --cflags libcurl 2>/dev/null)
CURL_LIBS := $(shell pkg-config --libs libcurl 2>/dev/null || echo -lcurl)
endif
RT_LIB = $(BUILD)/libqbrt-curl.a
RT_LIBS = $(SDL2_LIBS) $(CURL_LIBS) -lpthread -lm
else ifeq ($(HTTP),winhttp)
ifeq ($(WIN_LIBS),)
$(error HTTP=winhttp is for Windows (MinGW-w64) only)
endif
RT_LIB = $(BUILD)/libqbrt-winhttp.a
RT_LIBS = $(SDL2_LIBS) -lwinhttp -lpthread -lm $(WIN_LIBS)
else ifeq ($(HTTP),mbedtls)
RT_LIB = $(BUILD)/libqbrt-mbedtls.a
RT_LIBS = $(SDL2_LIBS) -lpthread -lm
ifeq ($(TARGET),ios)
# the OS judges the server's chain (docs/adr/1521-*.md): system frameworks only
RT_LIBS += -framework Security -framework CoreFoundation
endif
else ifneq ($(HTTP),none)
$(error HTTP must be none, curl, winhttp or mbedtls, not '$(HTTP)')
endif

# HTTP=mbedtls: HTTP and HTTPS over sockets and the vendored Mbed TLS
# (third_party/mbedtls, docs/adr/1505-*.md). The Mbed TLS objects go into the
# same archive, so only the members a program references are linked.
HTTP_MBEDTLS_OBJ = $(BUILD)/obj/rt/backends/http/qbrt_http_mbedtls.o $(BUILD)/obj/rt/backends/http/qbrt_http_strerror.o
ifeq ($(TARGET),ios)
HTTP_MBEDTLS_OBJ += $(BUILD)/obj/rt/backends/http/qbrt_http_trust_apple.o
endif
MBEDTLS_DIR = third_party/mbedtls
MBEDTLS_SRC = $(wildcard $(MBEDTLS_DIR)/library/*.c)
MBEDTLS_OBJ = $(patsubst $(MBEDTLS_DIR)/library/%.c,$(BUILD)/obj/mbedtls/%.o,$(MBEDTLS_SRC))
# Mbed TLS is compiled with the project's flags (it is clean under -Wall -Wextra) plus its
# configuration; _POSIX_C_SOURCE gives it gmtime_r and getrandom under -std=c99.
MBEDTLS_CFLAGS = -DMBEDTLS_CONFIG_FILE='<qbrt_mbedtls_config.h>' -D_POSIX_C_SOURCE=200809L \
	-I$(MBEDTLS_DIR) -I$(MBEDTLS_DIR)/include -I$(MBEDTLS_DIR)/library
ifeq ($(TARGET),ios)
MBEDTLS_CFLAGS += -D_DARWIN_C_SOURCE
endif

# The target the runtime and programs are built for (#64). TARGET=native, the
# default, is the host's C compiler. TARGET=wasm builds the runtime with
# Emscripten (emcc, in the dev image's emscripten stage) for wasm32, and
# programs as JavaScript plus NAME.wasm that node runs: the headless backend over
# node's own file system (NODERAWFS), environment and standard streams.
# build/qbooster itself is always native. WASM picks how a program yields to
# its host (docs/adr/1064-*.md): jspi (the default) or asyncify; the test
# targets run programs host-driven unless EXEC=straight.
TARGET ?= native
ifeq ($(TARGET),wasm)
WASM ?= jspi
ifeq ($(filter $(WASM),jspi asyncify),)
$(error WASM must be jspi or asyncify, not '$(WASM)')
endif
ifeq ($(filter $(BACKEND),headless browser),)
$(error TARGET=wasm has the headless and browser backends only, not BACKEND=$(BACKEND))
endif
# HTTP=curl is native only; the browser backend has HTTP through fetch (docs/adr/1067-*.md)
ifneq ($(HTTP),none)
$(error TARGET=wasm takes no HTTP= (HTTP=$(HTTP)): BACKEND=browser has fetch, BACKEND=headless none)
endif
EMCC ?= emcc
EMAR ?= emar
WBUILD = $(BUILD)/wasm
EMCC_ID := $(shell $(EMCC) --version 2>/dev/null | head -n 1)
ifeq ($(EMCC_ID),)
$(error TARGET=wasm needs emcc; QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh has it)
endif
# A program's host: the main loop (main(), the desktop host loop) under the
# headless backend; the page (browser.js) under the browser backend.
ifeq ($(BACKEND),headless)
WASM_RT_OBJ = $(patsubst runtime/%.c,$(WBUILD)/obj/rt/%.o,$(RT_SRC) runtime/backends/headless/headless.c \
	runtime/backends/http/qbrt_http_none.c runtime/backends/emscripten/ctx.c)
RT_LIB = $(WBUILD)/libqbrt-$(WASM).a
# What every program links: node's file system, environment and exit status;
# an 8 MiB stack, as a native main thread has (TYPE locals are large, ADR-0017).
RT_LIBS = -lm -sNODERAWFS=1 -sNODE_HOST_ENV=1 -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH=1 \
	-sSTACK_SIZE=8388608 -sINITIAL_MEMORY=33554432 --pre-js runtime/backends/emscripten/pre.js
WASM_HOST_EXPORT = main
else
# The browser backend (docs/adr/1066-*.md): the headless backend compiled again
# under the sdl2 layer's renames, with the page's canvas, input and audio over
# it. Programs are for a web page: no entry point (the page steps them through
# qbrt_browser_step), an in-memory file system the page fills from a data
# package, the same stack and memory as under node. Directories the page keeps
# across visits are IDBFS mounts, and HTTP goes through fetch (docs/adr/1067-*.md).
WASM_RT_OBJ = $(patsubst runtime/%.c,$(WBUILD)/obj/rt/%.o,$(RT_SRC) runtime/backends/http/qbrt_http_fetch.c \
	runtime/backends/http/qbrt_http_strerror.c runtime/backends/emscripten/ctx.c runtime/backends/browser/browser.c) \
	$(WBUILD)/obj/rt/backends/browser/headless.o
RT_LIB = $(WBUILD)/libqbrt-browser-$(WASM).a
RT_LIBS = -lm -sENVIRONMENT=web -sEXIT_RUNTIME=0 -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=8388608 \
	-sINITIAL_MEMORY=33554432 -sFORCE_FILESYSTEM=1 -lidbfs.js --no-entry -sEXPORTED_FUNCTIONS=_malloc \
	--pre-js runtime/backends/browser/keys.js --pre-js runtime/backends/browser/touch.js \
	--pre-js runtime/backends/browser/keyboard.js --js-library runtime/backends/browser/browser.js --js-library runtime/backends/http/qbrt_http_fetch.js
WASM_HOST_EXPORT = qbrt_browser_step
endif
# The yield mechanism (docs/adr/1064-*.md; runtime/backends/emscripten/ctx*):
# JSPI suspends the host (main, or qbrt_browser_step under the browser backend)
# and qbrt_em_program (the program) as two stacks; Asyncify instruments only
# the functions qbooster lists for the program (qbooster --asyncify-list,
# passed as -sASYNCIFY_ONLY=@FILE by the scripts that link programs); without
# a list it instruments every function that can reach the yield.
ifeq ($(WASM),jspi)
RT_LIBS += -sJSPI -sJSPI_EXPORTS=$(WASM_HOST_EXPORT),qbrt_em_program --js-library runtime/backends/emscripten/ctx_jspi.js
else
RT_LIBS += -sASYNCIFY -sASYNCIFY_IMPORTS=qbrt_plat_ctx_yield --js-library runtime/backends/emscripten/ctx_asyncify.js
endif
# The test targets run programs host-driven unless EXEC says otherwise.
ifeq ($(EXEC),)
export QBRT_EXEC := host
endif
endif

# TARGET=vita-linux (docs/adr/1430-*.md): the runtime with the headless
# backend, compiled by vitasdk's GCC with the Vita's flags (TARGET=vita's), and
# programs linked with the libc and libm that a Vita .vpk links, but as static
# 32-bit ARM Linux executables: runtime/backends/vita-linux/linux.c is their
# entry and gives vitasdk's newlib the kernel functions it imports from the
# Vita's system (sceIo*, sceKernel*, sceRtc*), over Linux's system calls. They
# run straight through (no threads) under qemu-arm (scripts/fetch-qemu.sh puts
# one in build/qemu) or on a Linux host that runs 32-bit ARM code.
# build/qbooster stays native (the host's cc), as under TARGET=wasm; the
# runtime goes to build/vita-linux/.
ifeq ($(TARGET),vita-linux)
ifeq ($(strip $(VITASDK)),)
$(error TARGET=vita-linux needs VITASDK; QBOOSTER_DEV_TARGET=vita scripts/dev.sh has it)
endif
ifneq ($(BACKEND),headless)
$(error TARGET=vita-linux has the headless backend only, not BACKEND=$(BACKEND))
endif
ifneq ($(HTTP),none)
$(error TARGET=vita-linux has no HTTP (HTTP=$(HTTP)))
endif
ifeq ($(EXEC),host)
$(error TARGET=vita-linux runs programs straight through only: it has no threads)
endif
XCC = $(VITASDK)/bin/arm-vita-eabi-gcc
XAR = $(VITASDK)/bin/arm-vita-eabi-gcc-ar
XCC_ID := $(shell $(XCC) --version 2>/dev/null | head -n 1) vita-linux
XBUILD = $(BUILD)/vita-linux
XCFLAGS = $(ALL_CFLAGS) -march=armv7-a -mfpu=neon -mfloat-abi=hard -mword-relocations -DVITA
XRT_OBJ = $(patsubst runtime/%.c,$(XBUILD)/obj/rt/%.o,$(RT_SRC) runtime/backends/headless/headless.c \
	runtime/backends/http/qbrt_http_none.c runtime/backends/thread/qbrt_thread.c)
XSTART_OBJ = $(XBUILD)/obj/rt/backends/vita-linux/linux.o
RT_LIB = $(XBUILD)/libqbrt.a
# main is in the runtime archive, which the link reads before the entry asks for it
RT_LIBS = $(XSTART_OBJ) -Wl,--undefined=main -nostartfiles -nodefaultlibs -static \
	-Wl,--start-group -lc -lm -lgcc -Wl,--end-group
endif

# TARGET=wiiu-linux (docs/adr/1431-*.md): the runtime with the headless
# backend, compiled by devkitPPC with the Wii U's flags (wut's MACHDEP), and
# programs linked with the newlib, libm and libsysbase that a Wii U build
# links, but as static 32-bit big-endian PowerPC Linux executables:
# runtime/backends/wiiu-linux/linux.c is their entry and gives libsysbase
# Linux's system calls in place of wut's. They run straight through (no
# threads) under qemu-ppc (scripts/fetch-qemu.sh puts one in build/qemu).
# build/qbooster stays native (the host's cc), as under TARGET=wasm; the
# runtime goes to build/wiiu-linux/.
ifeq ($(TARGET),wiiu-linux)
ifeq ($(strip $(DEVKITPPC)),)
$(error TARGET=wiiu-linux needs DEVKITPPC; QBOOSTER_DEV_TARGET=wiiu scripts/dev.sh has it)
endif
ifneq ($(BACKEND),headless)
$(error TARGET=wiiu-linux has the headless backend only, not BACKEND=$(BACKEND))
endif
ifneq ($(HTTP),none)
$(error TARGET=wiiu-linux has no HTTP (HTTP=$(HTTP)))
endif
ifeq ($(EXEC),host)
$(error TARGET=wiiu-linux runs programs straight through only: it has no threads)
endif
XCC = $(DEVKITPPC)/bin/powerpc-eabi-gcc
XAR = $(DEVKITPPC)/bin/powerpc-eabi-gcc-ar
XCC_ID := $(shell $(XCC) --version 2>/dev/null | head -n 1) wiiu-linux
XBUILD = $(BUILD)/wiiu-linux
XCFLAGS = $(ALL_CFLAGS) -DESPRESSO -mcpu=750 -meabi -mhard-float -D__WIIU__
XRT_OBJ = $(patsubst runtime/%.c,$(XBUILD)/obj/rt/%.o,$(RT_SRC) runtime/backends/headless/headless.c \
	runtime/backends/http/qbrt_http_none.c runtime/backends/thread/qbrt_thread.c)
XSTART_OBJ = $(XBUILD)/obj/rt/backends/wiiu-linux/linux.o
RT_LIB = $(XBUILD)/libqbrt.a
# main is in the runtime archive, which the link reads before the entry asks for it
RT_LIBS = $(XSTART_OBJ) -Wl,--undefined=main -nostartfiles -static -Wl,--start-group -lsysbase -lc -lm -Wl,--end-group
endif

.PHONY: all test rt-test sss-test qb64pe-test sss-audio-test sound-test oracle-test sss-determinism sss-game sss-render sss-playthrough sss-bench sss-play libretro-test web sss-web web-test web-kit web-kit-test web-run web-run-test web-ide web-ide-test bless clean print-cflags print-libs print-cc print-target print-backend difftest FORCE
# TARGET=switch-linux (docs/adr/1414-*.md): the runtime with the headless
# backend, compiled by devkitA64 with the Switch's flags (TARGET=switch's), and
# programs linked with the newlib, libm and libsysbase that a Switch .nro links,
# but as static aarch64 Linux executables: runtime/backends/newlib-linux/linux.c
# is their entry and gives libsysbase Linux's system calls in place of libnx's.
# They run straight through (no threads) under qemu-aarch64 through
# binfmt_misc, or on an aarch64 Linux host. build/qbooster stays native (the
# host's cc), as under TARGET=wasm; the runtime goes to build/switch-linux/.
ifeq ($(TARGET),switch-linux)
ifeq ($(strip $(DEVKITPRO)),)
$(error TARGET=switch-linux needs DEVKITPRO; QBOOSTER_DEV_TARGET=switch scripts/dev.sh has it)
endif
ifneq ($(BACKEND),headless)
$(error TARGET=switch-linux has the headless backend only, not BACKEND=$(BACKEND))
endif
ifneq ($(HTTP),none)
$(error TARGET=switch-linux has no HTTP (HTTP=$(HTTP)))
endif
ifeq ($(EXEC),host)
$(error TARGET=switch-linux runs programs straight through only: it has no threads)
endif
XCC = $(DEVKITPRO)/devkitA64/bin/aarch64-none-elf-gcc
XAR = $(DEVKITPRO)/devkitA64/bin/aarch64-none-elf-gcc-ar
XCC_ID := $(shell $(XCC) --version 2>/dev/null | head -n 1) switch-linux
XBUILD = $(BUILD)/switch-linux
XCFLAGS = $(ALL_CFLAGS) -march=armv8-a+crc+crypto -mtune=cortex-a57 -mtp=soft -fPIE -ffunction-sections -D__SWITCH__
XRT_OBJ = $(patsubst runtime/%.c,$(XBUILD)/obj/rt/%.o,$(RT_SRC) runtime/backends/headless/headless.c \
	runtime/backends/http/qbrt_http_none.c runtime/backends/thread/qbrt_thread.c)
XSTART_OBJ = $(XBUILD)/obj/rt/backends/newlib-linux/linux.o
RT_LIB = $(XBUILD)/libqbrt.a
# main is in the runtime archive, which the link reads before the entry asks for it
RT_LIBS = $(XSTART_OBJ) -Wl,--undefined=main -nostartfiles -static -Wl,--start-group -lsysbase -lc -lm -Wl,--end-group
endif


ifeq ($(TARGET),wasm)
all: $(BUILD)/qbooster $(RT_LIB)
else ifeq ($(TARGET),native)
all: $(BUILD)/qbooster $(BUILD)/libqbrt.a $(RT_LIB)
else ifeq ($(TARGET),ios)
all: $(RT_LIB)
else ifeq ($(TARGET),switch)
all: $(RT_LIB)
else ifeq ($(TARGET),vita)
all: $(RT_LIB)
else ifeq ($(TARGET),wiiu)
all: $(RT_LIB)
else ifneq ($(filter switch-linux vita-linux wiiu-linux,$(TARGET)),)
all: $(BUILD)/qbooster $(RT_LIB) $(XSTART_OBJ)
else
$(error TARGET must be native, wasm, ios, switch, switch-linux, vita, vita-linux, wiiu or wiiu-linux, not '$(TARGET)')
endif

$(BUILD)/cc-id: FORCE
	@mkdir -p $(BUILD)
	@printf '%s\n' '$(CC_ID)' | cmp -s - $@ || printf '%s\n' '$(CC_ID)' >$@

$(BUILD)/qbooster: $(QBOOSTER_OBJ)
	$(CC) $(ALL_CFLAGS) -o $@ $^ $(LDLIBS)

$(BUILD)/obj/qbooster/%.o: compiler/src/%.c $(wildcard compiler/src/*.h compiler/src/*.def) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -c -o $@ $<

difftest: $(BUILD)/difftest

$(BUILD)/difftest: tools/difftest/difftest.c $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -o $@ $<

# The archives are rebuilt from scratch when the backend changes, so they
# never hold two backends.
$(BUILD)/backend-id: FORCE
	@mkdir -p $(BUILD)
	@printf '%s\n' '$(BACKEND)' | cmp -s - $@ || printf '%s\n' '$(BACKEND)' >$@

$(BUILD)/libqbrt.a: $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_NONE_OBJ) $(BUILD)/backend-id
	@rm -f $@
	$(AR) rcs $@ $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_NONE_OBJ)

$(BUILD)/libqbrt-curl.a: $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_CURL_OBJ) $(HTTP_STRERROR_OBJ) $(BUILD)/backend-id
	@rm -f $@
	$(AR) rcs $@ $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_CURL_OBJ) $(HTTP_STRERROR_OBJ)

$(BUILD)/libqbrt-winhttp.a: $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_WINHTTP_OBJ) $(HTTP_STRERROR_OBJ) $(BUILD)/backend-id
	@rm -f $@
	$(AR) rcs $@ $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_WINHTTP_OBJ) $(HTTP_STRERROR_OBJ)

$(HTTP_CURL_OBJ): runtime/backends/http/qbrt_http_curl.c runtime/platform.h $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(CURL_CFLAGS) -c -o $@ $<

$(BUILD)/libqbrt-mbedtls.a: $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_MBEDTLS_OBJ) $(MBEDTLS_OBJ) $(BUILD)/backend-id
	@rm -f $@
	$(AR) rcs $@ $(RT_OBJ) $(BACKEND_OBJ) $(THREAD_OBJ) $(HTTP_MBEDTLS_OBJ) $(MBEDTLS_OBJ)

$(BUILD)/obj/rt/backends/http/qbrt_http_mbedtls.o: runtime/backends/http/qbrt_http_mbedtls.c runtime/platform.h $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(MBEDTLS_CFLAGS) -c -o $@ $<

$(BUILD)/obj/mbedtls/%.o: $(MBEDTLS_DIR)/library/%.c $(wildcard $(MBEDTLS_DIR)/library/*.h $(MBEDTLS_DIR)/include/*/*.h $(MBEDTLS_DIR)/*.h) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(MBEDTLS_CFLAGS) -c -o $@ $<

RT_HEADERS = $(wildcard runtime/*.h runtime/*/*.h runtime/backends/*/*.h runtime/gfx/stb/*.h)

$(BUILD)/obj/rt/%.o: runtime/%.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/sdl2.o: runtime/backends/sdl2/sdl2.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(SDL2_CFLAGS) $(SDL2_HOST_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/pads.o: runtime/backends/sdl2/pads.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(SDL2_CFLAGS) $(SDL2_HOST_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/touch.o: runtime/backends/sdl2/touch.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(SDL2_CFLAGS) $(SDL2_HOST_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/switch_main.o: runtime/backends/sdl2/switch_main.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) $(SDL2_CFLAGS) -c -o $@ $<

$(BUILD)/obj/rt/backends/sdl2/headless.o: runtime/backends/headless/headless.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -DQBRT_SDL2_LAYER -include runtime/backends/sdl2/layer.h -c -o $@ $<

$(BUILD)/obj/rt/backends/libretro/headless.o: runtime/backends/headless/headless.c $(RT_HEADERS) $(BUILD)/cc-id
	@mkdir -p $(dir $@)
	$(CC) $(ALL_CFLAGS) -DQBRT_LIBRETRO_LAYER -include runtime/backends/libretro/layer.h -c -o $@ $<

# The backend the runtime is built with (scripts/conformance.sh skips a failfast case that names it).
print-backend:
	@echo $(BACKEND)

# The flags scripts use to compile generated programs.
print-cflags:
	@echo $(if $(XCFLAGS),$(XCFLAGS),$(ALL_CFLAGS))

# What a generated program links: the runtime library and the libraries it needs.
print-libs:
	@echo $(RT_LIB) $(RT_LIBS)

# The compiler for generated programs, and the target: native, wasm-jspi or
# wasm-asyncify (a wasm program is JavaScript plus a .wasm file, run with node),
# ios-iphonesimulator or ios-iphoneos (an app bundle, scripts/ios-build.sh).
ifeq ($(TARGET),wasm)
print-cc:
	@echo $(EMCC)

print-target:
	@echo wasm-$(WASM)
else ifeq ($(TARGET),ios)
print-cc:
	@echo $(CC)

print-target:
	@echo ios-$(IOS_SDK)
else ifeq ($(TARGET),switch)
print-cc:
	@echo $(CC)

print-target:
	@echo switch$(if $(filter sdl2,$(BACKEND)),-sdl2)
else ifeq ($(TARGET),vita)
print-cc:
	@echo $(CC)

print-target:
	@echo vita$(if $(filter sdl2,$(BACKEND)),-sdl2)
else ifeq ($(TARGET),wiiu)
print-cc:
	@echo $(CC)

print-target:
	@echo wiiu
else ifneq ($(filter switch-linux vita-linux wiiu-linux,$(TARGET)),)
print-cc:
	@echo $(XCC)

print-target:
	@echo $(TARGET)
else
print-cc:
	@echo $(CC)

print-target:
	@echo native
endif

# The runtime for wasm32 (TARGET=wasm): the same sources and flags, built by
# emcc into build/wasm/.
$(WBUILD)/emcc-id: FORCE
	@mkdir -p $(WBUILD)
	@printf '%s\n' '$(EMCC_ID)' | cmp -s - $@ || printf '%s\n' '$(EMCC_ID)' >$@

$(WBUILD)/obj/rt/%.o: runtime/%.c $(RT_HEADERS) $(WBUILD)/emcc-id
	@mkdir -p $(dir $@)
	$(EMCC) $(ALL_CFLAGS) -c -o $@ $<

$(WBUILD)/obj/rt/backends/browser/headless.o: runtime/backends/headless/headless.c $(RT_HEADERS) $(WBUILD)/emcc-id
	@mkdir -p $(dir $@)
	$(EMCC) $(ALL_CFLAGS) -DQBRT_SDL2_LAYER -DQBRT_BROWSER_LAYER -include runtime/backends/sdl2/layer.h -c -o $@ $<

ifeq ($(TARGET),wasm)
$(RT_LIB): $(WASM_RT_OBJ)
	@rm -f $@
	$(EMAR) rcs $@ $(WASM_RT_OBJ)
endif

# The runtime for TARGET=switch-linux (devkitA64), TARGET=vita-linux (vitasdk's GCC) and
# TARGET=wiiu-linux (devkitPPC): into build/switch-linux/, build/vita-linux/ or build/wiiu-linux/.
ifneq ($(filter switch-linux vita-linux wiiu-linux,$(TARGET)),)
$(XBUILD)/xcc-id: FORCE
	@mkdir -p $(XBUILD)
	@printf '%s\n' '$(XCC_ID)' | cmp -s - $@ || printf '%s\n' '$(XCC_ID)' >$@

$(XBUILD)/obj/rt/%.o: runtime/%.c $(RT_HEADERS) $(XBUILD)/xcc-id
	@mkdir -p $(dir $@)
	$(XCC) $(XCFLAGS) -c -o $@ $<

$(RT_LIB): $(XRT_OBJ)
	@rm -f $@
	$(XAR) rcs $@ $(XRT_OBJ)
endif

# Under TARGET=wasm only the tests of what is built for the target run: the
# others test the scripts themselves, the same for every target.
# PART=scripts, cases or split runs one part (CI's wasm jobs; ADR-1355);
# test_part is 1 for the parts PART selects, every part when PART is empty.
ifneq ($(filter-out scripts cases split,$(PART)),)
$(error PART must be scripts, cases or split, not '$(PART)')
endif
test_part = $(if $(PART),$(if $(filter $(1),$(PART)),1),1)
TIMED = scripts/timed.sh

# test runs the phases through test-phases so that scripts/timed.sh prints one total
# line, pass or fail; each phase is a sub-make of its own that prints its time.
test: all
	$(TIMED) --total "make test" $(MAKE) --no-print-directory test-phases

test-phases:
ifeq ($(call test_part,scripts),1)
	$(TIMED) scripts $(MAKE) --no-print-directory test-scripts
endif
ifeq ($(call test_part,cases),1)
	$(TIMED) cases scripts/conformance.sh $(if $(JOBS),-j $(JOBS)) $(if $(WATCHDOG),--watchdog)
endif
ifeq ($(call test_part,split),1)
	$(TIMED) split scripts/conformance.sh --split $(if $(JOBS),-j $(JOBS)) $(if $(WATCHDOG),--watchdog)
endif

test-scripts:
ifeq ($(TARGET),native)
	scripts/adr-index.sh --check
	scripts/coverage-test.sh
	scripts/lock-test.sh
	scripts/case-stdin-test.sh
	scripts/fail-stderr-test.sh
	scripts/hang-diag-test.sh
	scripts/symlink-test.sh
	scripts/stmt-order-test.sh
	scripts/merge-pr-test.sh
	scripts/ci-gate-test.sh
	scripts/ci-short-test.sh
	scripts/ci-parts-test.sh
	scripts/ci-reuse-test.sh
	scripts/ios-sim-timeout-test.sh
	scripts/app-build-vars-test.sh
	scripts/sss-web-check-test.sh
	scripts/apps-check-test.sh
	scripts/pages-deploy-test.sh
	scripts/web-unpublished-test.sh
	scripts/web-llvm-script-test.sh
	scripts/fetch-web-llvm-test.sh
	scripts/fetch-firefox-test.sh
	scripts/build-platform-test.sh
	scripts/bless-test.sh
	scripts/sss-tests-test.sh
	scripts/sss-pin-test.sh
	scripts/sss-publish-test.sh
	scripts/site-run-test.sh
	scripts/nightly-release-test.sh
	scripts/oracle-programs-test.sh
	scripts/make-capture-test.sh
	scripts/timed-test.sh
endif
ifeq ($(filter switch-linux vita-linux wiiu-linux,$(TARGET)),)
	scripts/headless-output-test.sh
	scripts/headless-input-test.sh
	scripts/alloc-count-test.sh
	scripts/end-wait-test.sh
	scripts/midnight-test.sh
	scripts/pad-test.sh
	scripts/host-test.sh
endif
ifneq ($(filter native wasm,$(TARGET)),)
	scripts/web-ide-unsaved-test.sh
endif
ifeq ($(TARGET),wasm)
	scripts/browser-keys-test.sh $(if $(JOBS),-j $(JOBS))
	scripts/browser-touch-keys-test.sh
	scripts/browser-keyboard-test.sh
	scripts/browser-files-test.sh
endif

rt-test: all
	$(TIMED) --total "make rt-test" scripts/rt-test.sh

sss-test: all
	$(TIMED) --total "make sss-test" scripts/sss-tests.sh $(if $(JOBS),-j $(JOBS)) $(if $(WATCHDOG),--watchdog)

qb64pe-test: all
	scripts/qb64pe-tests.sh $(if $(JOBS),-j $(JOBS))

sss-audio-test: all
	scripts/sss-audio-oracle.sh

sound-test: all
	scripts/sound-oracle.sh
	scripts/sound-live-test.sh

oracle-test: all
	$(TIMED) --total "make oracle-test" scripts/oracle-programs.sh

sss-determinism: all
	scripts/sss-determinism.sh

sss-game: all
	scripts/sss-game.sh

sss-render: all
	scripts/sss-render.sh $(if $(JOBS),-j $(JOBS)) $(if $(RENDER_PART),--part $(RENDER_PART))

sss-playthrough: all
	scripts/sss-playthrough.sh

sss-bench: all
	scripts/sss-bench.sh $(if $(RUNS),--runs $(RUNS)) $(if $(CPU),--cpu $(CPU))

libretro-test: all
	scripts/libretro-test.sh

# builds in the dev container, so it needs no SDL2 headers here
sss-play:
	scripts/sss-play.sh

# The browser (docs/adr/1066-*.md). web: SSS's game for the browser in build/web
# (TARGET=wasm, in the emscripten stage); sss-web: the same from this host,
# built in the container, then served on 127.0.0.1:8066; web-test: the page in
# headless Chrome with both builds (TARGET=wasm, in the emscripten stage).
web:
ifneq ($(TARGET),wasm)
	$(error make web needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web))
endif
	scripts/sss-web.sh --build-only

sss-web:
	scripts/sss-web.sh

web-test:
ifneq ($(TARGET),wasm)
	$(error make web-test needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-test))
endif
	scripts/web-test.sh $(if $(WEB_WASM),--wasm $(WEB_WASM))

# The kit for compiling QBooster's C inside a page (docs/adr/1728-*.md), and its
# test against emcc (both TARGET=wasm, in the emscripten stage).
web-kit:
ifneq ($(TARGET),wasm)
	$(error make web-kit needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-kit))
endif
	scripts/web-kit.sh

web-kit-test:
ifneq ($(TARGET),wasm)
	$(error make web-kit-test needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-kit-test))
endif
	scripts/web-kit-test.sh

# The page that compiles and runs BASIC by itself (docs/adr/1731-*.md), and its test in headless
# Chrome (both TARGET=wasm, in the emscripten stage, after scripts/fetch-web-clang.sh).
web-run:
ifneq ($(TARGET),wasm)
	$(error make web-run needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-run); scripts/web-run.sh builds and serves it)
endif
	scripts/web-run.sh --build-only

web-run-test:
ifneq ($(TARGET),wasm)
	$(error make web-run-test needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-run-test))
endif
	scripts/web-run-test.sh

# The QB64-PE IDE as a page that builds and runs programs by itself (docs/adr/1711-*.md), and its test in
# headless Chrome (both TARGET=wasm, in the emscripten stage, after scripts/fetch-web-llvm.sh).
web-ide:
ifneq ($(TARGET),wasm)
	$(error make web-ide needs TARGET=wasm; scripts/web-ide.sh builds and serves it)
endif
	scripts/web-ide.sh --build-only

web-ide-test:
ifneq ($(TARGET),wasm)
	$(error make web-ide-test needs TARGET=wasm (QBOOSTER_DEV_TARGET=emscripten scripts/dev.sh make TARGET=wasm web-ide-test))
endif
	scripts/web-ide-test.sh

bless:
	scripts/bless.sh

clean:
	rm -rf $(BUILD)
