// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def STATIC: int = 1;
def CACHE: int = 8;
export type bytes = *[*]u8;
type ints = *[*]int;
type patch = struct { x: i16, y: i16, lump: int };
type texture = struct {
	name: [8]u8, width: i16, height: i16, index: int, next: nullable *texture,
	count: i16, first: patch,
};
type sprite = struct { count: int, frames: *[*]frame };
type frame = struct { rotate: int, lumps: [8]i16, flips: [8]u8 };
type node = struct { prev: *node, next: *node, action: uintptr };
type actor = struct { links: node, pos: [3]int, chain: [2]uintptr, angle: uint, sprite: int };
type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
type sector = struct {
	heights: [2]int, floor: i16, ceiling: i16, data: [3]i16, heard: int, target: uintptr,
	bounds: [4]int, origin: origin, valid: int, things: uintptr, action: uintptr,
	count: int, lines: uintptr,
};
type side = struct { origin: [2]int, top: i16, bottom: i16, middle: i16, area: *sector };

export let firstflat: int = 0;
export let lastflat: int = 0;
export let numflats: int = 0;
export let firstspritelump: int = 0;
export let lastspritelump: int = 0;
export let numspritelumps: int = 0;
export let numtextures: int = 0;
export let texturewidthmask: *[*]int = 0: uintptr: *[*]int;
export let textureheight: *[*]int = 0: uintptr: *[*]int;
export let texturecompositesize: *[*]int = 0: uintptr: *[*]int;
export let texturecolumnlump: *[*]*[*]i16 = 0: uintptr: *[*]*[*]i16;
export let texturecolumnofs: *[*]*[*]u16 = 0: uintptr: *[*]*[*]u16;
export let texturetranslation: *[*]int = 0: uintptr: *[*]int;
export let flattranslation: *[*]int = 0: uintptr: *[*]int;
export let spritewidth: *[*]int = 0: uintptr: *[*]int;
export let spriteoffset: *[*]int = 0: uintptr: *[*]int;
export let spritetopoffset: *[*]int = 0: uintptr: *[*]int;
export let colormaps: bytes = 0: uintptr: bytes;
export let flatmemory: int = 0;
export let texturememory: int = 0;
export let spritememory: int = 0;
let textures: *[*]*texture = 0: uintptr: *[*]*texture;
let buckets: *[*]nullable *texture = 0: uintptr: *[*]nullable *texture;
let cache: *[*]nullable *opaque = 0: uintptr: *[*]nullable *opaque;

let demoplayback: int;
let skytexture: int;
let numsectors: int;
let sectors: *[*]sector;
let numsides: int;
let sides: *[*]side;
let numsprites: int;
let sprites: *[*]sprite;
let thinkercap: node;

@symbol("P_MobjThinker") fn tick(m: *actor) void;
@symbol("W_LumpLength") fn length(lump: int) int;
@symbol("W_GetNumForName") fn require(s: bytes) int;
@symbol("W_CheckNumForName") fn lookup(s: bytes) int;
@symbol("W_LumpNameHash") fn hash(s: bytes) uint;
@symbol("W_CacheLumpNum") fn load(lump: int, tag: int) bytes;
@symbol("W_ReleaseLumpNum") fn drop(lump: int) void;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *nullable *opaque) *opaque;
@symbol("Z_Free") fn release(p: *opaque) void;
@symbol("Z_ChangeTag2") fn retag(p: *opaque, tag: int, file: bytes, line: int) void;
@symbol("I_Error") fn fail(s: bytes, ...) never;
@symbol("I_ConsoleStdout") fn console() int;
@symbol("strncasecmp") fn compare(a: bytes, b: bytes, n: size) int;
fn putchar(c: int) int;
fn puts(s: bytes) int;

fn cstr(s: str) bytes = *(&s: *bytes);
fn allocate(n: int) *opaque = zone(n, STATIC, null);
fn zeroes(n: int) bytes = {
	const p = allocate(n): bytes;
	for (let i = 0; i < n; i += 1) p[i] = 0;
	return p;
};
fn add(src: bytes, n: int) bytes = &src[n]: bytes;
fn short(src: bytes, n: int) int =
	(((src[n]: u16) | ((src[n+1]: u16) << 8)): i16): int;
