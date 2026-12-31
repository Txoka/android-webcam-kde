#!/usr/bin/env bash
# Run as an unprivileged user with Arch makepkg.
set -euo pipefail
tag=${1:?expected vX.Y.Z}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
version=${tag#v}
mkdir -p build/aur
archive="android-webcam-kde-$version.tar.gz"
curl --fail --location --retry 3 --silent --show-error \
    "https://github.com/Txoka/android-webcam-kde/archive/refs/tags/$tag.tar.gz" \
    -o "build/aur/$archive"
cd build/aur
sum=$(sha256sum "$archive" | cut -d ' ' -f1)
# Keep one package() implementation for local, release and AUR builds.
{
    echo '# Maintainer: Txoka <asiertxoka.2@gmail.com>'
    sed -e "s/^pkgver=.*/pkgver=$version/" \
        -e '/^build()/,$d' ../../PKGBUILD
    echo 'source=("$pkgname-$pkgver.tar.gz::$url/archive/refs/tags/v$pkgver.tar.gz")'
    echo "sha256sums=('$sum')"
    sed -n '/^build()/,$p' ../../PKGBUILD | sed 's|\$startdir|$srcdir/$pkgname-$pkgver|g'
} > PKGBUILD
makepkg --printsrcinfo > .SRCINFO
makepkg --verifysource --nodeps
