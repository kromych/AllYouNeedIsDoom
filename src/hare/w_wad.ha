// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// On this little-endian target the disk records have native byte order.
export type file = struct { methods: *opaque, mapped: nullable *[*]u8, length: uint };
type header = struct { magic: [4]u8, count: uint, start: uint };
type record = struct { pos: uint, length: uint, name: [8]u8 };
export type lump = struct {
	name: [8]u8, source: *file, pos: uint, length: uint,
	cache: nullable *opaque, next: nullable *lump,
};
export type string = *[*]u8;
type buckets = *[*]nullable *lump;
def STATIC: int = 1;
def CACHE: int = 8;
export let numlumps: uint = 0;
export let lumpinfo: *[*]lump = 0: uintptr: *[*]lump;
let index: nullable *[*]nullable *lump = null;

@symbol("W_OpenFile") fn open(path: string) nullable *file;
@symbol("W_Read") fn read(wad: *file, start: uint, buf: *opaque, n: size) size;
@symbol("M_ExtractFileBase") fn base(path: string, out: string) void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *nullable *opaque) *opaque;
@symbol("Z_Free") fn release(p: *opaque) void;
@symbol("Z_ChangeTag2") fn retag(p: *opaque, tag: int, path: string, line: int) void;
@symbol("Z_ChangeUser") fn reassign(p: *opaque, owner: *nullable *opaque) void;
@symbol("I_BeginRead") fn begin() void;
@symbol("I_EndRead") fn end() void;
@symbol("I_Error") fn fail(fmt: string, ...) never;
@symbol("printf") fn print(fmt: string, ...) int;
@symbol("calloc") fn calloc(n: size, width: size) nullable *[*]lump;
@symbol("free") fn dispose(p: *opaque) void;
@symbol("strlen") fn length(s: string) size;
@symbol("strncmp") fn compare(a: string, b: string, n: size) int;
@symbol("strncasecmp") fn compare_ci(a: string, b: string, n: size) int;
@symbol("strncpy") fn copy(dst: string, src: string, n: size) string;
@symbol("toupper") fn upper(c: int) int;
fn cstr(s: str) string = *(&s: *string);

export @symbol("W_LumpNameHash") fn hash(name: string) uint = {
	let value = 5381u;
	for (let i = 0z; i < 8 && name[i] != 0; i += 1)
		value = ((value << 5) ^ value) ^ (upper(name[i]: int): uint);
	return value;
};

fn number(e: *lump) uint =
	(((e: uintptr) - (lumpinfo: uintptr)) / (size(lump): uintptr)): uint;

fn extend(count: uint) void = {
	const mem = calloc(count: size, size(lump));
	if (mem == null) fail(cstr("Couldn't realloc lumpinfo\0"));
	const entries = mem as *[*]lump;
	for (let i = 0u; i < numlumps; i += 1) {
		entries[i] = lumpinfo[i];
		const e = &entries[i];
		if (e.cache != null) reassign(e.cache as *opaque, &e.cache);
		if (e.next != null) e.next = &entries[number(e.next as *lump)];
	};
	dispose(lumpinfo);
	lumpinfo = entries;
	numlumps = count;
};

fn discard_index() void = {
	if (index != null) release(index as *[*]nullable *lump);
	index = null;
};

