// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::draw;

const int WIDTH = 320;
const int HEIGHT = 200 - 32;
const int STATIC = 1;
const int CACHE = 8;
const int COMMERCIAL = 2;

extern char* video @cname("I_VideoBuffer");
extern char* colormaps;
extern int centery;
extern int gamemode;
extern fn void* alloc(int bytes, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");
extern fn char* lump(char* name, int tag) @cname("W_CacheLumpName");
extern fn char* cache_flat(char* name) @cname("R_CacheFlat");
extern fn void use_buffer(char* p) @cname("V_UseBuffer");
extern fn void restore_buffer() @cname("V_RestoreBuffer");
extern fn void patch(int x, int y, char* p) @cname("V_DrawPatch");
extern fn void mark(int x, int y, int w, int h) @cname("V_MarkRect");
extern fn void* memcpy(void* dst, void* src, usz n);

int viewwidth @export("viewwidth");
int viewheight @export("viewheight");
int scaledviewwidth @export("scaledviewwidth");
int viewwindowx @export("viewwindowx");
int viewwindowy @export("viewwindowy");
char*[800] rows;
char* background;

fn void init_buffer(int width, int height) @export("R_InitBuffer")
{
    viewwindowx = (render_pitch - width) >> 1;
    viewwindowy = width == render_pitch ? 0 : (HEIGHT - height) >> 1;
    for (int i = 0; i < height; i++)
    {
        rows[i] = video + (i + viewwindowy) * render_pitch + viewwindowx;
    }
}

int dc_x @export("dc_x");
int dc_yl @export("dc_yl");
int dc_yh @export("dc_yh");
int dc_iscale @export("dc_iscale");
int dc_texturemid @export("dc_texturemid");
char* dc_source @export("dc_source");
char* dc_colormap @export("dc_colormap");
char* dc_translation @export("dc_translation");
char* translationtables @export("translationtables");

fn void draw_column(int scale, bool player)
{
    if (dc_yl > dc_yh) return;
    char* dst = rows[dc_yl] + scale * dc_x;
    int frac = dc_texturemid + (dc_yl - centery) * dc_iscale;

    for (int y = dc_yl; y <= dc_yh; y++)
    {
        int row = frac >> 16;
        char color = player ? dc_translation[dc_source[row]] : dc_source[row & 127];
        dst[0] = dc_colormap[color];
        if (scale == 2) dst[1] = dst[0];
        frac += dc_iscale;
        dst += render_pitch;
    }
}

fn void column() @export("R_DrawColumn") => draw_column(1, false);
fn void column_low() @export("R_DrawColumnLow") => draw_column(2, false);
fn void player() @export("R_DrawTranslatedColumn") => draw_column(1, true);
fn void player_low() @export("R_DrawTranslatedColumnLow") => draw_column(2, true);

fn void init_tables() @export("R_InitTranslationTables")
{
    translationtables = alloc(3 * 256, STATIC, null);
    for (int i = 0; i < 256; i++)
    {
        bool green = i >= 0x70 && i < 0x80;
        translationtables[i] = (char)(green ? i - 0x10 : i);
        translationtables[i + 256] = (char)(green ? i - 0x30 : i);
        translationtables[i + 512] = (char)(green ? i - 0x50 : i);
    }
}

const int[50] FUZZ = {
    1,-1,1,-1,1,1,-1, 1,1,-1,1,1,1,-1, 1,1,1,-1,-1,-1,-1,
    1,-1,-1,1,1,1,1,-1, 1,-1,1,1,-1,-1,1, 1,-1,-1,-1,-1,1,1,
    1,1,-1,1,1,-1,1
};
int fuzzpos @export("fuzzpos");

fn void draw_fuzz(int scale)
{
    if (!dc_yl) dc_yl = 1;
    if (dc_yh == viewheight - 1) dc_yh--;
    if (dc_yl > dc_yh) return;

    char* dst = rows[dc_yl] + scale * dc_x;
    for (int y = dc_yl; y <= dc_yh; y++)
    {
        char* neighbor = dst + FUZZ[fuzzpos] * render_pitch;
        for (int i = 0; i < scale; i++) dst[i] = colormaps[1536 + neighbor[i]];
        if (++fuzzpos == 50) fuzzpos = 0;
        dst += render_pitch;
    }
}

fn void fuzz() @export("R_DrawFuzzColumn") => draw_fuzz(1);
fn void fuzz_low() @export("R_DrawFuzzColumnLow") => draw_fuzz(2);

int ds_y @export("ds_y");
int ds_x1 @export("ds_x1");
int ds_x2 @export("ds_x2");
int ds_xfrac @export("ds_xfrac");
int ds_yfrac @export("ds_yfrac");
int ds_xstep @export("ds_xstep");
int ds_ystep @export("ds_ystep");
char* ds_source @export("ds_source");
char* ds_colormap @export("ds_colormap");

// Two 6.10 coordinates in one word, including the carry from y into x.
fn uint pack(int x, int y) => (((uint)x << 10) & 0xffff0000) | (((uint)y >> 6) & 0xffff);

fn void draw_span(int scale)
{
    uint pos = pack(ds_xfrac, ds_yfrac);
    uint step = pack(ds_xstep, ds_ystep);
    int count = ds_x2 - ds_x1 + 1;
    ds_x1 *= scale;
    ds_x2 *= scale;
    char* dst = rows[ds_y] + ds_x1;
    for (int i = 0; i < count; i++)
    {
        uint spot = (pos >> 26) | ((pos >> 4) & 0xfc0);
        char color;
        if (art_shift)
        {
            uint width = 64u << art_shift;
            uint x = (pos >> (26-art_shift)) & (width-1);
            uint y = (pos >> (10-art_shift)) & (width-1);
            color = ds_colormap[flat_pixels[y*width+x]];
        }
        else { color = ds_colormap[ds_source[spot]]; }
        *dst++ = color;
        if (scale == 2) *dst++ = color;
        pos += step;
    }
}

fn void span() @export("R_DrawSpan") => draw_span(1);
fn void span_low() @export("R_DrawSpanLow") => draw_span(2);

fn void fill_background() @export("R_FillBackScreen")
{
    if (scaledviewwidth == WIDTH)
    {
        if (background != null) release(background);
        background = null;
        return;
    }
    if (background == null) background = alloc(WIDTH * HEIGHT, STATIC, null);
    char* name = gamemode == COMMERCIAL ? "GRNROCK" : "FLOOR7_2";
    char* tile = cache_flat(name);
    for (int y = 0; y < HEIGHT; y++)
    {
        for (int x = 0; x < WIDTH; x += 64)
        {
            memcpy(background + y * WIDTH + x, tile + (y & 63) * 64, 64);
        }
    }

    use_buffer(background);
    defer restore_buffer();
    int left = viewwindowx - 8;
    int right = viewwindowx + scaledviewwidth;
    int top = viewwindowy - 8;
    int bottom = viewwindowy + viewheight;
    char* edge = lump("brdr_t", CACHE);
    for (int x = viewwindowx; x < right; x += 8) patch(x, top, edge);
    edge = lump("brdr_b", CACHE);
    for (int x = viewwindowx; x < right; x += 8) patch(x, bottom, edge);
    edge = lump("brdr_l", CACHE);
    for (int y = viewwindowy; y < bottom; y += 8) patch(left, y, edge);
    edge = lump("brdr_r", CACHE);
    for (int y = viewwindowy; y < bottom; y += 8) patch(right, y, edge);
    patch(left, top, lump("brdr_tl", CACHE));
    patch(right, top, lump("brdr_tr", CACHE));
    patch(left, bottom, lump("brdr_bl", CACHE));
    patch(right, bottom, lump("brdr_br", CACHE));
}

fn void erase(uint start, int count) @export("R_VideoErase")
{
    if (background != null) memcpy(video + start, background + start, (usz)count);
}

fn void draw_border() @export("R_DrawViewBorder")
{
    if (scaledviewwidth == WIDTH) return;
    int top = (HEIGHT - viewheight) / 2;
    int side = (WIDTH - scaledviewwidth) / 2;
    erase(0, top * WIDTH + side);
    erase((uint)((viewheight + top) * WIDTH - side), top * WIDTH + side);
    for (int y = 1; y < viewheight; y++)
    {
        erase((uint)((top + y) * WIDTH - side), 2 * side);
    }
    mark(0, 0, WIDTH, HEIGHT);
}

struct Picture { ushort* pixels; int w, h, id, shift; }
extern int art_shift;

extern int render_pitch;
extern ushort* flat_pixels;
extern fn Picture* wall(int id) @cname("R_WallArt");

fn void textured(int id, int u) @export("R_DrawTexture")
{
    if (dc_yl > dc_yh) return;
    Picture* img = wall(id);
    int x = (u >> (16-art_shift)) & (img.w-1);
    char* dst = rows[dc_yl]+dc_x;
    int frac = dc_texturemid + (dc_yl-centery)*dc_iscale;
    for (int y = dc_yl; y <= dc_yh; ++y)
    {
        int v = (frac >> (16-art_shift)) & ((128 << art_shift)-1);
        ushort c = img.pixels[(v % img.h)*img.w+x];
        *dst = c == 65535 ? dc_colormap[dc_source[v >> art_shift]] : dc_colormap[c];
        dst += render_pitch;
        frac += dc_iscale;
    }
}

// A two-sided midtexture does not repeat vertically. Leave gaps untouched.
fn void grate(int id, int col) @export("R_DrawGrate")
{
    if (dc_yl > dc_yh) return;
    Picture* img = wall(id);
    int x = col & (img.w-1);
    char* dst = rows[dc_yl]+dc_x;
    int frac = dc_texturemid + (dc_yl-centery)*dc_iscale;
    for (int y = dc_yl; y <= dc_yh; ++y)
    {
        int v = frac >> (16-art_shift);
        if (v >= 0 && v < img.h)
        {
            ushort c = img.pixels[v*img.w+x];
            if (c != 65535) *dst = dc_colormap[c];
        }
        dst += render_pitch;
        frac += dc_iscale;
    }
}
