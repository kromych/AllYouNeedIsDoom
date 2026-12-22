// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def LEVEL: int = 5;
def RADIUS: int = 32 * 65536;
export type bytes = *[*]u8;
export type point = struct { x: i16, y: i16, angle: i16, kind: i16, options: i16 };
export type vertex = struct { x: int, y: int };
export type box = struct { top: int, bottom: int, left: int, right: int };
export type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
export type sector = struct {
	floor: int, ceiling: int, flat: i16, sky: i16, light: i16, special: i16, tag: i16,
	heard: int, target: nullable *opaque, blocks: box, origin: origin,
	valid: int, things: nullable *opaque,
	action: nullable *opaque, count: int, walls: *[*]*wall,
};
export type side = struct { dx: int, dy: int, top: i16, bottom: i16, middle: i16, area: *sector };
export type wall = struct {
	a: *vertex, b: *vertex, dx: int, dy: int, flags: i16, special: i16, tag: i16,
	faces: [2]i16, bounds: box, slope: int, front: *sector, back: nullable *sector,
	valid: int, data: nullable *opaque,
};
export type segment = struct {
	a: *vertex, b: *vertex, delta: int, angle: uint,
	face: *side, line: *wall, front: *sector, back: nullable *sector,
};
export type leaf = struct { area: *sector, count: i16, first: i16 };
export type node = struct { plane: [4]int, bounds: [2][4]int, children: [2]u16 };
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: nullable *opaque, header: [20]u8, z: int, inventory: [184]u8,
	kills: int, items: int, secrets: int, message: uintptr,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
type summary = struct { fields: [7]int, frags: int, par: int };

export let numvertexes = 0;
export let numsegs = 0;
export let numsectors = 0;
export let numsubsectors = 0;
export let numnodes = 0;
export let numlines = 0;
export let numsides = 0;
export let vertexes = 0: uintptr: *[*]vertex;
export let segs = 0: uintptr: *[*]segment;
export let sectors = 0: uintptr: *[*]sector;
export let subsectors = 0: uintptr: *[*]leaf;
export let nodes = 0: uintptr: *[*]node;
export let lines = 0: uintptr: *[*]wall;
export let sides = 0: uintptr: *[*]side;
export let bmapwidth = 0;
export let bmapheight = 0;
export let bmaporgx = 0;
export let bmaporgy = 0;
export let blockmap = 0: uintptr: *[*]i16;
export let blockmaplump = 0: uintptr: *[*]i16;
export let blocklinks = 0: uintptr: *[*]nullable *opaque;
export let rejectmatrix = 0: uintptr: bytes;
export let deathmatchstarts: [10]point = [point { ... }...];
export let playerstarts: [4]point = [point { ... }...];
export let deathmatch_p = 0: uintptr: *point;
let total = 0;
let null_sector: [16]u64 = [0...];
let initialized = false;
let totalkills: int;
let totalitems: int;
let totalsecret: int;
let consoleplayer: int;
let players: [4]player;
let playeringame: [4]int;
let wminfo: summary;
let gamemode: int;
let leveltime: int;
let bodyqueslot: int;
let deathmatch: int;
let iquehead: int;
let iquetail: int;
let precache: int;
let sprnames: [139]bytes;

