#!/bin/sh
# Installs bloodfmt: downloads the prebuilt command for your machine, puts it
# on your PATH, and sets up format-on-save for Neovim and Vim when it finds
# them. You do not need Blood installed.
#
#   curl -fsSL https://raw.githubusercontent.com/devalade/bloodfmt/main/install.sh | sh
#
# From a clone of the repository, ./install.sh builds that checkout instead.
#
# Settings (environment variables):
#   BLOODFMT_VERSION      version to install, e.g. 0.1.0   (default latest)
#   BLOODFMT_HOME         where bloodfmt is kept           (default ~/.bloodfmt)
#   BLOODFMT_BIN          where the command is linked      (default ~/.local/bin)
#   BLOODFMT_EDITORS      set to 0 to skip editor setup
#   BLOODFMT_FROM_SOURCE  set to 1 to build with Blood instead of downloading
set -eu

slug="devalade/bloodfmt"
repo="https://github.com/$slug"
home="${BLOODFMT_HOME:-$HOME/.bloodfmt}"
bin="${BLOODFMT_BIN:-$HOME/.local/bin}"
version="${BLOODFMT_VERSION:-latest}"
version="${version#v}"

say() { printf '%s\n' "$*"; }
die() { printf 'bloodfmt install: %s\n' "$*" >&2; exit 1; }

# The name of the prebuilt archive for this machine, or nothing if there is none.
host_name() {
  case "$(uname -sm)" in
    "Darwin arm64") echo macos-arm64 ;;
    "Linux x86_64") echo linux-x86_64 ;;
    "Linux aarch64" | "Linux arm64") echo linux-arm64 ;;
  esac
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d ' ' -f 1
  else
    shasum -a 256 "$1" | cut -d ' ' -f 1
  fi
}

# Downloads the release archive, checks it against SHA256SUMS.txt and unpacks
# it into $home. Returns 1, having changed nothing, when it cannot.
install_prebuilt() {
  host=$(host_name)
  [ -n "$host" ] || { say "No prebuilt bloodfmt for $(uname -sm)."; return 1; }
  command -v curl >/dev/null 2>&1 || { say "curl is not installed."; return 1; }
  if [ "$version" = "latest" ]; then
    base="$repo/releases/latest/download"
  else
    base="$repo/releases/download/v$version"
  fi
  archive="bloodfmt-$host.tar.gz"
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/bloodfmt.XXXXXX") || return 1
  say "Downloading bloodfmt ($version, $host)"
  if ! curl -fsSL "$base/$archive" -o "$tmp/$archive" ||
     ! curl -fsSL "$base/SHA256SUMS.txt" -o "$tmp/SHA256SUMS.txt"; then
    rm -rf "$tmp"
    say "Could not download $base/$archive"
    return 1
  fi
  want=$(grep "  $archive\$" "$tmp/SHA256SUMS.txt" | cut -d ' ' -f 1)
  got=$(sha256_of "$tmp/$archive")
  if [ -z "$want" ] || [ "$want" != "$got" ]; then
    rm -rf "$tmp"
    die "checksum mismatch for $archive; nothing was installed"
  fi
  tar -xzf "$tmp/$archive" -C "$tmp"
  unpacked="$tmp/bloodfmt-$host"
  if ! "$unpacked/bloodfmt" --version >/dev/null 2>&1; then
    rm -rf "$tmp"
    say "The prebuilt bloodfmt does not run on this machine."
    return 1
  fi
  mkdir -p "$home/editors"
  cp "$unpacked/bloodfmt" "$home/bloodfmt.new"
  mv -f "$home/bloodfmt.new" "$home/bloodfmt"
  cp -R "$unpacked/editors/." "$home/editors/"
  rm -rf "$tmp"
  src="$home"
}

# Builds bloodfmt with the Blood compiler, in this checkout or a fresh clone.
install_from_source() {
  # Blood's installer puts the compiler here; it may not be on PATH yet.
  if ! command -v blood >/dev/null 2>&1 && [ -x "$HOME/.blood/bin/blood" ]; then
    PATH="$HOME/.blood/bin:$PATH"
  fi
  command -v blood >/dev/null 2>&1 ||
    die "building from source needs Blood: https://github.com/anomalyco/blood#get-started"
  if [ -n "$checkout" ]; then
    src="$checkout"
  else
    command -v git >/dev/null 2>&1 || die "git is needed to fetch the source"
    src="$home/src"
    if [ -d "$src/.git" ]; then
      say "Updating $src"
      git -C "$src" pull --quiet --ff-only
    elif [ -e "$src" ]; then
      die "$src exists and is not a bloodfmt checkout. Move it, or set BLOODFMT_HOME"
    else
      say "Fetching the source into $src"
      mkdir -p "$home"
      git clone --quiet --depth 1 "$repo" "$src"
    fi
  fi
  say "Building with $(blood --version | head -n 1)"
  (cd "$src" && blood build >/dev/null) || die "blood build failed in $src"
  [ -x "$src/bloodfmt" ] || die "the build did not produce $src/bloodfmt"
}

# A checkout this script sits in, if any. Empty when piped from curl.
checkout=""
here=$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo "")
if [ -n "$here" ] && [ -f "$here/install.sh" ] && [ -f "$here/layout.blood" ]; then
  checkout="$here"
fi

src=""
if [ -n "$checkout" ] || [ "${BLOODFMT_FROM_SOURCE:-0}" = "1" ]; then
  install_from_source
elif ! install_prebuilt; then
  say "Building from source instead."
  install_from_source
fi

mkdir -p "$bin"
ln -sf "$src/bloodfmt" "$bin/bloodfmt"
say "Installed $("$bin/bloodfmt" --version) at $bin/bloodfmt"

if [ "${BLOODFMT_EDITORS:-1}" != "0" ]; then
  if command -v nvim >/dev/null 2>&1; then
    dir="${XDG_CONFIG_HOME:-$HOME/.config}/nvim/plugin"
    mkdir -p "$dir"
    cp "$src/editors/nvim/plugin/bloodfmt.lua" "$dir/bloodfmt.lua"
    say "Neovim: format on save is on ($dir/bloodfmt.lua)"
  fi
  if command -v vim >/dev/null 2>&1 && [ "$(command -v vim)" != "$(command -v nvim 2>/dev/null)" ]; then
    mkdir -p "$HOME/.vim/plugin"
    cp "$src/editors/vim/plugin/bloodfmt.vim" "$HOME/.vim/plugin/bloodfmt.vim"
    say "Vim: format on save is on ($HOME/.vim/plugin/bloodfmt.vim)"
  fi
fi

case ":$PATH:" in
  *":$bin:"*) ;;
  *) say "Add this to your shell profile:  export PATH=\"$bin:\$PATH\"" ;;
esac
say "Done. Try:  bloodfmt --help"
