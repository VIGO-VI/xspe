/* mkxsx.c - Xbox Series X|S executables of our own: PE32+ images that import the console's DLLs.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The fixtures of the xsx machine's tests (tests/sys/xsx): nothing in them
 * comes from a console, a game or Microsoft. Each is an x86-64 PE32+ image
 * ([PECOFF]) with its ImageBase at 140000000h, above the 4 GiB the loader
 * maps, so the loader must rebase it with its base relocations:
 *
 *   rva     file    what
 *   0x0000  0x0000  the MS-DOS header (e_lfanew 40h), "PE\0\0", the COFF header, the PE32+
 *                   optional header, three section headers
 *   0x1000  0x1000  .text: the code, the entry at its start
 *   0x2000  0x2000  .idata: the import descriptors, the lookup tables, the IAT, the names
 *   0x3000  0x3000  .data: a 64-bit pointer to .text (a DIR64 relocation), scratch
 *   0x4000  0x4000  .reloc: one block of base relocations
 *
 * The code follows Microsoft's x64 convention ([MSX64ABI]): arguments in
 * RCX, RDX, R8, R9, 32 bytes of home space, RSP + 8 a multiple of 16 at a
 * call. Each check that fails returns its own code from the entry (the
 * program's exit code); every check passed returns 42.
 *
 *   xload.exe: XGameRuntimeInitialize() is S_OK; XMemAlloc(64, 0) is not NULL and its memory is zero;
 *              XMemFree of it; an unknown export of xgameruntime.dll returns 0; xaudio2_9.dll's
 *              ordinal 4 (a stub) returns 0; the .data pointer equals the rebased .text.
 *   xmem.exe:  XMemSetAllocationHooks(f, NULL) is E_INVALIDARG; XMemGetAllocationHooks(&a, &f) is
 *              S_OK; a(32, 0) (the default allocator, called through its pointer) is not NULL; the
 *              block freed with f and a(32, 0) again gives the same block (first fit); XMemGetAll-
 *              ocationHooks(NULL, &f) is E_POINTER.
 *   xvirt.exe: XMemGetPageSize's sizes; XMemVirtualAlloc reserves 30000h bytes of 64 KiB pages,
 *              64 KiB aligned, which XMemVirtualQuery says are reserved; two physical pages
 *              allocated and mapped there; the first one mapped again at the third granule
 *              (XMemMapPhysicalPagesScatter) shows the first's write; a mapped page is not freed;
 *              the working set counts the two pages; unmapped, the granule reads zero; the pages
 *              freed; a commit of the second granule (MEM_COMMIT, XMemFlags 3); the reservation
 *              released (MEM_FREE); XMemTransferMemory lowers the title's limit by 2 MiB;
 *              no tools memory; the default allocator's large and small blocks.
 *
 * usage: mkxsx DIR
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define IMAGE_SIZE 0x5000
static uint8_t img[IMAGE_SIZE];
static uint32_t pc;                 /* the next code byte's rva */

static void w16(uint32_t at, uint16_t v) { img[at] = v; img[at + 1] = v >> 8; }
static void w32(uint32_t at, uint32_t v) { w16(at, v); w16(at + 2, v >> 16); }
static void w64(uint32_t at, uint64_t v) { w32(at, (uint32_t)v); w32(at + 4, (uint32_t)(v >> 32)); }
static void put(const char *bytes, int n) { memcpy(img + pc, bytes, n); pc += n; }
static void b1(uint8_t v) { img[pc++] = v; }
static void d32(uint32_t v) { w32(pc, v); pc += 4; }

/* call [rip + slot] */
static void call_slot(uint32_t slot) { b1(0xFF); b1(0x15); d32(slot - (pc + 4)); }
/* the failure block: mov eax, code; add rsp, 40; ret (10 bytes) */
static void fail(uint32_t code) { b1(0xB8); d32(code); put("\x48\x83\xC4\x28\xC3", 5); }
/* jcc over the failure block: return CODE unless the condition (the opcode JCC, short form) holds */
static void unless(uint8_t jcc, uint32_t code) { b1(jcc); b1(10); fail(code); }

