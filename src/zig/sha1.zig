// Copyright (C) 1998-2001 Free Software Foundation, Inc.
// SPDX-License-Identifier: GPL-3.0-or-later
const Context = extern struct {
    state: [5]u32,
    blocks: u32,
    buf: [64]u8,
    count: i32,

    fn transform(self: *Context) void {
        var words: [80]u32 = undefined;
        for (0..16) |i| {
            var w: u32 = 0;
            for (self.buf[4 * i ..][0..4]) |byte| w = (w << 8) | byte;
            words[i] = w;
        }
        for (16..80) |i| {
            const t = words[i - 3] ^ words[i - 8] ^ words[i - 14] ^ words[i - 16];
            words[i] = (t << 1) | (t >> 31);
        }
        var a = self.state[0];
        var b = self.state[1];
        var c = self.state[2];
        var d = self.state[3];
        var e = self.state[4];
        for (words, 0..) |w, i| {
            const mix = switch (i) {
                0...19 => (d ^ (b & (c ^ d))) +% 0x5a827999,
                20...39 => (b ^ c ^ d) +% 0x6ed9eba1,
                40...59 => ((b & c) | (d & (b | c))) +% 0x8f1bbcdc,
                else => (b ^ c ^ d) +% 0xca62c1d6,
            };
            const next = ((a << 5) | (a >> 27)) +% mix +% e +% w;
            e = d;
            d = c;
            c = (b << 30) | (b >> 2);
            b = a;
            a = next;
        }
        self.state[0] +%= a;
        self.state[1] +%= b;
        self.state[2] +%= c;
        self.state[3] +%= d;
        self.state[4] +%= e;
    }

    fn flush(self: *Context) void {
        if (self.count != self.buf.len) return;
        self.transform();
        self.blocks +%= 1;
        self.count = 0;
    }

    fn put(self: *Context, byte: u8) void {
        self.buf[@intCast(self.count)] = byte;
        self.count += 1;
        self.flush();
    }
};

export fn SHA1_Init(ctx: *Context) void {
    ctx.state = .{ 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476, 0xc3d2e1f0 };
    ctx.count = 0;
    ctx.blocks = 0;
}

export fn SHA1_Update(ctx: *Context, data: ?[*]const u8, len: usize) void {
    ctx.flush();
    const src = data orelse return;
    for (src[0..len]) |byte| ctx.put(byte);
}

export fn SHA1_UpdateInt32(ctx: *Context, value: u32) void {
    ctx.put(@truncate(value >> 24));
    ctx.put(@truncate(value >> 16));
    ctx.put(@truncate(value >> 8));
    ctx.put(@truncate(value));
}

export fn SHA1_UpdateString(ctx: *Context, text: [*:0]const u8) void {
    var i: usize = 0;
    while (text[i] != 0) : (i += 1) ctx.put(text[i]);
    ctx.put(0);
}

export fn SHA1_Final(digest: *[20]u8, ctx: *Context) void {
    ctx.flush();
    const bits = (@as(u64, ctx.blocks) * 64 + @as(u64, @intCast(ctx.count))) * 8;
    const extra = ctx.count >= 56;
    ctx.put(0x80);
    while (ctx.count != 56) ctx.put(0);
    for (0..8) |i| ctx.buf[63 - i] = @truncate(bits >> @intCast(8 * i));
    if (extra) ctx.count = 0;
    ctx.transform();
    for (0..20) |i| {
        const shift: u5 = @intCast(24 - 8 * (i % 4));
        ctx.buf[i] = @truncate(ctx.state[i / 4] >> shift);
        digest[i] = ctx.buf[i];
    }
}
