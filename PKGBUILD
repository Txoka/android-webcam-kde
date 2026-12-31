pkgname=android-webcam-kde
pkgver=${RELEASE_VERSION:-1.1.0}
pkgrel=1
pkgdesc="Android webcam panel button for Plasma 6"
arch=(x86_64)
url="https://github.com/Txoka/android-webcam-kde"
license=(MIT)
depends=(plasma-workspace qt6-declarative qt6-tools python libnotify v4l2loopback-dkms v4l-utils scrcpy android-tools ffmpeg polkit)
options=(!debug)
build() {
    make -C "$startdir" -B
}
check() {
    make -C "$startdir" test
}
package() {
    cd "$startdir"
    local widgetdir="$pkgdir/usr/share/plasma/plasmoids/io.github.txoka.androidwebcam"
    local lib="$pkgdir/usr/lib/$pkgname"
    install -d "$widgetdir" "$lib" "$pkgdir/usr/lib/systemd/user"
    cp -R widget/. "$widgetdir/"
    sed -i "s/\"Version\": \"[^\"]*\"/\"Version\": \"$pkgver\"/" "$widgetdir/metadata.json"
    install -m755 build/libwebcam.so "$widgetdir/contents/ui/backend/"
    install -m644 driver.sh webcam.py panel.js "$lib/"
    sed 's|%h/.local/lib/|/usr/lib/|' android-webcam.service > "$pkgdir/usr/lib/systemd/user/android-webcam.service"
    install -Dm755 arch-setup.sh "$pkgdir/usr/bin/android-webcam-setup"
    install -Dm644 LICENSE "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
}