#define JZ 0x74
#define JNZ 0x75

/* registers by number; the helpers below emit 64-bit forms */
enum { RAX, RCX, RDX, RBX, RSP, RBP, RSI, RDI, R8, R9 };
static void rex(int r, int b) { b1(0x48 | (r >= 8 ? 4 : 0) | (b >= 8 ? 1 : 0)); }
/* mov r, imm64 */
static void movi(int r, uint64_t v) { rex(0, r); b1(0xB8 + (r & 7)); w64(pc, v); pc += 8; }
/* lea r, [rip + rva] */
static void lea(int r, uint32_t rva) { rex(r, 0); b1(0x8D); b1(0x05 | (r & 7) << 3); d32(rva - (pc + 4)); }
/* mov r, [rip + rva] */
static void ld(int r, uint32_t rva) { rex(r, 0); b1(0x8B); b1(0x05 | (r & 7) << 3); d32(rva - (pc + 4)); }
/* mov [rip + rva], r */
static void st(uint32_t rva, int r) { rex(r, 0); b1(0x89); b1(0x05 | (r & 7) << 3); d32(rva - (pc + 4)); }
/* mov dst, src */
static void mov(int dst, int src) { rex(src, dst); b1(0x89); b1(0xC0 | (src & 7) << 3 | (dst & 7)); }
/* add r, imm32 */
static void addi(int r, uint32_t v) { rex(0, r); b1(0x81); b1(0xC0 | (r & 7)); d32(v); }
/* cmp rax, imm32 (sign-extended) */
static void cmpi(uint32_t v) { b1(0x48); b1(0x3D); d32(v); }
/* cmp rax, r */
static void cmpr(int r) { rex(r, 0); b1(0x39); b1(0xC0 | (r & 7) << 3); }
/* cmp rax, [rip + rva] */
static void cmpm(uint32_t rva) { b1(0x48); b1(0x3B); b1(0x05); d32(rva - (pc + 4)); }
/* mov rax, [rax + disp32] */
static void ldx(uint32_t disp) { b1(0x48); b1(0x8B); b1(0x80); d32(disp); }
/* mov eax, [rax + disp32] (zero-extended) */
static void ldx32(uint32_t disp) { b1(0x8B); b1(0x80); d32(disp); }
/* mov qword [rax], rcx */
static void stx(void) { put("\x48\x89\x08", 3); }
/* mov qword [rsp + 32], imm32: the 5th argument */
static void arg5(uint32_t v) { put("\x48\xC7\x44\x24\x20", 5); d32(v); }
/* movzx eax, al */
static void bool_eax(void) { put("\x0F\xB6\xC0", 3); }
/* return CODE unless rax equals V (imm32, sign-extended) */
static void want(uint32_t v, uint32_t code) { cmpi(v); unless(JZ, code); }
/* call the import slot with up to four integer arguments */
static void call4(uint32_t slot, uint64_t a, uint64_t b, uint64_t c, uint64_t d)
{
    movi(RCX, a); movi(RDX, b); movi(R8, c); movi(R9, d); call_slot(slot);
}

/* the imports: (dll, name or NULL, ordinal) */
struct imp { const char *dll; const char *name; int ordinal; uint32_t slot; };

