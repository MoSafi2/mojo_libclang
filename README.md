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

## Example

```c
//math_api.h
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

```bash
pixi run mojo run main.mojo
```

On Linux ARM64, the Mojo 1.3.0 JIT can crash when libclang parses a file.
For `mojo run`, load LLVM 18 first in the Pixi environment.

```bash
pixi run bash -c 'LD_PRELOAD="$CONDA_PREFIX/lib/libLLVM.so.18.1${LD_PRELOAD:+:$LD_PRELOAD}" mojo run main.mojo'
```

The repository's test tasks handle this automatically. Compiled executables
work without the preload.

## Compatibility

Choose a source revision matching your compiler:

| Source | Mojo | Purpose |
| --- | --- | --- |
| `v0.2.0` / `codex/mojo-1.2` | `1.2.0` | Stable release / stable maintenance |
| `v0.3.0-dev.20261031` | `1.3.0.dev2026103105` | Nightly prerelease |
| `master` | `1.3.0` | Stable compiler, build from source |

Both 0.3.0 builds call libclang directly,
without a native shim. Their raw `clang._ffi` functions use actual C signatures
with by-value structs and callbacks; `clang.cindex` retains its public API.
Raw fixed-array fields use numbered fields, such as `CXCursor.data_0` through
`data_2`, to preserve their C layout and support by-value calls.
Refresh the prerelease Pixi manifest and lockfile when upgrading from build 0.

All tracks use libclang 18. Rebuild compiled Mojo modules with the selected
toolchain; compiled packages are not interchangeable across compiler versions.
The raw FFI and layout checks are regenerated with mojo-bindgen at
`ad2ae77898a738ac88d7d4b9b4d87ca96e874790`.

## Install with Pixi

The [v0.2.0 release](https://github.com/MoSafi2/mojo_libclang/releases/tag/v0.2.0)
and the [nightly prerelease](https://github.com/MoSafi2/mojo_libclang/releases/tag/v0.3.0-dev.20261031)
provide prebuilt packages for Linux x86-64, Linux ARM64, and macOS ARM64.
Choose a manifest for your compiler:

| Release | Mojo | Pixi manifest |
| --- | --- | --- |
| Stable `v0.2.0` | `1.2.0` | [Download](https://github.com/MoSafi2/mojo_libclang/releases/download/v0.2.0/pixi.toml) |
| Prerelease `v0.3.0-dev.20261031` | `1.3.0.dev2026103105` | [Download](https://github.com/MoSafi2/mojo_libclang/releases/download/v0.3.0-dev.20261031/pixi.toml) |

Pixi installs the matching compiler and libclang 18 automatically.

With [Pixi](https://pixi.prefix.dev/latest/installation/) installed, run these
commands in an empty application directory to install the stable release:

```bash
curl -fL -o pixi.toml \
  https://github.com/MoSafi2/mojo_libclang/releases/download/v0.2.0/pixi.toml
pixi install
```

For the nightly prerelease, download its manifest from the table instead.
The manifest selects the package for your platform and verifies its checksum.
Use `from clang.cindex import Index` in your application, as in the example
above. Compile and run it with:

```bash
pixi run mojo build main.mojo -o clang-tool
pixi run ./clang-tool
```

Keep `pixi.toml` and the generated `pixi.lock` with your application. On deployment
hosts, use `pixi install --locked` and run the executable with `pixi run`.

## Developing From Source

For stable Mojo 1.3.0, build from source. Pixi installs Clang 18 headers in a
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

For the GitHub release, collect the three CI packages and run
`pixi run --locked -e package python scripts/conda_channel.py --output dist/release dist/conda/*/*.conda`.
Commit the resulting `dist/release/pixi.toml` as
`packaging/consumers/v0.3.0/pixi.toml` before running the published consumer
check. Publish the exact same manifest and packages with the channel archive
and checksums under `v0.3.0`. Keep the nightly assets separate.
