// The one program of tools/web-llvm (docs/adr/1728-*.md): Clang's driver, or LLD's linker for
// WebAssembly when it is started as wasm-ld. Clang's driver runs the compiler in this process, since a
// page cannot start another.
#include "lld/Common/Driver.h"
#include "lld/Common/ErrorHandler.h"
#include "llvm/ADT/StringRef.h"
#include "llvm/Support/Driver.h"
#include "llvm/Support/InitLLVM.h"
#include "llvm/Support/Path.h"
#include "llvm/Support/raw_ostream.h"

LLD_HAS_DRIVER(wasm)

int clang_main(int argc, char **argv, const llvm::ToolContext &);

int main(int argc, char **argv) {
  llvm::InitLLVM init(argc, argv);
  if (llvm::sys::path::filename(argv[0]) == "wasm-ld") {
    bool ok = lld::wasm::link(llvm::ArrayRef<const char *>(argv, argc), llvm::outs(), llvm::errs(),
                              /*exitEarly=*/true, /*disableOutput=*/false);
    lld::exitLld(ok ? 0 : 1); // as LLD's own program ends: it frees nothing
  }
  return clang_main(argc, argv, {argv[0], nullptr, false});
}