static void headers(void)
{
    memset(img, 0, sizeof img);
    img[0] = 'M'; img[1] = 'Z';
    w32(0x3C, 0x40);
    memcpy(img + 0x40, "PE\0\0", 4);
    uint32_t c = 0x44;
    w16(c, 0x8664); w16(c + 2, 4); w16(c + 16, 240); w16(c + 18, 0x0022);
    uint32_t o = c + 20;
    w16(o, 0x20B);
    w32(o + 16, 0x1000);                       /* AddressOfEntryPoint */
    w32(o + 20, 0x1000);
    w64(o + 24, 0x140000000ull);               /* ImageBase */
    w32(o + 32, 0x1000); w32(o + 36, 0x1000);  /* SectionAlignment, FileAlignment */
    w16(o + 40, 10); w16(o + 48, 10);
    w32(o + 56, IMAGE_SIZE); w32(o + 60, 0x1000);
    w16(o + 68, 3);                            /* the console subsystem */
    w16(o + 70, 0x0160);                       /* high-entropy VA, dynamic base, NX compatible */
    w64(o + 72, 0x100000); w64(o + 80, 0x1000); w64(o + 88, 0x100000); w64(o + 96, 0x1000);
    w32(o + 108, 16);
    uint32_t s = o + 240;
    static const char *names[4] = { ".text", ".idata", ".data", ".reloc" };
    static const uint32_t flags[4] = { 0x60000020, 0xC0000040, 0xC0000040, 0x42000040 };
    for (int i = 0; i < 4; i++) {
        uint32_t h = s + 40 * i;
        memcpy(img + h, names[i], strlen(names[i]));
        w32(h + 8, 0x1000); w32(h + 12, 0x1000 * (i + 1)); w32(h + 16, 0x1000); w32(h + 20, 0x1000 * (i + 1));
        w32(h + 36, flags[i]);
    }
}

/* the import directory at 0x2000 for IMPS (grouped by dll, in order); sets each slot's rva */
static void imports(struct imp *imps, int n)
{
    uint32_t o = 0x44 + 20;
    int ndll = 0;
    for (int i = 0; i < n; i++)
        if (i == 0 || strcmp(imps[i].dll, imps[i - 1].dll) != 0) ndll++;
    uint32_t desc = 0x2000, lookup = 0x2000 + 20 * (ndll + 1), iat = lookup + 8 * (n + ndll),
             str = iat + 8 * (n + ndll);
    w32(o + 112 + 8 * 1, desc); w32(o + 112 + 8 * 1 + 4, 20 * (ndll + 1));
    w32(o + 112 + 8 * 12, iat); w32(o + 112 + 8 * 12 + 4, 8 * (n + ndll));
    for (int i = 0; i < n; i++) {
        if (i == 0 || strcmp(imps[i].dll, imps[i - 1].dll) != 0) {
            if (i > 0) { lookup += 8; iat += 8; }  /* the previous dll's terminating entries */
            w32(desc, lookup); w32(desc + 12, str); w32(desc + 16, iat);
            desc += 20;
            strcpy((char *)img + str, imps[i].dll);
            str += (uint32_t)strlen(imps[i].dll) + 2 & ~1u;
        }
        uint64_t e;
        if (imps[i].name) {
            e = str;
            w16(str, 0);
            strcpy((char *)img + str + 2, imps[i].name);
            str += (uint32_t)strlen(imps[i].name) + 4 & ~1u;
        } else {
            e = (1ull << 63) | (uint64_t)imps[i].ordinal;
        }
        w64(lookup, e); w64(iat, e);
        imps[i].slot = iat;
        lookup += 8; iat += 8;
    }
}

/* the .data pointer to .text, and its DIR64 relocation */
static void relocs(void)
{
    uint32_t o = 0x44 + 20;
    w64(0x3000, 0x140001000ull);
    w32(0x4000, 0x3000); w32(0x4004, 12); w16(0x4008, (10 << 12) | 0); w16(0x400A, 0);
    w32(o + 112 + 8 * 5, 0x4000); w32(o + 112 + 8 * 5 + 4, 12);
}

/* the end: lea rax, [rip + .text]; cmp rax, [rip + 0x3000]; unless equal 99; eax 42 */
static void finish(void)
{
    b1(0x48); b1(0x8D); b1(0x05); d32(0x1000 - (pc + 4));
    b1(0x48); b1(0x3B); b1(0x05); d32(0x3000 - (pc + 4));
    unless(JZ, 99);
    b1(0xB8); d32(42);
    put("\x48\x83\xC4\x28\xC3", 5);
}

static int save(const char *dir, const char *name)
{
    char path[4096];
    snprintf(path, sizeof path, "%s/%s", dir, name);
    FILE *f = fopen(path, "wb");
    if (!f || fwrite(img, 1, sizeof img, f) != sizeof img || fclose(f) != 0) {
        fprintf(stderr, "mkxsx: cannot write %s\n", path);
        return 1;
    }
    return 0;
}

