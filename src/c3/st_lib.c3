// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::widgets;

const int TOP = 200 - 32;
struct Patch
{
    short width, height, left, top;
}
struct Number
{
    int x, y, width, old;
    int* value;
    int* on;
    Patch** digits;
    int data;
}
struct Percent
{
    Number num;
    Patch* sign;
}
struct Icon
{
    int x, y, old;
    int* value;
    int* on;
    Patch** images;
    int data;
}
struct Indicator
{
    int x, y, old;
    int* value;
    int* on;
    Patch* image;
    int data;
}

extern char* backing @cname("st_backing_screen");
extern fn void copy(int sx, int sy, char* src, int w, int h, int x, int y) @cname("V_CopyRect");
extern fn void draw(int x, int y, Patch* image) @cname("V_DrawPatch");
extern fn Patch* lump(char* name, int tag) @cname("W_CacheLumpName");
extern fn void fail(char* message, ...) @cname("I_Error");
Patch* sttminus @export("sttminus");

fn void init() @export("STlib_init")
{
    sttminus = lump("STTMINUS", 1);
}

fn void init_num(Number* n, int x, int y, Patch** digits,
                 int* value, int* on, int width) @export("STlib_initNum")
{
    n.x = x;
    n.y = y;
    n.width = width;
    n.old = 0;
    n.value = value;
    n.on = on;
    n.digits = digits;
}

fn void draw_num(Number* n, int refresh) @export("STlib_drawNum")
{
    int w = n.digits[0].width;
    int h = n.digits[0].height;
    int places = n.width;
    n.old = *n.value;
    int value = n.old;
    if (value < 0)
    {
        if (places == 2 && value < -9) value = -9;
        if (places == 3 && value < -99) value = -99;
        value = -value;
    }
    if (n.y < TOP) fail("drawNum: n->y - ST_Y < 0");
    int left = n.x - places * w;
    copy(left, n.y - TOP, backing, places * w, h, left, n.y);
    if (value == 1994) return;

    int x = n.x;
    if (!value) draw(x - w, n.y, n.digits[0]);
    while (value && places--)
    {
        x -= w;
        draw(x, n.y, n.digits[value % 10]);
        value /= 10;
    }
    if (n.old < 0) draw(x - 8, n.y, sttminus);
}

fn void update_num(Number* n, int refresh) @export("STlib_updateNum")
{
    if (*n.on) draw_num(n, refresh);
}

fn void init_percent(Percent* p, int x, int y, Patch** digits,
                     int* value, int* on, Patch* sign) @export("STlib_initPercent")
{
    init_num(&p.num, x, y, digits, value, on, 3);
    p.sign = sign;
}

fn void update_percent(Percent* p, int refresh) @export("STlib_updatePercent")
{
    if (refresh && *p.num.on) draw(p.num.x, p.num.y, p.sign);
    update_num(&p.num, refresh);
}

fn void init_icon(Icon* i, int x, int y, Patch** images,
                  int* value, int* on) @export("STlib_initMultIcon")
{
    i.x = x;
    i.y = y;
    i.old = -1;
    i.images = images;
    i.value = value;
    i.on = on;
}

fn void update_icon(Icon* i, int refresh) @export("STlib_updateMultIcon")
{
    if (!*i.on || *i.value == -1 || (!refresh && i.old == *i.value)) return;
    if (i.old != -1)
    {
        Patch* prev = i.images[i.old];
        int x = i.x - prev.left;
        int y = i.y - prev.top;
        if (y < TOP) fail("updateMultIcon: y - ST_Y < 0");
        copy(x, y - TOP, backing, prev.width, prev.height, x, y);
    }
    draw(i.x, i.y, i.images[*i.value]);
    i.old = *i.value;
}

fn void init_indicator(Indicator* b, int x, int y, Patch* image,
                       int* value, int* on) @export("STlib_initBinIcon")
{
    b.x = x;
    b.y = y;
    b.old = 0;
    b.image = image;
    b.value = value;
    b.on = on;
}

fn void update_indicator(Indicator* b, int refresh) @export("STlib_updateBinIcon")
{
    if (!*b.on || (!refresh && b.old == *b.value)) return;
    int x = b.x - b.image.left;
    int y = b.y - b.image.top;
    if (y < TOP) fail("updateBinIcon: y - ST_Y < 0");
    if (*b.value) { draw(b.x, b.y, b.image); }
    else { copy(x, y - TOP, backing, b.image.width, b.image.height, x, y); }
    b.old = *b.value;
}
