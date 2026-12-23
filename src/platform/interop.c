/* SPDX-License-Identifier: GPL-2.0-or-later
 * Adapt C varargs, platform constants and OS APIs to fixed signatures.
 * Only the translated engines need this adapter. */
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "m_misc.h"
#include "i_system.h"

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <io.h>
#ifdef _MSC_VER
#include <direct.h>
#endif
#else
#include <sys/stat.h>
#endif

#ifndef AYNID_PLAYGROUND
void DoomMkdir(char *path, int mode)
{
#ifdef _WIN32
    mkdir(path);
#else
    mkdir(path, mode);
#endif
}
#endif

/* Keep the runtime's platform spelling (_strdup on Windows) in string.h. */
char *DoomHostStrdup(const char *text) { return strdup(text); }

/* Search a single directory, then an OS-delimited list, for a bare filename.
 * Skip empty components. The caller already checked the working directory. */
char *DoomSearchPath(const char *name, const char *dir_var, const char *path_var)
{
#ifdef _WIN32
    const char separator = ';';
#else
    const char separator = ':';
#endif
    const char *dirs[] = {getenv(dir_var), getenv(path_var)};
    for (int i = 0; i < 2; ++i) {
        for (const char *p = dirs[i], *end; p && *p; p = end ? end + 1 : NULL) {
            end = i ? strchr(p, separator) : NULL;
            size_t len = end ? (size_t)(end - p) : strlen(p);
            if (!len) continue;
            char *path = malloc(len + strlen(name) + 2);
            if (!path) I_Error("Out of memory allocating a path");
            memcpy(path, p, len);
            path[len] = DIR_SEPARATOR;
            strcpy(path + len + 1, name);
            if (M_FileExists(path)) return path;
            free(path);
        }
    }
    return NULL;
}

int DoomDirectoryError(void) { return errno == EISDIR; }
const char *DoomTempDirectory(void)
{
#ifdef _WIN32
    const char *tmp = getenv("TEMP");
    return tmp ? tmp : ".";
#else
    return "/tmp";
#endif
}

#ifdef _WIN32
char *M_OEMToUTF8(const char *oem)
{
    int n = MultiByteToWideChar(CP_OEMCP, 0, oem, -1, NULL, 0);
    wchar_t *wide = malloc(n * sizeof(*wide));
    if (!wide || !n || !MultiByteToWideChar(CP_OEMCP, 0, oem, -1, wide, n))
        I_Error("Cannot decode OEM text");
    int bytes = WideCharToMultiByte(CP_UTF8, 0, wide, -1, NULL, 0, NULL, NULL);
    char *utf8 = malloc(bytes);
    if (!utf8 || !bytes || !WideCharToMultiByte(CP_UTF8, 0, wide, -1, utf8, bytes, NULL, NULL))
        I_Error("Cannot encode UTF-8 text");
    free(wide);
    return utf8;
}
#endif

int DoomScanInt(const char *text, const char *format, int *n)
{
    return sscanf(text, format, n);
}

void DoomTruncated(const char *file, const char *lump)
{
    printf("Warning: Truncated '%s' lump name to '%.8s'.\n", file, lump);
}

char *DoomJoin(const char **parts, size_t count);
char *M_StringJoin(const char *s, ...)
{
    va_list ap;
    const char *local[16];
    size_t count = 1;
    va_start(ap, s);
    while (va_arg(ap, const char *)) ++count;
    va_end(ap);
    const char **args = count <= 16 ? local : malloc(count * sizeof(*args));
    if (!args) I_Error("M_StringJoin: out of memory");
    args[0] = s;
    va_start(ap, s);
    for (size_t i = 1; i < count; ++i) args[i] = va_arg(ap, const char *);
    va_end(ap);
    char *result = DoomJoin(args, count);
    if (args != local) free(args);
    return result;
}

#if defined(_WIN32) && _MSC_VER < 1400
#define vsnprintf _vsnprintf
#endif
int DoomFormatLength(char *buffer, size_t size, int result);
int M_vsnprintf(char *buf, size_t size, const char *format, va_list ap)
{
    int result = size ? vsnprintf(buf, size, format, ap) : 0;
    return DoomFormatLength(buf, size, result);
}

