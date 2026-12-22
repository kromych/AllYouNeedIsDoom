// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const permanent = 1;
const cached = 8;
const Bytes = [*]u8;
const Name = [*]const u8;
const Patch = extern struct { x: i16, y: i16, lump: i32 };
const Texture = extern struct {
    name: [8]u8,
    width: i16,
    height: i16,
    index: i32,
    next: ?*Texture,
    count: i16,
    first: Patch,

    fn pieces(self: *Texture) [*]Patch {
        return @ptrCast(&self.first);
    }
};
const Frame = extern struct { rotate: i32, lumps: [8]i16, flips: [8]u8 };
const Sprite = extern struct { count: i32, frames: [*]Frame };
const Node = extern struct { prev: *Node, next: *Node, action: ?*const fn (*Actor) callconv(.c) void };
const Actor = extern struct { links: Node, pos: [3]i32, chain: [2]usize, angle: u32, sprite: i32 };
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    heights: [2]i32,
    floor: i16,
    ceiling: i16,
    attributes: [3]i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: usize,
    action: usize,
    count: i32,
    walls: usize,
};
const Side = extern struct { origin: [2]i32, top: i16, bottom: i16, middle: i16, area: *Sector };

export var firstflat: i32 = 0;
export var lastflat: i32 = 0;
export var numflats: i32 = 0;
export var firstspritelump: i32 = 0;
export var lastspritelump: i32 = 0;
export var numspritelumps: i32 = 0;
export var numtextures: i32 = 0;
export var texturewidthmask: [*]i32 = undefined;
export var textureheight: [*]i32 = undefined;
export var texturecompositesize: [*]i32 = undefined;
export var texturecolumnlump: [*][*]i16 = undefined;
export var texturecolumnofs: [*][*]u16 = undefined;
export var texturetranslation: [*]i32 = undefined;
export var flattranslation: [*]i32 = undefined;
export var spritewidth: [*]i32 = undefined;
export var spriteoffset: [*]i32 = undefined;
export var spritetopoffset: [*]i32 = undefined;
export var colormaps: Bytes = undefined;
export var flatmemory: i32 = 0;
export var texturememory: i32 = 0;
export var spritememory: i32 = 0;
var textures: [*]*Texture = undefined;
var buckets: [*]?*Texture = undefined;
var cache: [*]?Bytes = undefined;

extern var demoplayback: i32;
extern var skytexture: i32;
extern var numsectors: i32;
extern var sectors: [*]Sector;
extern var numsides: i32;
extern var sides: [*]Side;
extern var numsprites: i32;
extern var sprites: [*]Sprite;
extern var thinkercap: Node;
extern fn P_MobjThinker(m: *Actor) void;
extern fn W_LumpLength(id: i32) i32;
extern fn W_GetNumForName(s: Name) i32;
extern fn W_CheckNumForName(s: Name) i32;
extern fn W_LumpNameHash(s: Name) u32;
extern fn W_CacheLumpNum(id: i32, tag: i32) Bytes;
extern fn W_ReleaseLumpNum(id: i32) void;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*?Bytes) *anyopaque;
extern fn Z_Free(p: *anyopaque) void;
extern fn Z_ChangeTag2(p: Bytes, tag: i32, file: Name, line: i32) void;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;
extern fn I_ConsoleStdout() i32;
extern fn strncasecmp(a: Name, b: Name, n: usize) i32;
extern fn putchar(c: i32) i32;
extern fn puts(s: Name) i32;

fn alloc(comptime T: type, count: usize) [*]T {
    return @ptrCast(@alignCast(Z_Malloc(@intCast(count * @sizeOf(T)), permanent, null)));
}

fn zeroes(n: usize) Bytes {
    const p = alloc(u8, n);
    for (0..n) |i| p[i] = 0;
    return p;
}

fn read16(p: Name) i32 {
    const word = @as(u16, p[0]) | (@as(u16, p[1]) << 8);
    return @as(i16, @bitCast(word));
}

fn read32(p: Name) i32 {
    return (read16(p) & 65535) | (read16(p + 2) << 16);
}

