// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
type lump = struct {
	name: [8]u8, file: *opaque, position: uint, length: uint,
	cache: nullable *opaque, next: nullable *lump,
};
type context = [23]uint;
type directory = struct { files: nullable *[*]*opaque, count: uint };
let numlumps: uint;
let lumpinfo: *[*]lump;
@symbol("realloc") fn grow(p: nullable *opaque, bytes: size) *[*]*opaque;
@symbol("free") fn release(p: nullable *opaque) void;
@symbol("SHA1_Init") fn init(c: *context) void;
@symbol("SHA1_UpdateString") fn update_name(c: *context, name: *[*]u8) void;
@symbol("SHA1_UpdateInt32") fn update(c: *context, n: uint) void;
@symbol("SHA1_Final") fn finish(out: *[20]u8, c: *context) void;

// File numbers depend on first appearance, never the address of a handle.
fn number(d: *directory, handle: *opaque) uint = {
	for (let i = 0u; i < d.count; i += 1) {
		if ((d.files as *[*]*opaque)[i] == handle) return i;
	};
	const index = d.count;
	d.count += 1;
	const files = grow(d.files, (d.count: size) * size(*opaque));
	files[index] = handle;
	d.files = files;
	return index;
};

export @symbol("W_Checksum") fn checksum(out: *[20]u8) void = {
	let c: context = [0...];
	let d = directory { ... };
	defer release(d.files);
	init(&c);
	for (let i = 0u; i < numlumps; i += 1) {
		const entry = &lumpinfo[i];
		let name: [9]u8 = [0...];
		for (let j = 0z; j < len(entry.name); j += 1) name[j] = entry.name[j];
		update_name(&c, &name);
		update(&c, number(&d, entry.file));
		update(&c, entry.position);
		update(&c, entry.length);
	};
	finish(out, &c);
};
