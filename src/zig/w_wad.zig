// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// Disk directory records have native byte order on the target.
const Header = extern struct { magic: [4]u8, count: u32, start: u32 };
const Record = extern struct { pos: u32, length: u32, name: [8]u8 };
const File = extern struct { methods: *anyopaque, mapped: ?[*]u8, length: u32 };
const Entry = extern struct {
    name: [8]u8,
    file: *File,
    pos: u32,
    length: u32,
    cache: ?[*]u8,
    next: ?*Entry,

    fn number(self: *const Entry) usize {
        return (@intFromPtr(self) - @intFromPtr(lumpinfo.?)) / @sizeOf(Entry);
    }
};
const Text = [*:0]const u8;
const permanent = 1;
const cache = 8;
export var numlumps: u32 = 0;
export var lumpinfo: ?[*]Entry = null;
var buckets: ?[*]?*Entry = null;

extern fn W_OpenFile(path: Text) ?*File;
extern fn W_Read(file: *File, start: u32, dst: *anyopaque, n: usize) usize;
extern fn M_ExtractFileBase(path: Text, name: *[8]u8) void;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*?[*]u8) *anyopaque;
extern fn Z_Free(p: *anyopaque) void;
extern fn Z_ChangeTag2(p: [*]u8, tag: i32, source: Text, line: i32) void;
extern fn Z_ChangeUser(p: [*]u8, owner: *?[*]u8) void;
extern fn I_BeginRead() void;
extern fn I_EndRead() void;
extern fn I_Error(fmt: Text, ...) noreturn;
extern fn DoomErrorText(fmt: Text, value: Text) noreturn;
extern fn DoomErrorPair(fmt: Text, first: Text, second: Text) noreturn;
extern fn calloc(n: usize, width: usize) ?[*]Entry;
extern fn free(p: ?[*]Entry) void;
extern fn strlen(s: Text) usize;
extern fn strcasecmp(a: Text, b: Text) c_int;
extern fn strncasecmp(a: [*]const u8, b: [*]const u8, n: usize) c_int;
extern fn strncmp(a: [*]const u8, b: [*]const u8, n: usize) c_int;
extern fn strncpy(dst: [*]u8, src: [*]const u8, n: usize) [*]u8;
extern fn toupper(c: c_int) c_int;
extern fn printf(fmt: Text, ...) c_int;
extern fn puts(s: Text) c_int;

export fn W_LumpNameHash(name: [*]const u8) u32 {
    var h: u32 = 5381;
    for (0..8) |i| {
        const c = name[i];
        if (c == 0) break;
        h = (h << 5) ^ h ^ @as(u32, @intCast(toupper(c)));
    }
    return h;
}

fn extend(count: u32) void {
    const entries = calloc(count, @sizeOf(Entry)) orelse I_Error("Couldn't realloc lumpinfo");
    if (lumpinfo) |old| {
        for (old[0..numlumps], 0..) |item, i| {
            const e = &entries[i];
            e.* = item;
            if (item.cache) |p| Z_ChangeUser(p, &e.cache);
            if (item.next) |p| e.next = &entries[p.number()];
        }
        free(old);
    }
    lumpinfo = entries;
    numlumps = count;
}

fn discardIndex() void {
    if (buckets) |table| Z_Free(@ptrCast(table));
    buckets = null;
}