export fn R_DrawColumnInCache(src: Bytes, dst: Bytes, y: i32, height: i32) void {
    var p = src;
    while (p[0] != 255) {
        const pos = y + p[0];
        const first = @max(0, pos);
        const last = @min(height, pos + p[1]);
        var i: i32 = first;
        while (i < last) : (i += 1) dst[@intCast(i)] = p[@intCast(3 + i - first)];
        p += @as(usize, p[1]) + 4;
    }
}

export fn R_GenerateLookup(id: i32) void {
    const k: usize = @intCast(id);
    const t = textures[k];
    const width: usize = @intCast(t.width);
    cache[k] = null;
    texturecompositesize[k] = 0;
    const counts = zeroes(width);
    defer Z_Free(@ptrCast(counts));
    const parts = t.pieces();
    for (0..@as(usize, @intCast(t.count))) |i| {
        const p = parts[i];
        const image = W_CacheLumpNum(p.lump, cached);
        const end = @min(t.width, p.x + read16(image));
        var x: i32 = @max(0, p.x);
        while (x < end) : (x += 1) {
            const j: usize = @intCast(x);
            counts[j] +%= 1;
            texturecolumnlump[k][j] = @truncate(p.lump);
            const start = read32(image + 8 + 4 * @as(usize, @intCast(x - p.x)));
            texturecolumnofs[k][j] = @truncate(@as(u32, @bitCast(start + 3)));
        }
    }
    for (0..width) |x| {
        if (counts[x] == 0) {
            _ = puts("R_GenerateLookup: column without a patch");
            return;
        }
        if (counts[x] == 1) continue;
        texturecolumnlump[k][x] = -1;
        texturecolumnofs[k][x] = @intCast(texturecompositesize[k]);
        texturecompositesize[k] += t.height;
        if (texturecompositesize[k] > 65536) I_Error("R_GenerateLookup: texture exceeds 64k");
    }
}

export fn R_GenerateComposite(id: i32) void {
    const k: usize = @intCast(id);
    const t = textures[k];
    const block: Bytes = @ptrCast(Z_Malloc(texturecompositesize[k], permanent, &cache[k]));
    const parts = t.pieces();
    for (0..@as(usize, @intCast(t.count))) |i| {
        const p = parts[i];
        const image = W_CacheLumpNum(p.lump, cached);
        const end = @min(t.width, p.x + read16(image));
        var x: i32 = @max(0, p.x);
        while (x < end) : (x += 1) {
            const j: usize = @intCast(x);
            if (texturecolumnlump[k][j] >= 0) continue;
            const pos = read32(image + 8 + 4 * @as(usize, @intCast(x - p.x)));
            R_DrawColumnInCache(image + @as(usize, @intCast(pos)), block + texturecolumnofs[k][j], p.y, t.height);
        }
    }
    Z_ChangeTag2(block, cached, "r_data.zig", 0);
}

export fn R_GetColumn(id: i32, col: i32) Bytes {
    const k: usize = @intCast(id);
    const x: usize = @intCast(col & texturewidthmask[k]);
    const lump = texturecolumnlump[k][x];
    const pos = texturecolumnofs[k][x];
    if (lump > 0) return W_CacheLumpNum(lump, cached) + pos;
    if (cache[k] == null) R_GenerateComposite(id);
    return cache[k].? + pos;
}

fn bucket(name: Name) usize {
    return W_LumpNameHash(name) % @as(u32, @intCast(numtextures));
}

fn indexNames() void {
    const n: usize = @intCast(numtextures);
    buckets = alloc(?*Texture, n);
    for (0..n) |i| buckets[i] = null;
    // Prepending in reverse preserves the first occurrence of a name.
    var i = n;
    while (i > 0) {
        i -= 1;
        const t = textures[i];
        const key = bucket(&t.name);
        t.index = @intCast(i);
        t.next = buckets[key];
        buckets[key] = t;
    }
}

fn identity(n: usize) [*]i32 {
    const table = alloc(i32, n + 1);
    for (0..n) |i| table[i] = @intCast(i);
    return table;
}

