# Clang's driver and LLD's WebAssembly linker as one program for a web page
# (docs/adr/1728-*.md). Not a project of its own: scripts/web-llvm.sh gives this
# directory to LLVM's build as an external project (LLVM_EXTERNAL_PROJECTS), so
# LLVM's sources stay as they are. LLD's own program is not used because it
# always has the linkers for ELF, COFF and Mach-O too.

set(clang_driver ${LLVM_MAIN_SRC_DIR}/../clang/tools/driver)

include_directories(
  ${LLVM_MAIN_SRC_DIR}/../clang/include
  ${LLVM_BINARY_DIR}/tools/clang/include
  ${LLVM_MAIN_SRC_DIR}/../lld/include
  ${LLVM_BINARY_DIR}/tools/lld/include
)

set(LLVM_LINK_COMPONENTS
  ${LLVM_TARGETS_TO_BUILD}
  Option
  Support
  TargetParser
)

add_llvm_executable(web-llvm
  main.cpp
  ${clang_driver}/driver.cpp
  ${clang_driver}/cc1_main.cpp
  ${clang_driver}/cc1as_main.cpp
  ${clang_driver}/cc1gen_reproducer_main.cpp

  DEPENDS
  intrinsics_gen
  target_parser_gen
)

target_link_libraries(web-llvm PRIVATE
  clangBasic
  clangCodeGen
  clangDriver
  clangFrontend
  clangFrontendTool
  clangOptions
  clangSerialization
  lldCommon
  lldWasm
)

# A page or node starts it with callMain, as often as it needs, each time in a new
# instance; files are in memory, or the host's under node (scripts/web-llvm-node.mjs).
# The stack is a native program's. Memory starts small and grows: a compile of a
# large part needs some hundred megabytes.
set_target_properties(web-llvm PROPERTIES OUTPUT_NAME clang SUFFIX .mjs)
target_link_options(web-llvm PRIVATE
  -sMODULARIZE=1
  -sEXPORT_ES6=1
  -sENVIRONMENT=web,worker,node
  -sINVOKE_RUN=0
  -sEXIT_RUNTIME=1
  -sALLOW_MEMORY_GROWTH=1
  -sINITIAL_HEAP=16MB
  -sMAXIMUM_MEMORY=4GB
  -sSTACK_SIZE=8MB
  -sFORCE_FILESYSTEM=1
  -sEXPORTED_RUNTIME_METHODS=FS,NODEFS,callMain,HEAPU8
  -lnodefs.js
)
