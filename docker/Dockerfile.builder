# NetHunter lavender kernel builder image
# Built once by build_nethunter_4.19.sh as: nethunter-lavender-builder:22.04
# Rebuild with: REBUILD_IMAGE=1 ./build_nethunter_4.19.sh
#
# Toolchain: GCC 11 aarch64 cross-compiler (+ arm32 for compat vDSO) and ccache.
# Clang 14 / LLD are also installed so a Clang build can be tried without a new image.
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential bc bison flex libssl-dev libelf-dev libncurses-dev \
        gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
        clang-14 lld-14 llvm-14 \
        ccache git python3 kmod cpio zip unzip wget ca-certificates \
        device-tree-compiler \
    && rm -rf /var/lib/apt/lists/*

ENV ARCH=arm64 \
    SUBARCH=arm64 \
    CROSS_COMPILE=aarch64-linux-gnu- \
    CROSS_COMPILE_ARM32=arm-linux-gnueabihf- \
    CCACHE_DIR=/ccache \
    CCACHE_MAXSIZE=10G \
    KBUILD_BUILD_USER=nethunter \
    KBUILD_BUILD_HOST=lavender

WORKDIR /work