fn patchNames() []i32 {
    const id = W_GetNumForName("PNAMES");
    const src = W_CacheLumpNum(id, permanent);
    defer W_ReleaseLumpNum(id);
    const count: usize = @intCast(read32(src));
    const list = alloc(i32, count);
    var name: [9]u8 = @splat(0);
    for (0..count) |i| {
        for (0..8) |j| name[j] = src[4 + 8 * i + j];
        list[i] = W_CheckNumForName(&name);
    }
    return list[0..count];
}

fn parse(id: usize, src: Bytes, available: i32, list: []i32) void {
    const count = read16(src + 20);
    const w = read16(src + 12);
    const h = read16(src + 14);
    if (count < 1 or count > @divTrunc(available - 22, 10) or w < 1 or h < 1)
        I_Error("R_InitTextures: invalid dimensions or patch count");
    const n: usize = @intCast(count);
    const t: *Texture = @ptrCast(@alignCast(Z_Malloc(@sizeOf(Texture) + (count - 1) * @sizeOf(Patch), permanent, null)));
    textures[id] = t;
    t.width = @intCast(w);
    t.height = @intCast(h);
    t.count = @intCast(n);
    for (0..8) |j| t.name[j] = src[j];
    const parts = t.pieces();
    for (0..n) |j| {
        const p = src + 22 + 10 * j;
        const ref = read16(p + 4);
        if (ref < 0 or ref >= list.len or list[@intCast(ref)] < 0)
            I_Error("R_InitTextures: missing patch in texture");
        parts[j] = .{ .x = @intCast(read16(p)), .y = @intCast(read16(p + 2)), .lump = list[@intCast(ref)] };
    }
    texturecolumnlump[id] = alloc(i16, @intCast(w));
    texturecolumnofs[id] = alloc(u16, @intCast(w));
    var power: i32 = 1;
    while (power * 2 <= w) power *= 2;
    texturewidthmask[id] = power - 1;
    textureheight[id] = h << 16;
}

fn directory(src: Bytes, limit: i32, first: usize, count: usize, list: []i32) void {
    if (count > @divTrunc(limit - 4, 4)) I_Error("R_InitTextures: bad directory size");
    for (0..count) |i| {
        if ((first + i) & 63 == 0) _ = putchar('.');
        const pos = read32(src + 4 + 4 * i);
        if (pos < 0 or pos > limit - 22) I_Error("R_InitTextures: bad texture directory");
        parse(first + i, src + @as(usize, @intCast(pos)), limit - pos, list);
    }
}

export fn R_InitTextures() void {
    const names = patchNames();
    const id = W_GetNumForName("TEXTURE1");
    const first = W_CacheLumpNum(id, permanent);
    const n: usize = @intCast(read32(first));
    const other = W_CheckNumForName("TEXTURE2");
    const second = if (other < 0) null else W_CacheLumpNum(other, permanent);
    const m: usize = if (second) |p| @intCast(read32(p)) else 0;
    numtextures = @intCast(n + m);
    textures = alloc(*Texture, n + m);
    texturecolumnlump = alloc([*]i16, n + m);
    texturecolumnofs = alloc([*]u16, n + m);
    cache = alloc(?Bytes, n + m);
    texturecompositesize = alloc(i32, n + m);
    texturewidthmask = alloc(i32, n + m);
    textureheight = alloc(i32, n + m);
    const total = W_GetNumForName("S_END") - W_GetNumForName("S_START") - 1;
    if (I_ConsoleStdout() != 0) {
        const dots: usize = @intCast(@divTrunc(total + 63, 64) + @divTrunc(numtextures + 63, 64) + 9);
        _ = putchar('[');
        for (0..dots) |_| _ = putchar(' ');
        _ = putchar(']');
        for (0..dots + 1) |_| _ = putchar(8);
    }
    directory(first, W_LumpLength(id), 0, n, names);
    if (second) |p| directory(p, W_LumpLength(other), n, m, names);
    Z_Free(@ptrCast(names.ptr));
    W_ReleaseLumpNum(id);
    if (other >= 0) W_ReleaseLumpNum(other);
    for (0..n + m) |i| R_GenerateLookup(@intCast(i));
    texturetranslation = identity(n + m);
    indexNames();
}