int M_snprintf(char *buf, size_t size, const char *format, ...)
{
    va_list ap;
    va_start(ap, format);
    int result = M_vsnprintf(buf, size, format, ap);
    va_end(ap);
    return result;
}

void DoomZoneLog(void *base, int bytes)
{
    printf("zone memory: %p, %x allocated for zone\n", base, (unsigned)bytes);
}

/* Keep the va_list in the translation unit where it was created.
 * Headless failures go to stderr and never start a desktop application. */
int DoomBeginError(void);
void DoomQuitError(void);
void I_Error(char *message, ...)
{
    va_list ap;
    if (DoomBeginError())
        fputs("Warning: recursive call to I_Error detected.\n", stderr);
    va_start(ap, message);
    vfprintf(stderr, message, ap);
    va_end(ap);
    fputs("\n\n", stderr);
    fflush(stderr);
    DoomQuitError();
    exit(-1);
}

/* Keep the variadic call to the C error reporter on the host ABI. */
void DoomErrorText(char *format, const char *text)
{
    I_Error(format, text);
}

void DoomErrorPair(char *format, const char *first, const char *second)
{
    I_Error(format, first, second);
}

void DoomErrorAt(char *format, const char *file, int line)
{
    I_Error(format, file, line);
}

void DoomErrorInt(char *format, int value)
{
    I_Error(format, value);
}

void DoomErrorXYZ(char *format, int a, int b, int c)
{
    I_Error(format, a, b, c);
}

void DoomWarnInt(const char *format, int value)
{
    fprintf(stderr, format, value);
}

void DoomFormatInt(char *buf, size_t size, const char *format, int value)
{
    M_snprintf(buf, size, format, value);
}

void DoomFormatText(char *buf, size_t size, const char *format, const char *value)
{
    M_snprintf(buf, size, format, value);
}

void DoomFormatPair(char *buf, size_t size, const char *format, int a, int b)
{
    M_snprintf(buf, size, format, a, b);
}

void DoomDemoWarning(int version, int expected, const char *description)
{
    printf("Demo is from a different game version!\n"
           "(read %i, should be %i)\n\n"
           "*** You may need to upgrade your version of Doom to v1.9. ***\n"
           "    See: https://www.doomworld.com/classicdoom/info/patches.php\n"
           "    This appears to be %s.", version, expected, description);
}

void DoomReportTime(int tics, int elapsed, float fps)
{
    I_Error("timed %i gametics in %i realtics (%f fps)", tics, elapsed, fps);
}

#include "english.h"

void DoomFormatHex3(char *buf, size_t size, const char *format,
                    unsigned a, unsigned b, unsigned c)
{
    M_snprintf(buf, size, format, a, b, c);
}

void DoomPrintText(const char *fmt, const char *text) { printf(fmt, text); }
void DoomPrintInt(const char *fmt, int value) { printf(fmt, value); }
void DoomPrintPair(const char *fmt, const char *a, const char *b) { printf(fmt, a, b); }

#ifdef AYNID_HEADLESS
/* The replay and engine fixtures use the original file formats and input. */
int DesktopPreference(int key, int fallback) { (void)key; return fallback; }
int DesktopInputText(void) { return -1; }
/* The ports call this after the melt. The C control is the original engine
 * and never runs with a mouse, so it has no such call. */
void DG_DropMouse(void) {}
void DoomIncludeFile(const char *path) { (void)path; }
const char *DoomPreferencesPath(void) { return NULL; }
char *DoomSaveDirectory(const char *name) { (void)name; return NULL; }
int DoomSealFile(FILE *f) { return !ferror(f); }
char *DoomTempPath(const char *path)
{
    const char *parts[] = {path, ".tmp"};
    return DoomJoin(parts, 2);
}
int DoomReplaceFile(const char *tmp, const char *path)
{
#ifdef _WIN32
    return MoveFileExA(tmp, path, MOVEFILE_REPLACE_EXISTING) ? 0 : -1;
#else
    return rename(tmp, path);
#endif
}
#endif
