#!/usr/bin/env bash
# Publish only the files validated by the native jobs for this tag.
set -euo pipefail
cd dist/release
tag=${GITHUB_REF_NAME:?}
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
# Indexing can lag behind upload. Verify each digest, including skipped uploads.
for platform in linux-64 linux-aarch64 osx-arm64; do
    for attempt in {1..12}; do
        if curl -fsSL "https://forge.mojolang.org/$platform/repodata.json" -o index.json &&
            jq -r --arg name "$1" --arg version "${tag#v}" \
              '.["packages.conda"] | to_entries[] | select(.value.name == $name and .value.version == $version) | "\(.value.sha256)  \(.key)"' index.json > records &&
            [[ -s records ]]; then
            break
        fi
        sleep 10
    done
    [[ $(wc -l <records) == 1 ]]
    grep -Fx -f records SHA256SUMS
done
