#!/bin/sh
# Run a Vulkan program with the side-by-side PanVK Mali-G57 (Valhall v9) driver.
# Leaves system Mesa / Panfrost untouched.
HERE="$(cd "$(dirname "$0")" && pwd)"
export PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1
export VK_DRIVER_FILES="$HERE/panfrost_icd.json"
exec "$@"