@symbol("DoomIncludeFile") fn include_file(path: string) void;
export @symbol("W_AddFile") fn add(path: string) nullable *file = {
	const handle = open(path);
	if (handle == null) {
		print(cstr(" couldn't open %s\n\0"), path);
		return null;
	};
	const wad = handle as *file;
	const n = length(path);
	let count = 1u;
	let records: *[*]record = 0: uintptr: *[*]record;
	if (n >= 3 && compare_ci(&path[n - 3]: string, cstr("wad\0"), 3) == 0) {
		let h = header { ... };
		if (read(wad, 0, &h, size(header)) != size(header))
			fail(cstr("Short WAD header in %s\0"), path);
		if (compare(&h.magic, cstr("IWAD\0"), 4) != 0 &&
			compare(&h.magic, cstr("PWAD\0"), 4) != 0)
			fail(cstr("Wad file %s doesn't have IWAD or PWAD id\n\0"), path);
		if (h.start < size(header): uint || h.start > wad.length ||
			h.count == 0 || h.count > (wad.length - h.start) / (size(record): uint))
			fail(cstr("Invalid WAD directory in %s\0"), path);
		count = h.count;
		const bytes = (count: size) * size(record);
		records = zone(bytes: int, STATIC, null): *[*]record;
		if (read(wad, h.start, records, bytes) != bytes)
			fail(cstr("Short WAD directory in %s\0"), path);
		include_file(path);
	} else {
		records = zone(size(record): int, STATIC, null): *[*]record;
		records[0].pos = 0;
		records[0].length = wad.length;
		base(path, &records[0].name);
	};
	defer release(records);
	const first = numlumps;
	if (count > 33554432u - first) fail(cstr("Too many lumps in %s\0"), path);
	extend(first + count);
	for (let i = 0u; i < count; i += 1) {
		const r = &records[i];
		// Empty markers have no data and can carry arbitrary offsets.
		if (r.length == 0 && r.pos > wad.length) r.pos = 0;
		if (r.pos > wad.length || r.length > wad.length - r.pos)
			fail(cstr("Invalid lump bounds in %s\0"), path);
		const e = &lumpinfo[first + i];
		e.source = wad;
		e.pos = r.pos;
		e.length = r.length;
		copy(&e.name, &r.name, 8);
	};
	discard_index();
	return wad;
};

export @symbol("W_NumLumps") fn count() int = numlumps: int;

export @symbol("W_CheckNumForName") fn lookup(name: string) int = {
	if (index != null) {
		let node = (index as *[*]nullable *lump)[hash(name) % numlumps];
		for (node != null) {
			const e = node as *lump;
			if (compare_ci(&e.name, name, 8) == 0) return number(e): int;
			node = e.next;
		};
	} else {
		for (let i = numlumps; i > 0; i -= 1)
			if (compare_ci(&lumpinfo[i - 1].name, name, 8) == 0) return (i - 1): int;
	};
	return -1;
};

export @symbol("W_GetNumForName") fn require(name: string) int = {
	const i = lookup(name);
	if (i < 0) fail(cstr("W_GetNumForName: %s not found!\0"), name);
	return i;
};

fn matches(id: uint, part: uint, name: string) bool = {
	const i = id + part;
	return i < numlumps && lumpinfo[i].source == lumpinfo[id].source &&
		compare_ci(&lumpinfo[i].name, name, 8) == 0;
};

fn section(id: uint, part: uint, name: string, stride: uint) void = {
	if (!matches(id, part, name))
		fail(cstr("Map %.8s is missing %s or has it out of order\0"), &lumpinfo[id].name, name);
	const n = lumpinfo[id + part].length;
	// Only NODES and REJECT may be empty. LINEDEFS through SECTORS use 16-bit indices.
	if (n % stride != 0 || (n == 0 && part != 7 && part != 9))
		fail(cstr("Map %.8s has invalid %s data\0"), &lumpinfo[id].name, name);
	if (part >= 2 && part <= 8 && n > 32768u * stride)
		fail(cstr("Map %.8s has too many %s for classic Doom\0"), &lumpinfo[id].name, name);
};

