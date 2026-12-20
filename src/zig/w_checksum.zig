// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Entry = extern struct {
    name: [8]u8,
    file: *anyopaque,
    position: u32,
    length: u32,
    cache: ?*anyopaque,
    next: ?*Entry,
};
const Context = [23]u32;
extern var numlumps: u32;
extern var lumpinfo: [*]Entry;
extern fn realloc(ptr: ?[*]*anyopaque, bytes: usize) [*]*anyopaque;
extern fn free(ptr: ?[*]*anyopaque) void;
extern fn SHA1_Init(c: *Context) void;
extern fn SHA1_UpdateString(c: *Context, name: [*:0]const u8) void;
extern fn SHA1_UpdateInt32(c: *Context, n: u32) void;
extern fn SHA1_Final(out: *[20]u8, c: *Context) void;

const Catalog = struct {
    files: ?[*]*anyopaque = null,
    count: u32 = 0,

    fn number(self: *Catalog, handle: *anyopaque) u32 {
        if (self.files) |files| {
            for (0..self.count) |i| {
                if (files[i] == handle) return @intCast(i);
            }
        }
        const index = self.count;
        self.count += 1;
        const files = realloc(self.files, self.count * @sizeOf(*anyopaque));
        files[index] = handle;
        self.files = files;
        return index;
    }
};

export fn W_Checksum(out: *[20]u8) void {
    var c: Context = undefined;
    var catalog = Catalog{};
    defer free(catalog.files);
    SHA1_Init(&c);
    for (0..numlumps) |i| {
        const entry = &lumpinfo[i];
        var name: [9]u8 = undefined;
        @memcpy(name[0..8], &entry.name);
        name[8] = 0;
        SHA1_UpdateString(&c, name[0..8 :0]);
        SHA1_UpdateInt32(&c, catalog.number(entry.file));
        SHA1_UpdateInt32(&c, entry.position);
        SHA1_UpdateInt32(&c, entry.length);
    }
    SHA1_Final(out, &c);
}
