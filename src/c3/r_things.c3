// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::sprites;

const int UNIT = 65536;
const int LIMIT = 128;
const int SHADOW = 0x40000;
const int BRIGHT = 0x8000;
const int TRANSLATION = 0xc000000;

struct Frame { int rotate; short[8] lumps; char[8] flips; }
struct Sprite { int count; Frame* frames; }
struct Lump
{
    char[8] name;
    void* file;
    uint position, length;
    void* cache;
    Lump* next;
}
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int[2] heights;
    short[2] flats;
    short light;
    short[2] tags;
    int heard;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    Actor* things;
}
struct Actor
{
    usz[3] thinker;
    int x, y, z;
    Actor* next;
    Actor* prev;
    uint angle;
    int sprite, frame;
    usz[2] links;
    Sector** area;
    int[9] motion;
    void* info;
    int tics;
    void* state;
    int flags;
}
struct State { int sprite, frame; }
struct Overlay { State* state; int tics, x, y; }
struct Player
{
    Actor* body;
    char[48] stats;
    int[6] powers;
    int[37] inventory;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Overlay[2] weapons;
}
struct Visible
{
    Visible* prev;
    Visible* next;
    int first, last, x, y, bottom, top, start, scale, step, origin, patch;
    char* colors;
    int flags;
}
struct Drawseg
{
    void* wall;
    int first, last, scale, end, step, mask, bottom, top;
    short* above;
    short* below;
    short* columns;
}
alias Draw = fn void();

int pspritescale @export("pspritescale");
int pspriteiscale @export("pspriteiscale");
short[1280] negonearray @export("negonearray");
short[1280] screenheightarray @export("screenheightarray");
Sprite* sprites @export("sprites");
int numsprites @export("numsprites");
Visible[LIMIT] vissprites @export("vissprites");
Visible* vissprite_p @export("vissprite_p");
Visible vsprsortedhead @export("vsprsortedhead");
Visible overflowsprite @export("overflowsprite");
short* mfloorclip @export("mfloorclip");
short* mceilingclip @export("mceilingclip");
int spryscale @export("spryscale");
int sprtopscreen @export("sprtopscreen");
Frame[29] staged;
int count, light;
short[1280] clip_top, clip_bottom;

extern int firstspritelump;
extern int lastspritelump;
extern Lump* lumpinfo;
extern int modifiedgame;
extern int* spritewidth;
extern int* spriteoffset;
extern int* spritetopoffset;
extern Drawseg[256] drawsegs;
extern Drawseg* ds_p;
extern Player* viewplayer;
extern int viewangleoffset;
extern int viewwidth;
extern int viewheight;
extern int viewx;
extern int viewy;
extern int viewz;
extern int viewsin;
extern int viewcos;
extern int centeryfrac;
extern int centerxfrac;
extern int projection;
extern int detailshift;
extern int validcount;
extern int extralight;
extern char*[48][16] scalelight;
extern char* fixedcolormap;
extern char* colormaps;
extern char* translationtables;
extern char* dc_source;
extern char* dc_translation;
extern char* dc_colormap;
extern int dc_x;
extern int dc_yl;
extern int dc_yh;
extern int dc_iscale;
extern int dc_texturemid;
extern Draw colfunc;
extern Draw basecolfunc;
extern Draw transcolfunc;
extern Draw fuzzcolfunc;
extern fn void* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn int require_lump(char* name) @cname("W_GetNumForName");
extern fn char* load(int id, int tag) @cname("W_CacheLumpNum");
extern fn int mul(int a, int b) @cname("FixedMul");
extern fn int divide(int a, int b) @cname("FixedDiv");
extern fn uint angle(int x, int y) @cname("R_PointToAngle");
extern fn int side(int x, int y, void* wall) @cname("R_PointOnSegSide");
extern fn void posts(Drawseg* d, int first, int last) @cname("R_RenderMaskedSegRange");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn int strncasecmp(char* a, char* b, usz n);
extern fn void* memset(void* p, int value, usz n);
extern fn void* memcpy(void* dst, void* src, usz n);

