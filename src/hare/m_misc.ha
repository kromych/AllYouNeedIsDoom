// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
@symbol("DoomMkdir") fn mkdir(path: text, mode: int) void;
@symbol("DoomDirectoryError") fn directory_error() int;
@symbol("DoomTempDirectory") fn temp_directory() text;
@symbol("DoomPathSeparator") fn separator() int;
@symbol("DoomTruncated") fn truncated(path: text, lump: text) void;
@symbol("DoomScanInt") fn scan(s: text, format: text, out: *int) int;
@symbol("fopen") fn open(path: text, mode: text) nullable *opaque;
@symbol("fclose") fn close(f: *opaque) int;
@symbol("ftell") fn tell(f: *opaque) size;
@symbol("fseek") fn seek(f: *opaque, pos: size, origin: int) int;
@symbol("fwrite") fn write(p: text, size_: size, n: size, f: *opaque) size;
@symbol("fread") fn read(p: text, size_: size, n: size, f: *opaque) size;
@symbol("Z_Malloc") fn zone(n: int, tag: int, user: nullable *opaque) text;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("malloc") fn allocate(n: size) nullable *[*]u8;
@symbol("strdup") fn clone(s: text) nullable *[*]u8;
@symbol("strlen") fn length(s: text) size;
@symbol("strncmp") fn compare(a: text, b: text, n: size) int;
@symbol("strncasecmp") fn casecmp(a: text, b: text, n: size) int;
@symbol("toupper") fn upper(c: int) int;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("memset") fn fill(dst: *opaque, value: int, n: size) *opaque;

fn cstr(s: str) text = *(&s: *text);
fn flag(b: bool) int = if (b) 1 else 0;
fn buffer(n: size) text = {
	const out = allocate(n);
	if (out == null) fail(cstr("Cannot allocate string\0"));
	return out as *[*]u8;
};

export @symbol("M_MakeDirectory") fn make_directory(path: text) void = mkdir(path, 493);
export @symbol("M_FileExists") fn exists(path: text) int = {
	const f = open(path, cstr("r\0"));
	if (f == null) return directory_error();
	close(f as *opaque);
	return 1;
};

export @symbol("M_FileLength") fn file_length(f: *opaque) size = {
	const pos = tell(f);
	seek(f, 0, 2);
	const end = tell(f);
	seek(f, pos, 0);
	return end;
};

export @symbol("M_WriteFile") fn write_file(path: text, data: text, n: int) int = {
	const file = open(path, cstr("wb\0"));
	if (file == null) return 0;
	const f = file as *opaque;
	const count = write(data, 1, n: size, f);
	close(f);
	return flag(count == n: size);
};

export @symbol("M_ReadFile") fn read_file(path: text, out: *text) int = {
	const file = open(path, cstr("rb\0"));
	if (file == null) fail(cstr("Couldn't read file %s\0"), path);
	const f = file as *opaque;
	const n = file_length(f): int;
	const data = zone(n, 1, null);
	const count = read(data, 1, n: size, f);
	close(f);
	if (count != n: size) fail(cstr("Couldn't read file %s\0"), path);
	*out = data;
	return n;
};

export @symbol("M_TempFile") fn temp_file(name: text) text = {
	const sep: [2]u8 = [separator(): u8, 0];
	const parts: [3]text = [temp_directory(), &sep, name];
	return join(&parts, 3);
};

export @symbol("M_StrToInt") fn integer(s: text, out: *int) int = {
	const formats: [4]str = [" 0x%x\0", " 0X%x\0", " 0%o\0", " %d\0"];
	for (let i = 0z; i < len(formats); i += 1)
		if (scan(s, cstr(formats[i]), out) == 1) return 1;
	return 0;
};

export @symbol("M_ExtractFileBase") fn lump_name(path: text, dest: text) void = {
	let pos = length(path);
	if (pos > 0) pos -= 1;
	const sep = separator(): u8;
	for (pos > 0 && path[pos-1] != sep) pos -= 1;
	const name = &path[pos]: text;
	fill(dest, 0, 8);
	for (let i = 0z; name[i] != 0 && name[i] != '.'; i += 1) {
		if (i == 8) {
			truncated(name, dest);
			break;
		};
		dest[i] = upper(name[i]: int): u8;
	};
};

export @symbol("M_ForceUppercase") fn uppercase(s: text) void = {
	for (let i = 0z; s[i] != 0; i += 1) s[i] = upper(s[i]: int): u8;
};

export @symbol("M_StrCaseStr") fn search(s: text, part: text) nullable *[*]u8 = {
	const n = length(s), m = length(part);
	if (n < m) return null;
	for (let i = 0z; i <= n-m; i += 1)
		if (casecmp(&s[i]: text, part, m) == 0) return &s[i]: text;
	return null;
};

export @symbol("M_StringDuplicate") fn duplicate(s: text) text = {
	const p = clone(s);
	if (p == null) fail(cstr("Failed to duplicate string\0"));
	return p as *[*]u8;
};

export @symbol("M_StringReplace") fn replace(s: text, part: text, value: text) text = {
	const m = length(part), width = length(value);
	if (m == 0) return duplicate(s);
	let needed = length(s) + 1;
	for (let i = 0z; s[i] != 0) {
		if (compare(&s[i]: text, part, m) == 0) {
			needed = needed-m+width;
			i += m;
		} else i += 1;
	};
	const dest = buffer(needed);
	let j = 0z;
	for (let i = 0z; s[i] != 0) {
		if (compare(&s[i]: text, part, m) == 0) {
			copy(&dest[j], value, width);
			j += width;
			i += m;
		} else {
			dest[j] = s[i];
			j += 1;
			i += 1;
		};
	};
	dest[j] = 0;
	return dest;
};

export @symbol("M_StringCopy") fn string_copy(dst: text, src: text, n: size) int = {
	if (n == 0) return 0;
	let i = 0z;
	for (i+1 < n && src[i] != 0) {
		dst[i] = src[i];
		i += 1;
	};
	fill(&dst[i], 0, n-i);
	return flag(src[i] == 0);
};

export @symbol("M_StringConcat") fn append_text(dst: text, src: text, n: size) int = {
	const pos = length(dst);
	if (pos >= n) return 0;
	return string_copy(&dst[pos]: text, src, n-pos);
};

export @symbol("M_StringStartsWith") fn starts(s: text, prefix: text) int = {
	const n = length(prefix);
	return flag(length(s) > n && compare(s, prefix, n) == 0);
};

export @symbol("M_StringEndsWith") fn ends(s: text, suffix: text) int = {
	const n = length(s), m = length(suffix);
	return flag(n >= m && compare(&s[n-m]: text, suffix, m) == 0);
};

export @symbol("DoomJoin") fn join(parts: *[*]text, count: size) text = {
	let needed = 1z;
	for (let i = 0z; i < count; i += 1) needed += length(parts[i]);
	const result = buffer(needed);
	let pos = 0z;
	for (let i = 0z; i < count; i += 1) {
		const n = length(parts[i]);
		copy(&result[pos], parts[i], n);
		pos += n;
	};
	result[pos] = 0;
	return result;
};

export @symbol("DoomFormatLength") fn formatted(dst: text, n: size, result: int) int = {
	if (n == 0) return 0;
	if (result >= 0 && result: size < n) return result;
	dst[n-1] = 0;
	return (n-1): int;
};
