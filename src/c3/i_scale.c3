// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::scale;

alias Init = fn void(char*);
alias Draw = fn int(int, int, int, int);
struct Mode
{
    int width, height;
    Init init;
    Draw draw;
    int poor;
}

char* source;
char* target;
int pitch;
char* fifth;
char* two_fifths;
char* half;

extern fn char* zone(int size, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* ptr) @cname("Z_Free");
extern fn int option(char* key) @cname("M_CheckParm");
extern fn int puts(char* text);
extern fn void* memcpy(void* dst, void* src, usz n);
extern fn void* memset(void* dst, int value, usz n);

fn void init_scale(char* src, char* dst, int stride) @export("I_InitScale")
{
    source = src;
    target = dst;
    pitch = stride;
}

fn char closest(char* palette, int r, int g, int b)
{
    int best = 0;
    int distance = 200000;
    for (int i = 0; i < 256; ++i)
    {
        int dr = r - palette[3*i];
        int dg = g - palette[3*i+1];
        int db = b - palette[3*i+2];
        int d = dr*dr + dg*dg + db*db;
        if (!d) return (char)i;
        if (d < distance)
        {
            best = i;
            distance = d;
        }
    }
    return (char)best;
}

fn char* table(char* p, int weight)
{
    char* t = zone(65536, 1, null);
    for (int a = 0; a < 256; ++a)
    {
        for (int b = 0; b < 256; ++b)
        {
            int[3] rgb;
            for (int k = 0; k < 3; ++k)
            {
                rgb[k] = (p[a*3+k]*weight + p[b*3+k]*(100-weight))/100;
            }
            t[256*a+b] = closest(p, rgb[0], rgb[1], rgb[2]);
        }
    }
    return t;
}

fn void stretch_tables(char* palette)
{
    if (fifth) return;
    puts("I_InitStretchTables: Generating lookup tables....");
    fifth = table(palette, 20);
    two_fifths = table(palette, 40);
}

fn void half_table(char* palette)
{
    if (half) return;
    puts("I_InitSquashTable: Generating lookup table..");
    half = table(palette, 50);
}

fn void reset_tables(char* palette) @export("I_ResetScaleTables")
{
    if (fifth)
    {
        release(fifth);
        release(two_fifths);
        puts("I_ResetScaleTables: Regenerating lookup tables..");
        fifth = table(palette, 20);
        two_fifths = table(palette, 40);
    }
    if (half)
    {
        release(half);
        puts("I_ResetScaleTables: Regenerating lookup table..");
        half = table(palette, 50);
    }
}

// Express the part of the output pixel before a source boundary
// in fifths, or halves for the 800 by 600 mode.
fn char sample(int at, int step, int coverage, int span)
{
    int a = source[at];
    if (coverage >= span) return (char)a;
    int b = source[at+step];
    if (span == 2) return half[256*a+b];
    switch (coverage)
    {
        case 1: return fifth[256*a+b];
        case 2: return two_fifths[256*a+b];
        case 3: return two_fifths[256*b+a];
        default: return fifth[256*b+a];
    }
}

fn void repeat_line(char* line, int width, int n)
{
    for (int j = 1; j < n; ++j) memcpy(line+j*pitch, line, (usz)width);
}

fn int magnify(int n, int x, int y, int right, int bottom)
{
    for (int j = y; j < bottom; ++j)
    {
        char* line = target+j*n*pitch;
        for (int i = x*n; i < right*n; ++i) line[i] = source[320*j+i/n];
        repeat_line(line+x*n, (right-x)*n, n);
    }
    return 1;
}

fn int stretch(int n, int x, int y, int right, int bottom)
{
    if (x || y || right != 320 || bottom != 200) return 0;
    bool scan = n == 5 && option("-scanline") > 0;
    int period = n*6;
    for (int j = 0; j < n*240; ++j)
    {
        char* line = target+j*pitch;
        if (scan && j%3 == 2)
        {
            memset(line, 0, 1600);
            continue;
        }
        int row = j*5/period;
        int coverage = period-j*5%period;
        for (int i = 0; i < 320; ++i)
        {
            char c = sample(row*320+i, 320, coverage, 5);
            for (int k = 0; k < n; ++k) line[i*n+k] = c;
        }
    }
    return 1;
}

