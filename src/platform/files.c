/* SPDX-License-Identifier: GPL-2.0-or-later
 * Host filesystem bindings. All paths returned here use the C runtime's
 * path encoding. The games choose which inputs identify a save directory. */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include "i_system.h"

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <unistd.h>
#endif

extern void DoomMkdir(char *path, int mode);

int DoomDesktop(void) { return 1; }

static char *append(const char *prefix, const char *tail)
{
    size_t a = strlen(prefix), b = strlen(tail);
    char *s = malloc(a + b + 1);
    if (!s) I_Error("Out of memory allocating a path");
    memcpy(s, prefix, a);
    memcpy(s + a, tail, b + 1);
    return s;
}

static const char *profile(void)
{
    static char *root;
    if (!root) {
        const char *custom = getenv("AYNID_HOME");
        if (custom && *custom) {
            root = append(custom, "");
        } else {
#ifdef _WIN32
            const char *home = getenv("USERPROFILE");
#else
            const char *home = getenv("HOME");
#endif
            root = append(home && *home ? home : ".", "/.aynid");
        }
        DoomMkdir(root, 0700);
    }
    return root;
}

const char *DoomPreferencesPath(void)
{
    static char *path;
    if (!path) path = append(profile(), "/preferences.cfg");
    return path;
}

/* A temporary file lives in the target directory. Concurrent processes
 * have separate names and publication never crosses filesystems. */
char *DoomTempPath(const char *path)
{
    char suffix[40];
#ifdef _WIN32
    unsigned pid = GetCurrentProcessId();
#else
    unsigned pid = getpid();
#endif
    snprintf(suffix, sizeof suffix, ".%u.tmp", pid);
    return append(path, suffix);
}

int DoomReplaceFile(const char *temp, const char *path)
{
#ifdef _WIN32
    return MoveFileExA(temp, path, MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH) ? 0 : -1;
#else
    return rename(temp, path);
#endif
}

/* FNV-1a identifies ordered file contents independent of install path.
 * File lengths make the boundaries between successive inputs unambiguous. */
static uint64_t context = 0xcbf29ce484222325ULL;
static uint64_t update(uint64_t h, const unsigned char *p, size_t n)
{
    while (n--) h = (h ^ *p++) * 0x100000001b3ULL;
    return h;
}

static int fingerprint(FILE *f, long remaining, uint64_t *h)
{
    unsigned char buf[8192];
    while (remaining > 0) {
        size_t n = remaining < (long)sizeof buf ? (size_t)remaining : sizeof buf;
        if (fread(buf, 1, n, f) != n) return 0;
        *h = update(*h, buf, n);
        remaining -= (long)n;
    }
    return !ferror(f);
}

void DoomIncludeFile(const char *path)
{
    FILE *f = fopen(path, "rb");
    if (!f || fseek(f, 0, SEEK_END)) I_Error("Cannot measure %s", path);
    long length = ftell(f);
    uint64_t size = length;
    context = update(context, (const unsigned char *)&size, sizeof size);
    if (length < 0 || fseek(f, 0, SEEK_SET) || !fingerprint(f, length, &context))
        I_Error("Cannot read %s", path);
    fclose(f);
}

char *DoomSaveDirectory(const char *name)
{
    char suffix[32];
    snprintf(suffix, sizeof suffix, "/%08x%08x/", (unsigned)(context >> 32), (unsigned)context);
    char *parent = append(profile(), "/saves");
    DoomMkdir(parent, 0700);
    char *path = append(parent, suffix);
    free(parent);
    size_t end = strlen(path) - 1;
    path[end] = 0;
    DoomMkdir(path, 0700);
    path[end] = '/';
    printf("Using %s for %s saves\n", path, name);
    return path;
}

/* Append a context-bound checksum after the application payload. Read it
 * back before deserialization. All supported targets are little-endian. */
int DoomSealFile(FILE *f)
{
    if (fflush(f) || ferror(f)) return 0;
    long n = ftell(f);
    uint64_t tag = context;
    if (n <= 0 || fseek(f, 0, SEEK_SET) || !fingerprint(f, n, &tag)) return 0;
    return !fseek(f, 0, SEEK_END) && fwrite(&tag, 1, sizeof tag, f) == sizeof tag
        && !fflush(f) && !ferror(f);
}

int DoomCheckFile(FILE *f)
{
    if (fseek(f, 0, SEEK_END)) return 0;
    long size = ftell(f);
    uint64_t tag = context, stored = 0;
    if (size <= (long)sizeof tag || fseek(f, 0, SEEK_SET)) return 0;
    return fingerprint(f, size - (long)sizeof tag, &tag)
        && fread(&stored, 1, sizeof stored, f) == sizeof stored
        && stored == tag && !fseek(f, 0, SEEK_SET);
}
