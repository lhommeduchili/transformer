#!/usr/bin/env bash
# macOS installer for the published Transformer desktop beta.
set -euo pipefail

fail() {
  printf 'Transformer installer: %s\n' "$*" >&2
  exit 1
}

cleanup() {
  if [[ "$mounted" == yes ]] && ! hdiutil detach "$mount_dir" -quiet; then
    printf 'Transformer installer: detach the disk image at %s.\n' "$mount_dir" >&2
  else
    rm -rf "$download_dir"
  fi
  if [[ -n "$staging_dir" ]]; then
    rm -rf "$staging_dir"
  fi
}

resolve_beta() {
  local work_dir=$1 page=1 release_rows newest
  shift
  local api_url='https://api.github.com/repos/lhommeduchili/transformer/releases'
  local headers="$work_dir/releases.headers" releases="$work_dir/releases.json"
  local candidates="$work_dir/beta-releases.txt"

  while :; do
    curl -sS "$@" -H 'Accept: application/vnd.github+json' --dump-header "$headers" \
      "$api_url?per_page=100&page=$page" -o "$releases" \
      || fail 'Could not list GitHub releases. Try again or download the beta from GitHub Releases.'
    release_rows=$(osascript -l JavaScript -e '
      ObjC.import("Foundation");
      function run(argv) {
        const contents = $.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null);
        return JSON.parse(ObjC.unwrap(contents))
          .filter(release => release.draft === false && release.prerelease === true &&
            /^v\d+\.\d+\.\d+-beta(\.[0-9A-Za-z-]+)*$/.test(release.tag_name) &&
            /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(release.published_at) &&
            Number.isSafeInteger(release.id))
          .map(release => [release.published_at, release.id, release.tag_name].join(" "))
          .join("\n");
      }
    ' "$releases") || fail 'Could not read the GitHub releases list.'
    printf '%s\n' "$release_rows" >> "$candidates"
    if ! grep -qi '^link:.*rel="next"' "$headers"; then
      break
    fi
    page=$((page + 1))
  done

  newest=$(LC_ALL=C sort -k1,1 -k2,2n "$candidates" | awk 'END { print $3 }')
  [[ -n "$newest" ]] || fail 'No published Transformer beta was found on GitHub.'
  printf '%s\n' "$newest"
}

install_bundle() {
  local staged_app=$1 target_app=$2 operation=install existing_id

  [[ ! -L "$target_app" ]] || fail "The destination is a symbolic link: $target_app"
  if [[ -e "$target_app" ]]; then
    existing_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$target_app/Contents/Info.plist" 2>/dev/null) \
      || fail "The destination is not a Transformer app: $target_app"
    [[ "$existing_id" == 'com.lhommeduchili.transformer' ]] || fail "The destination is not a Transformer app: $target_app"
    if pgrep -x Transformer >/dev/null; then
      fail 'Quit Transformer to finish any active work, then rerun the installer to upgrade it.'
    fi
    operation=upgrade
  fi

  # RENAME_SWAP replaces the existing bundle atomically. RENAME_EXCL protects fresh installs.
  osascript -l JavaScript -e '
    ObjC.bindFunction("renamex_np", ["int", ["char *", "char *", "unsigned int"]]);
    function run(argv) {
      const [stagedApp, targetApp, operation] = argv;
      const renameSwap = 0x00000002;
      const renameExclusive = 0x00000004;
      const flags = operation === "upgrade" ? renameSwap : renameExclusive;
      if ($.renamex_np(stagedApp, targetApp, flags) !== 0) {
        throw new Error("Could not move the staged app into place.");
      }
    }
  ' "$staged_app" "$target_app" "$operation" || fail "Could not complete the $operation at $target_app."

  if [[ "$operation" == upgrade ]]; then
    printf 'Upgraded %s\n' "$target_app"
  else
    printf 'Installed %s\n' "$target_app"
  fi
}

