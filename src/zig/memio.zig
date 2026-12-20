// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Stream = extern struct {
    data: [*]u8,
    length: usize,
    capacity: usize,
    pos: u32,
    mode: enum(c_int) { read, write },
};

extern fn Z_Malloc(n: c_int, tag: c_int, owner: ?*anyopaque) *anyopaque;
extern fn Z_Free(p: *anyopaque) void;
extern fn printf(fmt: [*:0]const u8, ...) c_int;

fn newStream() *Stream {
    return @ptrCast(@alignCast(Z_Malloc(@sizeOf(Stream), 1, null)));
}

export fn mem_fopen_read(buf: [*]u8, n: usize) *Stream {
    const s = newStream();
    s.* = .{ .data = buf, .length = n, .capacity = 0, .pos = 0, .mode = .read };
    return s;
}

export fn mem_fread(buf: [*]u8, width: usize, count: usize, s: *Stream) usize {
    if (s.mode != .read) {
        _ = printf("not a read stream\n");
        return ~@as(usize, 0);
    }
    const left = s.length - s.pos;
    const items = if (width == 0) count else @min(count, left / width);
    const n = items * width;
    @memcpy(buf[0..n], s.data[s.pos..][0..n]);
    s.pos +%= @truncate(n);
    return items;
}

export fn mem_fopen_write() *Stream {
    const s = newStream();
    s.* = .{
        .data = @ptrCast(Z_Malloc(1024, 1, null)),
        .length = 0,
        .capacity = 1024,
        .pos = 0,
        .mode = .write,
    };
    return s;
}

export fn mem_fwrite(buf: [*]const u8, width: usize, count: usize, s: *Stream) usize {
    if (s.mode != .write) return ~@as(usize, 0);
    const n = width * count;
    while (n > s.capacity - s.pos) {
        const next: [*]u8 = @ptrCast(Z_Malloc(@intCast(s.capacity * 2), 1, null));
        @memcpy(next[0..s.capacity], s.data[0..s.capacity]);
        Z_Free(@ptrCast(s.data));
        s.data = next;
        s.capacity *= 2;
    }
    @memcpy(s.data[s.pos..][0..n], buf[0..n]);
    s.pos +%= @truncate(n);
    s.length = @max(s.length, s.pos);
    return count;
}

export fn mem_get_buf(s: *Stream, data: *[*]u8, n: *usize) void {
    data.* = s.data;
    n.* = s.length;
}

export fn mem_fclose(s: *Stream) void {
    if (s.mode == .write) Z_Free(@ptrCast(s.data));
    Z_Free(s);
}

export fn mem_ftell(s: *Stream) c_long {
    return @intCast(s.pos);
}

export fn mem_fseek(s: *Stream, delta: c_long, origin: c_int) c_int {
    const base: u32 = switch (origin) {
        0 => 0,
        1 => s.pos,
        2 => @truncate(s.length),
        else => return -1,
    };
    const offset: i64 = delta;
    const pos = base +% @as(u32, @truncate(@as(u64, @bitCast(offset))));
    if (pos >= s.length) {
        _ = printf("Error seeking to %i\n", @as(c_int, @bitCast(pos)));
        return -1;
    }
    s.pos = pos;
    return 0;
}
