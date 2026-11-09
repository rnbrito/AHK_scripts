/* Hash engines for ChecksumSidecars: BLAKE3, XXH3-64, XXH3-128 (seed 0, default secret) and
   SHA3-256/512, written from the published specifications. Compiled into one block of
   position-independent x64 machine code whose entry point (Windows x64 ABI) is at offset 0:
     long long entry(int op, void *state, void *data, unsigned long long len)
   ops: 0 blake3 init, 1 blake3 update, 2 blake3 final (32 bytes to data)
        3 xxh3 init,   4 xxh3 update,   5 xxh3-64 final (8 bytes, big-endian), 6 xxh3-128 final (16 bytes, big-endian)
        7 sha3 init (len = rate in bytes: 136 for SHA3-256, 72 for SHA3-512), 8 sha3 update, 9 sha3 final
        10 returns the state size in bytes */
typedef unsigned char u8;
typedef unsigned int u32;
typedef unsigned long long u64;
typedef unsigned long long usize;

static void copy_bytes(u8 *dst, const u8 *src, usize n) { while (n--) *dst++ = *src++; }
static u32 rd32(const u8 *p) { return (u32)p[0] | ((u32)p[1] << 8) | ((u32)p[2] << 16) | ((u32)p[3] << 24); }
static u64 rd64(const u8 *p) { return (u64)rd32(p) | ((u64)rd32(p + 4) << 32); }

/* ------------------------------------------------------------------ BLAKE3 */
#define B3_CHUNK_START 1u
#define B3_CHUNK_END 2u
#define B3_PARENT 4u
#define B3_ROOT 8u
static const u32 b3_iv[8] = {0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A, 0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19};
static const u8 b3_perm[16] = {2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8};

static u32 rotr32(u32 x, int n) { return (x >> n) | (x << (32 - n)); }
static void b3_g(u32 *s, int a, int b, int c, int d, u32 mx, u32 my) {
    s[a] = s[a] + s[b] + mx; s[d] = rotr32(s[d] ^ s[a], 16);
    s[c] = s[c] + s[d];      s[b] = rotr32(s[b] ^ s[c], 12);
    s[a] = s[a] + s[b] + my; s[d] = rotr32(s[d] ^ s[a], 8);
    s[c] = s[c] + s[d];      s[b] = rotr32(s[b] ^ s[c], 7);
}
static void b3_compress(const u32 cv[8], const u32 block[16], u64 counter, u32 block_len, u32 flags, u32 out[16]) {
    u32 s[16], m[16], t[16];
    int i, r;
    for (i = 0; i < 8; i++) s[i] = cv[i];
    for (i = 0; i < 4; i++) s[8 + i] = b3_iv[i];
    s[12] = (u32)counter; s[13] = (u32)(counter >> 32); s[14] = block_len; s[15] = flags;
    for (i = 0; i < 16; i++) m[i] = block[i];
    for (r = 0; r < 7; r++) {
        b3_g(s, 0, 4, 8, 12, m[0], m[1]);  b3_g(s, 1, 5, 9, 13, m[2], m[3]);
        b3_g(s, 2, 6, 10, 14, m[4], m[5]); b3_g(s, 3, 7, 11, 15, m[6], m[7]);
        b3_g(s, 0, 5, 10, 15, m[8], m[9]); b3_g(s, 1, 6, 11, 12, m[10], m[11]);
        b3_g(s, 2, 7, 8, 13, m[12], m[13]); b3_g(s, 3, 4, 9, 14, m[14], m[15]);
        if (r < 6) { for (i = 0; i < 16; i++) t[i] = m[b3_perm[i]]; for (i = 0; i < 16; i++) m[i] = t[i]; }
    }
    for (i = 0; i < 8; i++) { out[i] = s[i] ^ s[i + 8]; out[i + 8] = s[i + 8] ^ cv[i]; }
}
static void b3_words(const u8 *bytes, u32 words[16]) { for (int i = 0; i < 16; i++) words[i] = rd32(bytes + 4 * i); }

