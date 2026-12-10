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

int main(int argc, char **argv)
{
    if (argc != 2) {
        fprintf(stderr, "usage: mkxsx DIR\n");
        return 2;
    }
    return xload(argv[1]) | xmem(argv[1]);
}