const Entry = extern struct {
    name: [8]u8,
    file: *anyopaque,
    position: u32,
    length: u32,
    cache: ?*anyopaque,
    next: ?*Entry,
};
extern var numlumps: u32;
extern var lumpinfo: [*]Entry;

// Sectors and saves carry signed 16-bit slots. Preserve the first range,
// including markers. Later ranges replace the artwork in place.
const Slot = struct { lump: i32, next: i32 };
var slots: [32768]Slot = undefined;
var heads: [1024]i32 = undefined;

export fn R_CheckFlatNumForName(name: Name) i32 {
    if (numflats == 0) return -1;
    var i = heads[W_LumpNameHash(name) % heads.len];
    while (i >= 0) {
        const slot = slots[@intCast(i)];
        if (strncasecmp(&lumpinfo[@intCast(slot.lump)].name, name, 8) == 0) return i;
        i = slot.next;
    }
    return -1;
}

export fn R_InitFlats() void {
    @memset(&heads, -1);
    numflats = 0;
    var start: ?usize = null;
    for (lumpinfo[0..numlumps], 0..) |*e, i| {
        if (i > 0 and e.file != lumpinfo[i - 1].file) start = null;
        if (strncasecmp(&e.name, "F_START", 8) == 0 or strncasecmp(&e.name, "FF_START", 8) == 0)
            start = i + 1;
        const first = start orelse continue;
        if (strncasecmp(&e.name, "F_END", 8) != 0 and strncasecmp(&e.name, "FF_END", 8) != 0)
            continue;

        firstflat = @intCast(first);
        lastflat = @intCast(i - 1);
        const base = numflats == 0;
        for (first..i) |k| {
            const name = &lumpinfo[k].name;
            var id: i32 = if (base) -1 else R_CheckFlatNumForName(name);
            if (id < 0) {
                if (numflats == slots.len) I_Error("Too many flats");
                id = numflats;
                numflats += 1;
                const key = W_LumpNameHash(name) % heads.len;
                slots[@intCast(id)].next = heads[key];
                heads[key] = id;
            }
            slots[@intCast(id)].lump = @intCast(k);
        }
        start = null;
    }
    if (numflats == 0) I_Error("No flats found");
    flattranslation = identity(@intCast(numflats));
}

fn checked(id: i32) usize {
    if (id < 0 or id >= numflats) I_Error("Invalid flat number");
    return @intCast(id);
}

fn artworkLump(id: usize) i32 {
    const lump = slots[id].lump;
    if (W_LumpLength(lump) < 4096) I_Error("Incomplete flat %.8s", &lumpinfo[@intCast(lump)].name);
    return lump;
}

export fn R_FlatLump(pic: i32) i32 {
    return artworkLump(checked(flattranslation[checked(pic)]));
}

// Border and finale tiles stay on the named frame.
export fn R_CacheFlat(name: Name) Bytes {
    return W_CacheLumpNum(artworkLump(@intCast(R_FlatNumForName(name))), cached);
}

export fn R_InitSpriteLumps() void {
    firstspritelump = W_GetNumForName("S_START") + 1;
    lastspritelump = W_GetNumForName("S_END") - 1;
    numspritelumps = lastspritelump - firstspritelump + 1;
    const n: usize = @intCast(numspritelumps);
    spritewidth = alloc(i32, n);
    spriteoffset = alloc(i32, n);
    spritetopoffset = alloc(i32, n);
    for (0..n) |i| {
        if (i & 63 == 0) _ = putchar('.');
        const p = W_CacheLumpNum(firstspritelump + @as(i32, @intCast(i)), cached);
        spritewidth[i] = read16(p) << 16;
        spriteoffset[i] = read16(p + 4) << 16;
        spritetopoffset[i] = read16(p + 6) << 16;
    }
}

export fn R_InitColormaps() void {
    colormaps = W_CacheLumpNum(W_GetNumForName("COLORMAP"), permanent);
}

export fn R_InitData() void {
    R_InitTextures();
    _ = putchar('.');
    R_InitFlats();
    _ = putchar('.');
    R_InitSpriteLumps();
    _ = putchar('.');
    R_InitColormaps();
    initFilter();
}

export fn R_FlatNumForName(name: Name) i32 {
    const id = R_CheckFlatNumForName(name);
    if (id < 0) I_Error("Missing flat %.8s", name);
    return id;
}