static int xload(const char *dir)
{
    struct imp imps[] = {
        { "xgameruntime.dll", "XGameRuntimeInitialize", 0, 0 },
        { "xgameruntime.dll", "XMemAlloc", 0, 0 },
        { "xgameruntime.dll", "XMemFree", 0, 0 },
        { "xgameruntime.dll", "XNoSuchExportForTheTest", 0, 0 },
        { "xaudio2_9.dll", NULL, 4, 0 },
    };
    headers();
    imports(imps, 5);
    relocs();
    pc = 0x1000;
    put("\x48\x83\xEC\x28", 4);                       /* sub rsp, 40 */
    call_slot(imps[0].slot);
    put("\x85\xC0", 2); unless(JZ, 1);                /* S_OK */
    b1(0xB9); d32(64); put("\x31\xD2", 2);            /* ecx 64, edx 0 */
    call_slot(imps[1].slot);
    put("\x48\x85\xC0", 3); unless(JNZ, 2);           /* not NULL */
    put("\x48\x89\x44\x24\x20", 5);                   /* mov [rsp + 32], rax */
    put("\x48\x83\x38\x00", 4); unless(JZ, 3);        /* its first qword is 0 */
    put("\x48\x83\x78\x38\x00", 5); unless(JZ, 4);    /* its last qword is 0 */
    put("\x48\x8B\x4C\x24\x20\x31\xD2", 7);           /* rcx the block, edx 0 */
    call_slot(imps[2].slot);
    b1(0xB8); d32(0x77);                              /* eax 77h: the unknown import must clear it */
    call_slot(imps[3].slot);
    put("\x48\x85\xC0", 3); unless(JZ, 5);
    b1(0xB8); d32(0x77);
    call_slot(imps[4].slot);                          /* the stub by ordinal: 0 */
    put("\x48\x85\xC0", 3); unless(JZ, 6);
    finish();
    return save(dir, "xload.exe");
}

static int xmem(const char *dir)
{
    struct imp imps[] = {
        { "xgameruntime.dll", "XMemSetAllocationHooks", 0, 0 },
        { "xgameruntime.dll", "XMemGetAllocationHooks", 0, 0 },
    };
    headers();
    imports(imps, 2);
    relocs();
    pc = 0x1000;
    put("\x48\x83\xEC\x28", 4);
    /* XMemSetAllocationHooks(&scratch, NULL): E_INVALIDARG */
    b1(0x48); b1(0x8D); b1(0x0D); d32(0x3100 - (pc + 4));  /* lea rcx, [rip + 0x3100] */
    put("\x31\xD2", 2);
    call_slot(imps[0].slot);
    b1(0x3D); d32(0x80070057); unless(JZ, 1);              /* cmp eax, E_INVALIDARG */
    /* XMemGetAllocationHooks(0x3100, 0x3108): S_OK */
    b1(0x48); b1(0x8D); b1(0x0D); d32(0x3100 - (pc + 4));
    b1(0x48); b1(0x8D); b1(0x15); d32(0x3108 - (pc + 4));  /* lea rdx, [rip + 0x3108] */
    call_slot(imps[1].slot);
    put("\x85\xC0", 2); unless(JZ, 2);
    /* a(32, 0) */
    b1(0xB9); d32(32); put("\x31\xD2", 2);
    call_slot(0x3100);
    put("\x48\x85\xC0", 3); unless(JNZ, 3);
    b1(0x48); b1(0x89); b1(0x05); d32(0x3110 - (pc + 4));  /* mov [rip + 0x3110], rax */
    /* f(block, 0) */
    put("\x48\x89\xC1\x31\xD2", 5);                        /* mov rcx, rax; edx 0 */
    call_slot(0x3108);
    /* a(32, 0) again: the same block */
    b1(0xB9); d32(32); put("\x31\xD2", 2);
    call_slot(0x3100);
    b1(0x48); b1(0x3B); b1(0x05); d32(0x3110 - (pc + 4));  /* cmp rax, [rip + 0x3110] */
    unless(JZ, 4);
    /* XMemGetAllocationHooks(NULL, 0x3108): E_POINTER */
    put("\x31\xC9", 2);
    b1(0x48); b1(0x8D); b1(0x15); d32(0x3108 - (pc + 4));
    call_slot(imps[1].slot);
    b1(0x3D); d32(0x80004003); unless(JZ, 5);
    finish();
    return save(dir, "xmem.exe");
}

