// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::cheats;

struct Cheat
{
    char[25] sequence;
    usz original_len;
    int parameters;
    usz matched;
    int read;
    char[5] buffer;
}

fn int check(Cheat* code, char key) @export("cht_CheckCheat")
{
    usz n = 0;
    while (n < code.sequence.len && code.sequence[n] != 0) n++;
    if (code.parameters > 0 && n < code.original_len) return 0;

    if (code.matched < n)
    {
        code.matched = code.sequence[code.matched] == key ? code.matched + 1 : 0;
        code.read = 0;
    }
    else if (code.read < code.parameters)
    {
        code.buffer[code.read++] = key;
    }

    if (code.matched < n || code.read < code.parameters) return 0;
    code.matched = 0;
    code.read = 0;
    return 1;
}

fn void get_param(Cheat* code, char* dst) @export("cht_GetParam")
{
    for (int i = 0; i < code.parameters; i++) dst[i] = code.buffer[i];
}
