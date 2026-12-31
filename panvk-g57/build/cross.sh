#!/bin/bash
cd /root/vulkan-build
S=/root/vulkan-build/sysroot
# fix pc paths to be sysroot-relative absolute? keep prefix and use PKG_CONFIG paths
cat > cross-aarch64.ini <<EOF
[binaries]
c = 'aarch64-linux-gnu-gcc'
cpp = 'aarch64-linux-gnu-g++'
ar = 'aarch64-linux-gnu-ar'
strip = 'aarch64-linux-gnu-strip'
pkg-config = 'pkg-config'
llvm-config = '/usr/lib/llvm-19/bin/llvm-config'

[properties]
pkg_config_libdir = ['$S/usr/lib/aarch64-linux-gnu/pkgconfig', '$S/usr/share/pkgconfig']
sys_root = '$S'

[host_machine]
system = 'linux'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[built-in options]
c_args = ['--sysroot=$S']
cpp_args = ['--sysroot=$S']
c_link_args = ['--sysroot=$S', '-L$S/usr/lib/aarch64-linux-gnu']
cpp_link_args = ['--sysroot=$S', '-L$S/usr/lib/aarch64-linux-gnu']
EOF
# Debian multiarch: libs live in sysroot/usr/lib/aarch64-linux-gnu, but cross gcc sysroot looks in /lib and /usr/lib.
# Add symlinks so -l finds them.
mkdir -p $S/usr/lib
ln -sfn aarch64-linux-gnu $S/usr/lib/aarch64-linux-gnu-link 2>/dev/null
export PATH=/root/vulkan-build/build-host/src/compiler/clc:/root/vulkan-build/build-host/src/compiler/spirv:/root/vulkan-build/build-host/src/panfrost/clc:/usr/lib/llvm-19/bin:$PATH
cd mesa
meson setup /root/vulkan-build/build-arm64 --cross-file /root/vulkan-build/cross-aarch64.ini \
  -Dvulkan-drivers=panfrost -Dgallium-drivers= -Dopengl=false -Degl=disabled -Dgles1=disabled -Dgles2=disabled \
  -Dglx=disabled -Dgbm=disabled -Dplatforms=wayland,x11 -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system \
  -Dpanfrost-rust=false -Dbuildtype=release -Dstrip=true --prefix=/home/roofio/panvk-g57 > /root/vulkan-build/cross-setup.log 2>&1
echo setup=$?
grep -E "ERROR|error|not found|Run-time dependency.*(NO|found)" /root/vulkan-build/cross-setup.log | head -30
grep -A30 "^  User defined" /root/vulkan-build/cross-setup.log | head -30
