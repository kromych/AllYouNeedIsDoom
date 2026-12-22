// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::walls;

const uint QUARTER = 0x40000000;
const uint HALF = 0x80000000;
const int LOW = -2147483647-1;
const int HIGH = 2147483647;
const int UPPER = 2;
const int LOWER = 1;

struct Vertex { int x, y; }
struct Sector { int floor, ceiling; short flat, sky, light; }
struct Face { int dx, dy; short top, bottom, middle; }
struct Line { Vertex*[2] ends; int dx, dy; short flags; }
struct Segment
{
    Vertex* a;
    Vertex* b;
    int offset;
    uint angle;
    Face* side;
    Line* wall;
    Sector* front;
    Sector* back;
}
struct Drawseg
{
    Segment* wall;
    int first, last, scale, end, step, mask, bottom, top;
    short* above;
    short* below;
    short* columns;
}
struct Plane { int[5] info; char[322] top, bottom; }
struct Edge { int y, step; }
struct Layer { int texture, origin; }
alias Draw = fn void();

extern Drawseg[256] drawsegs;
extern Drawseg* ds_p;
extern Segment* curline;
extern Face* sidedef;
extern Line* linedef;
extern Sector* frontsector;
extern Sector* backsector;
extern Plane* floorplane;
extern Plane* ceilingplane;
extern short* lastopening;
extern short[81920] openings;
extern fn void fail(char* msg, ...) @cname("I_Error");
extern short[1280] floorclip;
extern short[1280] ceilingclip;
extern short[1280] screenheightarray;
extern short[1280] negonearray;
extern int* texturetranslation;
extern int* textureheight;
extern int skyflatnum;
extern uint viewangle;
extern int viewz;
extern int viewheight;
extern int centeryfrac;
extern uint[1281] xtoviewangle;
extern int[10240] finesine;
extern int[4096] finetangent;
extern char*[48][16] scalelight;
extern int extralight;
extern char* fixedcolormap;
extern short* mfloorclip;
extern short* mceilingclip;
extern int spryscale;
extern int sprtopscreen;
extern int dc_texturemid;
extern int dc_x;
extern int dc_yl;
extern int dc_yh;
extern int dc_iscale;
extern char* dc_source;
extern char* dc_colormap;
extern Draw colfunc;
extern fn int mul(int a, int b) @cname("FixedMul");
extern fn int distance(int x, int y) @cname("R_PointToDist");
extern fn int project(uint angle) @cname("R_ScaleFromGlobalAngle");
extern fn Plane* check(Plane* p, int first, int last) @cname("R_CheckPlane");
extern fn char* column(int texture, int x) @cname("R_GetColumn");
extern fn void draw_masked(char* src) @cname("R_DrawMaskedColumn");

uint rw_normalangle @export("rw_normalangle");
uint rw_angle1 @export("rw_angle1");
int rw_distance @export("rw_distance");
int rw_x @export("rw_x");
int rw_stopx @export("rw_stopx");
char** walllights @export("walllights");
int segtextured @export("segtextured");
int markfloor @export("markfloor");
int markceiling @export("markceiling");
int scale, step, offset;
uint center;
Edge top, bottom, high, low;
Layer upper, lower, middle;
short* masked;

fn int min(int a, int b) => a < b ? a : b;
fn int max(int a, int b) => a > b ? a : b;

fn void light(Segment* s)
{
    int level = (s.front.light >> 4) + extralight;
    if (s.a.y == s.b.y) { --level; }
    else if (s.a.x == s.b.x) { ++level; }
    walllights = &scalelight[max(0, min(15, level))][0];
}

fn char* shade(int factor)
{
    uint index = (uint)factor / (uint)(render_pitch/320) >> 12;
    return walllights[index >= 48 ? 47u : index];
}

fn int inverse(int factor) => (int)(0xffffffffu / (uint)factor);

