#!/usr/bin/env bash
set -euo pipefail

src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/middleware" && pwd -P)
name=@fsmiamoto/pi-habits
case "$(uname -s)" in
  Darwin) config="$HOME/Library/Application Support" ;;
  Linux) config="${XDG_CONFIG_HOME:-$HOME/.config}" ;;
  *) echo 'This installer supports macOS and Linux.' >&2; exit 1 ;;
esac
dest="$config/ai.sakana.sakanacode/wasm_middleware/pi-habits"
if [[ -L $dest || ( -e $dest && ! -d $dest ) ]]; then
  printf 'Refusing unexpected install path: %s\n' "$dest" >&2
  exit 1
fi
if [[ -d $dest ]] && ! grep -Fxq "name = \"$name\"" "$dest/manifest.toml"; then
  printf 'Refusing to replace a different module at %s\n' "$dest" >&2
  exit 1
fi
for file in manifest.toml pi_habits.wasm; do
  if [[ -L $dest/$file || -d $dest/$file ]]; then
    printf 'Refusing unexpected install file: %s\n' "$dest/$file" >&2
    exit 1
  fi
done

cargo=(cargo)
if [[ -n ${SAKANA_RUST_TOOLCHAIN:-} ]]; then
  cargo=(rustup run "$SAKANA_RUST_TOOLCHAIN" cargo)
  # Keep wrapper-managed PATHs from picking a different rustc for this build.
  export RUSTC
  RUSTC=$(rustup which --toolchain "$SAKANA_RUST_TOOLCHAIN" rustc)
fi
"${cargo[@]}" component build --locked --release --manifest-path "$src/Cargo.toml" \
  --target wasm32-wasip1 --target-dir "$src/target"
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp "$src/manifest.toml" "$src/target/wasm32-wasip1/release/pi_habits.wasm" "$stage/"
sakana module check "$stage/manifest.toml"
mkdir -p "$dest"
install -m 0644 "$stage/manifest.toml" "$stage/pi_habits.wasm" "$dest/"
printf 'Installed %s at %s\n' "$name" "$dest"
