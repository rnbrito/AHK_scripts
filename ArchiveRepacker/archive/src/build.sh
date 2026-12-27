#!/bin/sh
# Builds hashthread.bin (flat x64 machine code, entry point at offset 0) and prints its Base64 text.
set -e
x86_64-w64-mingw32-gcc -O2 -ffreestanding -fno-builtin -nostdlib -fno-stack-protector -mno-red-zone \
    -fcf-protection=none -fno-asynchronous-unwind-tables -c hashthread.c -o hashthread.o
x86_64-w64-mingw32-objcopy -O binary -j .text.entry hashthread.o hashthread.bin
base64 -w 0 hashthread.bin; echo
rm hashthread.o