export fn R_CheckTextureNumForName(name: Name) i32 {
    if (name[0] == '-') return 0;
    var entry = buckets[bucket(name)];
    while (entry) |t| : (entry = t.next) {
        if (strncasecmp(&t.name, name, 8) == 0) return t.index;
    }
    return -1;
}

export fn R_TextureNumForName(name: Name) i32 {
    const id = R_CheckTextureNumForName(name);
    if (id < 0) I_Error("R_TextureNumForName: texture not found");
    return id;
}

fn fetch(id: i32) i32 {
    _ = W_CacheLumpNum(id, cached);
    return W_LumpLength(id);
}

export fn R_PrecacheLevel() void {
    if (demoplayback != 0) return;
    const flats = zeroes(@intCast(numflats));
    for (0..@as(usize, @intCast(numsectors))) |i| {
        flats[checked(sectors[i].floor)] = 1;
        flats[checked(sectors[i].ceiling)] = 1;
    }
    flatmemory = 0;
    for (0..@as(usize, @intCast(numflats))) |i| {
        if (flats[i] != 0) flatmemory += fetch(slots[i].lump);
    }
    Z_Free(@ptrCast(flats));

    const walls = zeroes(@intCast(numtextures));
    for (0..@as(usize, @intCast(numsides))) |i| {
        walls[@intCast(sides[i].top)] = 1;
        walls[@intCast(sides[i].middle)] = 1;
        walls[@intCast(sides[i].bottom)] = 1;
    }
    walls[@intCast(skytexture)] = 1;
    texturememory = 0;
    for (0..@as(usize, @intCast(numtextures))) |i| {
        if (walls[i] == 0) continue;
        const t = textures[i];
        const parts = t.pieces();
        for (0..@as(usize, @intCast(t.count))) |j| texturememory += fetch(parts[j].lump);
    }
    Z_Free(@ptrCast(walls));

    const things = zeroes(@intCast(numsprites));
    var p = thinkercap.next;
    while (p != &thinkercap) : (p = p.next) {
        if (p.action == &P_MobjThinker) {
            const actor: *Actor = @ptrCast(p);
            things[@intCast(actor.sprite)] = 1;
        }
    }
    spritememory = 0;
    for (0..@as(usize, @intCast(numsprites))) |i| {
        if (things[i] == 0) continue;
        const s = sprites[i];
        for (0..@as(usize, @intCast(s.count))) |j| {
            for (0..8) |k| spritememory += fetch(firstspritelump + s.frames[j].lumps[k]);
        }
    }
    Z_Free(@ptrCast(things));
}

const Picture = extern struct {
    pixels: [*]u16 = undefined,
    w: usize = 0,
    h: usize = 0,
    id: i32 = 0,
    shift: u8 = 0,
};
extern var art_shift: u8;

// Keep a single scale for each picture. Separate texture and lump numbers
// and verify the key on every hit, including for WADs with many lumps.
var pictures: [12288]Picture = @splat(.{});
export var flat_pixels: [*]u16 = undefined;
extern fn malloc(bytes: usize) ?[*]u16;
extern fn free(ptr: [*]u16) void;

export fn R_ClearArt() void {
    for (&pictures) |*img| {
        if (img.w != 0) free(img.pixels);
        img.w = 0;
    }
    flat_pixels = undefined;
}

fn resize(img: *Picture, w: usize, h: usize) void {
    if (w == 0 or h == 0 or w > 32768 or h > 32768 or w * h > 67108864)
        I_Error("Invalid artwork size");
    img.pixels = malloc(2 * w * h) orelse I_Error("Out of memory for artwork");
    img.w = w;
    img.h = h;
}

fn lookupArt(base: usize, id: i32, w: i32, h: i32) *Picture {
    const img = &pictures[base + @as(usize, @intCast(id & 4095))];
    if (img.w != 0) {
        if (img.id == id and img.shift == art_shift) return img;
        free(img.pixels);
    }
    if (w <= 0 or h <= 0) I_Error("Invalid artwork size");
    resize(img, @intCast(w), @intCast(h));
    img.id = id;
    img.shift = 0;
    @memset(img.pixels[0 .. img.w * img.h], 65535);
    return img;
}

