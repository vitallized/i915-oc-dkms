pkgname=i915-oc-dkms
pkgver=1.0.0
pkgrel=1
pkgdesc="i915 that uses the BIOS iGPU ratio as its max clock (Alder Lake-S / Raptor Lake-S)"
arch=(x86_64)
url="https://github.com/vitallized/i915-oc-dkms"
license=(GPL-2.0-only)
# Kernel headers bring the compiler: clang/llvm/lld for linux-cachyos,
# gcc (via dkms) for Arch linux.
depends=(dkms git)
install=i915-oc-dkms.install
source=(dkms.conf
        build.sh
        i915-oc-fetch
        60-i915-oc-fetch.hook
        i915-bios-gt-oc.patch)
sha256sums=('527b7f648bf783d2bf8bffd2377f447bb576a700c1150765ffbcc591342fa52d'
            'd7b169a62f274557af405e5e49ecf1c9e765c90aa85a8f26bce026b6d1b2aa30'
            '6545b87db285e46f51a1810b2874a469e88c9b92c0eb75e8b101e1cd6dce95d2'
            '470993218a66af18e30f49847371f171201b8d21cad63af619c0fdacef3a1c26'
            '2bf5dce355a432cbb15da70692f2b7516ecd345eaf52ce6fdd16602ae6bc067a')

package() {
	local src="$pkgdir/usr/src/i915-oc-$pkgver"
	install -Dm644 dkms.conf "$src/dkms.conf"
	install -Dm755 build.sh "$src/build.sh"
	install -Dm644 i915-bios-gt-oc.patch "$src/i915-bios-gt-oc.patch"
	install -Dm755 i915-oc-fetch "$pkgdir/usr/lib/i915-oc/fetch"
	install -Dm644 60-i915-oc-fetch.hook "$pkgdir/usr/share/libalpm/hooks/60-i915-oc-fetch.hook"
}