@symbol("W_LumpLength") fn length(id: int) int;
@symbol("W_ReadLump") fn read(id: int, dest: *opaque) void;
@symbol("W_CacheLumpNum") fn cache(id: int, tag: int) *opaque;
@symbol("W_ReleaseLumpNum") fn release(id: int) void;
@symbol("W_GetMap") fn find(name: bytes) int;
@symbol("I_Error") fn fail(msg: bytes, ...) never;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *opaque;
@symbol("Z_FreeTags") fn free_level(low: int, high: int) void;
@symbol("memset") fn fill(p: *opaque, c: int, n: size) *opaque;
@symbol("R_TextureNumForName") fn texture(name: bytes) int;
@symbol("R_FlatNumForName") fn flat(name: bytes) int;
@symbol("I_GetMemoryValue") fn memory(delta: uint, value: *int, n: int) int;
@symbol("FixedDiv") fn divide(a: int, b: int) int;
@symbol("M_ClearBox") fn clear(b: *box) void;
@symbol("M_AddToBox") fn extend(b: *box, x: int, y: int) void;
@symbol("M_CheckParm") fn option(name: bytes) int;
@symbol("DoomWarnInt") fn warn(msg: bytes, n: int) void;
@symbol("DoomFormatInt") fn format(dest: bytes, n: size, pattern: bytes, value: int) void;
@symbol("P_SpawnMapThing") fn spawn(at: *point) void;
@symbol("G_DeathMatchSpawnPlayer") fn random_start(id: int) void;
@symbol("S_Start") fn start_audio() void;
@symbol("P_InitThinkers") fn init_thinkers() void;
@symbol("P_SpawnSpecials") fn specials() void;
@symbol("R_ClearArt") fn clear_art() void;
@symbol("R_PrecacheLevel") fn preload() void;
@symbol("P_InitSwitchList") fn switches() void;
@symbol("P_InitPicAnims") fn animations() void;
@symbol("R_InitSprites") fn sprites(names: *[*]bytes) void;
fn cstr(s: str) bytes = *(&s: *bytes);
fn allocate(n: int, stride: size) *opaque = {
	const count = (n: size)*stride;
	return fill(zone(count: int, LEVEL, null), 0, count);
};
fn fixed(x: i16) int = (x: int)<<16;
fn min(x: int, y: int) int = if (x < y) x else y;
fn max(x: int, y: int) int = if (x > y) x else y;

// WAD records contain little-endian words, including the eight-byte names.
export @symbol("P_LoadVertexes") fn vertices(id: int) void = {
	numvertexes = length(id)/4;
	vertexes = allocate(numvertexes, size(vertex)): *[*]vertex;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numvertexes; i += 1) {
		vertexes[i] = vertex { x = fixed(src[2*i]), y = fixed(src[2*i+1]) };
	};
	release(id);
};

export @symbol("GetSectorAtNullAddress") fn glass() *sector = {
	const s = &null_sector: *sector;
	if (!initialized) {
		memory(0, &s.floor, 4);
		memory(4, &s.ceiling, 4);
		initialized = true;
	};
	return s;
};

export @symbol("P_LoadSectors") fn rooms(id: int) void = {
	numsectors = length(id)/26;
	sectors = allocate(numsectors, size(sector)): *[*]sector;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numsectors; i += 1) {
		const s = &sectors[i], j = i*13;
		s.floor = fixed(src[j]);
		s.ceiling = fixed(src[j+1]);
		s.flat = flat(&src[j+2]: bytes): i16;
		s.sky = flat(&src[j+6]: bytes): i16;
		s.light = src[j+10];
		s.special = src[j+11];
		s.tag = src[j+12];
	};
	release(id);
};

export @symbol("P_LoadSideDefs") fn faces(id: int) void = {
	numsides = length(id)/30;
	sides = allocate(numsides, size(side)): *[*]side;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numsides; i += 1) {
		const s = &sides[i], j = i*15;
		s.dx = fixed(src[j]);
		s.dy = fixed(src[j+1]);
		s.top = texture(&src[j+2]: bytes): i16;
		s.bottom = texture(&src[j+6]: bytes): i16;
		s.middle = texture(&src[j+10]: bytes): i16;
		s.area = &sectors[src[j+14]];
	};
	release(id);
};

export @symbol("P_LoadLineDefs") fn walls(id: int) void = {
	numlines = length(id)/14;
	lines = allocate(numlines, size(wall)): *[*]wall;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numlines; i += 1) {
		const w = &lines[i], j = i*7;
		const a = &vertexes[src[j]], b = &vertexes[src[j+1]];
		w.a = a;
		w.b = b;
		w.dx = b.x-a.x;
		w.dy = b.y-a.y;
		w.flags = src[j+2];
		w.special = src[j+3];
		w.tag = src[j+4];
		w.slope = if (w.dx == 0) 1 else if (w.dy == 0) 0
			else if (divide(w.dy, w.dx) > 0) 2 else 3;
		w.bounds = box {
			top = max(a.y, b.y), bottom = min(a.y, b.y),
			left = min(a.x, b.x), right = max(a.x, b.x),
		};
		w.faces[0] = src[j+5];
		w.faces[1] = src[j+6];
		if (w.faces[0] >= 0) w.front = sides[w.faces[0]].area;
		if (w.faces[1] >= 0) w.back = sides[w.faces[1]].area;
	};
	release(id);
};