// Indexed MMPX, adapted from McGuire and Gagiu (2021).
// https://jcgt.org/published/0010/02/04/
extern fn R_GetFilterPreference() i32;
var mmpx = false;
var brightness: [256]u16 = undefined;

fn initFilter() void {
    mmpx = R_GetFilterPreference() != 0;
    if (!mmpx) return;
    // Use PLAYPAL before gamma, lighting and damage flashes.
    const id = W_GetNumForName("PLAYPAL");
    if (W_LumpLength(id) < 768) I_Error("Incomplete PLAYPAL");
    const p = W_CacheLumpNum(id, cached);
    for (0..256) |i| {
        brightness[i] = @as(u16, p[3 * i]) + p[3 * i + 1] + p[3 * i + 2];
    }
}

fn light(c: u16) u16 {
    return if (c == 65535) c else brightness[c];
}

const Neighborhood = struct {
    src: [*]const u16,
    w: i32,
    h: i32,
    tile: bool,

    fn sample(self: *const Neighborhood, x: i32, y: i32) u16 {
        if (x >= 0 and y >= 0 and x < self.w and y < self.h)
            return self.src[@intCast(y * self.w + x)];
        if (!self.tile) return 65535;
        return self.src[@intCast(@mod(y, self.h) * self.w + @mod(x, self.w))];
    }
};

fn refine(src: [*]const u16, dst: [*]u16, w: usize, h: usize, tile: bool) void {
    const field = Neighborhood{ .src = src, .w = @intCast(w), .h = @intCast(h), .tile = tile };
    // Clockwise from north. Side i connects corners i and j.
    const dx = [4]i32{ 0, 1, 0, -1 };
    const dy = [4]i32{ -1, 0, 1, 0 };
    for (0..h) |row| {
        const y: i32 = @intCast(row);
        for (0..w) |col| {
            const x: i32 = @intCast(col);
            const c = src[row * w + col];
            var side: [4]u16 = undefined;
            var diag: [4]u16 = undefined;
            var far: [4]u16 = undefined;
            var quad: [4]u16 = @splat(c);
            for (0..4) |i| {
                const l = (i + 3) & 3;
                side[i] = field.sample(x + dx[i], y + dy[i]);
                diag[i] = field.sample(x + dx[i] + dx[l], y + dy[i] + dy[l]);
                far[i] = field.sample(x + 2 * dx[i], y + 2 * dy[i]);
            }
            // Round corners while preserving single pixels.
            for (side, 0..) |ink, i| {
                const j = (i + 1) & 3;
                const k = (i + 2) & 3;
                const l = (i + 3) & 3;
                if (ink == c or ink != side[l] or ink == side[j] or ink == side[k]) continue;
                const darker = light(ink) <= light(c);
                if (c != diag[i] and (!darker or (c != diag[l] and c != diag[j]))) continue;
                if (ink == diag[i] and darker and c == far[l] and c == far[i]) continue;
                quad[i] = ink;
            }
            // Junctions and pointed tips span two corners.
            for (side, 0..) |ink, i| {
                const j = (i + 1) & 3;
                const k = (i + 2) & 3;
                const l = (i + 3) & 3;
                if (ink == c or side[k] != c or far[k] != c) continue;
                const join = diag[i] == c and diag[j] == c and side[l] == ink and side[j] == ink and
                    field.sample(x + 3 * dx[i], y + 3 * dy[i]) != ink;
                const tip = light(ink) < light(c) and diag[k] == c and diag[l] == c and
                    side[l] != c and side[j] != c and diag[i] != c and diag[j] != c;
                if (join or tip) {
                    quad[i] = ink;
                    quad[j] = ink;
                }
            }
            // Continue shallow slopes vertically before horizontally.
            for ([_]usize{ 0, 2, 3, 1 }) |i| {
                const j = (i + 1) & 3;
                const k = (i + 2) & 3;
                const l = (i + 3) & 3;
                const ink = side[i];
                if (ink == c or ink == side[k] or ink == diag[k] or ink == diag[l]) continue;
                if (diag[i] == ink and side[j] == ink and far[j] == ink and side[l] != ink and
                    field.sample(x + 2 * dx[j] - dx[i], y + 2 * dy[j] - dy[i]) != ink)
                {
                    quad[i] = quad[j];
                } else if (diag[j] == ink and side[l] == ink and far[l] == ink and side[j] != ink and
                    field.sample(x + 2 * dx[l] - dx[i], y + 2 * dy[l] - dy[i]) != ink)
                {
                    quad[j] = quad[i];
                }
            }
            const pos = 4 * row * w + 2 * col;
            dst[pos] = quad[0];
            dst[pos + 1] = quad[1];
            dst[pos + 2 * w] = quad[3];
            dst[pos + 2 * w + 1] = quad[2];
        }
    }
}

