// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Backend = extern struct {
    open: *const fn ([*:0]const u8) callconv(.c) ?*File,
    close: *const fn (*File) callconv(.c) void,
    read: *const fn (*File, u32, [*]u8, usize) callconv(.c) usize,
};
const File = extern struct {
    methods: *const Backend,
    mapped: ?[*]u8,
    length: u32,
};
const Stream = extern struct {
    wad: File,
    handle: *anyopaque,
};

extern fn fopen(path: [*:0]const u8, mode: [*:0]const u8) ?*anyopaque;
extern fn fclose(file: *anyopaque) c_int;
extern fn fseek(file: *anyopaque, start: c_long, origin: c_int) c_int;
extern fn fread(buffer: [*]u8, width: usize, count: usize, file: *anyopaque) usize;
extern fn M_FileLength(file: *anyopaque) c_long;
extern fn DoomErrorText(fmt: [*:0]const u8, path: [*:0]const u8) noreturn;
extern fn Z_Malloc(bytes: c_int, tag: c_int, owner: ?*anyopaque) *Stream;
extern fn Z_Free(stream: *Stream) void;

export var stdc_wad_file = Backend{ .open = &open, .close = &close, .read = &read };

fn open(path: [*:0]const u8) callconv(.c) ?*File {
    const handle = fopen(path, "rb") orelse return null;
    // Leave room for alignment and the zone header in signed byte counts.
    const n = M_FileLength(handle);
    if (n < 0 or n > 0x7fffff80) DoomErrorText("Invalid or unsupported file size for %s", path);
    const stream = Z_Malloc(@sizeOf(Stream), 1, null);
    stream.* = .{
        .wad = .{
            .methods = &stdc_wad_file,
            .mapped = null,
            .length = @intCast(n),
        },
        .handle = handle,
    };
    return &stream.wad;
}

fn close(wad: *File) callconv(.c) void {
    const stream: *Stream = @fieldParentPtr("wad", wad);
    _ = fclose(stream.handle);
    Z_Free(stream);
}

fn read(wad: *File, start: u32, buf: [*]u8, n: usize) callconv(.c) usize {
    const stream: *Stream = @fieldParentPtr("wad", wad);
    if (fseek(stream.handle, @intCast(start), 0) != 0) return 0;
    return fread(buf, 1, n, stream.handle);
}

// With HAVE_MMAP disabled, every WAD uses this backend.
export fn W_OpenFile(path: [*:0]const u8) ?*File {
    return stdc_wad_file.open(path);
}

export fn W_CloseFile(wad: *File) void {
    wad.methods.close(wad);
}

export fn W_Read(wad: *File, start: u32, buf: [*]u8, n: usize) usize {
    return wad.methods.read(wad, start, buf, n);
}