extern fn DoomIncludeFile(path: Text) void;
export fn W_AddFile(path: Text) ?*File {
    const wad = W_OpenFile(path) orelse {
        _ = printf(" couldn't open ");
        _ = puts(path);
        return null;
    };
    const n = strlen(path);
    var count: u32 = 1;
    var records: [*]Record = undefined;
    if (n >= 3 and strcasecmp(path + (n - 3), "wad") == 0) {
        var h: Header = undefined;
        if (W_Read(wad, 0, &h, @sizeOf(Header)) != @sizeOf(Header))
            DoomErrorText("Short WAD header in %s", path);
        if (strncmp(&h.magic, "IWAD", 4) != 0 and strncmp(&h.magic, "PWAD", 4) != 0)
            DoomErrorText("Wad file %s doesn't have IWAD or PWAD id", path);
        if (h.start < @sizeOf(Header) or h.start > wad.length or
            h.count == 0 or h.count > (wad.length - h.start) / @sizeOf(Record))
            DoomErrorText("Invalid WAD directory in %s", path);
        count = h.count;
        const bytes = count * @sizeOf(Record);
        records = @ptrCast(@alignCast(Z_Malloc(@intCast(bytes), permanent, null)));
        if (W_Read(wad, h.start, @ptrCast(records), bytes) != bytes)
            DoomErrorText("Short WAD directory in %s", path);
        DoomIncludeFile(path);
    } else {
        records = @ptrCast(@alignCast(Z_Malloc(@sizeOf(Record), permanent, null)));
        records[0].pos = 0;
        records[0].length = wad.length;
        M_ExtractFileBase(path, &records[0].name);
    }
    const first = numlumps;
    if (count > 33_554_432 - first) DoomErrorText("Too many lumps in %s", path);
    extend(first + count);
    for (records[0..count], 0..) |*record, i| {
        // Empty markers have no data and can carry arbitrary offsets.
        if (record.length == 0 and record.pos > wad.length) record.pos = 0;
        if (record.pos > wad.length or record.length > wad.length - record.pos)
            DoomErrorText("Invalid lump bounds in %s", path);
        const e = &lumpinfo.?[first + i];
        e.file = wad;
        e.pos = record.pos;
        e.length = record.length;
        _ = strncpy(&e.name, &record.name, 8);
    }
    Z_Free(@ptrCast(records));
    discardIndex();
    return wad;
}

export fn W_NumLumps() c_int {
    return @intCast(numlumps);
}

export fn W_CheckNumForName(name: Text) i32 {
    if (buckets) |table| {
        var entry = table[W_LumpNameHash(name) % numlumps];
        while (entry) |e| : (entry = e.next) {
            if (strncasecmp(&e.name, name, 8) == 0) return @intCast(e.number());
        }
    } else {
        var i = numlumps;
        while (i != 0) {
            i -= 1;
            if (strncasecmp(&lumpinfo.?[i].name, name, 8) == 0) return @intCast(i);
        }
    }
    return -1;
}

export fn W_GetNumForName(name: Text) i32 {
    const i = W_CheckNumForName(name);
    if (i < 0) I_Error("W_GetNumForName: lump not found!");
    return i;
}

fn matches(id: usize, part: usize, name: Text) bool {
    const i = id + part;
    const entries = lumpinfo.?;
    return i < numlumps and entries[i].file == entries[id].file and
        strncasecmp(&entries[i].name, name, 8) == 0;
}

export fn W_GetMap(name: Text) i32 {
    const found = W_CheckNumForName(name);
    if (found < 0) DoomErrorText("Map %s not found", name);
    const id: usize = @intCast(found);
    if (matches(id, 1, "TEXTMAP")) DoomErrorText("Map %s uses unsupported UDMF format (TEXTMAP)", name);
    if (matches(id, 11, "BEHAVIOR")) DoomErrorText("Map %s uses unsupported Hexen format (BEHAVIOR)", name);
    const Section = struct { name: Text, stride: u32, allow_empty: bool = false };
    const sections = [_]Section{
        .{ .name = "THINGS", .stride = 10 },
        .{ .name = "LINEDEFS", .stride = 14 },
        .{ .name = "SIDEDEFS", .stride = 30 },
        .{ .name = "VERTEXES", .stride = 4 },
        .{ .name = "SEGS", .stride = 12 },
        .{ .name = "SSECTORS", .stride = 4 },
        .{ .name = "NODES", .stride = 28, .allow_empty = true },
        .{ .name = "SECTORS", .stride = 26 },
        .{ .name = "REJECT", .stride = 1, .allow_empty = true },
        .{ .name = "BLOCKMAP", .stride = 2 },
    };
    for (sections, 1..) |section, part| {
        if (!matches(id, part, section.name))
            DoomErrorPair("Map %s is missing %s or has it out of order", name, section.name);
        const n = lumpinfo.?[id + part].length;
        if (n % section.stride != 0 or (n == 0 and !section.allow_empty))
            DoomErrorPair("Map %s has invalid %s data", name, section.name);
        // LINEDEFS through SECTORS use 16-bit indices.
        if (part >= 2 and part <= 8 and n > 32768 * section.stride)
            DoomErrorPair("Map %s has too many %s for classic Doom", name, section.name);
    }
    return found;
}