export @symbol("P_LoadSegs") fn segments(id: int) void = {
	numsegs = length(id)/12;
	segs = allocate(numsegs, size(segment)): *[*]segment;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numsegs; i += 1) {
		const s = &segs[i], j = i*6;
		s.a = &vertexes[src[j]];
		s.b = &vertexes[src[j+1]];
		s.angle = fixed(src[j+2]): uint;
		s.delta = fixed(src[j+5]);
		const w = &lines[src[j+3]], n = src[j+4]: int;
		s.line = w;
		s.face = &sides[w.faces[n]];
		s.front = s.face.area;
		if ((w.flags & 4) != 0) {
			const other = w.faces[n^1]: int;
			s.back = if (other < 0 || other >= numsides) glass() else sides[other].area;
		};
	};
	release(id);
};

export @symbol("P_LoadSubsectors") fn leaves(id: int) void = {
	numsubsectors = length(id)/4;
	subsectors = allocate(numsubsectors, size(leaf)): *[*]leaf;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numsubsectors; i += 1) {
		subsectors[i].count = src[i*2];
		subsectors[i].first = src[i*2+1];
	};
	release(id);
};

export @symbol("P_LoadNodes") fn branches(id: int) void = {
	numnodes = length(id)/28;
	nodes = allocate(numnodes, size(node)): *[*]node;
	const src = cache(id, 1): *[*]i16;
	for (let i = 0; i < numnodes; i += 1) {
		const n = &nodes[i], j = i*14;
		for (let k = 0; k < 4; k += 1) {
			n.plane[k] = fixed(src[j+k]);
			n.bounds[0][k] = fixed(src[j+k+4]);
			n.bounds[1][k] = fixed(src[j+k+8]);
		};
		n.children[0] = src[j+12]: u16;
		n.children[1] = src[j+13]: u16;
	};
	release(id);
};

export @symbol("P_LoadBlockMap") fn grid(id: int) void = {
	const n = length(id);
	if (n < 8) fail(cstr("Short BLOCKMAP header\0"));
	blockmaplump = zone(n, LEVEL, null): *[*]i16;
	read(id, blockmaplump);
	blockmap = &blockmaplump[4]: *[*]i16;
	bmaporgx = fixed(blockmaplump[0]);
	bmaporgy = fixed(blockmaplump[1]);
	bmapwidth = blockmaplump[2]: int;
	bmapheight = blockmaplump[3]: int;
	const cells = bmapwidth * bmapheight;
	let words = n / 2;
	if (bmapwidth <= 0 || bmapheight <= 0 || cells >= words - 4)
		fail(cstr("Invalid BLOCKMAP dimensions\0"));
	// Cell lists can overlap. Exclude trailing padding, then check the pool once.
	for (words > cells + 4 && blockmaplump[words - 1] != -1) words -= 1;
	if (words == cells + 4) fail(cstr("Unterminated BLOCKMAP list\0"));
	for (let i = 0; i < cells; i += 1) {
		const start = blockmap[i]: int;
		if (start < cells + 4 || start >= words) fail(cstr("Invalid BLOCKMAP offset\0"));
	};
	const line_count = length(id - 8) / 14; // LINEDEFS
	for (let i = cells + 4; i < words; i += 1) {
		const line = blockmaplump[i]: int;
		if (line < -1 || line >= line_count) fail(cstr("Invalid BLOCKMAP line\0"));
	};
	blocklinks = allocate(cells, size(uintptr)): *[*]nullable *opaque;
};

fn append_wall(s: *sector, w: *wall) void = {
	s.walls[s.count] = w;
	s.count += 1;
};

fn bounds(s: *sector) void = {
	let b = box { ... };
	clear(&b);
	for (let i = 0; i < s.count; i += 1) {
		const w = s.walls[i];
		extend(&b, w.a.x, w.a.y);
		extend(&b, w.b.x, w.b.y);
	};
	s.origin.x = (b.right+b.left)/2;
	s.origin.y = (b.top+b.bottom)/2;
	s.blocks.top = min((b.top-bmaporgy+RADIUS)>>23, bmapheight-1);
	s.blocks.bottom = max((b.bottom-bmaporgy-RADIUS)>>23, 0);
	s.blocks.right = min((b.right-bmaporgx+RADIUS)>>23, bmapwidth-1);
	s.blocks.left = max((b.left-bmaporgx-RADIUS)>>23, 0);
};

