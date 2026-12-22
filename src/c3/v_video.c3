// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::canvas;

const int WIDTH = 320;
const int HEIGHT = 200;
enum Style { NORMAL, FLIPPED, TINT, XLA, SHADOW }
struct Patch { short w, h, left, top; int first; }
alias Clip = fn int(Patch*, int, int);

char* tinttable @export("tinttable");
char* xlatab @export("xlatab");
int[4] dirtybox @export("dirtybox");
char* dest;
extern char[64000] ui_coverage;
Clip filter;
extern char* video @cname("I_VideoBuffer");
extern int usemouse;
extern float mouse_acceleration;
extern int mouse_threshold;
extern fn void include_point(int* box, int x, int y) @cname("M_AddToBox");
extern fn void fail(char* message, ...) @cname("I_Error");
extern fn int color(int r, int g, int b) @cname("I_GetPaletteIndex");
extern fn char* load(char* name, int tag) @cname("W_CacheLumpName");
extern fn char* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");
extern fn int write_file(char* path, char* data, int length) @cname("M_WriteFile");
extern fn int exists(char* path) @cname("M_FileExists");
extern fn void shot_name(char* out, char* format, int index, char* ext) @cname("DoomShotName");
extern fn void* memcpy(void* dst, void* src, usz n);
extern fn void* memset(void* dst, int value, usz n);

fn void check(int x, int y, int w, int h)
{
    if (x < 0 || y < 0 || w < 0 || h < 0 || x > WIDTH-w || y > HEIGHT-h)
    {
        fail("V_Draw: rectangle outside screen");
    }
}

fn void init() @export("V_Init") {}
fn void use_buffer(char* buf) @export("V_UseBuffer") { dest = buf; }
fn void restore() @export("V_RestoreBuffer") { dest = video; }
fn void set_clip(Clip callback) @export("V_SetPatchClipCallback") { filter = callback; }

fn void mark(int x, int y, int w, int h) @export("V_MarkRect")
{
    if (dest != video) return;
    include_point(&dirtybox[0], x, y);
    include_point(&dirtybox[0], x+w-1, y+h-1);
}

fn void blit(int x, int y, int w, int h, char* src, int stride)
{
    check(x,y,w,h);
    mark(x,y,w,h);
    for (int row = 0; row < h; ++row)
    {
        if (dest == video) memset(&ui_coverage[(y+row)*WIDTH+x], 1, (usz)w);
        memcpy(dest+(y+row)*WIDTH+x, src+row*stride, (usz)w);
    }
}

fn void copy_rect(int sx, int sy, char* src, int w, int h, int x, int y) @export("V_CopyRect")
{
    check(sx,sy,w,h);
    blit(x,y,w,h,src+sy*WIDTH+sx,WIDTH);
}

fn void block(int x, int y, int w, int h, char* src) @export("V_DrawBlock")
    => blit(x, y, w, h, src, w);

fn void raw(char* src) @export("V_DrawRawScreen")
{
    if (dest == video) memset(&ui_coverage[0], 1, WIDTH*HEIGHT);
    memcpy(dest, src, WIDTH*HEIGHT);
}

fn void paint(int x, int y, Patch* p, Style mode)
{
    x -= p.left;
    y -= p.top;
    int w = p.w;
    int h = p.h;
    if (filter && (mode == NORMAL || mode == FLIPPED || mode == XLA) && !filter(p,x,y)) return;
    // Widescreen pages and status bars add columns on both sides of the original.
    int first = 0;
    if (mode == NORMAL && x == 0 && y == 0 && w > WIDTH && (h == HEIGHT || h == 32))
    {
        first = (w-WIDTH)/2;
        w = WIDTH;
    }
    check(x,y,w,h);
    if (mode == NORMAL || mode == FLIPPED) mark(x,y,w,h);

    int* starts = &p.first + first;
    for (int col = 0; col < w; ++col)
    {
        int index = mode == FLIPPED ? w-1-col : col;
        char* post = (char*)p + starts[index];
        while (post[0] != 255)
        {
            int row = y+post[0];
            int n = post[1];
            int pos = row*WIDTH+x+col;
            for (int j = 0; j < n && row+j < y+h; ++j)
            {
                char pixel = post[j+3];
                switch (mode)
                {
                    case TINT: pixel = tinttable[dest[pos]*256+pixel];
                    case XLA: pixel = xlatab[pixel*256+dest[pos]];
                    case SHADOW:
                        if (x+col+2 < WIDTH && row+j+2 < HEIGHT)
                        {
                            int shade = pos+WIDTH*2+2;
                            if (dest == video) ui_coverage[shade] = 1;
                            dest[shade] = tinttable[dest[shade]*256];
                        }
                    default:
                        break;
                }
                if (dest == video) ui_coverage[pos] = 1;
                dest[pos] = pixel;
                pos += WIDTH;
            }
            post += (sz)(n+4);
        }
    }
}