fn void posts(Drawseg* d, int first, int last) @export("R_RenderMaskedSegRange")
{
    Segment* s = d.wall;
    Sector* f = s.front;
    Sector* b = s.back;
    curline = s;
    frontsector = f;
    backsector = b;
    int tex = texturetranslation[s.side.middle];
    light(s);
    step = d.step;
    spryscale = d.scale + (first-d.first)*step;
    mfloorclip = d.below;
    mceilingclip = d.above;
    int origin = (s.wall.flags & 16) ? max(f.floor, b.floor)+textureheight[tex]
                                     : min(f.ceiling, b.ceiling);
    dc_texturemid = origin-viewz+s.side.dy;
    if (fixedcolormap) dc_colormap = fixedcolormap;
    short done = art_shift ? -1 : 32767;
    for (dc_x = first; dc_x <= last; ++dc_x)
    {
        short col = d.columns[dc_x];
        if (col != done)
        {
            if (!fixedcolormap) dc_colormap = shade(spryscale);
            sprtopscreen = centeryfrac - mul(dc_texturemid, spryscale);
            dc_iscale = inverse(spryscale);
            if (art_shift)
            {
                dc_yl = max(0, mceilingclip[dc_x]+1);
                dc_yh = min(viewheight-1, mfloorclip[dc_x]-1);
                grate(tex, col);
            }
            else { draw_masked(column(tex, col)-3); }
            d.columns[dc_x] = done;
        }
        spryscale += step;
    }
}

fn void mark(Plane* p, int x, int first, int last)
{
    if (first > last) return;
    set_bounds(p, x, first, last);
}

fn void draw(Layer part, int col, int first, int last)
{
    dc_yl = first;
    dc_yh = last;
    dc_texturemid = part.origin;
    dc_source = column(part.texture, col >> 16);
    if (art_shift) { textured(part.texture, col); }
    else { colfunc(); }
}

fn void render() @export("R_RenderSegLoop")
{
    for (; rw_x < rw_stopx; ++rw_x)
    {
        int x = rw_x;
        int first = ceilingclip[x]+1;
        int last = floorclip[x]-1;
        int y1 = max((top.y+4095) >> 12, first);
        int y2 = min(bottom.y >> 12, last);
        if (markceiling) mark(ceilingplane, x, first, min(y1-1, last));
        if (markfloor) mark(floorplane, x, max(y2+1, first), last);
        int col = 0;
        if (segtextured)
        {
            uint angle = (center+xtoviewangle[x]) >> 19;
            // The reference continues into the sine table for edge-on walls.
            int t = angle < 4096 ? finetangent[angle] : finesine[angle-4096];
            col = offset-mul(t, rw_distance);
            dc_colormap = shade(scale);
            dc_x = x;
            dc_iscale = inverse(scale);
        }
        if (middle.texture)
        {
            draw(middle, col, y1, y2);
            ceilingclip[x] = (short)viewheight;
            floorclip[x] = -1;
        }
        else
        {
            if (upper.texture)
            {
                int end = min(high.y >> 12, last);
                high.y += high.step;
                if (end >= y1) draw(upper, col, y1, end);
                ceilingclip[x] = (short)max(end, y1-1);
            }
            else if (markceiling) { ceilingclip[x] = (short)(y1-1); }
            if (lower.texture)
            {
                int start = max((low.y+4095) >> 12, ceilingclip[x]+1);
                low.y += low.step;
                if (start <= y2) draw(lower, col, start, y2);
                floorclip[x] = (short)min(start, y2+1);
            }
            else if (markfloor) { floorclip[x] = (short)(y2+1); }
            if (masked)
            {
                // Scaled columns fit in 15 bits. Reserve -1 for consumed columns.
                int u = art_shift ? (col >> (16-art_shift)) & 32767 : col >> 16;
                masked[x] = (short)u;
            }
        }
        scale += step;
        top.y += top.step;
        bottom.y += bottom.step;
    }
}

// Allocate only the visible interval. The sprite pass uses screen coordinates.
fn short* reserve(int first)
{
    int n = rw_stopx-first;
    if (lastopening - &openings[0] + n > openings.len) fail("R_StoreWallRange: no more openings");
    short* result = lastopening-first;
    lastopening += n;
    return result;
}

fn short* save(short* src, int first)
{
    short* dst = reserve(first);
    for (int x = first; x < rw_stopx; ++x) dst[x] = src[x];
    return dst;
}

fn Edge edge(int height)
{
    int h = height >> 4;
    return { (centeryfrac >> 4)-mul(h, scale), -mul(step, h) };
}

fn void silhouette(Drawseg* d, Sector* f, Sector* b)
{
    d.mask = 0;
    d.above = null;
    d.below = null;
    if (f.floor > b.floor || b.floor > viewz)
    {
        d.mask |= LOWER;
        d.bottom = f.floor > b.floor ? f.floor : HIGH;
    }
    if (f.ceiling < b.ceiling || b.ceiling < viewz)
    {
        d.mask |= UPPER;
        d.top = f.ceiling < b.ceiling ? f.ceiling : LOW;
    }
    if (b.ceiling <= f.floor)
    {
        d.below = &negonearray[0];
        d.bottom = HIGH;
        d.mask |= LOWER;
    }
    if (b.floor >= f.ceiling)
    {
        d.above = &screenheightarray[0];
        d.top = LOW;
        d.mask |= UPPER;
    }
}