export fn W_LumpLength(i: u32) i32 {
    if (i >= numlumps) I_Error("W_LumpLength: index >= numlumps");
    return @intCast(lumpinfo.?[i].length);
}

export fn W_ReadLump(i: u32, dst: *anyopaque) void {
    if (i >= numlumps) I_Error("W_ReadLump: index >= numlumps");
    const e = &lumpinfo.?[i];
    I_BeginRead();
    const n = W_Read(e.file, e.pos, dst, e.length);
    if (n < e.length) I_Error("W_ReadLump: short read");
    I_EndRead();
}

export fn W_CacheLumpNum(i: i32, tag: i32) [*]u8 {
    const index: u32 = @bitCast(i);
    if (index >= numlumps) I_Error("W_CacheLumpNum: index >= numlumps");
    const e = &lumpinfo.?[index];
    if (e.file.mapped) |mapped| return mapped + e.pos;
    if (e.cache) |p| {
        Z_ChangeTag2(p, tag, "w_wad.c", 410);
        return p;
    }
    const data = Z_Malloc(@intCast(e.length), tag, &e.cache);
    e.cache = @as([*]u8, @ptrCast(data));
    W_ReadLump(index, data);
    return @ptrCast(data);
}

export fn W_CacheLumpName(name: Text, tag: i32) [*]u8 {
    return W_CacheLumpNum(W_GetNumForName(name), tag);
}

export fn W_ReleaseLumpNum(i: i32) void {
    const index: u32 = @bitCast(i);
    if (index >= numlumps) I_Error("W_ReleaseLumpNum: index >= numlumps");
    const e = &lumpinfo.?[index];
    if (e.file.mapped == null) Z_ChangeTag2(e.cache.?, cache, "w_wad.c", 461);
}

export fn W_ReleaseLumpName(name: Text) void {
    W_ReleaseLumpNum(W_GetNumForName(name));
}

export fn W_GenerateHashTable() void {
    discardIndex();
    if (numlumps == 0) return;
    const bytes = numlumps * @sizeOf(?*Entry);
    const table: [*]?*Entry = @ptrCast(@alignCast(Z_Malloc(@intCast(bytes), permanent, null)));
    for (0..numlumps) |i| table[i] = null;
    for (lumpinfo.?[0..numlumps]) |*e| {
        const slot = W_LumpNameHash(&e.name) % numlumps;
        e.next = table[slot];
        table[slot] = e;
    }
    buckets = table;
}

export fn W_CheckCorrectIWAD(mission: c_int) void {
    if (mission != 0 and W_CheckNumForName("POSSA1") >= 0) I_Error("This IWAD requires a Doom engine.");
    if (mission != 6 and W_CheckNumForName("IMPXA1") >= 0) I_Error("This IWAD requires a Heretic engine.");
    if (mission != 7 and W_CheckNumForName("ETTNA1") >= 0) I_Error("This IWAD requires a Hexen engine.");
    if (mission != 8 and W_CheckNumForName("AGRDA1") >= 0) I_Error("This IWAD requires a Strife engine.");
}