fn int squash(int n, int x, int y, int right, int bottom)
{
    if (x || y || right != 320 || bottom != 200) return 0;
    int width = n == 3 ? 800 : 256*n;
    int period = n == 3 ? 5 : 4*n;
    int span = n == 3 ? 2 : 5;
    for (int j = 0; j < 200; ++j)
    {
        char* line = target+j*n*pitch;
        for (int i = 0; i < width; ++i)
        {
            int pos = span*i;
            line[i] = sample(j*320+pos/period, 1, period-pos%period, span);
        }
        repeat_line(line, width, n);
    }
    return 1;
}

fn int s1(int x, int y, int r, int b) => magnify(1,x,y,r,b);
fn int s2(int x, int y, int r, int b) => magnify(2,x,y,r,b);
fn int s3(int x, int y, int r, int b) => magnify(3,x,y,r,b);
fn int s4(int x, int y, int r, int b) => magnify(4,x,y,r,b);
fn int s5(int x, int y, int r, int b) => magnify(5,x,y,r,b);
fn int v1(int x, int y, int r, int b) => stretch(1,x,y,r,b);
fn int v2(int x, int y, int r, int b) => stretch(2,x,y,r,b);
fn int v3(int x, int y, int r, int b) => stretch(3,x,y,r,b);
fn int v4(int x, int y, int r, int b) => stretch(4,x,y,r,b);
fn int v5(int x, int y, int r, int b) => stretch(5,x,y,r,b);
fn int h1(int x, int y, int r, int b) => squash(1,x,y,r,b);
fn int h2(int x, int y, int r, int b) => squash(2,x,y,r,b);
fn int h3(int x, int y, int r, int b) => squash(3,x,y,r,b);
fn int h4(int x, int y, int r, int b) => squash(4,x,y,r,b);
fn int h5(int x, int y, int r, int b) => squash(5,x,y,r,b);

Mode mode_scale_1x @export("mode_scale_1x") = { 320, 200, null, &s1, 0 };
Mode mode_scale_2x @export("mode_scale_2x") = { 640, 400, null, &s2, 0 };
Mode mode_scale_3x @export("mode_scale_3x") = { 960, 600, null, &s3, 0 };
Mode mode_scale_4x @export("mode_scale_4x") = { 1280, 800, null, &s4, 0 };
Mode mode_scale_5x @export("mode_scale_5x") = { 1600, 1000, null, &s5, 0 };
Mode mode_stretch_1x @export("mode_stretch_1x") = { 320, 240, &stretch_tables, &v1, 1 };
Mode mode_stretch_2x @export("mode_stretch_2x") = { 640, 480, &stretch_tables, &v2, 0 };
Mode mode_stretch_3x @export("mode_stretch_3x") = { 960, 720, &stretch_tables, &v3, 0 };
Mode mode_stretch_4x @export("mode_stretch_4x") = { 1280, 960, &stretch_tables, &v4, 0 };
Mode mode_stretch_5x @export("mode_stretch_5x") = { 1600, 1200, &stretch_tables, &v5, 0 };
Mode mode_squash_1x @export("mode_squash_1x") = { 256, 200, &stretch_tables, &h1, 1 };
Mode mode_squash_2x @export("mode_squash_2x") = { 512, 400, &stretch_tables, &h2, 0 };
Mode mode_squash_3x @export("mode_squash_3x") = { 800, 600, &half_table, &h3, 0 };
Mode mode_squash_4x @export("mode_squash_4x") = { 1024, 800, &stretch_tables, &h4, 0 };
Mode mode_squash_5x @export("mode_squash_5x") = { 1280, 1000, &stretch_tables, &h5, 0 };
