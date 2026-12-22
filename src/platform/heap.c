/* Deterministic, zero-initialized test heap. Some texture columns extend into
 * the next zone block header. Random pointer bytes there change the image.
 * Reserve the same unused range on each target, without replacing any mapping.
 * Blocks live until process exit. This is for the bounded headless test only. */
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <malloc.h>
#elif defined(__APPLE__)
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <mach/vm_statistics.h>
#include <malloc/malloc.h>
#elif !defined(__wasm__)
#include <sys/mman.h>
#include <malloc.h>
#endif

#if defined(__wasm__)
/* Linear memory starts at zero. The arena follows the static data and stack. */
#define BASE ((uintptr_t)1 << 26)
#define CAPACITY ((size_t)1 << 26)
#else
#define BASE ((uintptr_t)0x100000000000ull)
#define CAPACITY ((size_t)1 << 30)
#endif
#define HEADER 16
/* The reference renderer can read bytes from a neighbouring block's
 * zone links. Give the default 6 MiB zone its own slot at the address
 * recorded by the Clang control. stdio and the CRT make different
 * allocations before Z_Init on different systems. They use the space
 * at the top of the arena. After Z_Init the game allocations continue
 * immediately after the zone, including the WAD directory. */
#define ZONE_OFFSET ((size_t)0xfa050)
#define ZONE_BYTES ((size_t)6 << 20)
static unsigned char *arena;
static size_t used;
static size_t top = CAPACITY;
static int zone_taken;

static unsigned char *reserve(void)
{
#if defined(_WIN32)
    return VirtualAlloc((void *)BASE, CAPACITY, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
#elif defined(__APPLE__)
    mach_vm_address_t address = BASE;
    if (mach_vm_allocate(mach_task_self(), &address, CAPACITY, VM_FLAGS_FIXED) != KERN_SUCCESS)
        return NULL;
    return (unsigned char *)address;
#elif defined(__wasm__)
    size_t pages = (BASE + CAPACITY) >> 16, size = __builtin_wasm_memory_size(0);
    if (size > BASE >> 16 || __builtin_wasm_memory_grow(0, pages - size) != size)
        return NULL;
    return (unsigned char *)BASE;
#else
    /* A hint never replaces a mapping. Reject a different address below. */
    return mmap((void *)BASE, CAPACITY, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
#endif
}

void *malloc(size_t bytes)
{
    if (!arena) {
        arena = reserve();
        if ((uintptr_t)arena != BASE) {
            fputs("Cannot reserve the fixed test heap\n", stderr);
            _Exit(3);
        }
    }
    if (bytes > CAPACITY - HEADER) return NULL;
    size_t stride = (bytes + HEADER + 15) & ~(size_t)15;
    if (stride > top - used) return NULL;
    if (!zone_taken && bytes == ZONE_BYTES) {
        if (ZONE_OFFSET + bytes > top) return NULL;
        zone_taken = 1;
        used = ZONE_OFFSET - HEADER;
    }
    unsigned char *p;
    if (!zone_taken) {
        top -= stride;
        p = arena + top;
    } else {
        p = arena + used;
        used += stride;
    }
    *(size_t *)p = bytes;
    return p + HEADER;
}

void *calloc(size_t n, size_t bytes)
{
    if (bytes && n > SIZE_MAX / bytes) return NULL;
    return malloc(n * bytes);
}

void free(void *p) { (void)p; }

static size_t previous_size(void *p)
{
    if ((uintptr_t)p >= BASE + HEADER && (uintptr_t)p < BASE + CAPACITY)
        return *(size_t *)((unsigned char *)p - HEADER);
#if defined(_WIN32)
    return _msize(p);
#elif defined(__APPLE__)
    return malloc_size(p);
#elif defined(__wasm__)
    return 0;
#else
    return malloc_usable_size(p);
#endif
}

void *realloc(void *p, size_t n)
{
    if (!p) return malloc(n);
    size_t old = previous_size(p);
    void *q = malloc(n);
    if (q) memcpy(q, p, old < n ? old : n);
    return q;
}
