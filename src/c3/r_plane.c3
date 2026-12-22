// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::planes;
const int WIDTH = 320;
const int HEIGHT = 800;
const char UNUSED = 255;

struct Plane
{
    int height, picture, light, first, last;
    // Each edge has a guard column. Pixel x lives at x+1.
    char[322] top;
    char[322] bottom;
}
struct Row { int height, distance, dx, dy; }
alias Draw = fn void();

const int LIMIT = 512;
Plane[LIMIT] visplanes @export("visplanes");
Plane* lastvisplane @export("lastvisplane");
Plane* floorplane @export("floorplane");
Plane* ceilingplane @export("ceilingplane");
short[81920] openings @export("openings");
short* lastopening @export("lastopening");
short[1280] floorclip @export("floorclip");
short[1280] ceilingclip @export("ceilingclip");
int[HEIGHT] yslope @export("yslope");
int[1280] distscale @export("distscale");
int planeheight @export("planeheight");
int used, base_x, base_y, light;
int[HEIGHT] start;
Row[HEIGHT] cache;

extern int viewwidth;
extern int viewheight;
extern int viewx;
extern int viewy;
extern int viewz;
extern uint viewangle;
extern uint[1281] xtoviewangle;
extern int centerxfrac;
extern int detailshift;
extern int pspriteiscale;
extern int skyflatnum;
extern int skytexture;
extern int skytexturemid;
extern fn int flat_lump(int pic) @cname("R_FlatLump");
extern int extralight;
extern char*[128][16] zlight;
extern char* fixedcolormap;
extern char* colormaps;
extern int[10240] finesine;
extern int* finecosine;

extern int ds_xfrac;
extern int ds_yfrac;
extern int ds_xstep;
extern int ds_ystep;
extern int ds_x1;
extern int ds_x2;
extern int ds_y;
extern char* ds_colormap;
extern char* ds_source;
extern Draw spanfunc;
extern int dc_yl;
extern int dc_yh;
extern int dc_x;
extern int dc_iscale;
extern int dc_texturemid;
extern char* dc_colormap;
extern char* dc_source;
extern Draw colfunc;

extern fn int mul(int a, int b) @cname("FixedMul");
extern fn int divide(int a, int b) @cname("FixedDiv");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn char* column(int texture, int x) @cname("R_GetColumn");
extern fn char* load(int lump, int tag) @cname("W_CacheLumpNum");
extern fn void release(int lump) @cname("W_ReleaseLumpNum");

fn int min(int a, int b) => a < b ? a : b;
fn int max(int a, int b) => a > b ? a : b;

fn void init() @export("R_InitPlanes") {}

fn void clear() @export("R_ClearPlanes")
{
    for (int x = 0; x < viewwidth; x++)
    {
        floorclip[x] = (short)viewheight;
        ceilingclip[x] = -1;
    }
    used = 0;
    lastvisplane = &visplanes[0];
    lastopening = &openings[0];
    for (int y = 0; y < HEIGHT; y++) cache[y].height = 0;
    uint a = (viewangle - 0x40000000u) >> 19;
    base_x = divide(finecosine[a], centerxfrac);
    base_y = -divide(finesine[a], centerxfrac);
}

fn Plane* create(int height, int picture, int level, int first, int last)
{
    if (used == visplanes.len) fail("R_FindPlane: no more visplanes");
    Plane* p = &visplanes[used++];
    lastvisplane = p + 1;
    p.height = height;
    p.picture = picture;
    p.light = level;
    p.first = first;
    p.last = last;
    if (viewwidth > WIDTH)
    {
        for (int x = 1; x <= viewwidth; ++x) edges[used-1].top[x] = 65535;
    }
    else
    {
        for (int x = 1; x <= WIDTH; x++) p.top[x] = UNUSED;
    }
    return p;
}

fn Plane* find(int height, int picture, int level) @export("R_FindPlane")
{
    if (picture == skyflatnum)
    {
        height = 0;
        level = 0;
    }
    for (int i = 0; i < used; i++)
    {
        Plane* p = &visplanes[i];
        if (p.height == height && p.picture == picture && p.light == level) return p;
    }
    return create(height, picture, level, max(WIDTH, viewwidth), -1);
}

