// Copyright (C) 1998-2001 Free Software Foundation, Inc.
// SPDX-License-Identifier: GPL-3.0-or-later
// The directory checksum feeds a sequence of NUL-terminated names and
// big-endian integers into one stream.
export type digest = [20]u8;
export type context = struct {
	state: [5]u32, blocks: u32, buf: [64]u8, count: int,
};

export @symbol("SHA1_Init") fn init(c: *context) void = {
	*c = context {
		state = [0x67452301u32, 0xefcdab89u32, 0x98badcfeu32, 0x10325476u32, 0xc3d2e1f0u32],
		...
	};
};

fn rol(x: u32, n: u32) u32 = (x << n) | (x >> (32u32 - n));

fn transform(c: *context) void = {
	let words: [80]u32 = [0...];
	for (let i = 0z; i < 64; i += 1) {
		const j = i / 4;
		words[j] = (words[j] << 8) | (c.buf[i]: u32);
	};
	for (let i = 16z; i < 80; i += 1) {
		words[i] = rol(words[i-3] ^ words[i-8] ^ words[i-14] ^ words[i-16], 1);
	};

	let a = c.state[0], b = c.state[1], x = c.state[2];
	let d = c.state[3], e = c.state[4];
	for (let i = 0z; i < 80; i += 1) {
		let mix: u32 = 0;
		if (i < 20) {
			mix = (d ^ (b & (x ^ d))) + 0x5a827999u32;
		} else if (i < 40) {
			mix = (b ^ x ^ d) + 0x6ed9eba1u32;
		} else if (i < 60) {
			mix = ((b & x) | (d & (b | x))) + 0x8f1bbcdcu32;
		} else {
			mix = (b ^ x ^ d) + 0xca62c1d6u32;
		};
		const next = rol(a, 5) + mix + e + words[i];
		e = d;
		d = x;
		x = rol(b, 30);
		b = a;
		a = next;
	};
	c.state[0] += a;
	c.state[1] += b;
	c.state[2] += x;
	c.state[3] += d;
	c.state[4] += e;
};

fn flush(c: *context) void = {
	if (c.count != 64) return;
	transform(c);
	c.blocks += 1;
	c.count = 0;
};

fn put(c: *context, byte: u8) void = {
	c.buf[c.count] = byte;
	c.count += 1;
	flush(c);
};

export @symbol("SHA1_Update") fn update(c: *context, data: nullable *[*]u8, n: size) void = {
	flush(c);
	if (data == null) return;
	const bytes = data as *[*]u8;
	for (let i = 0z; i < n; i += 1) put(c, bytes[i]);
};

export @symbol("SHA1_UpdateInt32") fn integer(c: *context, value: u32) void = {
	put(c, (value >> 24): u8);
	put(c, (value >> 16): u8);
	put(c, (value >> 8): u8);
	put(c, value: u8);
};

export @symbol("SHA1_UpdateString") fn name(c: *context, s: *[*]u8) void = {
	for (let i = 0z; s[i] != 0; i += 1) put(c, s[i]);
	put(c, 0);
};

export @symbol("SHA1_Final") fn finish(out: *digest, c: *context) void = {
	flush(c);
	const bits = ((c.blocks: u64) * 64 + (c.count: u64)) * 8;
	const extra = c.count >= 56;
	put(c, 0x80);
	for (c.count != 56) put(c, 0);
	for (let i = 0z; i < 8; i += 1) c.buf[63-i] = (bits >> (8 * (i: u64))): u8;
	if (extra) c.count = 0;
	transform(c);
	for (let i = 0z; i < 20; i += 1) {
		const byte = (c.state[i / 4] >> (24 - 8 * ((i % 4): u32))): u8;
		c.buf[i] = byte;
		out[i] = byte;
	};
};
