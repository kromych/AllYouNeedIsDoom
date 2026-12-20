// Copyright (C) 1998-2001 Free Software Foundation, Inc.
// SPDX-License-Identifier: GPL-3.0-or-later
module doom::sha1;

struct Context
{
    uint[5] state;
    uint blocks;
    char[64] buf;
    int count;
}

fn void init(Context* ctx) @export("SHA1_Init")
{
    ctx.state = { 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476, 0xc3d2e1f0 };
    ctx.blocks = 0;
    ctx.count = 0;
}

fn uint rol(uint x, int n) => (x << n) | (x >> (32 - n));

fn void transform(Context* ctx)
{
    uint[80] words;
    for (int i = 0; i < 16; i++)
    {
        uint w = 0;
        for (int j = 0; j < 4; j++) w = (w << 8) | ctx.buf[4*i+j];
        words[i] = w;
    }
    for (int i = 16; i < 80; i++)
    {
        words[i] = rol(words[i-3] ^ words[i-8] ^ words[i-14] ^ words[i-16], 1);
    }
    uint a = ctx.state[0];
    uint b = ctx.state[1];
    uint c = ctx.state[2];
    uint d = ctx.state[3];
    uint e = ctx.state[4];
    for (int i = 0; i < 80; i++)
    {
        uint mix;
        switch (i)
        {
            case 0..19: mix = (d ^ (b & (c ^ d))) + 0x5a827999;
            case 20..39: mix = (b ^ c ^ d) + 0x6ed9eba1;
            case 40..59: mix = ((b & c) | (d & (b | c))) + 0x8f1bbcdc;
            default: mix = (b ^ c ^ d) + 0xca62c1d6;
        }
        uint next = rol(a, 5) + mix + e + words[i];
        e = d;
        d = c;
        c = rol(b, 30);
        b = a;
        a = next;
    }
    ctx.state[0] += a;
    ctx.state[1] += b;
    ctx.state[2] += c;
    ctx.state[3] += d;
    ctx.state[4] += e;
}

fn void flush(Context* ctx)
{
    if (ctx.count != 64) return;
    transform(ctx);
    ctx.blocks++;
    ctx.count = 0;
}

fn void put(Context* ctx, char byte)
{
    ctx.buf[ctx.count++] = byte;
    flush(ctx);
}

fn void update(Context* ctx, char* data, usz length) @export("SHA1_Update")
{
    flush(ctx);
    if (!data) return;
    for (usz i = 0; i < length; i++) put(ctx, data[i]);
}

fn void integer(Context* ctx, uint value) @export("SHA1_UpdateInt32")
{
    for (int shift = 24; shift >= 0; shift -= 8) put(ctx, (char)(value >> shift));
}

fn void name(Context* ctx, char* text) @export("SHA1_UpdateString")
{
    for (usz i = 0; text[i]; i++) put(ctx, text[i]);
    put(ctx, 0);
}

fn void finish(char* digest, Context* ctx) @export("SHA1_Final")
{
    flush(ctx);
    ulong bits = ((ulong)ctx.blocks * 64 + (uint)ctx.count) * 8;
    bool extra = ctx.count >= 56;
    put(ctx, 0x80);
    while (ctx.count != 56) put(ctx, 0);
    for (int i = 0; i < 8; i++) ctx.buf[63-i] = (char)(bits >> (8*i));
    if (extra) ctx.count = 0;
    transform(ctx);
    for (int i = 0; i < 20; i++)
    {
        ctx.buf[i] = (char)(ctx.state[i/4] >> (24-8*(i%4)));
        digest[i] = ctx.buf[i];
    }
}
