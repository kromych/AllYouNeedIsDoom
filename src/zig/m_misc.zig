// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*]const u8;
const Bytes = [*]u8;
const File = *anyopaque;
extern fn DoomMkdir(path: Text, mode: i32) void;
extern fn DoomDirectoryError() i32;
extern fn DoomTempDirectory() Text;
extern fn DoomPathSeparator() i32;
extern fn DoomTruncated(path: Text, dest: Text) void;
extern fn DoomScanInt(s: Text, format: Text, out: *i32) i32;
extern fn fopen(name: Text, mode: Text) ?File;
extern fn fclose(f: File) c_int;
extern fn fseek(f: File, pos: c_long, origin: c_int) c_int;
extern fn ftell(f: File) c_long;
extern fn fwrite(data: Text, width: usize, count: usize, f: File) usize;
extern fn fread(data: Bytes, width: usize, count: usize, f: File) usize;
extern fn Z_Malloc(n: i32, tag: i32, user: ?*anyopaque) Bytes;
extern fn DoomErrorText(format: [*:0]const u8, value: [*]const u8) noreturn;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn malloc(n: usize) ?Bytes;
extern fn strlen(s: Text) usize;
extern fn strdup(s: Text) ?Bytes;
extern fn toupper(c: i32) i32;
extern fn strncmp(a: Text, b: Text, n: usize) c_int;
extern fn strncasecmp(a: Text, b: Text, n: usize) c_int;

export fn M_MakeDirectory(path: Text) void {
    DoomMkdir(path, 0o755);
}

export fn M_FileExists(path: Text) i32 {
    const f = fopen(path, "r") orelse return DoomDirectoryError();
    _ = fclose(f);
    return 1;
}

export fn M_FileLength(f: File) c_long {
    const pos = ftell(f);
    _ = fseek(f, 0, 2);
    const length = ftell(f);
    _ = fseek(f, pos, 0);
    return length;
}

export fn M_WriteFile(name: Text, data: Text, n: i32) i32 {
    const f = fopen(name, "wb") orelse return 0;
    defer _ = fclose(f);
    const length: usize = @intCast(n);
    return @intFromBool(fwrite(data, 1, length, f) == length);
}

export fn M_ReadFile(name: Text, out: *Bytes) i32 {
    const f = fopen(name, "rb") orelse DoomErrorText("Couldn't read file %s", name);
    const n: i32 = @intCast(M_FileLength(f));
    const data = Z_Malloc(n, 1, null);
    const length: usize = @intCast(n);
    const count = fread(data, 1, length, f);
    _ = fclose(f);
    if (count != length) DoomErrorText("Couldn't read file %s", name);
    out.* = data;
    return n;
}

export fn M_TempFile(name: Text) Bytes {
    const sep = [2]u8{ @intCast(DoomPathSeparator()), 0 };
    const parts = [_]Text{ DoomTempDirectory(), &sep, name };
    return DoomJoin(&parts, parts.len);
}

export fn M_StrToInt(s: Text, out: *i32) i32 {
    const formats = [_]Text{ " 0x%x", " 0X%x", " 0%o", " %d" };
    for (formats) |format| {
        if (DoomScanInt(s, format, out) == 1) return 1;
    }
    return 0;
}

export fn M_ExtractFileBase(path: Text, dest: Bytes) void {
    var pos = strlen(path);
    if (pos != 0) pos -= 1;
    const sep: u8 = @intCast(DoomPathSeparator());
    while (pos != 0 and path[pos - 1] != sep) pos -= 1;
    const name = path + pos;
    @memset(dest[0..8], 0);
    var i: usize = 0;
    while (name[i] != 0 and name[i] != '.') : (i += 1) {
        if (i == 8) {
            DoomTruncated(name, dest);
            break;
        }
        dest[i] = @intCast(toupper(name[i]));
    }
}

export fn M_ForceUppercase(s: Bytes) void {
    for (s[0..strlen(s)]) |*c| c.* = @intCast(toupper(c.*));
}

export fn M_StrCaseStr(s: Bytes, part: Text) ?Bytes {
    const n = strlen(s);
    const m = strlen(part);
    if (n < m) return null;
    for (0..n - m + 1) |i| {
        if (strncasecmp(s + i, part, m) == 0) return s + i;
    }
    return null;
}

export fn M_StringDuplicate(s: Text) Bytes {
    return strdup(s) orelse I_Error("Failed to duplicate string");
}

export fn M_StringReplace(s: Text, part: Text, value: Text) Bytes {
    const n = strlen(s);
    const m = strlen(part);
    const width = strlen(value);
    if (m == 0) return M_StringDuplicate(s);
    var needed = n + 1;
    var i: usize = 0;
    while (i < n) {
        if (strncmp(s + i, part, m) == 0) {
            needed = needed - m + width;
            i += m;
        } else i += 1;
    }
    const result = malloc(needed) orelse I_Error("M_StringReplace: Failed to allocate new string");
    var j: usize = 0;
    i = 0;
    while (i < n) {
        if (strncmp(s + i, part, m) == 0) {
            @memcpy(result[j..][0..width], value[0..width]);
            j += width;
            i += m;
        } else {
            result[j] = s[i];
            j += 1;
            i += 1;
        }
    }
    result[j] = 0;
    return result;
}

export fn M_StringCopy(dst: Bytes, src: Text, size: usize) i32 {
    if (size == 0) return 0;
    var i: usize = 0;
    while (i + 1 < size and src[i] != 0) : (i += 1) dst[i] = src[i];
    @memset(dst[i..size], 0);
    return @intFromBool(src[i] == 0);
}

export fn M_StringConcat(dst: Bytes, src: Text, size: usize) i32 {
    const pos = strlen(dst);
    if (pos >= size) return 0;
    return M_StringCopy(dst + pos, src, size - pos);
}

export fn M_StringStartsWith(s: Text, prefix: Text) i32 {
    const m = strlen(prefix);
    return @intFromBool(strlen(s) > m and strncmp(s, prefix, m) == 0);
}

export fn M_StringEndsWith(s: Text, suffix: Text) i32 {
    const n = strlen(s);
    const m = strlen(suffix);
    return @intFromBool(n >= m and strncmp(s + (n - m), suffix, m) == 0);
}

export fn DoomJoin(parts: [*]const Text, count: usize) Bytes {
    var needed: usize = 1;
    for (parts[0..count]) |part| needed += strlen(part);
    const result = malloc(needed) orelse I_Error("M_StringJoin: Failed to allocate new string");
    var pos: usize = 0;
    for (parts[0..count]) |part| {
        const n = strlen(part);
        @memcpy(result[pos..][0..n], part[0..n]);
        pos += n;
    }
    result[pos] = 0;
    return result;
}

export fn DoomFormatLength(buf: Bytes, size: usize, result: i32) i32 {
    if (size == 0) return 0;
    if (result >= 0 and @as(usize, @intCast(result)) < size) return result;
    buf[size - 1] = 0;
    return @intCast(size - 1);
}
