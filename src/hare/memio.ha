// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type stream = struct {
	data: *[*]u8,
	length: size,
	capacity: size,
	pos: uint,
	writing: int,
};

@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *opaque;
@symbol("Z_Free") fn release(p: *opaque) void;
@symbol("memcpy") fn copy(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("printf") fn print(fmt: *[*]u8, ...) int;

export @symbol("mem_fopen_read") fn reader(buf: *[*]u8, n: size) *stream = {
	const s = zone(size(stream): int, 1, null): *stream;
	*s = stream { data = buf, length = n, ... };
	return s;
};

export @symbol("mem_fread") fn read(buf: *opaque, width: size,
		count: size, s: *stream) size = {
	if (s.writing != 0) {
		const msg = "not a read stream\n\0";
		print(*(&msg: **[*]u8));
		return ~0z;
	};
	const left = s.length - (s.pos: size);
	if (width != 0 && count > left / width) count = left / width;
	const n = count * width;
	if (n > 0) copy(buf, &s.data[s.pos], n);
	s.pos += n: uint;
	return count;
};

export @symbol("mem_fopen_write") fn writer() *stream = {
	const s = zone(size(stream): int, 1, null): *stream;
	*s = stream {
		data = zone(1024, 1, null): *[*]u8,
		capacity = 1024,
		writing = 1,
		...
	};
	return s;
};

export @symbol("mem_fwrite") fn write(buf: *opaque, width: size,
		count: size, s: *stream) size = {
	if (s.writing == 0) return ~0z;
	const n = width * count;
	for (n > s.capacity - (s.pos: size)) {
		const next = zone((2 * s.capacity): int, 1, null): *[*]u8;
		copy(next, s.data, s.capacity);
		release(s.data);
		s.data = next;
		s.capacity *= 2;
	};
	if (n > 0) copy(&s.data[s.pos], buf, n);
	s.pos += n: uint;
	if ((s.pos: size) > s.length) s.length = s.pos: size;
	return count;
};

export @symbol("mem_get_buf") fn buffer(s: *stream, data: **[*]u8, n: *size) void = {
	*data = s.data;
	*n = s.length;
};

export @symbol("mem_fclose") fn close(s: *stream) void = {
	if (s.writing != 0) release(s.data);
	release(s);
};

export @symbol("mem_ftell") fn tell(s: *stream) size = s.pos: size;

export @symbol("mem_fseek") fn seek(s: *stream, delta: size, origin: int) int = {
	const base = switch (origin) {
	case 0 => yield 0u;
	case 1 => yield s.pos;
	case 2 => yield s.length: uint;
	case => return -1;
	};
	const next = base + (delta: uint);
	if ((next: size) >= s.length) {
		const msg = "Error seeking to %i\n\0";
		print(*(&msg: **[*]u8), next: int);
		return -1;
	};
	s.pos = next;
	return 0;
};
