/* Test harness (Linux x64): loads hashcore.bin into executable memory, hashes stdin in chunks of argv[1]
   bytes (0 = all at once) with every embedded algorithm (or only algorithm argv[2]) and prints the digests:
   BLAKE3, XXH3-64, XXH3-128, SHA3-256, SHA3-512. Used by compare_reference.py. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
typedef long long (__attribute__((ms_abi)) *entry_t)(int, void*, const void*, unsigned long long);
int main(int argc, char **argv) {
  FILE *f = fopen("hashcore.bin", "rb"); fseek(f, 0, SEEK_END); long n = ftell(f); fseek(f, 0, SEEK_SET);
  void *m = mmap(0, n, PROT_READ|PROT_WRITE|PROT_EXEC, MAP_PRIVATE|MAP_ANONYMOUS, -1, 0); fread(m, 1, n, f); fclose(f);
  entry_t e = (entry_t)m;
  long long ss = e(10, 0, 0, 0);
  /* read stdin data */
  size_t cap = 1<<20, len = 0; unsigned char *buf = malloc(cap); size_t r;
  while ((r = fread(buf + len, 1, cap - len, stdin)) > 0) { len += r; if (len == cap) buf = realloc(buf, cap *= 2); }
  size_t chunk = atoi(argv[1]); if (!chunk) chunk = len ? len : 1;
  unsigned char *st = malloc(ss + 64), out[64];
  int ops[5][3] = {{0,1,2},{3,4,5},{3,4,6},{7,8,9},{7,8,9}}; int outl[5] = {32,8,16,32,64}; unsigned long long ip[5] = {0,0,0,136,72};
  int a0 = argc > 2 ? atoi(argv[2]) : 0, a1 = argc > 2 ? a0 + 1 : 5;
  for (int a = a0; a < a1; a++) {
    e(ops[a][0], st, 0, ip[a]);
    for (size_t p = 0; p < len; p += chunk) e(ops[a][1], st, buf + p, len - p < chunk ? len - p : chunk);
    e(ops[a][2], st, out, 0);
    for (int i = 0; i < outl[a]; i++) printf("%02x", out[i]); printf(a < 4 ? " " : "\n");
  }
  fprintf(stderr, "state %lld\n", ss);
}
