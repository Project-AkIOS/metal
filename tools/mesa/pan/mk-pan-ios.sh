#!/bin/bash
# Mesa 26.2.6's panfrost compiler cross-built for the phone (arm64 iOS 16.5): the libraries the Metal driver's Mali
# back end links, to compile shaders on the Pixel 8a itself for its Mali-G715 -- what tools/mk-mesa.sh does with 25.0.7
# for redwood's Adreno, with the same cross compiler (xnu-deps/host/bin/xnu-clang) and SDK. Only the compiler's
# archives are built (NIR, the compiler's glue, panfrost's compiler, util); the configuration is mk-pan-host.sh's.
#
#   tools/mesa/pan/mk-pan-ios.sh       -> xnu-deps/build/mesa26/build-ios/...  (archives listed in out-ios/archives)
set -e
# ARCH=arm64e (the default since 11-20: the iPhone 13 mini's userland, d16ap, and the newer iOS releases'; an arm64
# library does not load into an arm64e process) or arm64 (the iPhone X's, d22ap). arm64 builds where it always did; another architecture beside it, its name on the
# cross file and on the build and output directories, so that neither build takes the other's objects.
ARCH=${ARCH:-arm64e}
case $ARCH in arm64) SFX= ;; arm64e) SFX=-arm64e ;; *) echo "$0: ARCH=$ARCH: arm64 or arm64e" >&2; exit 1 ;; esac
VERSION=${MESA_VERSION:-26.2.6}
ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../../.." && pwd)
# akios's toolchain (.cache/toolchain, `ak toolchain`), as ak kernel sets it up
T=$(cd "$ROOT/.." && pwd)/.cache/toolchain
export XNU_HOST_OS=$(uname) THEOS=${THEOS:-$HOME/theos} XNUDEPS=$T PATH=$T/host/bin:$PATH XNU_SDK_VERSION=16.5 \
	XNU_SDK_PATH=$T/sdk/iPhoneOS16.5.xnu.sdk XNU_PLATFORM_PATH=$T/sdk/Platforms/iPhoneOS.platform
AKIOS=$(cd "$ROOT/.." && pwd)
B=$AKIOS/.cache/mesa26
SDK=$THEOS/sdks/iPhoneOS16.5.sdk
CC=$T/host/bin/xnu-clang
BUILD=build-ios$SFX
OUT=out-ios$SFX
CROSS=cross-ios$SFX.ini
mkdir -p "$B/$OUT"
cd "$B"
# THE MESA TREE: AkIOS's own (akios/mesa, github.com/Project-AkIOS/mesa) -- the release with our commits on it (the
# panfrost fixes, the upstream ones, the AIR front end in src/compiler/air); see its AKIOS.md. MESA_TREE= for another.
SRC=${MESA_TREE:-$AKIOS/mesa}
if [ ! -f "$SRC/src/compiler/air/air_to_nir.c" ]; then
	echo "$0: no Mesa tree at $SRC (in akios: git submodule update --init mesa)" >&2
	exit 1
fi
cat > $CROSS <<INI
[binaries]
c = ['$CC', '-arch', '$ARCH', '-isysroot', '$SDK', '-miphoneos-version-min=16.0']
cpp = ['$CC++', '-arch', '$ARCH', '-isysroot', '$SDK', '-miphoneos-version-min=16.0', '-fuse-cxa-atexit']
objc = ['$CC', '-arch', '$ARCH', '-isysroot', '$SDK']
ar = 'llvm-ar'
ranlib = 'llvm-ranlib'
strip = 'llvm-strip'
pkg-config = 'false'

[host_machine]
system = 'darwin'
subsystem = 'ios'
cpu_family = 'aarch64'
cpu = 'arm64'
endian = 'little'

[properties]
needs_exe_wrapper = true
INI
[ -f $BUILD/build.ninja ] || meson setup $BUILD "$SRC" --cross-file $CROSS --wrap-mode=nofallback \
	--buildtype=release -Db_ndebug=true -Dplatforms= -Dgallium-drivers=softpipe -Dvulkan-drivers= -Dglx=disabled \
	-Degl=disabled -Dgbm=disabled -Dllvm=disabled -Dopengl=true -Dgles1=disabled -Dgles2=enabled -Dzstd=disabled \
	-Dexpat=disabled -Dvalgrind=disabled -Dlibunwind=disabled -Dglvnd=disabled -Dvideo-codecs= -Dlmsensors=disabled \
	-Dbuild-tests=false -Dshader-cache=disabled -Dxmlconfig=disabled -Dtools=panfrost > meson-ios$SFX.log
LIBS="src/compiler/air/libair.a src/panfrost/compiler/libpanfrost_compiler.a src/panfrost/compiler/bifrost/libpanfrost_bifrost.a
src/panfrost/compiler/bifrost/libpanfrost_bifrost_disasm.a src/panfrost/compiler/bifrost/valhall/libpanfrost_valhall_disasm.a
src/panfrost/compiler/midgard/libpanfrost_midgard.a src/panfrost/compiler/midgard/libpanfrost_midgard_disasm.a
src/panfrost/model/libpanfrost_model_lib.a src/compiler/nir/libnir.a src/compiler/libcompiler.a src/util/libmesa_util.a
src/util/blake3/libblake3.a src/c11/impl/libmesa_util_c11.a"
ninja -C $BUILD $LIBS > ninja-ios$SFX.log
for l in $LIBS; do echo "$B/$BUILD/$l"; done > $OUT/archives
echo "mk-pan-ios.sh: $(wc -l < $OUT/archives) archives for $ARCH iOS in $B/$BUILD"
# the flags Mesa's iOS build compiles its compiler with (defines, include paths), for a C file that calls it from
# outside the build -- hakios-metal's src/mali/compile_mali.c (its Makefile reads out-ios/cflags and out-ios/archives)
(cd $BUILD && python3 - <<'PY'
import json, shlex
for e in json.load(open('compile_commands.json')):
    if e['file'].endswith('compiler/pan_compiler.c'):
        a, out, skip = shlex.split(e['command']), [], False
        for x in a[1:]:
            if skip: skip = False; continue
            if x in ('-o', '-MF', '-MQ'): skip = True; continue
            if x == '-c' or x.endswith('.c') or x.startswith('-M'): continue
            if x.startswith('-I') and not x.startswith('-I/'): x = '-I' + __import__('os').path.abspath(x[2:])
            out.append(x)
        print(' '.join(shlex.quote(x) for x in out)); break
PY
) > $OUT/cflags
echo "mk-pan-ios.sh: flags in $B/$OUT/cflags"
