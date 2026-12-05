#!/bin/bash
# Build the patched i915 for one kernel. DKMS runs this from its build dir:
#
#   build.sh <kernelver> <kernel build dir>
#
# The source comes from the cache filled by i915-oc-fetch (see that script
# for which kernels are supported). If the cache is missing, as on a manual
# `dkms install`, it runs the fetch itself.

set -euo pipefail

kver=$1
kdir=$2
here=$PWD
cache=${I915_OC_CACHE:-/var/cache/i915-oc}
fetch=${I915_OC_FETCH:-/usr/lib/i915-oc/fetch}

if [[ ! -e $cache/$kver/.complete ]]; then
	I915_OC_CACHE=$cache "$fetch" "$kver"
fi

rm -rf linux
cp -a "$cache/$kver" linux
git -C linux apply "$here/i915-bios-gt-oc.patch"

# define_trace.h includes "../../drivers/gpu/drm/i915/<name>_trace.h"
# relative to include/trace. Building against the headers package, that only
# resolves through an include directory at <source tree>/include/trace.
mkdir -p linux/include/trace

# Build with the same compiler as the kernel (CachyOS uses clang, Arch gcc).
llvm=()
grep -q '^CONFIG_CC_IS_CLANG=y' "$kdir/.config" && llvm=(LLVM=1)

make -C "$kdir" M="$here/linux/drivers/gpu/drm/i915" "${llvm[@]}" \
	KCFLAGS="-I$here/linux/include/trace" -j"$(nproc)" modules

cp linux/drivers/gpu/drm/i915/i915.ko "$here/i915.ko"