fn Plane* extend(Plane* p, int first, int last) @export("R_CheckPlane")
{
    int end = min(p.last, last);
    for (int x = max(p.first, first); x <= end; x++)
    {
        if (upper(p, x+1) != 65535) return create(p.height, p.picture, p.light, first, last);
    }
    p.first = min(p.first, first);
    p.last = max(p.last, last);
    return p;
}

fn void map_row(int y, int first, int last) @export("R_MapPlane")
{
    Row* r = &cache[y];
    if (r.height != planeheight)
    {
        r.height = planeheight;
        r.distance = mul(planeheight, yslope[y]);
        r.dx = mul(r.distance, base_x);
        r.dy = mul(r.distance, base_y);
    }
    ds_xstep = r.dx;
    ds_ystep = r.dy;
    int length = mul(r.distance, distscale[first]);
    uint angle = (viewangle + xtoviewangle[first]) >> 19;
    ds_xfrac = viewx + mul(finecosine[angle], length);
    ds_yfrac = -viewy - mul(finesine[angle], length);
    int i = r.distance >> 20;
    ds_colormap = fixedcolormap ? fixedcolormap : zlight[light][i < 0 || i > 127 ? 127 : i];
    ds_y = y;
    ds_x1 = first;
    ds_x2 = last;
    spanfunc();
}

fn void spans(int x, int a, int b, int c, int d) @export("R_MakeSpans")
{
    for (; a < c && a <= b; a++) map_row(a, start[a], x-1);
    for (; b > d && b >= a; b--) map_row(b, start[b], x-1);
    for (; c < a && c <= d; c++) start[c] = x;
    for (; d > b && d >= c; d--) start[d] = x;
}

fn void draw_sky(Plane* p)
{
    dc_iscale = pspriteiscale >> detailshift;
    dc_colormap = colormaps;
    dc_texturemid = skytexturemid;
    for (int x = p.first; x <= p.last; x++)
    {
        dc_yl = upper(p, x+1);
        dc_yh = lower(p, x+1);
        if (dc_yl > dc_yh) continue;
        dc_x = x;
        uint angle = viewangle + xtoviewangle[x];
        dc_source = column(skytexture, (int)(angle >> 22));
        // One turn covers 1024 columns. Keep 16 fractional bits for scaled art.
        if (art_shift) { textured(skytexture, (int)(angle >> 6)); }
        else { colfunc(); }
    }
}

fn void draw() @export("R_DrawPlanes")
{
    for (int i = 0; i < used; i++)
    {
        Plane* p = &visplanes[i];
        if (p.first > p.last) continue;
        if (p.picture == skyflatnum)
        {
            draw_sky(p);
            continue;
        }
        int lump = flat_lump(p.picture);
        ds_source = load(lump, 1);
        if (art_shift) select_flat(lump, ds_source);
        defer release(lump);
        planeheight = p.height - viewz;
        if (planeheight < 0) planeheight = -planeheight;
        light = max(0, min(15, (p.light >> 4) + extralight));
        if (viewwidth > WIDTH)
        {
            edges[i].top[p.first] = edges[i].top[p.last+2] = 65535;
        }
        else
        {
            p.top[p.first] = p.top[p.last+2] = UNUSED;
        }
        for (int x = p.first; x <= p.last+1; x++)
        {
            spans(x, upper(p, x), lower(p, x), upper(p, x+1), lower(p, x+1));
        }
    }
}

// Preserve the classic plane ABI while allowing 800 rows plus a sentinel.
struct Bounds { ushort[1282] top, bottom; }
Bounds[LIMIT] edges;
extern int art_shift;
extern fn void textured(int id, int u) @cname("R_DrawTexture");
extern fn void select_flat(int id, char* data) @cname("R_SelectFlat");

fn Bounds* bounds(Plane* p) => &edges[p - &visplanes[0]];

fn int upper(Plane* p, int x)
{
    if (viewwidth > WIDTH) return bounds(p).top[x];
    return p.top[x] == UNUSED ? 65535 : (int)p.top[x];
}

fn int lower(Plane* p, int x)
{
    if (viewwidth > WIDTH) return bounds(p).bottom[x];
    return p.bottom[x];
}

fn void set_bounds(Plane* p, int x, int a, int b) @export("R_MarkPlane")
{
    if (viewwidth > WIDTH)
    {
        Bounds* e = bounds(p);
        e.top[x+1] = (ushort)a;
        e.bottom[x+1] = (ushort)b;
    }
    else
    {
        p.top[x+1] = (char)a;
        p.bottom[x+1] = (char)b;
    }
}
