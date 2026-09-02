#!/usr/bin/env bash
#
# Build the Debian package without debhelper.
#
# The repository's packaging lives in packaging/debian/ rather than debian/, so
# `dpkg-buildpackage` is not the entry point here. This script assembles the
# same binary package from the same files: it builds the jar with Maven (unless
# it is already there), stages /usr/share/java/geode/, generates DEBIAN/control
# with dpkg-gencontrol from packaging/debian/control and the changelog, and
# builds the .deb with dpkg-deb.
#
# Usage: packaging/debian/build-deb.sh [output-directory]
#
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$here/../.." && pwd)
out=${1:-$root/dist}

pkg=geode

version=$(dpkg-parsechangelog -l "$here/changelog" -S Version)
upstream=${version%-*}
arch=all

jar=$root/core/target/$pkg-$upstream.jar

if [ ! -f "$jar" ]; then
	echo "==> building $pkg-$upstream.jar with Maven"
	(cd "$root" && mvn --batch-mode --no-transfer-progress -Dmaven.test.skip=true package)
fi
if [ ! -f "$jar" ]; then
	echo "error: expected $jar after the Maven build" >&2
	exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
stage=$work/${pkg}_${version}_${arch}

install -d "$stage/DEBIAN" \
	"$stage/usr/share/java/$pkg" \
	"$stage/usr/share/doc/$pkg"

install -m 0644 "$jar" "$stage/usr/share/java/$pkg/$pkg-$upstream.jar"
ln -s "$pkg-$upstream.jar" "$stage/usr/share/java/$pkg/$pkg.jar"

# The jar, the licence and the README live together under /usr/share/java/geode.
install -m 0644 "$root/LICENSE" "$stage/usr/share/java/$pkg/LICENSE"
install -m 0644 "$root/README.md" "$stage/usr/share/java/$pkg/README.md"

# Policy files under /usr/share/doc/geode.
install -m 0644 "$here/copyright" "$stage/usr/share/doc/$pkg/copyright"
gzip -9nc "$here/changelog" >"$stage/usr/share/doc/$pkg/changelog.Debian.gz"
chmod 0644 "$stage/usr/share/doc/$pkg/changelog.Debian.gz"

# dpkg-gencontrol fills in Version, Architecture and Installed-Size and strips
# the source-only fields. ${misc:Depends} is a debhelper substitution, empty
# here because this package needs no maintainer scripts.
: >"$work/files"
dpkg-gencontrol \
	-c"$here/control" \
	-l"$here/changelog" \
	-f"$work/files" \
	-p"$pkg" \
	-P"$stage" \
	-V"misc:Depends="

mkdir -p "$out"
deb=$out/${pkg}_${version}_${arch}.deb
dpkg-deb --root-owner-group --build "$stage" "$deb"

echo "==> $deb"