export @symbol("W_GetMap") fn get_map(name: string) int = {
	const found = lookup(name);
	if (found < 0) fail(cstr("Map %s not found\0"), name);
	const id = found: uint;
	if (matches(id, 1, cstr("TEXTMAP\0")))
		fail(cstr("Map %s uses unsupported UDMF format (TEXTMAP)\0"), name);
	if (matches(id, 11, cstr("BEHAVIOR\0")))
		fail(cstr("Map %s uses unsupported Hexen format (BEHAVIOR)\0"), name);
	section(id, 1, cstr("THINGS\0"), 10);
	section(id, 2, cstr("LINEDEFS\0"), 14);
	section(id, 3, cstr("SIDEDEFS\0"), 30);
	section(id, 4, cstr("VERTEXES\0"), 4);
	section(id, 5, cstr("SEGS\0"), 12);
	section(id, 6, cstr("SSECTORS\0"), 4);
	section(id, 7, cstr("NODES\0"), 28);
	section(id, 8, cstr("SECTORS\0"), 26);
	section(id, 9, cstr("REJECT\0"), 1);
	section(id, 10, cstr("BLOCKMAP\0"), 2);
	return found;
};

export @symbol("W_LumpLength") fn bytes(i: uint) int = {
	if (i >= numlumps) fail(cstr("W_LumpLength: %i >= numlumps\0"), i);
	return lumpinfo[i].length: int;
};

export @symbol("W_ReadLump") fn read_lump(i: uint, dst: *opaque) void = {
	if (i >= numlumps) fail(cstr("W_ReadLump: %i >= numlumps\0"), i);
	const e = &lumpinfo[i];
	begin();
	const got = read(e.source, e.pos, dst, e.length: size);
	if (got < e.length: size)
		fail(cstr("W_ReadLump: only read %i of %i on lump %i\0"), got: int, e.length, i);
	end();
};

export @symbol("W_CacheLumpNum") fn cache(i: int, tag: int) *opaque = {
	if (i: uint >= numlumps) fail(cstr("W_CacheLumpNum: %i >= numlumps\0"), i);
	const e = &lumpinfo[i];
	if (e.source.mapped != null) return &(e.source.mapped as *[*]u8)[e.pos];
	if (e.cache != null) {
		retag(e.cache as *opaque, tag, cstr("w_wad.c\0"), 410);
	} else {
		e.cache = zone(e.length: int, tag, &e.cache);
		read_lump(i: uint, e.cache as *opaque);
	};
	return e.cache as *opaque;
};

export @symbol("W_CacheLumpName") fn cache_name(name: string, tag: int) *opaque =
	cache(require(name), tag);

export @symbol("W_ReleaseLumpNum") fn drop(i: int) void = {
	if (i: uint >= numlumps) fail(cstr("W_ReleaseLumpNum: %i >= numlumps\0"), i);
	const e = &lumpinfo[i];
	if (e.source.mapped == null) retag(e.cache as *opaque, CACHE, cstr("w_wad.c\0"), 461);
};

export @symbol("W_ReleaseLumpName") fn drop_name(name: string) void = drop(require(name));

export @symbol("W_GenerateHashTable") fn generate() void = {
	discard_index();
	if (numlumps == 0) return;
	const table = zone((numlumps: int) * (size(*lump): int), STATIC, null): buckets;
	for (let i = 0u; i < numlumps; i += 1) table[i] = null;
	for (let i = 0u; i < numlumps; i += 1) {
		const e = &lumpinfo[i];
		const slot = hash(&e.name) % numlumps;
		e.next = table[slot];
		table[slot] = e;
	};
	index = table;
};

export @symbol("W_CheckCorrectIWAD") fn check_game(mission: int) void = {
	if (mission != 0 && lookup(cstr("POSSA1\0")) >= 0) fail(cstr("This IWAD requires a Doom engine.\0"));
	if (mission != 6 && lookup(cstr("IMPXA1\0")) >= 0) fail(cstr("This IWAD requires a Heretic engine.\0"));
	if (mission != 7 && lookup(cstr("ETTNA1\0")) >= 0) fail(cstr("This IWAD requires a Hexen engine.\0"));
	if (mission != 8 && lookup(cstr("AGRDA1\0")) >= 0) fail(cstr("This IWAD requires a Strife engine.\0"));
};
