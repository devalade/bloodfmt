#!/bin/sh
# Installs bloodfmt: builds it with Blood, links it onto your PATH, and sets
# up format-on-save for Neovim and Vim when it finds them.
#
#   curl -fsSL https://raw.githubusercontent.com/devalade/bloodfmt/main/install.sh | sh
#
# Or, from a clone of the repository:  ./install.sh
#
# Settings (environment variables):
#   BLOODFMT_HOME      where to keep the source   (default ~/.bloodfmt)
#   BLOODFMT_BIN       where to link the command  (default ~/.local/bin)
#   BLOODFMT_EDITORS   set to 0 to skip editor setup
set -eu

repo="https://github.com/devalade/bloodfmt"
home="${BLOODFMT_HOME:-$HOME/.bloodfmt}"
bin="${BLOODFMT_BIN:-$HOME/.local/bin}"

say() { printf '%s\n' "$*"; }
die() { printf 'bloodfmt install: %s\n' "$*" >&2; exit 1; }

# Blood's installer puts the compiler here; it may not be on PATH yet.
if ! command -v blood >/dev/null 2>&1 && [ -x "$HOME/.blood/bin/blood" ]; then
  PATH="$HOME/.blood/bin:$PATH"
fi
command -v blood >/dev/null 2>&1 ||
  die "Blood is not installed. See https://github.com/anomalyco/blood#get-started"

# Use this checkout when run from one; otherwise fetch the source.
here=$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo "")
if [ -n "$here" ] && [ -f "$here/package.blood" ] && [ -f "$here/layout.blood" ]; then
  src="$here"
else
  command -v git >/dev/null 2>&1 || die "git is needed to fetch the source"
  src="$home"
  if [ -d "$src/.git" ]; then
    say "Updating $src"
    git -C "$src" pull --quiet --ff-only
  elif [ -e "$src" ]; then
    die "$src exists and is not a bloodfmt checkout. Move it, or set BLOODFMT_HOME"
  else
    say "Fetching bloodfmt into $src"
    git clone --quiet --depth 1 "$repo" "$src"
  fi
fi

say "Building"
(cd "$src" && blood build >/dev/null) || die "blood build failed in $src"
[ -x "$src/bloodfmt" ] || die "the build did not produce $src/bloodfmt"

mkdir -p "$bin"
ln -sf "$src/bloodfmt" "$bin/bloodfmt"
say "Installed $bin/bloodfmt"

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