fn void draw(int x, int y, Patch* p) @export("V_DrawPatch") => paint(x, y, p, NORMAL);
fn void direct(int x, int y, Patch* p) @export("V_DrawPatchDirect") => draw(x, y, p);
fn void flipped(int x, int y, Patch* p) @export("V_DrawPatchFlipped") => paint(x, y, p, FLIPPED);
fn void tinted(int x, int y, Patch* p) @export("V_DrawTLPatch") => paint(x, y, p, TINT);
fn void alt(int x, int y, Patch* p) @export("V_DrawAltTLPatch") => tinted(x, y, p);
fn void xla(int x, int y, Patch* p) @export("V_DrawXlaPatch") => paint(x, y, p, XLA);
fn void shadow(int x, int y, Patch* p) @export("V_DrawShadowedPatch") => paint(x, y, p, SHADOW);
fn void load_tint() @export("V_LoadTintTable") { tinttable = load("TINTTAB", 1); }
fn void load_xla() @export("V_LoadXlaTable") { xlatab = load("XLATAB", 1); }

fn void horizontal(int x, int y, int w, int c) @export("V_DrawHorizLine")
{
    if (w > 0)
    {
        memset(&ui_coverage[y*WIDTH+x], 1, (usz)w);
        memset(video+y*WIDTH+x, c, (usz)w);
    }
}
fn void vertical(int x, int y, int h, int c) @export("V_DrawVertLine")
{
    for (int i = 0; i < h; ++i)
    {
        ui_coverage[(y+i)*WIDTH+x] = 1;
        video[(y+i)*WIDTH+x] = (char)c;
    }
}
fn void filled(int x, int y, int w, int h, int c) @export("V_DrawFilledBox")
{
    for (int i = 0; i < h; ++i) horizontal(x,y+i,w,c);
}
fn void box(int x, int y, int w, int h, int c) @export("V_DrawBox")
{
    horizontal(x,y,w,c);
    horizontal(x,y+h-1,w,c);
    vertical(x,y,h,c);
    vertical(x+w-1,y,h,c);
}

fn void word(char* buf, int pos, int value)
{
    buf[pos] = (char)value;
    buf[pos+1] = (char)(value >> 8);
}

fn void pcx(char* path, char* data, int w, int h, char* palette) @export("WritePCXfile")
{
    char* buf = zone(w*h*2+1000, 1, null);
    defer release(buf);
    memset(buf, 0, 128);
    buf[0] = 10;
    buf[1] = 5;
    buf[2] = 1;
    buf[3] = 8;
    word(buf, 8, w-1);
    word(buf, 10, h-1);
    word(buf, 12, w);
    word(buf, 14, h);
    buf[65] = 1;
    word(buf, 66, w);
    word(buf, 68, 2);
    int n = 128;
    for (int i = 0; i < w*h; ++i)
    {
        if (data[i] >= 192) buf[n++] = 193;
        buf[n++] = data[i];
    }
    buf[n++] = 12;
    memcpy(buf+n, palette, 768);
    write_file(path, buf, n+768);
}

fn void screenshot(char* format) @export("V_ScreenShot")
{
    char[16] name;
    for (int i = 0; i < 100; ++i)
    {
        shot_name(&name[0], format, i, "pcx");
        if (!exists(&name[0]))
        {
            pcx(&name[0], video, WIDTH, HEIGHT, load("PLAYPAL", 8));
            return;
        }
    }
    fail("V_ScreenShot: no available filename");
}

fn void speed_box(int speed) @export("V_DrawMouseSpeedBox")
{
    int bg = color(119,119,119);
    int border = color(85,85,85);
    int red = color(255,0,0);
    int black = color(0,0,0);
    int yellow = color(255,255,0);
    int white = color(255,255,255);
    float a = mouse_acceleration;
    int limit = mouse_threshold;
    if (!usemouse || limit <= 0 || a <= 0.0 || (a > 0.99 && a < 1.01)) return;
    filled(190,15,120,9,bg);
    box(190,15,120,9,border);
    if (speed >= limit) speed = limit + (int)((float)(speed-limit)/a);
    int n = speed*40/limit;
    if (n > 119) n = 119;
    horizontal(191,19,118,black);
    horizontal(191,19,n < 40 ? n : 40,white);
    if (n >= 40) horizontal(230,19,n-40,yellow);
    vertical(230,16,7,red);
}
