# i915-oc-dkms

> [!IMPORTANT]
> **This project was written by an AI**, working on my machine under my
> supervision. I tested the result, but I did not write the code myself. Read the patch and the scripts before you install
> it: it replaces your iGPU driver and overclocks hardware.

On Linux, the Intel graphics driver ignores the iGPU overclock you set in
the BIOS. This package makes it use that setting on 12th to 14th gen Intel
desktop CPUs (Alder Lake-S and Raptor Lake-S, such as the UHD 770 in an
i9-13900K).

It is a 22-line patch to the `i915` kernel driver, packaged with DKMS, so a
kernel update rebuilds only that one module.

## The problem

Set "Max CPU Graphics Ratio" to 42 in the BIOS and Windows runs the iGPU at
2100 MHz. Linux stays at the factory maximum (1650 MHz on a 13900K) whatever
the BIOS says.

The official driver doesn't support GPU overclocking. Intel's developers
confirmed this in
[i915 issue #7983](https://gitlab.freedesktop.org/drm/i915/kernel/-/issues/7983),
where a user reported the same thing on an i7-13700K:

> Linux does not support overclocking at this time. Max freq is limited to
> RP0 value of the platform.

## How it works

The iGPU has two registers that matter here:

| Register | Holds | Example |
|---|---|---|
| `RP_STATE_CAP` (MCHBAR `0x5998`) | the factory maximum, called RP0 | 33 → 1650 MHz |
| `RP_STATE_LIMITS` (MCHBAR `0x5994`) | the ratio the BIOS set | 42 → 2100 MHz |

`i915` uses the first one as its ceiling. It reads the second only to print
it in debugfs, as "Render p-state limit".

The patch makes `i915` use the BIOS value as its ceiling when:

- the CPU is Alder Lake-S or Raptor Lake-S, and
- the BIOS value is above the factory maximum, and
- it is 42 or lower, the highest graphics ratio these CPUs accept.

Anything else, including the BIOS left on Auto, keeps the stock behaviour.
No kernel parameters are needed. Both of the driver's clock-control paths
(GuC firmware and the driver's own) read the ceiling from the patched
function, so it works with the default settings.

### Packaging

- DKMS builds `i915` against your installed kernel headers and installs it
  to `/usr/lib/modules/<kernel>/updates/dkms/`, where it takes priority over
  the stock module.
- The source has to match your kernel exactly, so it is downloaded from your
  kernel's own git tag: `CachyOS/linux` for `linux-cachyos`,
  `archlinux/linux` for Arch `linux`. Only the `i915` folder is downloaded,
  about 30 MB.
- Recent pacman versions run hooks without network access (see
  `NetworkAccess` in `man alpm-hooks`). The package ships a small hook,
  `60-i915-oc-fetch.hook`, that is allowed network access and runs before
  the DKMS hook. It downloads the source into `/var/cache/i915-oc/`, and the
  DKMS build runs offline from there.

## Supported systems

CPUs: Intel 12th to 14th gen desktop (Alder Lake-S, Raptor Lake-S, Raptor
Lake-S Refresh) with the iGPU enabled and a BIOS option for the graphics
ratio. Laptop chips are not covered.

Kernels:

| Kernel | Status |
|---|---|
| `linux-cachyos` | Tested, in daily use |
| `linux` (Arch) | Builds, never booted |
| Anything else (lts, zen, hardened, other distros) | Not supported: DKMS skips it and you keep the stock driver |

Driver: `i915` only. If you switched your iGPU to the newer `xe` driver,
this does nothing.

## Tested on

- Intel Core i9-13900K (UHD Graphics 770)
- MSI MPG Z790 CARBON WIFI, Max CPU Graphics Ratio set to 42, every other
  iGPU setting on Auto
- linux-cachyos 7.3.7-2

Without the patch, the iGPU maxes out at its stock maximum, 1650 MHz on this
CPU. With the patch, the driver's ceiling is 2100 MHz and the iGPU held
2050 MHz under load.

The load test was short: about 10 seconds of uncapped `vkcube` at
2560×1440, sampling the real clock once a second. The driver asked for
2100 MHz, and the CPU granted 2050 with PL4 (its peak power/current limit)
as the reason. **There is no long-term stability data yet.**

The Arch `linux` path was checked by building against `linux-headers`
7.3.6.arch1-2. That module has never been loaded on a running Arch kernel.

## Requirements

- Arch Linux or an Arch-based distro such as CachyOS
- `linux-cachyos` or `linux`, plus its headers package
  (`linux-cachyos-headers` or `linux-headers`)
- `dkms` and `git`, pulled in automatically
- Internet access while pacman installs or upgrades a kernel
- A BIOS that lets you raise "Max CPU Graphics Ratio" (MSI's name for it;
  other boards may call it GT ratio or iGPU ratio)

## Install

1. Set the graphics ratio in your BIOS (42 for 2100 MHz) and boot.
2. Build and install the package:

   ```sh
   git clone https://github.com/vitallized/i915-oc-dkms
   cd i915-oc-dkms
   makepkg -si
   ```

   pacman's hooks download the `i915` source and build the module, which
   takes about 30 seconds plus the download.

3. Reboot. The new module only loads at boot.

## Check that it works

The kernel log has one line when the patch takes effect:

```sh
journalctl -k -b | grep 'BIOS GT ratio'
# i915: BIOS GT ratio 42 (2100 MHz) above fused RP0 33 (1650 MHz), using it
```

The driver's ceiling should now be your BIOS value:

```sh
cat /sys/class/drm/card*/gt/gt0/rps_RP0_freq_mhz
# 2100
```

For the real clock, put the iGPU under load and read:

```sh
cat /sys/class/drm/card*/gt/gt0/rps_act_freq_mhz
```

`dkms status i915-oc` should say `installed`.

## Uninstall

```sh
sudo pacman -R i915-oc-dkms
```

This removes the module and the downloaded sources. Reboot to go back to the
stock driver.

## When your kernel updates

pacman's hooks download the matching source and rebuild `i915` on their own.
The build can fail if there is no internet during the upgrade, the new
kernel's tag isn't published yet, or a kernel change means the patch no
longer applies. pacman then prints a DKMS error, and you run the stock
driver at the stock clock until a build succeeds.

To retry later, for example once the tag exists:

```sh
sudo dkms install i915-oc/1.0.0 -k $(uname -r)
```

## Caveats

- This is overclocking. Higher clocks mean more heat and power, and an
  unstable overclock shows up as GPU hangs. Check with
  `journalctl -k | grep -i 'gpu hang'` and lower the ratio in the BIOS if
  you see any.
- The clock may stop short of your target. Mine stops at 2050 instead of
  2100 because of the CPU's PL4 limit, which is a BIOS setting, not
  something this package changes.
- BCLK overclocking skews the reported clock. The driver assumes 50 MHz per
  ratio step, which only holds at the default 100 MHz BCLK. At BCLK 125 the
  iGPU runs 25% faster than sysfs, `intel_gpu_top` and similar tools show.
- The module isn't signed. `linux-cachyos` loads unsigned modules and marks
  the kernel as "tainted". If your kernel enforces signatures
  (`cat /sys/module/module/parameters/sig_enforce` prints `Y`), set up DKMS
  module signing first. Otherwise the patched module won't load, the stock
  one won't load in its place, and you'll have no iGPU driver until you
  remove the package.

## Troubleshooting

| Symptom | Where to look |
|---|---|
| DKMS error during a pacman upgrade | `/var/lib/dkms/i915-oc/1.0.0/build/make.log` |
| "could not fetch" from the i915-oc hook | network during the upgrade, or the kernel's tag isn't on GitHub yet |
| No "BIOS GT ratio" line after reboot | `modinfo -n i915` should point to `updates/dkms/`; check that the BIOS ratio is above stock |
| Ceiling is 2100 but the clock stays lower | a power or current limit: `grep . /sys/class/drm/card*/gt/gt0/throttle_reason_*` |

## Files

| File | What it does |
|---|---|
| `i915-bios-gt-oc.patch` | the driver change, one function in `gt/intel_rps.c` |
| `i915-oc-fetch` | downloads the `i915` source for each installed kernel |
| `60-i915-oc-fetch.hook` | runs the fetch, with network, before DKMS builds |
| `build.sh` | DKMS build step: applies the patch, builds `i915.ko` |
| `dkms.conf` | DKMS settings, limited to the supported kernels |
| `PKGBUILD`, `i915-oc-dkms.install` | the pacman package |

## License

GPL-2.0-only, the same as the Linux kernel this patches. See [LICENSE](LICENSE).