// Scale2x operates on indices. Tiles wrap, sprites have transparent
// borders, and all 256 palette entries remain available for opaque pixels.
fn scale2x(src: [*]const u16, dst: [*]u16, w: usize, h: usize, tile: bool) void {
    for (0..h) |y| {
        for (0..w) |x| {
            const i = y * w + x;
            const c = src[i];
            const u = if (y > 0) src[i - w] else if (tile) src[i + w * (h - 1)] else 65535;
            const d = if (y + 1 < h) src[i + w] else if (tile) src[x] else 65535;
            const l = if (x > 0) src[i - 1] else if (tile) src[i + w - 1] else 65535;
            const r = if (x + 1 < w) src[i + 1] else if (tile) src[i + 1 - w] else 65535;
            const edge = u != d and l != r;
            const j = 4 * y * w + 2 * x;
            dst[j] = if (edge and u == l) u else c;
            dst[j + 1] = if (edge and u == r) u else c;
            dst[j + 2 * w] = if (edge and d == l) d else c;
            dst[j + 2 * w + 1] = if (edge and d == r) d else c;
        }
    }
}

fn enlarge(img: *Picture, tile: bool) void {
    while (img.shift < art_shift) : (img.shift += 1) {
        const w = img.w;
        const h = img.h;
        const src = img.pixels;
        resize(img, 2 * w, 2 * h);
        const dst = img.pixels;
        if (mmpx) refine(src, dst, w, h, tile) else scale2x(src, dst, w, h, tile);
        free(src);
    }
}

fn posts(img: *Picture, x: usize, origin: i32, data: Name) void {
    var src = data;
    while (src[0] != 255) {
        const n: usize = src[1];
        for (0..n) |i| {
            const y = origin + src[0] + @as(i32, @intCast(i));
            if (y >= 0 and y < img.h) img.pixels[@as(usize, @intCast(y)) * img.w + x] = src[i + 3];
        }
        src += n + 4;
    }
}

export fn R_WallArt(id: i32) *Picture {
    const t = textures[@intCast(id)];
    const img = lookupArt(0, id, t.width, t.height);
    if (img.shift != 0) return img;
    const parts = t.pieces();
    for (0..@as(usize, @intCast(t.count))) |i| {
        const p = parts[i];
        const data = W_CacheLumpNum(p.lump, cached);
        const end = @min(t.width, p.x + read16(data));
        var x: i32 = @max(0, p.x);
        while (x < end) : (x += 1) {
            const pos = read32(data + 8 + 4 * @as(usize, @intCast(x - p.x)));
            posts(img, @intCast(x), p.y, data + @as(usize, @intCast(pos)));
        }
    }
    enlarge(img, true);
    return img;
}

export fn R_SpriteArt(id: i32, data: Name) *Picture {
    const img = lookupArt(4096, id, read16(data), read16(data + 2));
    if (img.shift != 0) return img;
    for (0..img.w) |x| {
        const pos = read32(data + 8 + 4 * x);
        posts(img, x, 0, data + @as(usize, @intCast(pos)));
    }
    enlarge(img, false);
    return img;
}

export fn R_SelectFlat(id: i32, data: Name) void {
    const img = lookupArt(8192, id, 64, 64);
    if (img.shift == 0) {
        for (0..4096) |i| img.pixels[i] = data[i];
        enlarge(img, true);
    }
    flat_pixels = img.pixels;
}