typedef struct {
    u32 chunk_cv[8];
    u64 chunk_counter;
    u8 block[64];
    u32 block_len;
    u32 blocks_compressed;
    u32 stack_len;
    u32 stack[54][8];
} b3_state;

static void b3_chunk_reset(b3_state *h, u64 counter) {
    for (int i = 0; i < 8; i++) h->chunk_cv[i] = b3_iv[i];
    h->chunk_counter = counter; h->block_len = 0; h->blocks_compressed = 0;
    for (int i = 0; i < 64; i++) h->block[i] = 0;
}
static u32 b3_start_flag(const b3_state *h) { return h->blocks_compressed == 0 ? B3_CHUNK_START : 0; }
static void b3_parent_cv(const u32 left[8], const u32 right[8], u32 out_cv[8]) {
    u32 block[16], out[16];
    for (int i = 0; i < 8; i++) { block[i] = left[i]; block[8 + i] = right[i]; }
    b3_compress(b3_iv, block, 0, 64, B3_PARENT, out);
    for (int i = 0; i < 8; i++) out_cv[i] = out[i];
}
static void b3_add_chunk_cv(b3_state *h, u32 cv[8], u64 total_chunks) {
    while ((total_chunks & 1) == 0) {
        h->stack_len--;
        b3_parent_cv(h->stack[h->stack_len], cv, cv);
        total_chunks >>= 1;
    }
    for (int i = 0; i < 8; i++) h->stack[h->stack_len][i] = cv[i];
    h->stack_len++;
}
static void b3_init(b3_state *h) { h->stack_len = 0; b3_chunk_reset(h, 0); }
static void b3_update(b3_state *h, const u8 *in, usize len) {
    u32 words[16], out[16];
    while (len) {
        if (h->blocks_compressed * 64 + h->block_len == 1024) {   /* chunk complete and more input follows */
            b3_words(h->block, words);
            b3_compress(h->chunk_cv, words, h->chunk_counter, 64, b3_start_flag(h) | B3_CHUNK_END, out);
            u64 total_chunks = h->chunk_counter + 1;
            b3_add_chunk_cv(h, out, total_chunks);
            b3_chunk_reset(h, total_chunks);
        }
        if (h->block_len == 64) {   /* block complete and more input follows */
            b3_words(h->block, words);
            b3_compress(h->chunk_cv, words, h->chunk_counter, 64, b3_start_flag(h), out);
            for (int i = 0; i < 8; i++) h->chunk_cv[i] = out[i];
            h->blocks_compressed++; h->block_len = 0;
            for (int i = 0; i < 64; i++) h->block[i] = 0;
        }
        usize take = 64 - h->block_len;
        if (take > len) take = len;
        copy_bytes(h->block + h->block_len, in, take);
        h->block_len += (u32)take; in += take; len -= take;
    }
}
static void b3_final(b3_state *h, u8 *digest) {
    u32 cv[8], block[16], out[16];
    u32 flags = b3_start_flag(h) | B3_CHUNK_END, block_len = h->block_len;
    u64 counter = h->chunk_counter;
    for (int i = 0; i < 8; i++) cv[i] = h->chunk_cv[i];
    b3_words(h->block, block);
    for (int remaining = (int)h->stack_len; remaining > 0; remaining--) {   /* merge the stack into the root */
        b3_compress(cv, block, counter, block_len, flags, out);
        for (int i = 0; i < 8; i++) { block[i] = h->stack[remaining - 1][i]; block[8 + i] = out[i]; cv[i] = b3_iv[i]; }
        counter = 0; block_len = 64; flags = B3_PARENT;
    }
    b3_compress(cv, block, counter, block_len, flags | B3_ROOT, out);
    for (int i = 0; i < 8; i++) {
        digest[4 * i] = (u8)out[i]; digest[4 * i + 1] = (u8)(out[i] >> 8);
        digest[4 * i + 2] = (u8)(out[i] >> 16); digest[4 * i + 3] = (u8)(out[i] >> 24);
    }
}

