#!/bin/sh
# Builds hashcore.bin (flat x64 machine code, entry point at offset 0) and its Base64 text.
set -e
gcc -O3 -funroll-loops -fPIE -fvisibility=hidden -ffreestanding -fno-builtin -nostdlib -fno-stack-protector \
    -mno-red-zone -fcf-protection=none -fno-asynchronous-unwind-tables -fno-plt -fno-tree-loop-distribute-patterns \
    -c hashcore.c -o hashcore.o
ld -T flat.ld --oformat binary -o hashcore.bin hashcore.o
base64 -w 120 hashcore.bin > hashcore.b64
# Test against the reference libraries (pip install blake3 xxhash):
#   gcc -O1 test_harness.c -o test && python3 compare_reference.py
