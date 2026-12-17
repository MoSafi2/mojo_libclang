#!/usr/bin/env bash
set -euo pipefail

# The Linux ARM64 Mojo 1.3 JIT loads its own LLVM before libclang 18.
# Load the versioned runtime first to avoid crashes in clang_parseTranslationUnit2.
if [[ "$(uname -s)" == Linux && "$(uname -m)" == aarch64 ]]; then
  llvm="${CONDA_PREFIX:?Run through Pixi}/lib/libLLVM.so.18.1"
  if [[ ! -r "$llvm" ]]; then
    echo "Missing libclang runtime: $llvm" >&2
    exit 1
  fi
  export LD_PRELOAD="$llvm${LD_PRELOAD:+:$LD_PRELOAD}"
fi
exec mojo run "$@"
