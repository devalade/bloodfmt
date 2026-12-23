#!/bin/sh
# Builds the macOS (Apple Silicon) download and adds it to a GitHub release.
# GitHub Actions builds the Linux downloads; this one is built on a Mac.
#
#   tools/release-macos.sh v0.1.0
#
# Run it after the tag's release exists. It needs Blood and the gh CLI.
set -eu

tag="${1:?usage: tools/release-macos.sh vX.Y.Z}"
slug="devalade/bloodfmt"
host="macos-arm64"

[ "$(uname -sm)" = "Darwin arm64" ] || { echo "run this on an Apple Silicon Mac" >&2; exit 1; }
cd "$(dirname "$0")/.."
[ "$(git rev-parse HEAD)" = "$(git rev-parse "$tag^{commit}")" ] ||
  { echo "check out $tag first: the build must match the tag" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "commit or stash your changes first" >&2; exit 1; }

blood test
blood build
./bloodfmt --check .
[ "$(./bloodfmt --version)" = "bloodfmt ${tag#v}" ] ||
  { echo "VERSION in main.blood does not match $tag" >&2; exit 1; }

work=$(mktemp -d "${TMPDIR:-/tmp}/bloodfmt-release.XXXXXX")
dir="bloodfmt-$host"
mkdir "$work/$dir"
cp bloodfmt LICENSE README.md "$work/$dir/"
cp -R editors "$work/$dir/"
(cd "$work" && tar -czf "$dir.tar.gz" "$dir")

# Add this archive's line to the release's checksum list.
gh release download "$tag" --repo "$slug" --pattern SHA256SUMS.txt --dir "$work"
(cd "$work" &&
  grep -v "  $dir.tar.gz\$" SHA256SUMS.txt > sums.new || true
  shasum -a 256 "$dir.tar.gz" >> sums.new
  sort -k 2 sums.new > SHA256SUMS.txt)

gh release upload "$tag" "$work/$dir.tar.gz" "$work/SHA256SUMS.txt" --repo "$slug" --clobber
cat "$work/SHA256SUMS.txt"
echo "Uploaded $dir.tar.gz to $tag"
