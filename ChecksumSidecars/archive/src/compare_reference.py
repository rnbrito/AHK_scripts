"""Compares the embedded hash engines (via ./test) against reference Python libraries."""
import hashlib
import os
import subprocess

import blake3
import xxhash

SIZES = list(range(0, 300)) + [1040, 1060, 1087, 1088, 1089, 2111, 2112, 2113, 5000, 70001] + [0, 1, 3, 15, 16, 17, 63, 64, 65, 127, 128, 129, 135, 136, 137, 239, 240, 241, 255, 256, 257,
         511, 512, 1023, 1024, 1025, 2047, 2048, 2049, 3072, 4096, 8191, 8192, 100000, 1048576 + 13, 3 * 1048576 + 7]
CHUNKS = [0, 1, 13, 64, 1024, 65536]

bad = 0
for size in SIZES:
    data = os.urandom(size)
    ref = " ".join([blake3.blake3(data).hexdigest(), xxhash.xxh3_64(data).hexdigest(),
                    xxhash.xxh3_128(data).hexdigest(), hashlib.sha3_256(data).hexdigest(),
                    hashlib.sha3_512(data).hexdigest()])
    for chunk in CHUNKS:
        if chunk == 1 and size > 5000:
            continue
        out = subprocess.run(["./test", str(chunk)], input=data, capture_output=True, check=True).stdout.decode().strip()
        if out != ref:
            bad += 1
            print("MISMATCH", size, chunk)
print("cases with mismatch:", bad)
