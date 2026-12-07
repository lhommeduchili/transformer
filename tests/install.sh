#!/usr/bin/env bash
set -euo pipefail

installer=$(cd "$(dirname "$0")/.." && pwd)/install.sh
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
mkdir "$test_dir/bin" "$test_dir/tmp"
export PATH="$test_dir/bin:$PATH" TMPDIR="$test_dir/tmp"
export TRANSFORMER_INSTALL_DIR="$test_dir/Applications"
export TEST_OS=Darwin TEST_ARCH=arm64 TEST_ROSETTA=0 TEST_CHECKSUM=valid
export TEST_RELEASES=valid
export TEST_SIGNATURE=valid TEST_RUNNING=no TEST_SWAP=valid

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
    if [[ "$url" == https://api.github.com/repos/lhommeduchili/transformer/releases\?* ]]; then
      [[ "$TEST_RELEASES" != unavailable ]] || exit 22
      headers=${@: -4:1}
      printf 'HTTP/2 200\r\n' > "$headers"
      if [[ "$TEST_RELEASES" == empty ]]; then
        printf '[]\n' > "$output"
      elif [[ "$TEST_RELEASES" == malformed ]]; then
        printf '{}\n' > "$output"
      elif [[ "$url" == *'&page=1' ]]; then
        printf 'Link: <https://api.github.com/repos/lhommeduchili/transformer/releases?per_page=100&page=2>; rel="next"\r\n' >> "$headers"
        cat > "$output" <<'JSON'
[
  {"id": 1, "tag_name": "v0.1.0-beta.1", "draft": false, "prerelease": true, "published_at": "2026-07-21T21:06:49Z"},
  {"id": 2, "tag_name": "v1.0.0", "draft": false, "prerelease": false, "published_at": "2026-12-01T00:00:00Z"},
  {"id": 3, "tag_name": "v1.1.0-beta.1", "draft": true, "prerelease": true, "published_at": "2026-12-02T00:00:00Z"},
  {"id": 4, "tag_name": "v1.1.0-rc.1", "draft": false, "prerelease": true, "published_at": "2026-12-03T00:00:00Z"}
]
JSON
      else
        cat > "$output" <<'JSON'
[
  {"id": 5, "tag_name": "v0.1.0-beta.2", "draft": false, "prerelease": true, "published_at": "2026-08-01T00:00:00Z"},
  {"id": 6, "tag_name": "v0.1.0-beta.3", "draft": false, "prerelease": true, "published_at": "2026-08-01T00:00:00Z"}
]
JSON
      fi
    elif [[ "$url" == */SHA256-darwin-*.txt ]]; then
      [[ "$TEST_CHECKSUM" != missing ]] || exit 22
      arch=${url##*/SHA256-darwin-}
      release=${url%/*}
      hash=$(printf '%s' "$fixture" | shasum -a 256)
      printf '%s  Transformer-%s-macos-%s.dmg\n' "${hash%% *}" "${release##*/}" "${arch%.txt}" > "$output"
    else
      [[ "$TEST_CHECKSUM" == valid ]] || fixture='changed DMG contents'
      printf '%s' "$fixture" > "$output"
    fi
    ;;
  hdiutil)
    if [[ "$1" == attach ]]; then
      mkdir -p "$4/Transformer.app/Contents"
      basename "$2" > "$4/Transformer.app/asset"
      cat > "$4/Transformer.app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.lhommeduchili.transformer</string>
</dict></plist>
PLIST
    fi
    ;;
  ditto) cp -R "$1" "$2" ;;
  codesign) [[ "$TEST_SIGNATURE" == valid ]] ;;
  pgrep) [[ "$TEST_RUNNING" == yes ]] ;;
  osascript)
    if [[ "${@: -1}" == upgrade && "$TEST_SWAP" != valid ]]; then
      exit 1
    fi
    exec /usr/bin/osascript "$@"
    ;;
esac
MOCK
chmod +x "$test_dir/bin/mock"
for command in uname sysctl curl hdiutil ditto codesign pgrep osascript; do
  ln -s mock "$test_dir/bin/$command"
done

assert_install() {
  local arch=$1
  bash "$installer"
  [[ "$(cat "$TRANSFORMER_INSTALL_DIR/Transformer.app/asset")" == "Transformer-v0.1.0-beta.3-macos-$arch.dmg" ]]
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
installed_app="$TRANSFORMER_INSTALL_DIR/Transformer.app"
printf 'previous installation\n' > "$installed_app/old-only"

export TEST_SIGNATURE=invalid
assert_failure 'The staged app did not pass code signature verification'
export TEST_SIGNATURE=valid TEST_RUNNING=yes
assert_failure 'Quit Transformer'
export TEST_RUNNING=no TEST_SWAP=invalid
assert_failure 'Could not complete the upgrade'
export TEST_SWAP=valid TEST_CHECKSUM=changed
assert_failure 'Disk image checksum mismatch'
[[ -f "$installed_app/old-only" ]]

export TEST_ARCH=x86_64 TEST_CHECKSUM=valid
assert_install x64
[[ ! -e "$installed_app/old-only" ]]

/usr/libexec/PlistBuddy -c 'Set CFBundleIdentifier com.example.other' "$installed_app/Contents/Info.plist"
assert_failure 'The destination is not a Transformer app'
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$installed_app/Contents/Info.plist")" == com.example.other ]]
mv "$installed_app" "$test_dir/other.app"
ln -s "$test_dir/other.app" "$installed_app"
assert_failure 'The destination is a symbolic link'
[[ -L "$installed_app" && -f "$test_dir/other.app/asset" ]]
rm "$installed_app"

export TEST_ROSETTA=1
assert_install arm64
rm -rf "$TRANSFORMER_INSTALL_DIR/Transformer.app"

export TEST_CHECKSUM=changed
assert_failure 'Disk image checksum mismatch'
export TEST_CHECKSUM=missing
assert_failure 'Could not download the published SHA-256 checksum'
export TEST_RELEASES=empty
assert_failure 'No published Transformer beta was found'
export TEST_RELEASES=malformed
assert_failure 'Could not read the GitHub releases list'
export TEST_RELEASES=unavailable
assert_failure 'Could not list GitHub releases'
export TEST_OS=Linux
assert_failure 'This command is for macOS'
[[ ! -e "$installed_app" ]]
[[ -z "$(ls -A "$TRANSFORMER_INSTALL_DIR")" ]]
[[ -z "$(ls -A "$TMPDIR")" ]]
printf 'Installer tests passed.\n'
