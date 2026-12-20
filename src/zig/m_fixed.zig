// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const frac_bits = 16;

export fn FixedMul(a: i32, b: i32) i32 {
    const product = @as(i64, a) * b;
    return @truncate(product >> frac_bits);
}

export fn FixedDiv(a: i32, b: i32) i32 {
    if ((@abs(a) >> 14) >= @abs(b)) {
        return if ((a ^ b) < 0) -0x80000000 else 0x7fffffff;
    }
    return @intCast(@divTrunc(@as(i64, a) << frac_bits, b));
}
