// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// config.h disables mmap. Both W_OpenFile paths therefore choose stdio.
export type file = struct {
	methods: *backend,
	mapped: nullable *[*]u8,
	length: uint,
};
export type backend = struct {
	open: *fn(path: *[*]u8) nullable *file,
	close: *fn(wad: *file) void,
	read: *fn(wad: *file, start: uint, buf: *opaque, n: size) size,
};
type stream = struct { wad: file, handle: *opaque };

@symbol("fopen") fn fopen(path: *[*]u8, mode: *[*]u8) nullable *opaque;
@symbol("fseek") fn fseek(f: *opaque, pos: i64, origin: int) int;
@symbol("fread") fn fread(buf: *opaque, width: size, n: size, f: *opaque) size;
@symbol("fclose") fn fclose(f: *opaque) int;
@symbol("M_FileLength") fn length(f: *opaque) i64;
@symbol("DoomErrorText") fn report(fmt: *[*]u8, path: *[*]u8) never;
@symbol("Z_Malloc") fn zone(bytes: int, tag: int, owner: nullable *opaque) *stream;
@symbol("Z_Free") fn release(p: *opaque) void;

export let stdc_wad_file: backend = backend {
	open = &open_stdio,
	close = &close_stdio,
	read = &read_stdio,
};

fn open_stdio(path: *[*]u8) nullable *file = {
	const mode: [3]u8 = [114, 98, 0]; // "rb"
	const handle = fopen(path, &mode);
	if (handle == null) return null;
	// Leave room for alignment and the zone header in signed byte counts.
	const n = length(handle as *opaque);
	if (n < 0 || n > 0x7fffff80) {
		const msg = "Invalid or unsupported file size for %s\0";
		report(*(&msg: **[*]u8), path);
	};
	const s = zone(size(stream): int, 1, null);
	s.handle = handle as *opaque;
	s.wad.methods = &stdc_wad_file;
	s.wad.mapped = null;
	s.wad.length = n: uint;
	return &s.wad;
};

fn close_stdio(wad: *file) void = {
	const s = wad: *stream;
	fclose(s.handle);
	release(s);
};

fn read_stdio(wad: *file, start: uint, buf: *opaque, n: size) size = {
	const s = wad: *stream;
	if (fseek(s.handle, start: i64, 0) != 0) return 0;
	return fread(buf, 1, n, s.handle);
};

export @symbol("W_OpenFile") fn open(path: *[*]u8) nullable *file =
	stdc_wad_file.open(path);

export @symbol("W_CloseFile") fn close(wad: *file) void =
	wad.methods.close(wad);

export @symbol("W_Read") fn read(wad: *file, start: uint, buf: *opaque, n: size) size =
	wad.methods.read(wad, start, buf, n);
