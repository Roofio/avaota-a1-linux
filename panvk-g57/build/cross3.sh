#!/bin/bash
cd /root/vulkan-build/mesa
export PATH=/root/vulkan-build/build-host/src/compiler/clc:/root/vulkan-build/build-host/src/compiler/spirv:/root/vulkan-build/build-host/src/panfrost/clc:/usr/lib/llvm-19/bin:$PATH
meson setup --reconfigure /root/vulkan-build/build-arm64 --cross-file /root/vulkan-build/cross-aarch64.ini \
  -Dvulkan-drivers=panfrost -Dgallium-drivers= -Dopengl=false -Degl=disabled -Dgles1=disabled -Dgles2=disabled \
  -Dglx=disabled -Dgbm=disabled -Dplatforms=wayland,x11 -Dllvm=disabled -Dmesa-clc=system -Dprecomp-compiler=system \
  -Dpanfrost-rust=false -Dbuildtype=release -Dstrip=true --prefix=/home/roofio/panvk-g57 > /root/vulkan-build/cross-setup.log 2>&1
echo setup=$?
grep -E "ERROR|not found" /root/vulkan-build/cross-setup.log | head -20
grep -E "wayland-protocols|Vulkan drivers|Gallium drivers|Platforms" /root/vulkan-build/cross-setup.log | head