static int xvirt(const char *dir)
{
    struct imp imps[] = {
        { "xgameruntime.dll", "XMemGetPageSize", 0, 0 },
        { "xgameruntime.dll", "XMemVirtualQuery", 0, 0 },
        { "xgameruntime.dll", "XMemAllocatePhysicalPages", 0, 0 },
        { "xgameruntime.dll", "XMemMapPhysicalPages", 0, 0 },
        { "xgameruntime.dll", "XMemMapPhysicalPagesScatter", 0, 0 },
        { "xgameruntime.dll", "XMemFreePhysicalPages", 0, 0 },
        { "xgameruntime.dll", "XMemGetWorkingSetStatistics", 0, 0 },
        { "xgameruntime.dll", "XMemUnmapPhysicalPages", 0, 0 },
        { "xgameruntime.dll", "XMemVirtualFree", 0, 0 },
        { "xgameruntime.dll", "XMemTransferMemory", 0, 0 },
        { "xgameruntime.dll", "XMemIsToolsMemAvailable", 0, 0 },
        { "xgameruntime.dll", "XMemAllocDefault", 0, 0 },
        { "xgameruntime.dll", "XMemFreeDefault", 0, 0 },
        { "xmem.dll", "XMemVirtualAlloc", 0, 0 },
    };
    enum { PAGESIZE, QUERY, ALLOCPP, MAPPP, SCATTER, FREEPP, WSSTATS, UNMAPPP, VFREE, TRANSFER, TOOLS,
           ALLOCDEF, FREEDEF, VALLOC };
    /* .data: P the reservation, N the page count, PAGES two page numbers, ADDRS one address, Q a
       query's XMEM_MEMORY_BASIC_INFORMATION, WS the working set statistics, B1 B2 two heap blocks */
    const uint32_t P = 0x3100, N = 0x3120, PAGES = 0x3130, ADDRS = 0x3140, Q = 0x3200, WS = 0x3300,
                   B1 = 0x3400, B2 = 0x3408;
    headers();
    imports(imps, 14);
    relocs();
    pc = 0x1000;
    put("\x48\x83\xEC\x28", 4);
    /* the page sizes of the XMem flags */
    call4(imps[PAGESIZE].slot, 0x20000000, 0, 0, 0); want(0x10000, 1);
    call4(imps[PAGESIZE].slot, 0x40000000, 0, 0, 0); want(0x400000, 2);
    /* P = XMemVirtualAlloc(NULL, 30000h, MEM_RESERVE | the 64 KiB pages, 0, PAGE_READWRITE) */
    arg5(4); call4(imps[VALLOC].slot, 0, 0x30000, 0x20402000, 0);
    put("\x48\x85\xC0", 3); unless(JNZ, 3);
    st(P, RAX);
    put("\xA9\xFF\xFF\x00\x00", 5); unless(JZ, 4);          /* test eax, FFFFh */
    /* XMemVirtualQuery(NULL, P, Q): reserved, 30000h bytes, from P */
    movi(RCX, 0); ld(RDX, P); lea(R8, Q); call_slot(imps[QUERY].slot); want(1, 5);
    lea(RAX, Q); ldx32(0x20); want(0x2000, 6);
    lea(RAX, Q); ldx(0x18); want(0x30000, 7);
    lea(RAX, Q); ldx(0x08); cmpm(P); unless(JZ, 8);
    /* two physical pages */
    movi(RAX, 2); st(N, RAX);
    movi(RCX, 0); lea(RDX, N); lea(R8, PAGES); call_slot(imps[ALLOCPP].slot); want(1, 9);
    ld(RAX, PAGES); put("\x48\x85\xC0", 3); unless(JNZ, 10);
    /* mapped at P: XMemMapPhysicalPages(P, 2, PAGES) is P */
    ld(RCX, P); movi(RDX, 2); lea(R8, PAGES); call_slot(imps[MAPPP].slot); cmpm(P); unless(JZ, 11);
    /* a write through P; the first page mapped again at P + 20000h (scatter); the write shows there */
    ld(RAX, P); movi(RCX, 0x1234); stx();
    ld(RAX, P); addi(RAX, 0x20000); st(ADDRS, RAX);
    lea(RCX, ADDRS); movi(RDX, 1); lea(R8, PAGES); call_slot(imps[SCATTER].slot); want(1, 12);
    ld(RAX, P); ldx(0x20000); want(0x1234, 13);
    /* a mapped page is not freed */
    movi(RCX, 2); lea(RDX, PAGES); call_slot(imps[FREEPP].slot); want(0, 14);
    /* the working set: two physical pages */
    movi(RCX, 0); lea(RDX, WS); call_slot(imps[WSSTATS].slot); want(1, 15);
    lea(RAX, WS); ldx32(0x24); want(2, 16);
    /* every mapping unmapped: P's bytes are its own again, zero (nothing copied) */
    ld(RCX, P); movi(RDX, 3); call_slot(imps[UNMAPPP].slot); want(1, 17);
    ld(RAX, P); ldx(0); want(0, 18);
    movi(RCX, 2); lea(RDX, PAGES); call_slot(imps[FREEPP].slot); want(1, 19);
    /* a commit of the second granule */
    ld(RCX, P); addi(RCX, 0x10000); movi(RDX, 0x10000); movi(R8, 0x1000); movi(R9, 0); arg5(4);
    call_slot(imps[VALLOC].slot);
    ld(RCX, P); addi(RCX, 0x10000); cmpr(RCX); unless(JZ, 20);
    movi(RCX, 0); ld(RDX, P); addi(RDX, 0x10000); lea(R8, Q); call_slot(imps[QUERY].slot);
    lea(RAX, Q); ldx32(0x20); want(0x1000, 21);
    lea(RAX, Q); ldx(0x30); want(3, 22);
    /* released: free */
    ld(RCX, P); movi(RDX, 0); movi(R8, 0x8000); call_slot(imps[VFREE].slot); bool_eax(); want(1, 23);
    movi(RCX, 0); ld(RDX, P); lea(R8, Q); call_slot(imps[QUERY].slot);
    lea(RAX, Q); ldx32(0x20); want(0x10000, 24);
    /* 1 byte transferred is 2 MiB less of the title's limit */
    call4(imps[TRANSFER].slot, 0, 1, 0, 0); want(1, 25);
    movi(RCX, 0); lea(RDX, WS); call_slot(imps[WSSTATS].slot);
    lea(RAX, WS); ldx(0); movi(RCX, 0x280000000ull + 0xE0000000ull - 0x200000); cmpr(RCX); unless(JZ, 26);
    call4(imps[TOOLS].slot, 0, 0, 0, 0); want(0, 27);
    /* the default allocator: a large block and a small one, zeroed, freed */
    call4(imps[ALLOCDEF].slot, 5000, 0, 0, 0); put("\x48\x85\xC0", 3); unless(JNZ, 28); st(B1, RAX);
    ldx(4992); want(0, 29);
    call4(imps[ALLOCDEF].slot, 16, 0, 0, 0); put("\x48\x85\xC0", 3); unless(JNZ, 30); st(B2, RAX);
    ld(RCX, B1); movi(RDX, 0); call_slot(imps[FREEDEF].slot);
    ld(RCX, B2); movi(RDX, 0); call_slot(imps[FREEDEF].slot);
    finish();
    return save(dir, "xvirt.exe");
}

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: mkxsx DIR\n");
        return 2;
    }
    return xload(argv[1]) | xmem(argv[1]) | xvirt(argv[1]);
}