fn int min(int a, int b) => a < b ? a : b;
fn int max(int a, int b) => a > b ? a : b;
fn int abs(int n) => n < 0 ? -n : n;

fn void install(int id, uint index, uint rot, int flip) @export("R_InstallSpriteLump")
{
    if (index >= 29 || rot > 8) fail("R_InstallSpriteLump: invalid frame or rotation");
    count = max(count, (int)index+1);
    Frame* f = &staged[index];
    if (!f.rotate || (!rot && f.rotate == 1)) fail("R_InitSprites: conflicting rotations");
    short image = (short)(id-firstspritelump);
    if (!rot)
    {
        f.rotate = 0;
        for (int j = 0; j < 8; ++j)
        {
            f.lumps[j] = image;
            f.flips[j] = (char)flip;
        }
        return;
    }
    f.rotate = 1;
    if (f.lumps[rot-1] != -1) fail("R_InitSprites: duplicate rotation");
    f.lumps[rot-1] = image;
    f.flips[rot-1] = (char)flip;
}

fn void definitions(char** names) @export("R_InitSpriteDefs")
{
    numsprites = 0;
    while (names[numsprites]) ++numsprites;
    if (!numsprites) return;
    sprites = zone(numsprites*(int)Sprite::size, 1, null);
    for (int i = 0; i < numsprites; ++i)
    {
        count = 0;
        memset(&staged[0], -1, 29*Frame::size);
        for (int j = firstspritelump; j <= lastspritelump; ++j)
        {
            char* name = &lumpinfo[j].name[0];
            if (strncasecmp(name, names[i], 4)) continue;
            int id = modifiedgame ? require_lump(name) : j;
            install(id, (uint)name[4]-'A', (uint)name[5]-'0', 0);
            if (name[6]) install(j, (uint)name[6]-'A', (uint)name[7]-'0', 1);
        }
        sprites[i].count = count;
        if (!count) continue;
        for (int j = 0; j < count; ++j)
        {
            for (int k = 0; k < 8; ++k)
            {
                if (staged[j].lumps[k] == -1) fail("R_InitSprites: missing frame or rotation");
            }
        }
        int bytes = count*(int)Frame::size;
        sprites[i].frames = zone(bytes, 1, null);
        memcpy(sprites[i].frames, &staged[0], (usz)bytes);
    }
}

fn void init(char** names) @export("R_InitSprites")
{
    for (int i = 0; i < 1280; ++i) negonearray[i] = -1;
    definitions(names);
}

fn void clear() @export("R_ClearSprites")
{
    vissprite_p = &vissprites[0];
}

fn Visible* new_sprite() @export("R_NewVisSprite")
{
    if (vissprite_p == &vissprites[0]+LIMIT) return &overflowsprite;
    return vissprite_p++;
}

fn void masked(char* p) @export("R_DrawMaskedColumn")
{
    int base = dc_texturemid;
    while (p[0] != 255)
    {
        int y = sprtopscreen+spryscale*p[0];
        int end = y+spryscale*p[1];
        dc_yl = max((y+UNIT-1) >> 16, mceilingclip[dc_x]+1);
        dc_yh = min((end-1) >> 16, mfloorclip[dc_x]-1);
        if (dc_yl <= dc_yh)
        {
            dc_source = p+3;
            dc_texturemid = base-p[0]*UNIT;
            colfunc();
        }
        p += (sz)(p[1]+4);
    }
    dc_texturemid = base;
}

