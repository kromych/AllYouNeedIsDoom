// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// The zone is a circular list of contiguous blocks, with the sentinel
// embedded in the zone header. The rover remembers where to search next.
def MAGIC: int = 0x1d4a11;
def STATIC: int = 1;
def FREE: int = 4;
def PURGE: int = 7;
def MIN_FRAGMENT: int = 64;

export type owner = nullable *nullable *opaque;
export type block = struct {
	bytes: int, user: owner, tag: int, id: int, next: *block, prev: *block,
};
export type zone = struct { bytes: int, head: block, rover: *block };
export let mainzone: *zone = 0: uintptr: *zone;
@symbol("I_ZoneBase") fn arena(bytes: *int) *zone;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
@symbol("printf") fn print(fmt: *[*]u8, ...) int;
@symbol("fprintf") fn write(f: *opaque, fmt: *[*]u8, ...) int;

fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);
fn header(p: *opaque) *block = ((p: uintptr) - (size(block): uintptr)): *block;
fn data(b: *block) *opaque = ((b: uintptr) + (size(block): uintptr)): *opaque;
fn after(b: *block, bytes: int) *block = ((b: uintptr) + (bytes: uintptr)): *block;

export @symbol("Z_ClearZone") fn clear(z: *zone) void = {
	const first = ((z: uintptr) + (size(zone): uintptr)): *block;
	z.head.prev = first;
	z.head.next = first;
	z.head.user = z: *nullable *opaque;
	z.head.tag = STATIC;
	z.rover = first;
	first.prev = &z.head;
	first.next = &z.head;
	first.tag = FREE;
	first.bytes = z.bytes - (size(zone): int);
};

export @symbol("Z_Init") fn init() void = {
	let bytes = 0;
	mainzone = arena(&bytes);
	mainzone.bytes = bytes;
	clear(mainzone);
};

fn merge(left: *block, right: *block) void = {
	left.bytes += right.bytes;
	left.next = right.next;
	left.next.prev = left;
	if (mainzone.rover == right) mainzone.rover = left;
};

export @symbol("Z_Free") fn release(p: *opaque) void = {
	let b = header(p);
	if (b.id != MAGIC) fail(cstr("Z_Free: freed a pointer without ZONEID\0"));
	if (b.tag != FREE && b.user != null) *(b.user as *nullable *opaque) = null;
	b.tag = FREE;
	b.user = null;
	b.id = 0;
	if (b.prev.tag == FREE) {
		merge(b.prev, b);
		b = b.prev;
	};
	if (b.next.tag == FREE) merge(b, b.next);
};

fn find(bytes: int) *block = {
	let base = mainzone.rover;
	if (base.prev.tag == FREE) base = base.prev;
	const start = base.prev;
	let cursor = base;
	for (true) {
		if (cursor == start) fail(cstr("Z_Malloc: failed on allocation of %i bytes\0"), bytes);
		if (cursor.tag == FREE) {
			cursor = cursor.next;
		} else if (cursor.tag < PURGE) {
			cursor = cursor.next;
			base = cursor;
		} else {
			// Freeing can coalesce either neighbor, so keep the predecessor.
			const prev = base.prev;
			release(data(cursor));
			base = prev.next;
			cursor = base.next;
		};
		if (base.tag == FREE && base.bytes >= bytes) return base;
	};
};

export @symbol("Z_Malloc") fn allocate(n: int, tag: int, user: owner) *opaque = {
	const alignment = size(*opaque): int;
	const bytes = ((n + alignment - 1) & ~(alignment - 1)) + (size(block): int);
	const b = find(bytes);
	const extra = b.bytes - bytes;
	if (extra > MIN_FRAGMENT) {
		const tail = after(b, bytes);
		tail.bytes = extra;
		tail.tag = FREE;
		tail.user = null;
		tail.prev = b;
		tail.next = b.next;
		tail.next.prev = tail;
		b.next = tail;
		b.bytes = bytes;
	};
	if (user == null && tag >= PURGE)
		fail(cstr("Z_Malloc: an owner is required for purgable blocks\0"));
	b.user = user;
	b.tag = tag;
	const p = data(b);
	if (user != null) *(user as *nullable *opaque) = p;
	mainzone.rover = b.next;
	b.id = MAGIC;
	return p;
};

export @symbol("Z_FreeTags") fn free_tags(low: int, high: int) void = {
	const head = &mainzone.head;
	for (let b = head.next; b != head) {
		const next = b.next;
		if (b.tag != FREE && b.tag >= low && b.tag <= high) release(data(b));
		b = next;
	};
};

export @symbol("Z_ChangeTag2") fn change_tag(p: *opaque, tag: int,
		file: *[*]u8, line: int) void = {
	const b = header(p);
	if (b.id != MAGIC)
		fail(cstr("%s:%i: Z_ChangeTag: block without a ZONEID!\0"), file, line);
	if (tag >= PURGE && b.user == null)
		fail(cstr("%s:%i: Z_ChangeTag: an owner is required for purgable blocks\0"), file, line);
	b.tag = tag;
};

export @symbol("Z_ChangeUser") fn change_user(p: *opaque, user: *nullable *opaque) void = {
	const b = header(p);
	if (b.id != MAGIC)
		fail(cstr("Z_ChangeUser: Tried to change user for invalid block!\0"));
	b.user = user;
	*user = p;
};

export @symbol("Z_FreeMemory") fn available() int = {
	const head = &mainzone.head;
	let count = 0;
	for (let b = head.next; b != head; b = b.next) {
		if (b.tag == FREE || b.tag >= PURGE) count += b.bytes;
	};
	return count;
};

export @symbol("Z_ZoneSize") fn capacity() uint = mainzone.bytes: uint;

fn report(f: nullable *opaque, strict: bool, message: str) void = {
	if (strict) fail(cstr("Z_CheckHeap: %s\n\0"), cstr(message));
	if (f == null) print(cstr("ERROR: %s\n\0"), cstr(message))
	else write(f as *opaque, cstr("ERROR: %s\n\0"), cstr(message));
};

fn inspect(f: nullable *opaque, low: int, high: int, strict: bool) void = {
	const z = mainzone;
	const title = cstr("zone size: %i  location: %p\n\0");
	const fmt = cstr("block:%p    size:%7i    user:%p    tag:%3i\n\0");
	if (f != null) write(f as *opaque, title, z.bytes, z)
	else if (!strict) {
		print(title, z.bytes, z);
		print(cstr("tag range: %i to %i\n\0"), low, high);
	};
	for (let b = z.head.next; b != &z.head; b = b.next) {
		if (f != null) write(f as *opaque, fmt, b, b.bytes, b.user, b.tag)
		else if (!strict && b.tag >= low && b.tag <= high)
			print(fmt, b, b.bytes, b.user, b.tag);
		if (b.next == &z.head) break;
		if (after(b, b.bytes) != b.next)
			report(f, strict, "block size does not touch the next block\0");
		if (b.next.prev != b)
			report(f, strict, "next block doesn't have proper back link\0");
		if (b.tag == FREE && b.next.tag == FREE)
			report(f, strict, "two consecutive free blocks\0");
	};
};

export @symbol("Z_CheckHeap") fn check() void = inspect(null, 0, 0, true);
export @symbol("Z_DumpHeap") fn dump(low: int, high: int) void = inspect(null, low, high, false);
export @symbol("Z_FileDumpHeap") fn file_dump(f: *opaque) void = inspect(f, 0, 0, false);