/* ------------------------------------------------------------------ XXH3 (seed 0, default secret) */
#define P32_1 0x9E3779B1ULL
#define P32_2 0x85EBCA77ULL
#define P32_3 0xC2B2AE3DULL
#define P64_1 0x9E3779B185EBCA87ULL
#define P64_2 0xC2B2AE3D27D4EB4FULL
#define P64_3 0x165667B19E3779F9ULL
#define P64_4 0x85EBCA77C2B2AE63ULL
#define P64_5 0x27D4EB2F165667C5ULL
#define PMX1 0x165667919E3779F9ULL
#define PMX2 0x9FB21C651E98DF25ULL
#define X3_BLOCK 1024
static const u8 x3_secret[192] = {
    0xb8, 0xfe, 0x6c, 0x39, 0x23, 0xa4, 0x4b, 0xbe, 0x7c, 0x01, 0x81, 0x2c, 0xf7, 0x21, 0xad, 0x1c,
    0xde, 0xd4, 0x6d, 0xe9, 0x83, 0x90, 0x97, 0xdb, 0x72, 0x40, 0xa4, 0xa4, 0xb7, 0xb3, 0x67, 0x1f,
    0xcb, 0x79, 0xe6, 0x4e, 0xcc, 0xc0, 0xe5, 0x78, 0x82, 0x5a, 0xd0, 0x7d, 0xcc, 0xff, 0x72, 0x21,
    0xb8, 0x08, 0x46, 0x74, 0xf7, 0x43, 0x24, 0x8e, 0xe0, 0x35, 0x90, 0xe6, 0x81, 0x3a, 0x26, 0x4c,
    0x3c, 0x28, 0x52, 0xbb, 0x91, 0xc3, 0x00, 0xcb, 0x88, 0xd0, 0x65, 0x8b, 0x1b, 0x53, 0x2e, 0xa3,
    0x71, 0x64, 0x48, 0x97, 0xa2, 0x0d, 0xf9, 0x4e, 0x38, 0x19, 0xef, 0x46, 0xa9, 0xde, 0xac, 0xd8,
    0xa8, 0xfa, 0x76, 0x3f, 0xe3, 0x9c, 0x34, 0x3f, 0xf9, 0xdc, 0xbb, 0xc7, 0xc7, 0x0b, 0x4f, 0x1d,
    0x8a, 0x51, 0xe0, 0x4b, 0xcd, 0xb4, 0x59, 0x31, 0xc8, 0x9f, 0x7e, 0xc9, 0xd9, 0x78, 0x73, 0x64,
    0xea, 0xc5, 0xac, 0x83, 0x34, 0xd3, 0xeb, 0xc3, 0xc5, 0x81, 0xa0, 0xff, 0xfa, 0x13, 0x63, 0xeb,
    0x17, 0x0d, 0xdd, 0x51, 0xb7, 0xf0, 0xda, 0x49, 0xd3, 0x16, 0x55, 0x26, 0x29, 0xd4, 0x68, 0x9e,
    0x2b, 0x16, 0xbe, 0x58, 0x7d, 0x47, 0xa1, 0xfc, 0x8f, 0xf8, 0xb8, 0xd1, 0x7a, 0xd0, 0x31, 0xce,
    0x45, 0xcb, 0x3a, 0x8f, 0x95, 0x16, 0x04, 0x28, 0xaf, 0xd7, 0xfb, 0xca, 0xbb, 0x4b, 0x40, 0x7e,
};

typedef struct {
    u64 acc[8];
    u64 total;
    u32 buf_len;
    u32 blocks_done;
    u8 prev_tail[64];   /* last 64 bytes of the previous block (the final stripe may overlap it) */
    u8 buf[X3_BLOCK];
} x3_state;

