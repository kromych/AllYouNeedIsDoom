// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::camera;

const int UNIT = 65536;
const uint QUARTER = 0x40000000;
const uint HALF = 0x80000000;
const uint SOUTH = 0xc0000000;
const int FINE = 19;

struct Vertex { int x, y; }
struct Segment { Vertex* a; Vertex* b; }
struct Node { int x, y, dx, dy; int[4][2] bounds; ushort[2] children; }
struct Leaf { void* sector; short count, first; }
struct Actor { void*[3] thinker; int x, y, z; void*[2] links; uint angle; }
struct Player
{
    Actor* body;
    int state;
    char[16] command;
    int z;
    int[49] stats;
    char* message;
    int damage, bonus;
    Actor* attacker;
    int extra, light;
}
alias Draw = fn void();

int viewangleoffset @export("viewangleoffset");
int validcount @export("validcount") = 1;
int framecount @export("framecount");
int sscount @export("sscount");
int linecount @export("linecount");
int loopcount @export("loopcount");
int viewx @export("viewx");
int viewy @export("viewy");
int viewz @export("viewz");
uint viewangle @export("viewangle");
int viewcos @export("viewcos");
int viewsin @export("viewsin");
Player* viewplayer @export("viewplayer");
uint clipangle @export("clipangle");
int[4096] viewangletox @export("viewangletox");
uint[1281] xtoviewangle @export("xtoviewangle");
int centerx @export("centerx");
int centery @export("centery");
int centerxfrac @export("centerxfrac");
int centeryfrac @export("centeryfrac");
int projection @export("projection");
int detailshift @export("detailshift");
int extralight @export("extralight");
char* fixedcolormap @export("fixedcolormap");
char*[48][16] scalelight @export("scalelight");
char*[48] scalelightfixed @export("scalelightfixed");
char*[128][16] zlight @export("zlight");
Draw colfunc @export("colfunc");
Draw basecolfunc @export("basecolfunc");
Draw fuzzcolfunc @export("fuzzcolfunc");
Draw transcolfunc @export("transcolfunc");
Draw spanfunc @export("spanfunc");
int setsizeneeded @export("setsizeneeded");
int setblocks @export("setblocks");
int setdetail @export("setdetail");

extern Node* nodes;
extern int numnodes;
extern Leaf* subsectors;
extern uint rw_normalangle;
extern int rw_distance;
extern char** walllights;
extern int viewwidth;
extern int viewheight;
extern int scaledviewwidth;
extern int screenblocks;
extern int detail_level @cname("detailLevel");
extern int pspritescale;
extern int pspriteiscale;
extern short[1280] screenheightarray;
extern int[1280] distscale;
extern int[800] yslope;
extern char* colormaps;
extern int[4096] finetangent;
extern int[10240] finesine;
extern int* finecosine;
extern uint[2049] tantoangle;
extern fn int mul(int a, int b) @cname("FixedMul");
extern fn int divide(int a, int b) @cname("FixedDiv");
extern fn int slope(uint a, uint b) @cname("SlopeDiv");
extern fn void column() @cname("R_DrawColumn");
extern fn void column_low() @cname("R_DrawColumnLow");
extern fn void fuzz() @cname("R_DrawFuzzColumn");
extern fn void fuzz_low() @cname("R_DrawFuzzColumnLow");
extern fn void translated() @cname("R_DrawTranslatedColumn");
extern fn void translated_low() @cname("R_DrawTranslatedColumnLow");
extern fn void span() @cname("R_DrawSpan");
extern fn void span_low() @cname("R_DrawSpanLow");
extern fn void buffer(int width, int height) @cname("R_InitBuffer");
extern fn void data() @cname("R_InitData");
extern fn void planes() @cname("R_InitPlanes");
extern fn void sky() @cname("R_InitSkyMap");
extern fn void translations() @cname("R_InitTranslationTables");
extern fn void clear_clip() @cname("R_ClearClipSegs");
extern fn void clear_segs() @cname("R_ClearDrawSegs");
extern fn void clear_planes() @cname("R_ClearPlanes");
extern fn void clear_sprites() @cname("R_ClearSprites");
extern fn void update() @cname("NetUpdate");
extern fn void render_node(int i) @cname("R_RenderBSPNode");
extern fn void draw_planes() @cname("R_DrawPlanes");
extern fn void masked() @cname("R_DrawMasked");
extern fn int putchar(int c);

