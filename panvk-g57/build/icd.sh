#!/bin/bash
cd /root/vulkan-build
export PATH=/root/vulkan-build/build-host/src/compiler/clc:/root/vulkan-build/build-host/src/compiler/spirv:/root/vulkan-build/build-host/src/panfrost/clc:/usr/lib/llvm-19/bin:$PATH
ninja -C build-arm64 src/panfrost/vulkan/panfrost_icd.aarch64.json > icd.log 2>&1; echo icd=$?; tail -2 icd.log
cat build-arm64/src/panfrost/vulkan/panfrost_icd.aarch64.json
mkdir -p out
cp build-arm64/src/panfrost/vulkan/libvulkan_panfrost.so out/libvulkan_panfrost.so.unstripped
aarch64-linux-gnu-strip -o out/libvulkan_panfrost.so out/libvulkan_panfrost.so.unstripped
ls -la out
sha256sum out/*