fn longword(src: bytes, n: int) int =
	(short(src, n) & 65535) | (short(src, n+2) << 16);
fn pieces(t: *texture) *[*]patch = &t.first: *[*]patch;
fn min(a: int, b: int) int = if (a < b) a else b;
fn max(a: int, b: int) int = if (a > b) a else b;

export @symbol("R_DrawColumnInCache") fn paint(src: bytes, dst: bytes, y: int, height: int) void = {
	for (src[0] != 255) {
		const pos = y+(src[0]: int), n = src[1]: int;
		const first = max(pos, 0), last = min(pos+n, height);
		// Even a clipped post starts at the first source pixel.
		for (let i = first; i < last; i += 1) dst[i] = src[3+i-first];
		src = add(src, n+4);
	};
};

// First count the contributing patches. Only overlapping columns need a cache.
export @symbol("R_GenerateLookup") fn index_columns(id: int) void = {
	const t = textures[id], width = t.width: int;
	cache[id] = null;
	texturecompositesize[id] = 0;
	const counts = zeroes(width);
	const lumps = texturecolumnlump[id], starts = texturecolumnofs[id];
	for (let i = 0; i < (t.count: int); i += 1) {
		const p = pieces(t)[i], image = load(p.lump, CACHE);
		const left = p.x: int, end = min(width, left+short(image, 0));
		for (let x = max(0, left); x < end; x += 1) {
			counts[x] += 1;
			lumps[x] = p.lump: i16;
			starts[x] = (longword(image, 8+4*(x-left))+3): u16;
		};
	};
	for (let x = 0; x < width; x += 1) {
		if (counts[x] == 0) {
			puts(cstr("R_GenerateLookup: column without a patch\0"));
			break;
		};
		if (counts[x] == 1) continue;
		lumps[x] = -1;
		starts[x] = texturecompositesize[id]: u16;
		texturecompositesize[id] += t.height: int;
		if (texturecompositesize[id] > 65536) fail(cstr("R_GenerateLookup: texture exceeds 64k\0"));
	};
	release(counts);
};

export @symbol("R_GenerateComposite") fn compose(id: int) void = {
	const t = textures[id];
	const block = zone(texturecompositesize[id], STATIC, &cache[id]): bytes;
	for (let i = 0; i < (t.count: int); i += 1) {
		const p = pieces(t)[i], image = load(p.lump, CACHE);
		const left = p.x: int, end = min(t.width: int, left+short(image, 0));
		for (let x = max(0, left); x < end; x += 1) {
			if (texturecolumnlump[id][x] >= 0) continue;
			const col = add(image, longword(image, 8+4*(x-left)));
			paint(col, add(block, texturecolumnofs[id][x]: int), p.y: int, t.height: int);
		};
	};
	retag(block, CACHE, cstr("r_data.ha\0"), 0);
};

export @symbol("R_GetColumn") fn column(id: int, x: int) bytes = {
	x &= texturewidthmask[id];
	const lump = texturecolumnlump[id][x]: int, pos = texturecolumnofs[id][x]: int;
	if (lump > 0) return add(load(lump, CACHE), pos);
	if (cache[id] == null) compose(id);
	return add((cache[id] as *opaque): bytes, pos);
};

fn bucket(name: bytes) uint = hash(name) % (numtextures: uint);

fn index_names() void = {
	buckets = zeroes(numtextures*(size(uintptr): int)): *[*]nullable *texture;
	// Prepend in reverse order so the first texture with a given name wins.
	for (let i = numtextures-1; i >= 0; i -= 1) {
		const t = textures[i], key = bucket(&t.name[0]: bytes);
		t.index = i;
		t.next = buckets[key];
		buckets[key] = t;
	};
};

fn identity(n: int) ints = {
	const table = allocate((n+1)*4): ints;
	for (let i = 0; i < n; i += 1) table[i] = i;
	return table;
};