fn void surfaces(Drawseg* d)
{
    Sector* f = frontsector;
    Sector* b = backsector;
    Face* s = sidedef;
    bool unpeg = (linedef.flags & 16) != 0;
    int roof = f.ceiling-viewz;
    int base = f.floor-viewz;
    middle.texture = upper.texture = lower.texture = 0;
    masked = null;
    markfloor = markceiling = 1;
    if (!b)
    {
        middle.texture = texturetranslation[s.middle];
        middle.origin = s.dy + (unpeg ? base+textureheight[s.middle] : roof);
        d.mask = UPPER | LOWER;
        d.above = &screenheightarray[0];
        d.below = &negonearray[0];
        d.bottom = HIGH;
        d.top = LOW;
    }
    else
    {
        silhouette(d, f, b);
        int hi = b.ceiling-viewz;
        int lo = b.floor-viewz;
        if (f.sky == skyflatnum && b.sky == skyflatnum) roof = hi;
        if (b.ceiling > f.floor && b.floor < f.ceiling && f.light == b.light)
        {
            if (lo == base && b.flat == f.flat) markfloor = 0;
            if (hi == roof && b.sky == f.sky) markceiling = 0;
        }
        if (hi < roof)
        {
            upper.texture = texturetranslation[s.top];
            upper.origin = s.dy + ((linedef.flags & 8) ? roof : hi+textureheight[s.top]);
            high = edge(hi);
        }
        if (lo > base)
        {
            lower.texture = texturetranslation[s.bottom];
            lower.origin = s.dy + (unpeg ? roof : lo);
            low = edge(lo);
        }
        if (s.middle) masked = reserve(rw_x);
    }
    d.columns = masked;
    top = edge(roof);
    bottom = edge(base);
    if (f.floor >= viewz) markfloor = 0;
    if (f.ceiling <= viewz && f.sky != skyflatnum) markceiling = 0;
    segtextured = middle.texture | upper.texture | lower.texture | (int)(masked != null);
}

fn void store(int first, int last) @export("R_StoreWallRange")
{
    Drawseg* d = ds_p;
    if (d == &drawsegs[0]+256) return;
    Segment* s = curline;
    sidedef = s.side;
    linedef = s.wall;
    linedef.flags |= 256;
    rw_normalangle = s.angle+QUARTER;
    uint diff = rw_normalangle-rw_angle1;
    uint a = diff > HALF ? 0u-diff : diff;
    if (a > QUARTER) a = QUARTER;
    int hyp = distance(s.a.x, s.a.y);
    rw_distance = mul(hyp, finesine[(QUARTER-a) >> 19]);
    d.first = rw_x = first;
    rw_stopx = last+1;
    d.last = last;
    d.wall = s;
    scale = project(viewangle+xtoviewangle[first]);
    d.scale = d.end = scale;
    if (last > first)
    {
        d.end = project(viewangle+xtoviewangle[last]);
        step = (d.end-scale)/(last-first);
        d.step = step;
    }
    surfaces(d);
    if (segtextured)
    {
        offset = mul(hyp, finesine[a >> 19]);
        if (diff < HALF) offset = -offset;
        offset += sidedef.dx+s.offset;
        center = QUARTER+viewangle-rw_normalangle;
        if (!fixedcolormap) light(s);
    }
    if (markceiling) ceilingplane = check(ceilingplane, first, last);
    if (markfloor) floorplane = check(floorplane, first, last);
    render();

    if (masked)
    {
        if (!(d.mask & UPPER)) d.top = LOW;
        if (!(d.mask & LOWER)) d.bottom = HIGH;
        d.mask = UPPER | LOWER;
    }
    if ((d.mask & UPPER) && !d.above) d.above = save(&ceilingclip[0], first);
    if ((d.mask & LOWER) && !d.below) d.below = save(&floorclip[0], first);
    ++ds_p;
}

extern int render_pitch;
extern int art_shift;
extern fn void set_bounds(Plane* p, int x, int a, int b) @cname("R_MarkPlane");
extern fn void textured(int id, int u) @cname("R_DrawTexture");
extern fn void grate(int id, int col) @cname("R_DrawGrate");
