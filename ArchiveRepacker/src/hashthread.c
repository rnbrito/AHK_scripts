/* Hash thread of ArchiveRepacker (parallel jobs of the scan): a Windows thread procedure that reads an open
   file to its end and feeds every block to one or more hashers. It never calls back into AutoHotkey, which is
   not safe on other threads; the script only polls the context. Position-independent x64 machine code with its
   entry point at offset 0, no imports: the functions it calls come in the context.
     DWORD WINAPI hash_thread(CTX *ctx)
   Offsets are used by fpHashThreadStart in the script: keep in step. */
typedef unsigned int u32;
typedef unsigned long long u64;

typedef struct {
    u64 kind;     /* +0   0 CRC-32 (RtlComputeCrc32), 1 CNG (BCryptHashData), 2 hashcore entry point */
    void *fn;     /* +8   that function */
    void *obj;    /* +16  CNG hash handle, or hashcore state */
    u64 op;       /* +24  hashcore update operation */
    u64 crc;      /* +32  running CRC-32 */
} HASHER;

typedef struct {
    void *file;            /* +0  handle opened for sequential reading */
    void *read_file;       /* +8  kernel32 ReadFile */
    void *last_error;      /* +16 kernel32 GetLastError */
    void *buf;             /* +24 */
    u64 buf_size;          /* +32 */
    volatile u64 done;     /* +40 bytes hashed so far */
    volatile u64 cancel;   /* +48 set by the script: stop at the next block */
    volatile u64 status;   /* +56 0 running, 1 finished, 2 read error, 3 hash error, 4 canceled */
    volatile u64 error;    /* +64 Windows error of a read error */
    u64 count;             /* +72 number of hashers */
    HASHER h[1];           /* +80 40 bytes each */
} CTX;

typedef int (*READFILE)(void *, void *, u32, u32 *, void *);
typedef u32 (*LASTERROR)(void);
typedef u32 (*CRC)(u32, const void *, int);
typedef u32 (*CNG)(void *, const void *, u32, u32);
typedef u64 (*CORE)(int, void *, const void *, u64);

__attribute__((section(".text.entry"))) u32 hash_thread(CTX *c) {
    for (;;) {
        u32 got = 0;
        u64 i;
        if (c->cancel) { c->status = 4; return 0; }
        if (!((READFILE)c->read_file)(c->file, c->buf, (u32)c->buf_size, &got, 0)) {
            c->error = ((LASTERROR)c->last_error)();
            c->status = 2;
            return 0;
        }
        if (!got) { c->status = 1; return 0; }
        for (i = 0; i < c->count; i++) {
            HASHER *h = &c->h[i];
            if (h->kind == 0)
                h->crc = ((CRC)h->fn)((u32)h->crc, c->buf, (int)got);
            else if (h->kind == 1) {
                if (((CNG)h->fn)(h->obj, c->buf, got, 0)) { c->status = 3; return 0; }
            } else
                ((CORE)h->fn)((int)h->op, h->obj, c->buf, got);
        }
        c->done += got;
    }
}