fn patch_names(count: *int) ints = {
	const id = require(cstr("PNAMES\0")), src = load(id, STATIC);
	*count = longword(src, 0);
	const list = allocate(*count*4): ints;
	let name: [9]u8 = [0...];
	for (let i = 0; i < *count; i += 1) {
		for (let j = 0; j < 8; j += 1) name[j] = src[4+8*i+j];
		list[i] = lookup(&name[0]: bytes);
	};
	drop(id);
	return list;
};

fn parse(id: int, src: bytes, available: int, list: ints, count: int) void = {
	const n = short(src, 20), width = short(src, 12), height = short(src, 14);
	if (n < 1 || n > (available-22)/10 || width < 1 || height < 1)
		fail(cstr("R_InitTextures: bad texture dimensions or patch count\0"));
	const t = allocate((size(texture): int)+(n-1)*(size(patch): int)): *texture;
	textures[id] = t;
	t.width = width: i16;
	t.height = height: i16;
	t.count = n: i16;
	for (let j = 0; j < 8; j += 1) t.name[j] = src[j];
	for (let j = 0; j < n; j += 1) {
		const k = 22+10*j, ref = short(src, k+4);
		if (ref < 0 || ref >= count || list[ref] < 0)
			fail(cstr("R_InitTextures: missing patch in texture\0"));
		pieces(t)[j] = patch { x = short(src, k): i16, y = short(src, k+2): i16,
			lump = list[ref] };
	};
	texturecolumnlump[id] = allocate(width*2): *[*]i16;
	texturecolumnofs[id] = allocate(width*2): *[*]u16;
	let power = 1;
	for (power*2 <= width) power *= 2;
	texturewidthmask[id] = power-1;
	textureheight[id] = height << 16;
};

fn directory(src: bytes, limit: int, first: int, count: int, list: ints, names: int) void = {
	if (count < 0 || count > (limit-4)/4) fail(cstr("R_InitTextures: bad directory size\0"));
	for (let i = 0; i < count; i += 1) {
		if (((first+i) & 63) == 0) putchar(46);
		const pos = longword(src, 4+4*i);
		if (pos < 0 || pos > limit-22) fail(cstr("R_InitTextures: bad texture directory\0"));
		parse(first+i, add(src, pos), limit-pos, list, names);
	};
};

export @symbol("R_InitTextures") fn init_textures() void = {
	let names = 0;
	const list = patch_names(&names);
	const id = require(cstr("TEXTURE1\0")), first = load(id, STATIC);
	const n = longword(first, 0);
	const other = lookup(cstr("TEXTURE2\0"));
	let second = first, m = 0;
	if (other >= 0) {
		second = load(other, STATIC);
		m = longword(second, 0);
	};
	numtextures = n+m;
	textures = allocate(numtextures*(size(uintptr): int)): *[*]*texture;
	texturecolumnlump = allocate(numtextures*(size(uintptr): int)): *[*]*[*]i16;
	texturecolumnofs = allocate(numtextures*(size(uintptr): int)): *[*]*[*]u16;
	cache = allocate(numtextures*(size(uintptr): int)): *[*]nullable *opaque;
	texturecompositesize = allocate(numtextures*4): ints;
	texturewidthmask = allocate(numtextures*4): ints;
	textureheight = allocate(numtextures*4): ints;
	const total = require(cstr("S_END\0")) - require(cstr("S_START\0")) - 1;
	if (console() != 0) {
		const slots = (total+63)/64 + (numtextures+63)/64 + 9;
		putchar(91);
		for (let i = 0; i < slots; i += 1) putchar(32);
		putchar(93);
		for (let i = 0; i <= slots; i += 1) putchar(8);
	};
	directory(first, length(id), 0, n, list, names);
	if (other >= 0) directory(second, length(other), n, m, list, names);
	release(list);
	drop(id);
	if (other >= 0) drop(other);
	for (let i = 0; i < numtextures; i += 1) index_columns(i);
	texturetranslation = identity(numtextures);
	index_names();
};