typedef struct { u64 lo, hi; } u128s;
static u128s mul128(u64 a, u64 b) { unsigned __int128 r = (unsigned __int128)a * b; u128s o = {(u64)r, (u64)(r >> 64)}; return o; }
static u64 mul_fold(u64 a, u64 b) { u128s r = mul128(a, b); return r.lo ^ r.hi; }
static u64 rotl64(u64 x, int n) { return (x << n) | (x >> (64 - n)); }
static u32 rotl32(u32 x, int n) { return (x << n) | (x >> (32 - n)); }
static u32 bswap32(u32 x) { return (x >> 24) | ((x >> 8) & 0xFF00) | ((x << 8) & 0xFF0000) | (x << 24); }
static u64 bswap64(u64 x) { return ((u64)bswap32((u32)x) << 32) | bswap32((u32)(x >> 32)); }
static u64 x3_avalanche(u64 x) { x ^= x >> 37; x *= PMX1; x ^= x >> 32; return x; }
static u64 x64_avalanche(u64 x) { x ^= x >> 33; x *= P64_2; x ^= x >> 29; x *= P64_3; x ^= x >> 32; return x; }
static u64 x3_mix16(const u8 *data, const u8 *secret) { return mul_fold(rd64(data) ^ rd64(secret), rd64(data + 8) ^ rd64(secret + 8)); }

