// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::levels;

const int LEVEL = 5;
const int RADIUS = 32 << 16;
struct Point { short x, y, angle, kind, options; }
struct Vertex { int x, y; }
struct Box { int top, bottom, left, right; }
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short flat, sky, light, special, tag;
    int heard;
    void* target;
    Box blocks;
    Origin origin;
    int valid;
    void* things, action;
    int count;
    Line** walls;
}
struct Side { int dx, dy; short top, bottom, middle; Sector* area; }
struct Line
{
    Vertex* a, b;
    int dx, dy;
    short flags, special, tag;
    short[2] faces;
    Box bounds;
    int slope;
    Sector* front, back;
    int valid;
    void* data;
}
struct Segment
{
    Vertex* a, b;
    int offset;
    uint angle;
    Side* face;
    Line* line;
    Sector* front, back;
}
struct Leaf { Sector* area; short count, first; }
struct Node { int[4] plane; int[4][2] bounds; ushort[2] children; }
struct Layer { void* state; int[3] values; }
struct Player
{
    void* body;
    char[20] header;
    int z;
    char[184] inventory;
    int kills, items, secrets;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Summary { int[7] fields; int frags, par; }

// Fixed-width on-disk records. Names are eight bytes without a terminator.
struct DiskRoom
{
    short floor, ceiling;
    char[8] flat, sky;
    short light, special, tag;
}
struct DiskSide
{
    short dx, dy;
    char[8] top, bottom, middle;
    short area;
}
struct DiskLine { short a, b, flags, special, tag; short[2] faces; }
struct DiskSeg { short a, b, angle, line, face, offset; }
struct DiskNode { short[4] plane; short[4][2] bounds; ushort[2] children; }

int numvertexes @export("numvertexes");
int numsegs @export("numsegs");
int numsectors @export("numsectors");
int numsubsectors @export("numsubsectors");
int numnodes @export("numnodes");
int numlines @export("numlines");
int numsides @export("numsides");
Vertex* vertexes @export("vertexes");
Segment* segs @export("segs");
Sector* sectors @export("sectors");
Leaf* subsectors @export("subsectors");
Node* nodes @export("nodes");
Line* lines @export("lines");
Side* sides @export("sides");
int bmapwidth @export("bmapwidth");
int bmapheight @export("bmapheight");
int bmaporgx @export("bmaporgx");
int bmaporgy @export("bmaporgy");
short* blockmap @export("blockmap");
short* blockmaplump @export("blockmaplump");
void** blocklinks @export("blocklinks");
char* rejectmatrix @export("rejectmatrix");
Point[10] deathmatchstarts @export("deathmatchstarts");
Point[4] playerstarts @export("playerstarts");
Point* deathmatch_p @export("deathmatch_p");
int total;
Sector null_sector;
bool initialized;
extern int totalkills;
extern int totalitems;
extern int totalsecret;
extern int consoleplayer;
extern Player[4] players;
extern int[4] playeringame;
extern Summary wminfo;
extern int gamemode;
extern int leveltime;
extern int bodyqueslot;
extern int deathmatch;
extern int iquehead;
extern int iquetail;
extern int precache;
extern char*[139] sprnames;

extern fn int length(int lump) @cname("W_LumpLength");
extern fn void read_lump(int lump, void* p) @cname("W_ReadLump");
extern fn void* cache(int lump, int tag) @cname("W_CacheLumpNum");
extern fn void release(int lump) @cname("W_ReleaseLumpNum");
extern fn int find(char* name) @cname("W_GetMap");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn void* zone(int bytes, int tag, void* owner) @cname("Z_Malloc");
extern fn void free_level(int low, int high) @cname("Z_FreeTags");
extern fn void* memset(void* p, int value, usz n);
extern fn void* memcpy(void* p, void* src, usz n);
extern fn int texture(char* name) @cname("R_TextureNumForName");
extern fn int flat(char* name) @cname("R_FlatNumForName");
extern fn int memory(uint off, int* value, int n) @cname("I_GetMemoryValue");
extern fn int divide(int x, int y) @cname("FixedDiv");
extern fn void clear(Box* b) @cname("M_ClearBox");
extern fn void extend(Box* b, int x, int y) @cname("M_AddToBox");
extern fn int option(char* name) @cname("M_CheckParm");
extern fn void warn(char* msg, int value) @cname("DoomWarnInt");
extern fn void format(char* p, usz n, char* pattern, int value) @cname("DoomFormatInt");
extern fn void spawn(Point* at) @cname("P_SpawnMapThing");
extern fn void random_start(int id) @cname("G_DeathMatchSpawnPlayer");
extern fn void start_audio() @cname("S_Start");
extern fn void init_thinkers() @cname("P_InitThinkers");
extern fn void specials() @cname("P_SpawnSpecials");
extern fn void clear_art() @cname("R_ClearArt");
extern fn void preload() @cname("R_PrecacheLevel");
extern fn void switches() @cname("P_InitSwitchList");
extern fn void animations() @cname("P_InitPicAnims");
extern fn void sprites(char** names) @cname("R_InitSprites");

fn void* allocate(int count, usz stride)
{
    int bytes = count*(int)stride;
    return memset(zone(bytes, LEVEL, null), 0, (usz)bytes);
}

fn int fixed(short value) => (int)value << 16;
fn int min(int x, int y) => x < y ? x : y;
fn int max(int x, int y) => x > y ? x : y;

fn void vertices(int id) @export("P_LoadVertexes")
{
    numvertexes = length(id)/4;
    vertexes = allocate(numvertexes, Vertex::size);
    short* src = cache(id, 1);
    for (int i = 0; i < numvertexes; i++)
    {
        vertexes[i].x = fixed(src[2*i]);
        vertexes[i].y = fixed(src[2*i+1]);
    }
    release(id);
}

fn Sector* glass() @export("GetSectorAtNullAddress")
{
    if (!initialized)
    {
        memory(0, &null_sector.floor, 4);
        memory(4, &null_sector.ceiling, 4);
        initialized = true;
    }
    return &null_sector;
}

fn void rooms(int id) @export("P_LoadSectors")
{
    numsectors = length(id)/(int)DiskRoom::size;
    sectors = allocate(numsectors, Sector::size);
    DiskRoom* src = cache(id, 1);
    for (int i = 0; i < numsectors; i++)
    {
        Sector* s = &sectors[i];
        DiskRoom* r = &src[i];
        s.floor = fixed(r.floor);
        s.ceiling = fixed(r.ceiling);
        s.flat = (short)flat(&r.flat[0]);
        s.sky = (short)flat(&r.sky[0]);
        s.light = r.light;
        s.special = r.special;
        s.tag = r.tag;
    }
    release(id);
}

fn void faces(int id) @export("P_LoadSideDefs")
{
    numsides = length(id)/(int)DiskSide::size;
    sides = allocate(numsides, Side::size);
    DiskSide* src = cache(id, 1);
    for (int i = 0; i < numsides; i++)
    {
        Side* s = &sides[i];
        DiskSide* r = &src[i];
        s.dx = fixed(r.dx);
        s.dy = fixed(r.dy);
        s.top = (short)texture(&r.top[0]);
        s.bottom = (short)texture(&r.bottom[0]);
        s.middle = (short)texture(&r.middle[0]);
        s.area = &sectors[r.area];
    }
    release(id);
}

fn void walls(int id) @export("P_LoadLineDefs")
{
    numlines = length(id)/(int)DiskLine::size;
    lines = allocate(numlines, Line::size);
    DiskLine* src = cache(id, 1);
    for (int i = 0; i < numlines; i++)
    {
        Line* w = &lines[i];
        DiskLine* r = &src[i];
        Vertex* a = &vertexes[r.a];
        Vertex* b = &vertexes[r.b];
        w.a = a;
        w.b = b;
        w.dx = b.x - a.x;
        w.dy = b.y - a.y;
        w.flags = r.flags;
        w.special = r.special;
        w.tag = r.tag;
        w.slope = !w.dx ? 1 : !w.dy ? 0 : divide(w.dy, w.dx) > 0 ? 2 : 3;
        w.bounds.top = max(a.y, b.y);
        w.bounds.bottom = min(a.y, b.y);
        w.bounds.left = min(a.x, b.x);
        w.bounds.right = max(a.x, b.x);
        w.faces = r.faces;
        if (w.faces[0] >= 0) w.front = sides[w.faces[0]].area;
        if (w.faces[1] >= 0) w.back = sides[w.faces[1]].area;
    }
    release(id);
}

fn void segments(int id) @export("P_LoadSegs")
{
    numsegs = length(id)/(int)DiskSeg::size;
    segs = allocate(numsegs, Segment::size);
    DiskSeg* src = cache(id, 1);
    for (int i = 0; i < numsegs; i++)
    {
        Segment* s = &segs[i];
        DiskSeg* r = &src[i];
        s.a = &vertexes[r.a];
        s.b = &vertexes[r.b];
        s.angle = (uint)fixed(r.angle);
        s.offset = fixed(r.offset);
        Line* w = &lines[r.line];
        s.line = w;
        s.face = &sides[w.faces[r.face]];
        s.front = s.face.area;
        if (w.flags & 4)
        {
            int other = w.faces[r.face ^ 1];
            s.back = other < 0 || other >= numsides ? glass() : sides[other].area;
        }
    }
    release(id);
}

fn void leaves(int id) @export("P_LoadSubsectors")
{
    numsubsectors = length(id)/4;
    subsectors = allocate(numsubsectors, Leaf::size);
    short* src = cache(id, 1);
    for (int i = 0; i < numsubsectors; i++)
    {
        subsectors[i].count = src[i*2];
        subsectors[i].first = src[i*2+1];
    }
    release(id);
}

fn void branches(int id) @export("P_LoadNodes")
{
    numnodes = length(id)/(int)DiskNode::size;
    nodes = allocate(numnodes, Node::size);
    DiskNode* src = cache(id, 1);
    for (int i = 0; i < numnodes; i++)
    {
        Node* n = &nodes[i];
        DiskNode* r = &src[i];
        for (int k = 0; k < 4; k++)
        {
            n.plane[k] = fixed(r.plane[k]);
            n.bounds[0][k] = fixed(r.bounds[0][k]);
            n.bounds[1][k] = fixed(r.bounds[1][k]);
        }
        n.children = r.children;
    }
    release(id);
}

fn void grid(int id) @export("P_LoadBlockMap")
{
    int n = length(id);
    if (n < 8) fail("Short BLOCKMAP header");
    blockmaplump = zone(n, LEVEL, null);
    read_lump(id, blockmaplump);
    blockmap = blockmaplump + 4;
    bmaporgx = fixed(blockmaplump[0]);
    bmaporgy = fixed(blockmaplump[1]);
    bmapwidth = blockmaplump[2];
    bmapheight = blockmaplump[3];
    int cells = bmapwidth * bmapheight;
    int words = n / 2;
    if (bmapwidth <= 0 || bmapheight <= 0 || cells >= words - 4)
    {
        fail("Invalid BLOCKMAP dimensions");
    }
    // Cell lists can overlap. Exclude trailing padding, then check the pool once.
    while (words > cells + 4 && blockmaplump[words - 1] != -1) words--;
    if (words == cells + 4) fail("Unterminated BLOCKMAP list");
    for (int i = 0; i < cells; i++)
    {
        if (blockmap[i] < cells + 4 || blockmap[i] >= words) fail("Invalid BLOCKMAP offset");
    }
    int line_count = length(id - 8) / (int)DiskLine::size; // LINEDEFS
    for (int i = cells + 4; i < words; i++)
    {
        if (blockmaplump[i] < -1 || blockmaplump[i] >= line_count) fail("Invalid BLOCKMAP line");
    }
    blocklinks = allocate(cells, usz::size);
}

fn void append_wall(Sector* s, Line* w)
{
    s.walls[s.count++] = w;
}

fn void bounds(Sector* s)
{
    Box b;
    clear(&b);
    for (int i = 0; i < s.count; i++)
    {
        Line* w = s.walls[i];
        extend(&b, w.a.x, w.a.y);
        extend(&b, w.b.x, w.b.y);
    }
    s.origin.x = (b.right + b.left)/2;
    s.origin.y = (b.top + b.bottom)/2;
    s.blocks.top = min((b.top - bmaporgy + RADIUS) >> 23, bmapheight - 1);
    s.blocks.bottom = max((b.bottom - bmaporgy - RADIUS) >> 23, 0);
    s.blocks.left = max((b.left - bmaporgx - RADIUS) >> 23, 0);
    s.blocks.right = min((b.right - bmaporgx + RADIUS) >> 23, bmapwidth - 1);
}

fn void group() @export("P_GroupLines")
{
    for (int i = 0; i < numsubsectors; i++)
    {
        subsectors[i].area = segs[subsectors[i].first].face.area;
    }
    total = numlines;
    for (int i = 0; i < numlines; i++)
    {
        Line* w = &lines[i];
        w.front.count++;
        if (w.back && w.front != w.back)
        {
            w.back.count++;
            total++;
        }
    }
    Line** cursor = allocate(total, usz::size);
    for (int i = 0; i < numsectors; i++)
    {
        sectors[i].walls = cursor;
        cursor += sectors[i].count;
        sectors[i].count = 0;
    }
    for (int i = 0; i < numlines; i++)
    {
        Line* w = &lines[i];
        append_wall(w.front, w);
        if (w.back && w.front != w.back) append_wall(w.back, w);
    }
    for (int i = 0; i < numsectors; i++) bounds(&sectors[i]);
}

fn void reject(int id)
{
    int n = (numsectors*numsectors + 7)/8;
    int actual = length(id);
    if (actual >= n)
    {
        rejectmatrix = cache(id, LEVEL);
        return;
    }
    rejectmatrix = zone(n, LEVEL, &rejectmatrix);
    read_lump(id, rejectmatrix);
    // A short lump exposed part of the following DOS zone header.
    int[4] pad = { total*4 + 24, 0, 50, 0x1d4a11 };
    int missing = n - actual;
    memcpy(rejectmatrix + actual, &pad, (usz)min(16, missing));
    if (missing > 16)
    {
        warn("PadRejectArray: REJECT lump too short to pad! (%i > 16)\n", missing);
        int value = option("-reject_pad_with_ff") ? 255 : 0;
        memset(rejectmatrix + actual + 16, value, (usz)(missing-16));
    }
}

fn bool sequel(short kind)
{
    return (kind >= 64 && kind <= 69) || kind == 71 || kind == 84 || kind == 88 || kind == 89;
}

fn void things(int id) @export("P_LoadThings")
{
    Point* src = cache(id, 1);
    int count = length(id)/(int)Point::size;
    for (int i = 0; i < count; i++)
    {
        Point at = src[i];
        if (gamemode != 2 && sequel(at.kind)) break;
        spawn(&at);
    }
    release(id);
}

fn int map_id(int episode, int map)
{
    char[9] name;
    if (gamemode == 2) { format(&name[0], 9, "MAP%02i", map); }
    else
    {
        name[0] = 'E';
        name[1] = (char)('0' + episode);
        name[2] = 'M';
        name[3] = (char)('0' + map);
        name[4] = 0;
    }
    return find(&name[0]);
}

fn void setup(int episode, int map, int mask, int skill) @export("P_SetupLevel")
{
    totalkills = totalitems = totalsecret = wminfo.frags = 0;
    wminfo.par = 180;
    for (int i = 0; i < 4; i++)
    {
        Player* p = &players[i];
        p.kills = p.items = p.secrets = 0;
    }
    players[consoleplayer].z = 1;
    start_audio();
    clear_art(); // Demo playback skips the optional preload.
    free_level(LEVEL, 6);
    init_thinkers();

    int id = map_id(episode, map);
    leveltime = 0;
    grid(id+10);
    vertices(id+4);
    rooms(id+8);
    faces(id+3);
    walls(id+2);
    leaves(id+6);
    branches(id+7);
    segments(id+5);
    group();
    reject(id+9);

    bodyqueslot = 0;
    deathmatch_p = &deathmatchstarts[0];
    things(id+1);
    if (deathmatch)
    {
        for (int i = 0; i < 4; i++)
        {
            if (!playeringame[i]) continue;
            players[i].body = null;
            random_start(i);
        }
    }
    iquehead = iquetail = 0;
    specials();
    if (precache) preload();
}

fn void init() @export("P_Init")
{
    switches();
    animations();
    sprites(&sprnames[0]);
}