type entry = struct {
	name: [8]u8, file: *opaque, position: uint, length: uint,
	cache: nullable *opaque, next: nullable *entry,
};
let numlumps: uint;
let lumpinfo: *[*]entry;

// Sectors and saves carry signed 16-bit slots. Keep the first range in
// directory order, including markers. Later ranges replace art in place.
type slot = struct { lump: int, next: int };
let slots: [32768]slot = [slot { ... }...];
let heads: [1024]int = [0...];

export @symbol("R_CheckFlatNumForName") fn find_flat(name: bytes) int = {
	if (numflats == 0) return -1;
	for (let i = heads[hash(name)%1024u]; i >= 0; i = slots[i].next) {
		if (compare(&lumpinfo[slots[i].lump].name, name, 8) == 0) return i;
	};
	return -1;
};

export @symbol("R_InitFlats") fn init_flats() void = {
	for (let i = 0; i < 1024; i += 1) heads[i] = -1;
	numflats = 0;
	let start = -1;
	for (let i = 0; i < (numlumps: int); i += 1) {
		const e = &lumpinfo[i];
		if (i > 0 && e.file != lumpinfo[i-1].file) start = -1;
		if (compare(&e.name, cstr("F_START\0"), 8) == 0 ||
			compare(&e.name, cstr("FF_START\0"), 8) == 0) start = i+1;
		if (start < 0 || (compare(&e.name, cstr("F_END\0"), 8) != 0 &&
			compare(&e.name, cstr("FF_END\0"), 8) != 0)) continue;

		firstflat = start;
		lastflat = i-1;
		const base = numflats == 0;
		for (let k = start; k < i; k += 1) {
			const name = &lumpinfo[k].name[0]: bytes;
			let id = if (base) -1 else find_flat(name);
			if (id < 0) {
				if (numflats == 32768) fail(cstr("Too many flats\0"));
				id = numflats;
				numflats += 1;
				const key = hash(name)%1024u;
				slots[id].next = heads[key];
				heads[key] = id;
			};
			slots[id].lump = k;
		};
		start = -1;
	};
	if (numflats == 0) fail(cstr("No flats found\0"));
	flattranslation = identity(numflats);
};

fn checked(id: int) int = {
	if (id < 0 || id >= numflats) fail(cstr("Invalid flat number\0"));
	return id;
};

fn artwork_lump(id: int) int = {
	const lump = slots[id].lump;
	if (length(lump) < 4096) fail(cstr("Incomplete flat %.8s\0"), &lumpinfo[lump].name);
	return lump;
};

export @symbol("R_FlatLump") fn flat_lump(pic: int) int =
	artwork_lump(checked(flattranslation[checked(pic)]));

// Border and finale tiles stay on the named frame.
export @symbol("R_CacheFlat") fn cache_flat(name: bytes) bytes =
	load(artwork_lump(flat(name)), CACHE);

export @symbol("R_InitSpriteLumps") fn init_sprites() void = {
	firstspritelump = require(cstr("S_START\0"))+1;
	lastspritelump = require(cstr("S_END\0"))-1;
	numspritelumps = lastspritelump-firstspritelump+1;
	spritewidth = allocate(numspritelumps*4): ints;
	spriteoffset = allocate(numspritelumps*4): ints;
	spritetopoffset = allocate(numspritelumps*4): ints;
	for (let i = 0; i < numspritelumps; i += 1) {
		if ((i & 63) == 0) putchar(46);
		const p = load(firstspritelump+i, CACHE);
		spritewidth[i] = short(p, 0) << 16;
		spriteoffset[i] = short(p, 4) << 16;
		spritetopoffset[i] = short(p, 6) << 16;
	};
};

export @symbol("R_InitColormaps") fn init_maps() void = {
	colormaps = load(require(cstr("COLORMAP\0")), STATIC);
};

export @symbol("R_InitData") fn init() void = {
	init_textures();
	putchar(46);
	init_flats();
	putchar(46);
	init_sprites();
	putchar(46);
	init_maps();
	init_filter();
};