export @symbol("P_GroupLines") fn group() void = {
	for (let i = 0; i < numsubsectors; i += 1) {
		const s = &subsectors[i];
		s.area = segs[s.first].face.area;
	};
	total = numlines;
	for (let i = 0; i < numlines; i += 1) {
		const w = &lines[i];
		w.front.count += 1;
		if (w.back != null && w.back != w.front) {
			(w.back as *sector).count += 1;
			total += 1;
		};
	};
	// Keep the original ordering within a single block of line pointers.
	const buffer = allocate(total, size(*wall)): *[*]*wall;
	let used = 0;
	for (let i = 0; i < numsectors; i += 1) {
		const s = &sectors[i];
		s.walls = &buffer[used]: *[*]*wall;
		used += s.count;
		s.count = 0;
	};
	for (let i = 0; i < numlines; i += 1) {
		const w = &lines[i];
		append_wall(w.front, w);
		if (w.back != null && w.back != w.front) append_wall(w.back as *sector, w);
	};
	for (let i = 0; i < numsectors; i += 1) bounds(&sectors[i]);
};

fn reject(id: int) void = {
	const n = (numsectors*numsectors+7)/8, bytes_in = length(id);
	if (bytes_in >= n) {
		rejectmatrix = cache(id, LEVEL): bytes;
		return;
	};
	rejectmatrix = zone(n, LEVEL, &rejectmatrix): bytes;
	read(id, rejectmatrix);
	// Reproduce the next DOS zone header without reading beyond the lump.
	const pad = [total*4+24, 0, 50, 0x1d4a11];
	const missing = n-bytes_in;
	for (let i = 0; i < min(missing, 16); i += 1) {
		rejectmatrix[bytes_in+i] = (pad[i/4]>>((i%4)*8)): u8;
	};
	if (missing > 16) {
		warn(cstr("PadRejectArray: REJECT lump too short to pad! (%i > 16)\n\0"), missing);
		const value = if (option(cstr("-reject_pad_with_ff\0")) != 0) 255 else 0;
		fill(&rejectmatrix[bytes_in+16], value, (missing-16): size);
	};
};

fn sequel(kind: i16) bool = switch (kind) {
case 64, 65, 66, 67, 68, 69, 71, 84, 88, 89 => yield true;
case => yield false;
};

export @symbol("P_LoadThings") fn things(id: int) void = {
	const src = cache(id, 1): *[*]point;
	const count = length(id)/10;
	for (let i = 0; i < count; i += 1) {
		let at = src[i];
		if (gamemode != 2 && sequel(at.kind)) break;
		spawn(&at);
	};
	release(id);
};

fn map_id(episode: int, map: int) int = {
	let name: [9]u8 = [0...];
	if (gamemode == 2) {
		format(&name: bytes, 9, cstr("MAP%02i\0"), map);
	} else {
		name[0] = 69;
		name[1] = (48+episode): u8;
		name[2] = 77;
		name[3] = (48+map): u8;
	};
	return find(&name: bytes);
};

export @symbol("P_SetupLevel") fn setup(episode: int, map: int, mask: int, skill: int) void = {
	totalkills = 0;
	totalitems = 0;
	totalsecret = 0;
	wminfo.frags = 0;
	wminfo.par = 180;
	for (let i = 0; i < 4; i += 1) {
		players[i].kills = 0;
		players[i].items = 0;
		players[i].secrets = 0;
	};
	players[consoleplayer].z = 1;
	start_audio();
	clear_art(); // Demo playback skips the optional preload.
	free_level(LEVEL, 6);
	init_thinkers();

	const id = map_id(episode, map);
	leveltime = 0;
	grid(id+10);
	vertices(id+4);
	rooms(id+8);
	faces(id+3);
	walls(id+2);
	leaves(id+6);
	branches(id+7);
	segments(id+5);
	group();
	reject(id+9);

	bodyqueslot = 0;
	deathmatch_p = &deathmatchstarts[0];
	things(id+1);
	if (deathmatch != 0) {
		for (let i = 0; i < 4; i += 1) {
			if (playeringame[i] == 0) continue;
			players[i].body = null;
			random_start(i);
		};
	};
	iquehead = 0;
	iquetail = 0;
	specials();
	if (precache != 0) preload();
};

export @symbol("P_Init") fn init() void = {
	switches();
	animations();
	sprites(&sprnames: *[*]bytes);
};