fn void paint(Visible* v, int first, int last) @export("R_DrawVisSprite")
{
    char* data = load(firstspritelump+v.patch, 8);
    int* columns = (int*)(data+8);
    dc_colormap = v.colors;
    if (!dc_colormap) { colfunc = fuzzcolfunc; }
    else if (v.flags & TRANSLATION)
    {
        colfunc = transcolfunc;
        dc_translation = translationtables + ((v.flags & TRANSLATION) >> 18)-256;
    }
    dc_iscale = abs(v.step) >> detailshift;
    dc_texturemid = v.origin;
    spryscale = v.scale;
    sprtopscreen = centeryfrac - mul(v.origin, v.scale);
    if (art_shift && dc_colormap)
    {
        draw_art(v, sprite_art(firstspritelump+v.patch, data));
        colfunc = basecolfunc;
        return;
    }
    int frac = v.start;
    for (dc_x = v.first; dc_x <= v.last; ++dc_x)
    {
        masked(data+columns[frac >> 16]);
        frac += v.step;
    }
    colfunc = basecolfunc;
}

fn void select_light(Sector* s)
{
    light = max(0, min(15, (s.light >> 4)+extralight));
}

fn char* palette(bool invisible, int frame, int level)
{
    if (invisible) return null;
    if (fixedcolormap) return fixedcolormap;
    if (frame & BRIGHT) return colormaps;
    return scalelight[light][min(47, level)];
}

fn void place(Visible* v, int first, int last, int id, bool flip, int scale, int inverse)
{
    v.first = max(0, first);
    v.last = min(viewwidth-1, last);
    v.patch = id;
    v.scale = scale << detailshift;
    v.step = flip ? -inverse : inverse;
    v.start = flip ? spritewidth[id]-1 : 0;
    v.start += v.step*(v.first-first);
}

fn void project(Actor* m) @export("R_ProjectSprite")
{
    int x = m.x-viewx;
    int y = m.y-viewy;
    int depth = mul(x, viewcos)+mul(y, viewsin);
    if (depth < 4*UNIT) return;
    int lateral = mul(x, viewsin)-mul(y, viewcos);
    if (abs(lateral) > (depth << 2)) return;
    int scale = divide(projection, depth);
    Frame* f = &sprites[m.sprite].frames[m.frame & 0x7fff];
    uint rot = f.rotate ? (angle(m.x, m.y)-m.angle+0x90000000u) >> 29 : 0;
    int id = f.lumps[rot];
    int left = lateral-spriteoffset[id];
    int first = (centerxfrac + mul(left, scale)) >> 16;
    int last = ((centerxfrac + mul(left+spritewidth[id], scale)) >> 16)-1;
    if (first > viewwidth || last < 0) return;
    Visible* v = new_sprite();
    place(v, first, last, id, f.flips[rot] != 0, scale, divide(UNIT, scale));
    v.flags = m.flags;
    v.x = m.x;
    v.y = m.y;
    v.bottom = m.z;
    v.top = m.z+spritetopoffset[id];
    v.origin = v.top-viewz;
    v.colors = palette((m.flags & SHADOW) != 0, m.frame, (scale/(render_pitch/320)) >> (12-detailshift));
}

fn void add(Sector* s) @export("R_AddSprites")
{
    if (s.valid == validcount) return;
    s.valid = validcount;
    select_light(s);
    for (Actor* m = s.things; m; m = m.next) project(m);
}

fn void weapon(Overlay* p) @export("R_DrawPSprite")
{
    State* st = p.state;
    Frame* f = &sprites[st.sprite].frames[st.frame & 0x7fff];
    int id = f.lumps[0];
    int left = p.x-160*UNIT-spriteoffset[id];
    int first = (centerxfrac + mul(left, pspritescale)) >> 16;
    int last = ((centerxfrac + mul(left+spritewidth[id], pspritescale)) >> 16)-1;
    if (first > viewwidth || last < 0) return;
    Visible v = {};
    place(&v, first, last, id, f.flips[0] != 0, pspritescale, pspriteiscale);
    v.origin = 100*UNIT+UNIT/2-p.y+spritetopoffset[id];
    int cloak = viewplayer.powers[2];
    v.colors = palette(cloak > 128 || (cloak & 8) != 0, st.frame, 47);
    paint(&v, v.first, v.last);
}