export @symbol("R_FlatNumForName") fn flat(name: bytes) int = {
	const id = find_flat(name);
	if (id < 0) fail(cstr("Missing flat %.8s\0"), name);
	return id;
};

export @symbol("R_CheckTextureNumForName") fn find(name: bytes) int = {
	if (name[0] == 45) return 0;
	let entry = buckets[bucket(name)];
	for (entry != null) {
		const t = entry as *texture;
		if (compare(&t.name[0]: bytes, name, 8) == 0) return t.index;
		entry = t.next;
	};
	return -1;
};

export @symbol("R_TextureNumForName") fn number(name: bytes) int = {
	const id = find(name);
	if (id < 0) fail(cstr("R_TextureNumForName: texture not found\0"));
	return id;
};

fn fetch(lump: int) int = {
	load(lump, CACHE);
	return length(lump);
};

export @symbol("R_PrecacheLevel") fn preload() void = {
	if (demoplayback != 0) return;
	const flats = zeroes(numflats);
	for (let i = 0; i < numsectors; i += 1) {
		flats[checked(sectors[i].floor)] = 1;
		flats[checked(sectors[i].ceiling)] = 1;
	};
	flatmemory = 0;
	for (let i = 0; i < numflats; i += 1) {
		if (flats[i] != 0) flatmemory += fetch(slots[i].lump);
	};
	release(flats);

	const walls = zeroes(numtextures);
	for (let i = 0; i < numsides; i += 1) {
		walls[sides[i].top] = 1;
		walls[sides[i].middle] = 1;
		walls[sides[i].bottom] = 1;
	};
	walls[skytexture] = 1;
	texturememory = 0;
	for (let i = 0; i < numtextures; i += 1) {
		if (walls[i] == 0) continue;
		const t = textures[i];
		for (let j = 0; j < (t.count: int); j += 1)
			texturememory += fetch(pieces(t)[j].lump);
	};
	release(walls);

	const things = zeroes(numsprites);
	for (let p = thinkercap.next; p != &thinkercap; p = p.next) {
		if (p.action == (&tick: uintptr)) things[(p: *actor).sprite] = 1;
	};
	spritememory = 0;
	for (let i = 0; i < numsprites; i += 1) {
		if (things[i] == 0) continue;
		const s = sprites[i];
		for (let j = 0; j < s.count; j += 1) {
			for (let k = 0; k < 8; k += 1)
				spritememory += fetch(firstspritelump+(s.frames[j].lumps[k]: int));
		};
	};
	release(things);
};

export type image = struct { pixels: *[*]u16, w: int, h: int, id: int, shift: int };
let art_shift: int;

// Cache one scale per picture. Walls have texture numbers, whereas sprites
// and floors have lump numbers. Check the full key before reusing a slot.
let images: [12288]image = [image { pixels = 0: uintptr: *[*]u16, ... }...];
export let flat_pixels: *[*]u16 = 0: uintptr: *[*]u16;
@symbol("malloc") fn reserve(n: size) nullable *opaque;
@symbol("free") fn dispose(p: *opaque) void;

export @symbol("R_ClearArt") fn clear_art() void = {
	for (let i = 0; i < 12288; i += 1) {
		if (images[i].w == 0) continue;
		dispose(images[i].pixels);
		images[i].w = 0;
	};
	flat_pixels = 0: uintptr: *[*]u16;
};

fn resize(img: *image, w: int, h: int) void = {
	if (w <= 0 || h <= 0 || w > 32768 || h > 32768 || w > 67108864/h)
		fail(cstr("Invalid artwork size\0"));
	const p = reserve((2*w*h): size);
	if (p == null) fail(cstr("Out of memory for artwork\0"));
	img.pixels = (p as *opaque): *[*]u16;
	img.w = w;
	img.h = h;
};

fn lookup_art(base: int, id: int, w: int, h: int) *image = {
	const img = &images[base + (id & 4095)];
	if (img.w != 0) {
		if (img.id == id && img.shift == art_shift) return img;
		dispose(img.pixels);
	};
	resize(img, w, h);
	img.id = id;
	img.shift = 0;
	for (let i = 0; i < w*h; i += 1) img.pixels[i] = 65535;
	return img;
};

