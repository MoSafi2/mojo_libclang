# libclang_mojo

High-level Mojo bindings for LLVM `libclang`.

`libclang_mojo` provides a Python `clang.cindex`-style API for source-code tooling in Mojo.

## Highlights

- Exposes most of `libclang` API for `C`, `C++`, and some `obj-C`
- Parse C/C++ files and unsaved in-memory buffers.
- Inspect cursor spelling, kind, location, extent, parents, and type.
- Traverse all children using growable storage, without a fixed sibling cap.
- Read diagnostics with formatted messages.
- Query canonical types, pointee types, result types, fields, and declarations.

## Install from Mojo Forge

In an existing Mojo project, add the channel once and install the package.

```bash
pixi workspace channel prepend https://prefix.dev/mojo-forge
pixi add libclang_mojo
```

For a new project, run `pixi init -c https://conda.modular.com/max -c conda-forge`
in an empty directory first. Use [Pixi](https://pixi.prefix.dev/latest/installation/)
0.87 or later. The package requires Mojo 1.3.0 or later and installs libclang 18
on Linux x86-64, Linux ARM64 and Apple Silicon macOS.

Alternatively, download the checksum-pinned GitHub manifest in an empty directory.

```bash
curl -fL -o pixi.toml \
  https://github.com/MoSafi2/mojo_libclang/releases/download/v0.3.1/pixi.toml
pixi install
```

Pixi selects the package for your platform, verifies its SHA-256 checksum and
installs the matching compiler and libclang. Keep `pixi.toml` and `pixi.lock`
with your application. Use `pixi install --locked` on other machines.

## Compatibility

Version 0.3.1 ships Mojo source so your compiler builds the module. Rebuild your application
when switching compilers.

| Mojo | Package | Pixi manifest |
| --- | --- | --- |
| `>=1.3.0` | Stable `v0.3.1` | [Download](https://github.com/MoSafi2/mojo_libclang/releases/download/v0.3.1/pixi.toml) |
| `1.2.0` | `v0.2.0` | [Download](https://github.com/MoSafi2/mojo_libclang/releases/download/v0.2.0/pixi.toml) |
| `1.3.0.dev2026103105` | Nightly `v0.3.0-dev.20261031` | [Download](https://github.com/MoSafi2/mojo_libclang/releases/download/v0.3.0-dev.20261031/pixi.toml) |

## Example

Save the following files as `math_api.h` and `main.mojo` in your Pixi project.

```c
// math_api.h
typedef struct Point { int x; int y; } Point;
int add(int a, int b);
```

```mojo
# main.mojo
from clang.cindex import CursorKind, Index


def main() raises:
    var index = Index.create()
    var tu = index.parse("math_api.h")

    for diagnostic in tu.diagnostics():
        print(diagnostic.format())

    for cursor in tu.cursor():
        if cursor.kind() == CursorKind.FUNCTION_DECL:
            print("function: ", cursor.spelling(), sep="")
        elif cursor.kind() == CursorKind.TYPEDEF_DECL:
            print("typedef: ", cursor.spelling(), sep="")
```

Build and run the example on any supported platform. It prints the typedef
`Point` and function `add`.

```bash
pixi run mojo build main.mojo -o clang-tool
pixi run ./clang-tool
```

For JIT execution on Linux x86-64 or macOS ARM64, run `pixi run mojo run main.mojo`.

On Linux ARM64, the Mojo 1.3.0 JIT can crash when libclang parses a file.
For `mojo run`, load LLVM 18 first in the Pixi environment.

```bash
pixi run bash -c 'LD_PRELOAD="$CONDA_PREFIX/lib/libLLVM.so.18.1${LD_PRELOAD:+:$LD_PRELOAD}" mojo run main.mojo'
```

The repository's test tasks handle this automatically. Compiled executables
work without the preload.

## Developing From Source

`master` requires Mojo 1.3.0 or later. Use the `v0.3.1` tag to reproduce the stable release
or `codex/mojo-1.2` for Mojo 1.2 maintenance. Pixi installs Clang 18 headers in a
separate `headers` environment when generation or tests need them. This keeps
LLVM development libraries out of the Mojo compiler environment.

Clone this repository and install the development environment:

```bash
git clone https://github.com/MoSafi2/mojo_libclang.git
cd mojo_libclang
pixi install --locked -e dev
```

Run all tests through both Mojo execution and compiled executables:

```bash
pixi run --locked -e dev test
```

To run one test file:

```bash
pixi run --locked -e dev run-test test/test_translation_unit.mojo
```

For build-only checks:

```bash
pixi run --locked -e dev build-test -o /tmp/libclang-layout-test test/_ffi_layout_tests.mojo
```

### Regenerate Low-Level Bindings

Regenerate only when updating LLVM/libclang
coverage or changing ABI handling:

```bash
pixi run -e dev generate
```

Generation updates:

- `clang/_ffi.mojo`
- `test/_ffi_layout_tests.mojo`
- `clang/_metadata.mojo`

Do not edit generated low-level files by hand, either update the generator or
add a deterministic patch.

`pixi run --locked -e dev check-generated` regenerates twice and checks all
generated source files for drift. CI also tests native Linux x86-64, Linux ARM64,
and macOS ARM64, builds the package layout, and exercises an external consumer.

The raw `clang._ffi` bindings call libclang directly with by-value structs
and callbacks. Numbered fields such as `CXCursor.data_0` through `data_2`
preserve the C layout of fixed arrays. The generator is pinned to mojo-bindgen
revision `ad2ae77898a738ac88d7d4b9b4d87ca96e874790`.

## Packaging

This repository builds the conda package `libclang_mojo`:

```mojo
from clang.cindex import Index
```

The staged Modular Community recipe lives in
`packaging/modular-community/libclang_mojo/`. To mirror the recipe install
layout locally:

```bash
pixi run --locked -e dev build-package-layout
```

Verify the installed layout, without importing this source checkout:

```bash
pixi run --locked -e dev check-consumer
```

To build the staged recipe for a prefix.dev channel:

```bash
pixi install -e package
PREFIX_CHANNEL=your-channel pixi run -e package render-recipe
PREFIX_CHANNEL=your-channel pixi run -e package build-recipe
```

Upload is explicit and only uploads existing `.conda` artifacts from
`dist/conda/`:

```bash
PREFIX_CHANNEL=your-channel PREFIX_API_KEY=... pixi run -e package upload-recipe
```

Merging a same-repository `release/vX.Y.Z` PR into `master` runs `.github/workflows/release.yml`. It validates all three
native packages, publishes the tested files to GitHub Releases and Mojo Forge,
and compiles fresh consumers from both sources. Keep nightly assets separate.

### Compiler compatibility

Daily jobs compile a fresh Forge consumer on each target, including an
advisory nightly check. A new stable compiler can reuse the existing source
package. Two consecutive compile or runtime failures after installation
trigger a compatibility PR. Inspect the logs, fix the failure, regenerate
the bindings and update the version and recipe revision before merging.
The release workflow verifies the package against the listed compilers.
Close a proposal to skip it or add the `snooze` label to pause reminders.