main() {
  local releases_url='https://github.com/lhommeduchili/transformer/releases'
  local arch install_dir target_app release filename checksum_file expected_hash actual_hash
  local -a curl_flags=(--fail --location --proto '=https' --proto-redir '=https' --tlsv1.2)

  [[ "$(uname -s)" == Darwin ]] || fail "This command is for macOS. Other downloads: $releases_url"
  case "$(uname -m)" in
    arm64) arch=arm64 ;;
    x86_64)
      arch=x64
      if [[ "$(sysctl -in sysctl.proc_translated)" == 1 ]]; then
        arch=arm64
      fi
      ;;
    *) fail 'Unsupported Mac architecture.' ;;
  esac

  install_dir=${TRANSFORMER_INSTALL_DIR:-/Applications}
  if [[ -z "${TRANSFORMER_INSTALL_DIR:-}" && ! -e "$install_dir/Transformer.app" && ! -L "$install_dir/Transformer.app" ]]; then
    if [[ -e "$HOME/Applications/Transformer.app" || -L "$HOME/Applications/Transformer.app" || ! -w "$install_dir" ]]; then
      install_dir="$HOME/Applications"
    fi
  fi
  [[ "$install_dir" == /* ]] || fail 'TRANSFORMER_INSTALL_DIR must be an absolute path.'
  mkdir -p "$install_dir" || fail "Cannot create $install_dir."
  [[ -w "$install_dir" ]] || fail "Cannot write to $install_dir."
  target_app="$install_dir/Transformer.app"

  download_dir=$(mktemp -d "${TMPDIR:-/tmp}/transformer-install.XXXXXXXX")
  mount_dir="$download_dir/mount"
  mounted=no
  staging_dir=''
  trap cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM

  printf 'Finding the latest published Transformer beta…\n'
  release=$(resolve_beta "$download_dir" "${curl_flags[@]}") || exit 1
  filename="Transformer-$release-macos-$arch.dmg"
  checksum_file="SHA256-darwin-$arch.txt"
  local release_url="$releases_url/download/$release"

  printf 'Downloading Transformer %s for macOS (%s)…\n' "$release" "$arch"
  curl -sS "${curl_flags[@]}" "$release_url/$checksum_file" -o "$download_dir/$checksum_file" \
    || fail 'Could not download the published SHA-256 checksum.'
  expected_hash=$(awk -v filename="$filename" '$2 == filename || $2 == "*" filename {print $1; exit}' "$download_dir/$checksum_file")
  [[ "$expected_hash" =~ ^[0-9a-f]{64}$ ]] || fail "No valid SHA-256 checksum for $filename."
  curl --progress-bar "${curl_flags[@]}" "$release_url/$filename" -o "$download_dir/$filename" \
    || fail 'Could not download the disk image.'
  actual_hash=$(shasum -a 256 "$download_dir/$filename")
  [[ "${actual_hash%% *}" == "$expected_hash" ]] || fail 'Disk image checksum mismatch.'

  mkdir "$mount_dir"
  hdiutil attach "$download_dir/$filename" -mountpoint "$mount_dir" -readonly -nobrowse -quiet \
    || fail 'Could not mount the disk image.'
  mounted=yes
  [[ -d "$mount_dir/Transformer.app" ]] || fail 'Transformer.app is missing from the disk image.'

  staging_dir=$(mktemp -d "$install_dir/.transformer-install.XXXXXXXX")
  ditto "$mount_dir/Transformer.app" "$staging_dir/Transformer.app" || fail 'Could not copy Transformer.app.'
  codesign --verify --deep --strict "$staging_dir/Transformer.app" || fail 'The staged app did not pass code signature verification.'
  hdiutil detach "$mount_dir" -quiet || fail 'Could not detach the disk image.'
  mounted=no

  install_bundle "$staging_dir/Transformer.app" "$target_app"
  printf 'Open Transformer from Finder. If macOS blocks the beta, use System Settings > Privacy & Security > Open Anyway.\n'
}

main "$@"