// Indexed MMPX, adapted from McGuire and Gagiu (2021).
// https://jcgt.org/published/0010/02/04/
@symbol("R_GetFilterPreference") fn filter_preference() int;
let mmpx: bool = false;
let brightness: [256]u16 = [0...];

fn init_filter() void = {
	mmpx = filter_preference() != 0;
	if (!mmpx) return;
	// Use PLAYPAL before gamma, lighting and damage flashes.
	const id = require(cstr("PLAYPAL\0"));
	if (length(id) < 768) fail(cstr("Incomplete PLAYPAL\0"));
	const p = load(id, CACHE);
	for (let i = 0; i < 256; i += 1)
		brightness[i] = (p[3*i]: u16) + (p[3*i+1]: u16) + (p[3*i+2]: u16);
};

fn light(c: u16) u16 = if (c == 65535) c else brightness[c];

fn sample(src: *[*]u16, w: int, h: int, tile: bool, x: int, y: int) u16 = {
	if (x < 0 || y < 0 || x >= w || y >= h) {
		if (!tile) return 65535;
		x = (x+3*w) % w;
		y = (y+3*h) % h;
	};
	return src[y*w+x];
};

fn refine(src: *[*]u16, dst: *[*]u16, w: int, h: int, tile: bool) void = {
	// Clockwise sides start at north. Each side starts at corner i and
	// ends at corner j. Apply the slope rules vertically before horizontally.
	const dx: [4]int = [0,1,0,-1], dy: [4]int = [-1,0,1,0];
	const order: [4]int = [0,2,3,1];
	let side: [4]u16 = [0...], diag: [4]u16 = [0...];
	let far: [4]u16 = [0...], quad: [4]u16 = [0...];
	for (let y = 0; y < h; y += 1) {
		for (let x = 0; x < w; x += 1) {
			const c = src[y*w+x];
			for (let i = 0; i < 4; i += 1) {
				const l = (i+3) & 3;
				side[i] = sample(src,w,h,tile,x+dx[i],y+dy[i]);
				diag[i] = sample(src,w,h,tile,x+dx[i]+dx[l],y+dy[i]+dy[l]);
				far[i] = sample(src,w,h,tile,x+2*dx[i],y+2*dy[i]);
				quad[i] = c;
			};
			// Round corners while preserving one-pixel details.
			for (let i = 0; i < 4; i += 1) {
				const j = (i+1) & 3, k = (i+2) & 3, l = (i+3) & 3;
				const ink = side[i];
				if (ink == c || ink != side[l] || ink == side[j] || ink == side[k]) continue;
				const darker = light(ink) <= light(c);
				if (c != diag[i] && (!darker || (c != diag[l] && c != diag[j]))) continue;
				if (ink == diag[i] && darker && c == far[l] && c == far[i]) continue;
				quad[i] = ink;
			};
			// Junctions and pointed tips extend across a pair of corners.
			for (let i = 0; i < 4; i += 1) {
				const j = (i+1) & 3, k = (i+2) & 3, l = (i+3) & 3;
				const ink = side[i];
				if (ink == c || side[k] != c || far[k] != c) continue;
				const join = diag[i] == c && diag[j] == c && side[l] == ink && side[j] == ink &&
					sample(src,w,h,tile,x+3*dx[i],y+3*dy[i]) != ink;
				const tip = light(ink) < light(c) && diag[k] == c && diag[l] == c &&
					side[l] != c && side[j] != c && diag[i] != c && diag[j] != c;
				if (join || tip) {
					quad[i] = ink;
					quad[j] = ink;
				};
			};
			// Continue shallow slopes using the already resolved corners.
			for (let t = 0; t < 4; t += 1) {
				const i = order[t], ink = side[i];
				const j = (i+1) & 3, k = (i+2) & 3, l = (i+3) & 3;
				if (ink == c || ink == side[k] || ink == diag[k] || ink == diag[l]) continue;
				if (diag[i] == ink && side[j] == ink && far[j] == ink && side[l] != ink &&
					sample(src,w,h,tile,x+2*dx[j]-dx[i],y+2*dy[j]-dy[i]) != ink)
					quad[i] = quad[j]
				else if (diag[j] == ink && side[l] == ink && far[l] == ink && side[j] != ink &&
					sample(src,w,h,tile,x+2*dx[l]-dx[i],y+2*dy[l]-dy[i]) != ink)
					quad[j] = quad[i];
			};
			const pos = 4*y*w+2*x;
			dst[pos] = quad[0];
			dst[pos+1] = quad[1];
			dst[pos+2*w] = quad[3];
			dst[pos+2*w+1] = quad[2];
		};
	};
};