static void x3_short(const u8 *in, usize len, u64 out[3]) {
    const u8 *k = x3_secret;
    if (len == 0) {
        out[0] = x64_avalanche(rd64(k + 56) ^ rd64(k + 64));
        out[2] = x64_avalanche(rd64(k + 64) ^ rd64(k + 72));
        out[1] = x64_avalanche(rd64(k + 80) ^ rd64(k + 88));
        return;
    }
    if (len <= 3) {
        u32 combined = (u32)in[len - 1] | ((u32)len << 8) | ((u32)in[0] << 16) | ((u32)in[len >> 1] << 24);
        u64 low = (u64)(rd32(k) ^ rd32(k + 4)) ^ combined;
        u64 high = (u64)(rd32(k + 8) ^ rd32(k + 12)) ^ (u64)rotl32(bswap32(combined), 13);
        out[0] = out[2] = x64_avalanche(low); out[1] = x64_avalanche(high);
        return;
    }
    if (len <= 8) {
        u32 first = rd32(in), last = rd32(in + len - 4);
        u64 v = (rd64(k + 8) ^ rd64(k + 16)) ^ ((u64)last | ((u64)first << 32));
        v ^= rotl64(v, 49) ^ rotl64(v, 24);
        v *= PMX2; v ^= (v >> 35) + len; v *= PMX2; v ^= v >> 28;
        out[0] = v;
        u64 w = (rd64(k + 16) ^ rd64(k + 24)) ^ ((u64)first | ((u64)last << 32));
        u128s m = mul128(w, P64_1 + (len << 2));
        u64 h = m.hi + (m.lo << 1), l = m.lo ^ (h >> 3);
        l ^= l >> 35; l *= PMX2; l ^= l >> 28;
        out[1] = x3_avalanche(h); out[2] = l;
        return;
    }
    {   /* 9-16 */
        u64 first = rd64(in), last = rd64(in + len - 8);
        u64 low = (rd64(k + 24) ^ rd64(k + 32)) ^ first;
        u64 high = (rd64(k + 40) ^ rd64(k + 48)) ^ last;
        u128s m = mul128(low, high);
        out[0] = x3_avalanche(len + bswap64(low) + high + (m.lo ^ m.hi));
        u64 val1 = (rd64(k + 32) ^ rd64(k + 40)) ^ first ^ last;
        u64 val2 = (rd64(k + 48) ^ rd64(k + 56)) ^ last;
        u128s m1 = mul128(val1, P64_1);
        u64 l = m1.lo + ((u64)(len - 1) << 54);
        u64 h = m1.hi + val2 + (u64)(u32)val2 * (P32_2 - 1);
        l ^= bswap64(h);
        u128s m2 = mul128(l, P64_2);
        l = m2.lo; h = m2.hi + h * P64_2;
        out[2] = x3_avalanche(l); out[1] = x3_avalanche(h);
    }
}
/* out[0] = XXH3-64, out[1] = XXH3-128 high half, out[2] = XXH3-128 low half, for 0..240 bytes */
static void x3_upto240(const u8 *in, usize len, u64 out[3]) {
    const u8 *k = x3_secret;
    if (len <= 16) { x3_short(in, len, out); return; }
    u64 acc = len * P64_1, a0 = len * P64_1, a1 = 0;
    if (len <= 128) {
        int rounds = (int)((len - 1) >> 5) + 1;
        for (int i = rounds - 1; i >= 0; i--) {
            const u8 *d1 = in + i * 16, *d2 = in + len - i * 16 - 16;
            acc += x3_mix16(d1, k + i * 32);
            acc += x3_mix16(d2, k + i * 32 + 16);
            a0 += x3_mix16(d1, k + i * 32);
            a1 += x3_mix16(d2, k + i * 32 + 16);
            a0 ^= rd64(d2) + rd64(d2 + 8);
            a1 ^= rd64(d1) + rd64(d1 + 8);
        }
    } else {
        usize chunks = len >> 4;
        for (usize i = 0; i < 8; i++) acc += x3_mix16(in + i * 16, k + i * 16);
        acc = x3_avalanche(acc);
        for (usize i = 8; i < chunks; i++) acc += x3_mix16(in + i * 16, k + (i - 8) * 16 + 3);
        acc += x3_mix16(in + len - 16, k + 119);
        usize pairs = len >> 5;
        for (usize i = 0; i < 4; i++) {
            const u8 *d1 = in + i * 32, *d2 = in + i * 32 + 16;
            a0 += x3_mix16(d1, k + i * 32); a1 += x3_mix16(d2, k + i * 32 + 16);
            a0 ^= rd64(d2) + rd64(d2 + 8); a1 ^= rd64(d1) + rd64(d1 + 8);
        }
        a0 = x3_avalanche(a0); a1 = x3_avalanche(a1);
        for (usize i = 4; i < pairs; i++) {
            const u8 *d1 = in + i * 32, *d2 = in + i * 32 + 16;
            a0 += x3_mix16(d1, k + (i - 4) * 32 + 3); a1 += x3_mix16(d2, k + (i - 4) * 32 + 3 + 16);
            a0 ^= rd64(d2) + rd64(d2 + 8); a1 ^= rd64(d1) + rd64(d1 + 8);
        }
        const u8 *d1 = in + len - 16, *d2 = in + len - 32;
        a0 += x3_mix16(d1, k + 103); a1 += x3_mix16(d2, k + 103 + 16);
        a0 ^= rd64(d2) + rd64(d2 + 8); a1 ^= rd64(d1) + rd64(d1 + 8);
    }
    out[0] = x3_avalanche(acc);
    out[2] = x3_avalanche(a0 + a1);
    out[1] = (u64)0 - x3_avalanche(a0 * P64_1 + a1 * P64_4 + len * P64_2);
}