fn int abs(int v) => v < 0 ? -v : v;
fn int clamp(int v, int lo, int hi) => v < lo ? lo : (v > hi ? hi : v);

fn void include_point(int x, int y, int* box) @export("R_AddPointToBox")
{
    if (x < box[2]) box[2] = x;
    if (x > box[3]) box[3] = x;
    if (y < box[1]) box[1] = y;
    if (y > box[0]) box[0] = y;
}

fn int side(int x, int y, int a, int b, int dx, int dy)
{
    if (!dx) return (int)(x <= a ? dy > 0 : dy < 0);
    if (!dy) return (int)(y <= b ? dx < 0 : dx > 0);
    x -= a;
    y -= b;
    if ((dx ^ dy ^ x ^ y) < 0) return (int)((dy ^ x) < 0);
    return (int)(mul(y, dx >> 16) >= mul(dy >> 16, x));
}

fn int partition(int x, int y, Node* n) @export("R_PointOnSide")
    => side(x, y, n.x, n.y, n.dx, n.dy);

fn int seg_side(int x, int y, Segment* s) @export("R_PointOnSegSide")
    => side(x, y, s.a.x, s.a.y, s.b.x-s.a.x, s.b.y-s.a.y);

fn Leaf* locate(int x, int y) @export("R_PointInSubsector")
{
    if (!numnodes) return subsectors;
    int i = numnodes-1;
    while (!(i & 0x8000))
    {
        Node* n = &nodes[i];
        i = n.children[partition(x, y, n)];
    }
    return &subsectors[i & 0x7fff];
}

fn uint angle(int x, int y) @export("R_PointToAngle")
{
    x -= viewx;
    y -= viewy;
    if (!x && !y) return 0;
    int dx = abs(x);
    int dy = abs(y);
    if (dx > dy)
    {
        uint a = tantoangle[slope((uint)dy, (uint)dx)];
        if (x < 0) return y < 0 ? HALF+a : HALF-1-a;
        return y < 0 ? 0u-a : a;
    }
    uint a = tantoangle[slope((uint)dx, (uint)dy)];
    if (y < 0) return x < 0 ? SOUTH-1-a : SOUTH+a;
    return x < 0 ? QUARTER+a : QUARTER-1-a;
}

fn uint bearing(int x, int y, int tx, int ty) @export("R_PointToAngle2")
{
    viewx = x;
    viewy = y;
    return angle(tx, ty);
}

fn int distance(int x, int y) @export("R_PointToDist")
{
    int dx = abs(x-viewx);
    int dy = abs(y-viewy);
    if (dy > dx)
    {
        int temp = dx;
        dx = dy;
        dy = temp;
    }
    if (!dx) return 0;
    uint a = tantoangle[divide(dy, dx) >> 5] + QUARTER;
    return divide(dx, finesine[a >> FINE]);
}

fn int scale(uint a) @export("R_ScaleFromGlobalAngle")
{
    int num = mul(projection, finesine[(QUARTER+a-rw_normalangle) >> FINE]) << detailshift;
    int den = mul(rw_distance, finesine[(QUARTER+a-viewangle) >> FINE]);
    return den <= (num >> 16) ? 64*UNIT : clamp(divide(num, den), 256, 64*UNIT);
}

// These tables are supplied by the data module.
fn void init_angles() @export("R_InitPointToAngle") {}
fn void init_tables() @export("R_InitTables") {}

fn void mapping() @export("R_InitTextureMapping")
{
    int focal = divide(centerxfrac, finetangent[3072]);
    for (int i = 0; i < 4096; ++i)
    {
        int t = finetangent[i];
        if (t > 2*UNIT) { viewangletox[i] = -1; }
        else if (t < -2*UNIT) { viewangletox[i] = viewwidth+1; }
        else { viewangletox[i] = clamp((centerxfrac-mul(t, focal)+UNIT-1) >> 16, -1, viewwidth+1); }
    }
    // Walk the inverse mapping before clamping the two guard columns.
    int next = 0;
    for (int x = viewwidth; x >= 0; --x)
    {
        while (viewangletox[next] > x) ++next;
        xtoviewangle[x] = ((uint)next << FINE) - QUARTER;
    }
    for (int i = 0; i < 4096; ++i) viewangletox[i] = clamp(viewangletox[i], 0, viewwidth);
    clipangle = xtoviewangle[0];
}

