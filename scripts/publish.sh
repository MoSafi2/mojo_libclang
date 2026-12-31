#!/usr/bin/env bash
# Publish only the files validated by the native jobs for this tag.
set -euo pipefail
cd dist/release
tag=${RELEASE_TAG:?}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
sha256sum -c SHA256SUMS
packages=("$1-${tag#v}-"*.conda)
[[ ${#packages[@]} == 3 ]]
if gh release view "$tag" >/dev/null 2>&1; then
    # A retry must reuse the original GitHub artifacts.
    original=$(mktemp -d)
    gh release download "$tag" -D "$original"
    (cd "$original" && sha256sum -c SHA256SUMS)
    for file in "${packages[@]}" pixi.toml; do
        cmp "$file" "$original/$file"
    done
else
    bundle=()
    if [[ $1 == libclang_mojo ]]; then bundle=( *.tar.gz ); fi
    gh release create "$tag" --verify-tag --generate-notes --title "$1 $tag" \
        "${packages[@]}" pixi.toml SHA256SUMS "${bundle[@]}"
fi
for package in "${packages[@]}"; do
    pixi upload prefix --channel mojo-forge --generate-attestation --skip-existing "$package"
done
# Forge caches repodata for 30 minutes. Verify the actual downloaded bytes.
# The separate clean consumer jobs also exercise solver visibility.
for platform in linux-64 linux-aarch64 osx-arm64; do
    file="$1-${tag#v}-source_${platform//-/_}_1.conda"
    curl -fsSL --retry 8 --retry-all-errors --retry-delay 10 \
        "https://forge.mojolang.org/$platform/$file" -o verified.conda
    cmp "$file" verified.conda
done
