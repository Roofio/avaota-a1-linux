#!/bin/bash
cd /root/vulkan-build/mesa
export PATH=/usr/lib/llvm-19/bin:$PATH
meson setup /root/vulkan-build/build-host -Dtools=panfrost -Dmesa-clc=enabled -Dinstall-mesa-clc=true -Dprecomp-compiler=enabled -Dinstall-precomp-compiler=true -Dvulkan-drivers= -Dgallium-drivers= -Dopengl=false -Dglx=disabled -Degl=disabled -Dgbm=disabled -Dplatforms= -Dllvm=enabled > /root/vulkan-build/host-setup.log 2>&1
echo setup=$?
tail -25 /root/vulkan-build/host-setup.log
ninja -C /root/vulkan-build/build-host > /root/vulkan-build/host-build.log 2>&1
echo build=$?
tail -5 /root/vulkan-build/host-build.log
find /root/vulkan-build/build-host -type f \( -name mesa_clc -o -name vtn_bindgen2 -o -name panfrost_compile \) -perm -u+x
