// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
module doom::misc;

extern fn void make_dir(char* path, int mode) @cname("DoomMkdir");
extern fn int directory_error() @cname("DoomDirectoryError");
extern fn char* temp_dir() @cname("DoomTempDirectory");
extern fn int separator() @cname("DoomPathSeparator");
extern fn void truncated(char* path, char* lump) @cname("DoomTruncated");
extern fn int scan_int(char* s, char* fmt, int* out) @cname("DoomScanInt");
extern fn void* fopen(char* path, char* mode);
extern fn int fclose(void* f);
extern fn sz ftell(void* f);
extern fn int fseek(void* f, sz pos, int origin);
extern fn usz fwrite(void* buf, usz width, usz n, void* f);
extern fn usz fread(void* buf, usz width, usz n, void* f);
extern fn char* zone(int n, int tag, void* user) @cname("Z_Malloc");
extern fn void report_text(char* format, char* value) @cname("DoomErrorText");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn char* malloc(usz n);
extern fn char* host_duplicate(char* text) @cname("DoomHostStrdup");
extern fn usz strlen(char* text);
extern fn int toupper(int c);
extern fn int strncmp(char* a, char* b, usz n);
extern fn int strncasecmp(char* a, char* b, usz n);
extern fn char* strncpy(char* dst, char* src, usz n);
extern fn void* memcpy(void* dst, void* src, usz n);
extern fn void* memset(void* dst, int value, usz n);

fn void make_directory(char* path) @export("M_MakeDirectory") => make_dir(path, 0o755);

fn int exists(char* path) @export("M_FileExists")
{
    void* f = fopen(path, "r");
    if (!f) return directory_error();
    fclose(f);
    return 1;
}

fn sz file_length(void* f) @export("M_FileLength")
{
    sz pos = ftell(f);
    fseek(f, 0, 2);
    sz length = ftell(f);
    fseek(f, pos, 0);
    return length;
}

fn int write_file(char* path, void* data, int n) @export("M_WriteFile")
{
    void* f = fopen(path, "wb");
    if (!f) return 0;
    defer fclose(f);
    return fwrite(data, 1, (usz)n, f) == (usz)n ? 1 : 0;
}

fn int read_file(char* path, char** data) @export("M_ReadFile")
{
    void* f = fopen(path, "rb");
    if (!f) report_text("Couldn't read file %s", path);
    int n = (int)file_length(f);
    char* buffer = zone(n, 1, null);
    usz count = fread(buffer, 1, (usz)n, f);
    fclose(f);
    if (count != (usz)n) report_text("Couldn't read file %s", path);
    *data = buffer;
    return n;
}

fn char* temp_file(char* name) @export("M_TempFile")
{
    char[2] sep = { (char)separator(), 0 };
    char*[3] parts = { temp_dir(), &sep[0], name };
    return join(&parts[0], 3);
}

fn int parse_int(char* s, int* out) @export("M_StrToInt")
{
    return scan_int(s, " 0x%x", out) == 1 || scan_int(s, " 0X%x", out) == 1 ||
           scan_int(s, " 0%o", out) == 1 || scan_int(s, " %d", out) == 1 ? 1 : 0;
}

fn void lump_name(char* path, char* dest) @export("M_ExtractFileBase")
{
    usz pos = strlen(path);
    if (pos) --pos;
    char sep = (char)separator();
    while (pos && path[pos-1] != sep) --pos;
    char* name = path + pos;
    memset(dest, 0, 8);
    for (int i = 0; name[i] && name[i] != '.'; ++i)
    {
        if (i == 8)
        {
            truncated(name, dest);
            break;
        }
        dest[i] = (char)toupper(name[i]);
    }
}

fn void uppercase(char* s) @export("M_ForceUppercase")
{
    for (; *s; ++s) *s = (char)toupper(*s);
}

fn char* find_case(char* s, char* part) @export("M_StrCaseStr")
{
    usz n = strlen(s);
    usz m = strlen(part);
    if (n < m) return null;
    for (usz i = 0; i <= n-m; ++i)
    {
        if (!strncasecmp(s+i, part, m)) return s+i;
    }
    return null;
}

fn char* duplicate(char* s) @export("M_StringDuplicate")
{
    char* copy = host_duplicate(s);
    if (!copy) fail("Failed to duplicate string");
    return copy;
}

fn char* replace(char* s, char* part, char* value) @export("M_StringReplace")
{
    usz m = strlen(part);
    usz width = strlen(value);
    if (!m) return duplicate(s);
    usz needed = strlen(s) + 1;
    for (char* p = s; *p;)
    {
        if (!strncmp(p, part, m))
        {
            needed = needed - m + width;
            p += (sz)m;
        }
        else { ++p; }
    }
    char* result = malloc(needed);
    if (!result) fail("M_StringReplace: Failed to allocate new string");
    char* out = result;
    while (*s)
    {
        if (!strncmp(s, part, m))
        {
            memcpy(out, value, width);
            out += (sz)width;
            s += (sz)m;
        }
        else { *out++ = *s++; }
    }
    *out = 0;
    return result;
}

fn int copy(char* dst, char* src, usz size) @export("M_StringCopy")
{
    if (!size) return 0;
    dst[size-1] = 0;
    strncpy(dst, src, size-1);
    return src[strlen(dst)] == 0 ? 1 : 0;
}

fn int concat(char* dst, char* src, usz size) @export("M_StringConcat")
{
    usz pos = strlen(dst);
    return pos < size ? copy(dst+pos, src, size-pos) : 0;
}

fn int starts(char* s, char* prefix) @export("M_StringStartsWith")
{
    usz n = strlen(prefix);
    return strlen(s) > n && !strncmp(s, prefix, n) ? 1 : 0;
}

fn int ends(char* s, char* suffix) @export("M_StringEndsWith")
{
    usz n = strlen(s);
    usz m = strlen(suffix);
    return n >= m && !strncmp(s+(n-m), suffix, m) ? 1 : 0;
}

fn char* join(char** parts, usz count) @export("DoomJoin")
{
    usz needed = 1;
    for (usz i = 0; i < count; ++i) needed += strlen(parts[i]);
    char* result = malloc(needed);
    if (!result) fail("M_StringJoin: Failed to allocate new string");
    char* out = result;
    for (usz i = 0; i < count; ++i)
    {
        usz n = strlen(parts[i]);
        memcpy(out, parts[i], n);
        out += (sz)n;
    }
    *out = 0;
    return result;
}

fn int formatted(char* buf, usz size, int result) @export("DoomFormatLength")
{
    if (!size) return 0;
    if (result >= 0 && (usz)result < size) return result;
    buf[size-1] = 0;
    return (int)(size-1);
}