// Scale2x compares palette indices. Wrap tiled surfaces, but treat the
// outside of a sprite as transparent, distinct from all 256 palette colors.
fn scale2x(src: *[*]u16, dst: *[*]u16, w: int, h: int, tile: bool) void = {
	for (let y = 0; y < h; y += 1) {
		for (let x = 0; x < w; x += 1) {
			const i = y*w+x, c = src[i];
			const u = if (y > 0) src[i-w] else if (tile) src[i+w*(h-1)] else 65535u16;
			const d = if (y+1 < h) src[i+w] else if (tile) src[x] else 65535u16;
			const l = if (x > 0) src[i-1] else if (tile) src[i+w-1] else 65535u16;
			const r = if (x+1 < w) src[i+1] else if (tile) src[i-w+1] else 65535u16;
			const edge = u != d && l != r;
			const j = 4*y*w+2*x;
			dst[j] = if (edge && u == l) u else c;
			dst[j+1] = if (edge && u == r) u else c;
			dst[j+2*w] = if (edge && d == l) d else c;
			dst[j+2*w+1] = if (edge && d == r) d else c;
		};
	};
};

fn enlarge(img: *image, tile: bool) void = {
	for (img.shift < art_shift; img.shift += 1) {
		const w = img.w, h = img.h, src = img.pixels;
		resize(img, 2*w, 2*h);
		const dst = img.pixels;
		if (mmpx) refine(src, dst, w, h, tile)
		else scale2x(src, dst, w, h, tile);
		dispose(src);
	};
};

fn posts(img: *image, x: int, origin: int, src: bytes) void = {
	for (src[0] != 255) {
		const start = origin+(src[0]: int), n = src[1]: int;
		for (let i = 0; i < n; i += 1) {
			const y = start+i;
			if (y >= 0 && y < img.h) img.pixels[y*img.w+x] = src[i+3]: u16;
		};
		src = add(src, n+4);
	};
};

export @symbol("R_WallArt") fn wall(id: int) *image = {
	const t = textures[id];
	const img = lookup_art(0, id, t.width: int, t.height: int);
	if (img.shift != 0) return img;
	for (let i = 0; i < (t.count: int); i += 1) {
		const p = pieces(t)[i], data = load(p.lump, CACHE);
		const left = p.x: int, end = min(img.w, left+short(data, 0));
		for (let x = max(0, left); x < end; x += 1) {
			posts(img, x, p.y: int, add(data, longword(data, 8+4*(x-left))));
		};
	};
	enlarge(img, true);
	return img;
};

export @symbol("R_SpriteArt") fn sprite_art(id: int, data: bytes) *image = {
	const img = lookup_art(4096, id, short(data, 0), short(data, 2));
	if (img.shift != 0) return img;
	for (let x = 0; x < img.w; x += 1)
		posts(img, x, 0, add(data, longword(data, 8+4*x)));
	enlarge(img, false);
	return img;
};

export @symbol("R_SelectFlat") fn select_flat(id: int, data: bytes) void = {
	const img = lookup_art(8192, id, 64, 64);
	if (img.shift == 0) {
		for (let i = 0; i < 4096; i += 1) img.pixels[i] = data[i]: u16;
		enlarge(img, true);
	};
	flat_pixels = img.pixels;
};
