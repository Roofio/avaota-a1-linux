#!/bin/bash
cd /root/vulkan-build/mesa
export PATH=/usr/lib/llvm-19/bin:$PATH
meson setup --reconfigure /root/vulkan-build/build-host > /root/vulkan-build/host-setup.log 2>&1
echo setup=$?
grep -i libdrm /root/vulkan-build/host-setup.log | head -3
ninja -C /root/vulkan-build/build-host > /root/vulkan-build/host-build.log 2>&1
echo build=$?
grep -E "FAILED|error:" /root/vulkan-build/host-build.log | head
tail -3 /root/vulkan-build/host-build.log
find /root/vulkan-build/build-host -type f \( -name mesa_clc -o -name vtn_bindgen2 -o -name panfrost_compile \) -perm -u+x