fn char* shade(int light, int attenuation)
    => colormaps + 256 * clamp((15-light)*4 - attenuation/2, 0, 31);

fn void lights() @export("R_InitLightTables")
{
    for (int j = 0; j < 128; ++j)
    {
        int factor = divide(160*UNIT, (j+1) << 20) >> 12;
        for (int i = 0; i < 16; ++i) zlight[i][j] = shade(i, factor);
    }
}

fn void resize(int blocks, int detail) @export("R_SetViewSize")
{
    setsizeneeded = 1;
    setblocks = blocks;
    setdetail = detail;
}

fn void apply_size() @export("R_ExecuteSetViewSize")
{
    setsizeneeded = 0;
    scaledviewwidth = setblocks == 11 ? 320 : setblocks*32;
    viewheight = setblocks == 11 ? 200 : (setblocks*168/10) & ~7;
    scaledviewwidth *= render_pitch/320;
    viewheight *= render_pitch/320;
    detailshift = setdetail;
    viewwidth = scaledviewwidth >> detailshift;
    centerx = viewwidth/2;
    centery = viewheight/2;
    centerxfrac = centerx*UNIT;
    centeryfrac = centery*UNIT;
    projection = centerxfrac;
    colfunc = detailshift ? &column_low : &column;
    basecolfunc = colfunc;
    fuzzcolfunc = detailshift ? &fuzz_low : &fuzz;
    transcolfunc = detailshift ? &translated_low : &translated;
    spanfunc = detailshift ? &span_low : &span;

    buffer(scaledviewwidth, viewheight);
    mapping();
    pspritescale = UNIT*viewwidth/320;
    pspriteiscale = UNIT*320/viewwidth;
    for (int x = 0; x < viewwidth; ++x)
    {
        screenheightarray[x] = (short)viewheight;
        distscale[x] = divide(UNIT, abs(finecosine[xtoviewangle[x] >> FINE]));
    }
    for (int y = 0; y < viewheight; ++y)
    {
        int dy = abs((y-centery)*UNIT + UNIT/2);
        yslope[y] = divide(scaledviewwidth/2*UNIT, dy);
    }
    for (int i = 0; i < 16; ++i) {
        for (int j = 0; j < 48; ++j) {
            scalelight[i][j] = shade(i, j*render_pitch/scaledviewwidth);
        }
    }
}

fn void init() @export("R_Init")
{
    data();
    putchar('.');
    init_angles();
    putchar('.');
    init_tables();
    putchar('.');
    resize(screenblocks, detail_level);
    planes();
    putchar('.');
    lights();
    putchar('.');
    sky();
    translations();
    putchar('.');
    framecount = 0;
}

fn void setup(Player* p) @export("R_SetupFrame")
{
    viewplayer = p;
    viewx = p.body.x;
    viewy = p.body.y;
    viewz = p.z;
    viewangle = p.body.angle + (uint)viewangleoffset;
    extralight = p.extra;
    viewsin = finesine[viewangle >> FINE];
    viewcos = finecosine[viewangle >> FINE];
    sscount = 0;
    fixedcolormap = null;
    if (p.light)
    {
        fixedcolormap = colormaps + p.light*256;
        walllights = &scalelightfixed[0];
        for (int i = 0; i < 48; ++i) scalelightfixed[i] = fixedcolormap;
    }
    ++framecount;
    ++validcount;
}

fn void render(Player* p) @export("R_RenderPlayerView")
{
    bool enhanced = setblocks >= 10 && setdetail == 0 && begin_view() != 0;
    if (enhanced) apply_size();
    setup(p);
    clear_clip();
    clear_segs();
    clear_planes();
    clear_sprites();
    update();
    render_node(numnodes-1);
    update();
    draw_planes();
    update();
    masked();
    if (enhanced)
    {
        end_view(viewheight);
        apply_size();
    }
    update();
}

extern int render_pitch;
extern fn int begin_view() @cname("R_BeginView");
extern fn void end_view(int height) @cname("R_EndView");
