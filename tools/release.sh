#!/bin/sh
# Release a folder of built guests from the commit that is checked out: tools/release.sh DIR [--check]
# DIR holds each ELF with its <elf>.siblings.txt and <elf>.licences.txt, as tools/build.sh writes them. The tag is the
# commit's Go pseudo-version (RFD66606-2312). --check writes SHA256SUMS and the release's CITATION.cff and publishes
# nothing. A tag that has a release is left as it is.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
dir=$(cd "$1" && pwd)
check=${2:-}
commit=$(git -C "$root" rev-parse HEAD)
tag=$(TZ=UTC git -C "$root" log -1 --format='v0.0.0-%cd-%h' --date=format-local:%Y%m%d%H%M%S --abbrev=12)
echo "$tag" | grep -Eq '^v0\.0\.0-[0-9]{14}-[0-9a-f]{12}$' || { echo "not a pseudo-version: $tag" >&2; exit 1; }
cd "$dir"
set -- *.elf
[ -f "$1" ] || { echo "no ELF in $dir" >&2; exit 1; }
for elf in "$@"; do
	for part in siblings licences; do
		[ -s "$elf.$part.txt" ] || { echo "$elf has no $elf.$part.txt" >&2; exit 1; }
	done
done
{
	cat "$root/CITATION.cff"
	echo "version: $tag"
	echo "commit: $commit"
	echo "date-released: \"$(TZ=UTC git -C "$root" log -1 --format=%cd --date=format-local:%Y-%m-%d)\""
} > CITATION.cff
sha256sum ./*.elf ./*.elf.*.txt CITATION.cff | sed 's# \./# #' > SHA256SUMS
cat SHA256SUMS
[ "$check" != --check ] || { echo "would release $tag"; exit 0; }
if gh release view "$tag" -R "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
	echo "$tag is released already"
	exit 0
fi
gh release create "$tag" -R "$GITHUB_REPOSITORY" --target "$commit" --title "$tag" \
	--notes "Built from $commit. Check the files with SHA256SUMS." ./*.elf ./*.elf.*.txt CITATION.cff SHA256SUMS
