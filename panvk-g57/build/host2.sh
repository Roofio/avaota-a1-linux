#!/bin/bash
cd /root/vulkan-build
export PATH=/usr/lib/llvm-19/bin:$PATH
meson setup --reconfigure build-host > host-setup.log 2>&1
echo setup=$?
grep -i libdrm host-setup.log | head -3
ninja -C build-host > host-build.log 2>&1
echo build=$?
grep -E "FAILED|error:" host-build.log | head
tail -3 host-build.log
find build-host -type f \( -name mesa_clc -o -name vtn_bindgen2 -o -name panfrost_compile \) -perm -u+x