fn void weapons() @export("R_DrawPlayerSprites")
{
    select_light(*viewplayer.body.area);
    mfloorclip = &screenheightarray[0];
    mceilingclip = &negonearray[0];
    for (int i = 0; i < 2; ++i)
    {
        Overlay* p = &viewplayer.weapons[i];
        if (p.state) weapon(p);
    }
}

fn void sort() @export("R_SortVisSprites")
{
    Visible* head = &vsprsortedhead;
    head.next = head.prev = head;
    for (Visible* v = &vissprites[0]; v < vissprite_p; ++v)
    {
        // Insert after the last image with equal scale.
        Visible* prev = head.prev;
        while (prev != head && prev.scale > v.scale) prev = prev.prev;
        v.prev = prev;
        v.next = prev.next;
        prev.next.prev = v;
        prev.next = v;
    }
}

fn void draw(Visible* v) @export("R_DrawSprite")
{
    for (int x = v.first; x <= v.last; ++x) clip_bottom[x] = clip_top[x] = -2;
    Drawseg* d = ds_p;
    while (d != &drawsegs[0])
    {
        --d;
        int first = max(d.first, v.first);
        int last = min(d.last, v.last);
        if (first > last || (!d.mask && !d.columns)) continue;
        if (max(d.scale, d.end) < v.scale ||
            (min(d.scale, d.end) < v.scale && !side(v.x, v.y, d.wall)))
        {
            if (d.columns) posts(d, first, last);
            continue;
        }
        bool below = (d.mask & 1) != 0 && v.bottom < d.bottom;
        bool above = (d.mask & 2) != 0 && v.top > d.top;
        for (int x = first; x <= last; ++x)
        {
            if (below && clip_bottom[x] == -2) clip_bottom[x] = d.below[x];
            if (above && clip_top[x] == -2) clip_top[x] = d.above[x];
        }
    }
    for (int x = v.first; x <= v.last; ++x)
    {
        if (clip_bottom[x] == -2) clip_bottom[x] = (short)viewheight;
        if (clip_top[x] == -2) clip_top[x] = -1;
    }
    mfloorclip = &clip_bottom[0];
    mceilingclip = &clip_top[0];
    paint(v, v.first, v.last);
}

fn void draw_all() @export("R_DrawMasked")
{
    sort();
    Visible* head = &vsprsortedhead;
    for (Visible* v = head.next; v != head; v = v.next) draw(v);
    Drawseg* d = ds_p;
    while (d != &drawsegs[0])
    {
        --d;
        if (d.columns) posts(d, d.first, d.last);
    }
    if (!viewangleoffset) weapons();
}

struct Picture { ushort* pixels; int w, h, id, shift; }
extern int art_shift;

extern int render_pitch;
extern char* video @cname("I_VideoBuffer");
extern fn Picture* sprite_art(int id, char* data) @cname("R_SpriteArt");

fn void draw_art(Visible* v, Picture* img)
{
    int upper = max(0, (sprtopscreen+UNIT-1) >> 16);
    int lower = min(viewheight-1, (sprtopscreen+spryscale*(img.h >> art_shift)-1) >> 16);
    int frac = v.start;
    for (int x = v.first; x <= v.last; ++x)
    {
        int u = frac >> (16-art_shift);
        frac += v.step;
        if (u < 0 || u >= img.w) continue;
        int a = max(upper, mceilingclip[x]+1);
        int b = min(lower, mfloorclip[x]-1);
        for (int y = a; y <= b; ++y)
        {
            int row = (v.origin+(y-(centeryfrac >> 16))*dc_iscale) >> (16-art_shift);
            if (row < 0 || row >= img.h) continue;
            ushort c = img.pixels[row*img.w+u];
            if (c == 65535) continue;
            if (v.flags & TRANSLATION) c = dc_translation[c];
            video[y*render_pitch+x] = dc_colormap[c];
        }
    }
}
