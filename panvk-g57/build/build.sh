#!/bin/bash
cd /root/vulkan-build
export PATH=/root/vulkan-build/build-host/src/compiler/clc:/root/vulkan-build/build-host/src/compiler/spirv:/root/vulkan-build/build-host/src/panfrost/clc:/usr/lib/llvm-19/bin:$PATH
grep -E "Platforms|Vulkan drivers|Gallium drivers" cross-setup.log
ninja -C build-arm64 src/panfrost/vulkan/libvulkan_panfrost.so > cross-build.log 2>&1
echo build=$?
grep -E "FAILED|error:" cross-build.log | head -20
tail -3 cross-build.log
ls -la build-arm64/src/panfrost/vulkan/ | grep -E "libvulkan|icd"
