// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::fixed;

const int FRACBITS = 16;

fn int fixed_mul(int a, int b) @export("FixedMul")
{
    return (int)(((long)a * b) >> FRACBITS);
}

fn long magnitude(long x) => x < 0 ? -x : x;

fn int fixed_div(int a, int b) @export("FixedDiv")
{
    // The original conservative overflow test also catches zero divisors.
    if ((magnitude(a) >> 14) >= magnitude(b))
    {
        return (a ^ b) < 0 ? int::min : int::max;
    }
    return (int)(((long)a << FRACBITS) / b);
}
