#!/usr/bin/env bash
set -euo pipefail

installer=$(cd "$(dirname "$0")/.." && pwd)/install.sh
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
mkdir "$test_dir/bin" "$test_dir/tmp"
export PATH="$test_dir/bin:$PATH" TMPDIR="$test_dir/tmp"
export TRANSFORMER_INSTALL_DIR="$test_dir/Applications"
export TEST_OS=Darwin TEST_ARCH=arm64 TEST_ROSETTA=0 TEST_CHECKSUM=valid

cat > "$test_dir/bin/mock" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "${0##*/}" in
  uname)
    case "$1" in
      -s) printf '%s\n' "$TEST_OS" ;;
      -m) printf '%s\n' "$TEST_ARCH" ;;
    esac
    ;;
  sysctl) printf '%s\n' "$TEST_ROSETTA" ;;
  curl)
    url=${@: -3:1}
    output=${@: -1}
    fixture='DMG contents'
    if [[ "$url" == */SHA256-darwin-*.txt ]]; then
      [[ "$TEST_CHECKSUM" != missing ]] || exit 22
      arch=${url##*/SHA256-darwin-}
      hash=$(printf '%s' "$fixture" | shasum -a 256)
      printf '%s  Transformer-v0.1.0-beta.1-macos-%s.dmg\n' "${hash%% *}" "${arch%.txt}" > "$output"
    else
      [[ "$TEST_CHECKSUM" == valid ]] || fixture='changed DMG contents'
      printf '%s' "$fixture" > "$output"
    fi
    ;;
  hdiutil)
    if [[ "$1" == attach ]]; then
      mkdir "$4/Transformer.app"
      basename "$2" > "$4/Transformer.app/asset"
    fi
    ;;
  ditto) cp -R "$1" "$2" ;;
esac
MOCK
chmod +x "$test_dir/bin/mock"
for command in uname sysctl curl hdiutil ditto; do
  ln -s mock "$test_dir/bin/$command"
done

assert_install() {
  local arch=$1
  bash "$installer"
  [[ "$(cat "$TRANSFORMER_INSTALL_DIR/Transformer.app/asset")" == "Transformer-v0.1.0-beta.1-macos-$arch.dmg" ]]
}

assert_failure() {
  local message=$1 output
  if output=$(bash "$installer" 2>&1); then
    printf 'Expected installation to fail: %s\n' "$message" >&2
    exit 1
  fi
  [[ "$output" == *"$message"* ]]
}

assert_install arm64
assert_failure 'Move the existing app'
[[ -f "$TRANSFORMER_INSTALL_DIR/Transformer.app/asset" ]]
rm -rf "$TRANSFORMER_INSTALL_DIR/Transformer.app"

export TEST_ARCH=x86_64
assert_install x64
rm -rf "$TRANSFORMER_INSTALL_DIR/Transformer.app"

export TEST_ROSETTA=1
assert_install arm64
rm -rf "$TRANSFORMER_INSTALL_DIR/Transformer.app"

export TEST_CHECKSUM=changed
assert_failure 'Disk image checksum mismatch'
export TEST_CHECKSUM=missing
assert_failure 'Could not download the published SHA-256 checksum'
export TEST_OS=Linux
assert_failure 'This command is for macOS'
[[ ! -e "$TRANSFORMER_INSTALL_DIR/Transformer.app" ]]
[[ -z "$(ls -A "$TMPDIR")" ]]
printf 'Installer tests passed.\n'