static void x3_accumulate(u64 acc[8], const u8 *stripe, const u8 *secret) {
    for (int i = 0; i < 8; i++) {
        u64 d = rd64(stripe + 8 * i), v = d ^ rd64(secret + 8 * i);
        acc[i ^ 1] += d;
        acc[i] += (v & 0xFFFFFFFFULL) * (v >> 32);
    }
}
static void x3_scramble(u64 acc[8]) {
    for (int i = 0; i < 8; i++) { u64 a = acc[i]; a ^= a >> 47; a ^= rd64(x3_secret + 128 + 8 * i); acc[i] = a * P32_1; }
}
static u64 x3_merge(const u64 acc[8], u64 start, const u8 *secret) {
    u64 r = start;
    for (int i = 0; i < 4; i++) r += mul_fold(acc[2 * i] ^ rd64(secret + 16 * i), acc[2 * i + 1] ^ rd64(secret + 16 * i + 8));
    return x3_avalanche(r);
}
static void x3_init(x3_state *s) {
    static const u64 init[8] = {P32_3, P64_1, P64_2, P64_3, P64_4, P32_2, P64_5, P32_1};
    for (int i = 0; i < 8; i++) s->acc[i] = init[i];
    s->total = 0; s->buf_len = 0; s->blocks_done = 0;
}
static void x3_update(x3_state *s, const u8 *in, usize len) {
    s->total += len;
    while (len) {
        if (s->buf_len == X3_BLOCK) {   /* full block and more input follows: process it */
            for (int n = 0; n < 16; n++) x3_accumulate(s->acc, s->buf + n * 64, x3_secret + n * 8);
            x3_scramble(s->acc);
            copy_bytes(s->prev_tail, s->buf + X3_BLOCK - 64, 64);
            s->buf_len = 0; s->blocks_done = 1;
        }
        usize take = X3_BLOCK - s->buf_len;
        if (take > len) take = len;
        copy_bytes(s->buf + s->buf_len, in, take);
        s->buf_len += (u32)take; in += take; len -= take;
    }
}
/* out[0] = XXH3-64, out[1] = XXH3-128 high, out[2] = XXH3-128 low */
static void x3_final(const x3_state *s, u64 out[3]) {
    if (s->total <= 240) { x3_upto240(s->buf, s->total, out); return; }
    u64 acc[8];
    u8 last[64];
    for (int i = 0; i < 8; i++) acc[i] = s->acc[i];
    usize len = s->buf_len, stripes = (len - 1) / 64;
    for (usize n = 0; n < stripes; n++) x3_accumulate(acc, s->buf + n * 64, x3_secret + n * 8);
    if (len >= 64) copy_bytes(last, s->buf + len - 64, 64);
    else { copy_bytes(last, s->prev_tail + len, 64 - len); copy_bytes(last + 64 - len, s->buf, len); }
    x3_accumulate(acc, last, x3_secret + 192 - 71);
    out[0] = x3_merge(acc, s->total * P64_1, x3_secret + 11);
    out[2] = out[0];
    out[1] = x3_merge(acc, ~(s->total * P64_2), x3_secret + 192 - 75);
}
static void put_be64(u8 *p, u64 v) { for (int i = 7; i >= 0; i--) { p[i] = (u8)v; v >>= 8; } }

/* ------------------------------------------------------------------ SHA3 (Keccak-f[1600]) */
typedef struct { u64 st[25]; u32 rate, pos; } sha3_state;
static const u64 keccak_rc[24] = {
    0x0000000000000001ULL, 0x0000000000008082ULL, 0x800000000000808aULL, 0x8000000080008000ULL,
    0x000000000000808bULL, 0x0000000080000001ULL, 0x8000000080008081ULL, 0x8000000000008009ULL,
    0x000000000000008aULL, 0x0000000000000088ULL, 0x0000000080008009ULL, 0x000000008000000aULL,
    0x000000008000808bULL, 0x800000000000008bULL, 0x8000000000008089ULL, 0x8000000000008003ULL,
    0x8000000000008002ULL, 0x8000000000000080ULL, 0x000000000000800aULL, 0x800000008000000aULL,
    0x8000000080008081ULL, 0x8000000000008080ULL, 0x0000000080000001ULL, 0x8000000080008008ULL};
static const u8 keccak_rotc[24] = {1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 2, 14, 27, 41, 56, 8, 25, 43, 62, 18, 39, 61, 20, 44};
static const u8 keccak_piln[24] = {10, 7, 11, 17, 18, 3, 5, 16, 8, 21, 24, 4, 15, 23, 19, 13, 12, 2, 20, 14, 22, 9, 6, 1};
static void keccakf(u64 st[25]) {
    u64 t, bc[5];
    for (int r = 0; r < 24; r++) {
        for (int i = 0; i < 5; i++) bc[i] = st[i] ^ st[i + 5] ^ st[i + 10] ^ st[i + 15] ^ st[i + 20];
        for (int i = 0; i < 5; i++) { t = bc[(i + 4) % 5] ^ rotl64(bc[(i + 1) % 5], 1); for (int j = 0; j < 25; j += 5) st[j + i] ^= t; }
        t = st[1];
        for (int i = 0; i < 24; i++) { int j = keccak_piln[i]; bc[0] = st[j]; st[j] = rotl64(t, keccak_rotc[i]); t = bc[0]; }
        for (int j = 0; j < 25; j += 5) {
            for (int i = 0; i < 5; i++) bc[i] = st[j + i];
            for (int i = 0; i < 5; i++) st[j + i] ^= (~bc[(i + 1) % 5]) & bc[(i + 2) % 5];
        }
        st[0] ^= keccak_rc[r];
    }
}
static void sha3_byte(sha3_state *s, u8 b) {
    s->st[s->pos >> 3] ^= (u64)b << (8 * (s->pos & 7));
    if (++s->pos == s->rate) { keccakf(s->st); s->pos = 0; }
}
static void sha3_update(sha3_state *s, const u8 *p, usize len) {
    while (len && s->pos) { sha3_byte(s, *p++); len--; }
    while (len >= s->rate) {   /* whole blocks, one lane at a time */
        for (u32 w = 0; w < s->rate / 8; w++) s->st[w] ^= rd64(p + 8 * w);
        keccakf(s->st); p += s->rate; len -= s->rate;
    }
    while (len) { sha3_byte(s, *p++); len--; }
}
static void sha3_final(sha3_state *s, u8 *out) {
    u32 outlen = (200 - s->rate) / 2;
    s->st[s->pos >> 3] ^= (u64)0x06 << (8 * (s->pos & 7));
    s->st[(s->rate - 1) >> 3] ^= (u64)0x80 << (8 * ((s->rate - 1) & 7));
    keccakf(s->st);
    for (u32 i = 0; i < outlen; i++) out[i] = (u8)(s->st[i >> 3] >> (8 * (i & 7)));
}

/* ------------------------------------------------------------------ entry point */
__attribute__((ms_abi, section(".text.entry"), used))
long long entry(int op, void *state, void *data, unsigned long long len) {
    u64 x3_out[3];
    switch (op) {
    case 0: b3_init((b3_state *)state); return 1;
    case 1: b3_update((b3_state *)state, (const u8 *)data, len); return 1;
    case 2: b3_final((b3_state *)state, (u8 *)data); return 1;
    case 3: x3_init((x3_state *)state); return 1;
    case 4: x3_update((x3_state *)state, (const u8 *)data, len); return 1;
    case 5: x3_final((x3_state *)state, x3_out); put_be64((u8 *)data, x3_out[0]); return 1;
    case 6: x3_final((x3_state *)state, x3_out); put_be64((u8 *)data, x3_out[1]); put_be64((u8 *)data + 8, x3_out[2]); return 1;
    case 7: { sha3_state *s = (sha3_state *)state; for (int i = 0; i < 25; i++) s->st[i] = 0; s->rate = (u32)len; s->pos = 0; return 1; }
    case 8: sha3_update((sha3_state *)state, (const u8 *)data, len); return 1;
    case 9: sha3_final((sha3_state *)state, (u8 *)data); return 1;
    case 10: {
        usize a = sizeof(b3_state), b = sizeof(x3_state), c = sizeof(sha3_state);
        usize m = a > b ? a : b;
        return (long long)(m > c ? m : c);
    }
    }
    return 0;
}
