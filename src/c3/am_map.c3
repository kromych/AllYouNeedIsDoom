// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::automap;

struct Cheat
{
    char[25] sequence;
    usz original_len;
    int parameters;
    usz matched;
    int read;
    char[5] buffer;
}

const int UNIT = 65536;
const int WIDTH = 320;
const int HEIGHT = 168;
const int BLOCK = 128*UNIT;
const int MAX = 2147483647;
struct Event { int kind, code, key, x, y; }
struct Point { int x, y; }
struct Stroke { int x, y, u, v; }
struct Slope { int direct, inverse; }
struct Window { int x, y, w, h; }
struct Actor
{
    usz[3] link;
    int x, y, z;
    Actor* next, prev;
    uint angle;
}
struct Layer { void* state; int[3] values; }
struct Player
{
    Actor* body;
    char[48] data;
    int[6] powers;
    int[37] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short[5] data;
    int heard;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    Actor* things;
    void* action;
    int count;
    void* lines;
}
struct Wall
{
    Point* a, b;
    int dx, dy;
    short flags, special;
    short tag;
    short[2] sides;
    int[4] bounds;
    int slope;
    Sector* front, back;
    int valid;
    void* data;
}
extern Player[4] players;
extern int[4] playeringame;
extern int consoleplayer;
extern int netgame;
extern int deathmatch;
extern int singledemo;
extern int gamemap;
extern int gameepisode;
extern int viewactive;
extern Point* vertexes;
extern int numvertexes;
extern Wall* lines;
extern int numlines;
extern Sector* sectors;
extern int numsectors;
extern int bmaporgx;
extern int bmaporgy;
extern int[10240] finesine;
extern char* video @cname("I_VideoBuffer");
extern int key_map_east;
extern int key_map_west;
extern int key_map_north;
extern int key_map_south;
extern int key_map_zoomin;
extern int key_map_zoomout;
extern int key_map_toggle;
extern int key_map_maxzoom;
extern int key_map_follow;
extern int key_map_grid;
extern int key_map_mark;
extern int key_map_clearmark;
extern fn int mul(int a, int b) @cname("FixedMul");
extern fn int divide(int a, int b) @cname("FixedDiv");
extern fn void* memset(void* p, int value, usz n);
extern fn int abs(int n);
extern fn void* load(char* name, int tag) @cname("W_CacheLumpName");
extern fn void release(char* name) @cname("W_ReleaseLumpName");
extern fn int notify(Event* e) @cname("ST_Responder");
extern fn int check(Cheat* c, char key) @cname("cht_CheckCheat");
extern fn void format(char* p, usz n, char* fmt, int i) @cname("DoomFormatInt");
extern fn void patch(int x, int y, void* p) @cname("V_DrawPatch");
extern fn void dirty(int x, int y, int w, int h) @cname("V_MarkRect");

int automapactive @export("automapactive");
Cheat cheat_amap @export("cheat_amap") = { .sequence = {'i','d','d','t',0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}, .original_len = 4 };
char* fb;
Player* local;
Window view;
Window saved;
Point low;
Point high;
Point pan;
Point previous;
int zoom = UNIT;
int scale = 13107;
int inverse;
int minimum;
int maximum;
int episode = -1;
int level = -1;
bool stopped = true;
bool follow = true;
bool grid;
bool full;
int reveal;
Point[10] markers;
void*[10] digits;
int next_mark;
char[20] message;
int ticks;
int light;
int next_tick;
int phase;
int[8] levels = {0,4,7,10,12,14,15,15};

fn int pixels(int n) { return mul(n,scale)>>16; }
fn int world(int n) { return mul(n<<16,inverse); }
fn int project_x(int x) { return pixels(x-view.x); }
fn int project_y(int y) { return HEIGHT-pixels(y-view.y); }
fn int ratio(int a, int b) { return b ? divide(a,b) : (a < 0 ? -MAX : MAX); }

fn void gradients(Stroke* s, Slope* result) @export("AM_getIslope")
{
    int dx = s.u-s.x;
    int dy = s.y-s.v;
    result.inverse = ratio(dx,dy);
    result.direct = ratio(dy,dx);
}

fn void center(int x, int y)
{
    view.x = x-view.w/2;
    view.y = y-view.h/2;
}
fn void resize() @export("AM_activateNewScale")
{
    int x = view.x+view.w/2;
    int y = view.y+view.h/2;
    view.w = world(WIDTH);
    view.h = world(HEIGHT);
    center(x,y);
}
fn void save() @export("AM_saveScaleAndLoc") { saved = view; }
fn void restore() @export("AM_restoreScaleAndLoc")
{
    view = saved;
    if (follow) center(local.body.x,local.body.y);
    scale = divide(WIDTH*UNIT,view.w);
    inverse = divide(UNIT,scale);
}

fn void mark() @export("AM_addMark")
{
    markers[next_mark] = { view.x+view.w/2, view.y+view.h/2 };
    next_mark = (next_mark+1)%10;
}
fn void clear_marks() @export("AM_clearMarks")
{
    for (int i = 0; i < 10; i++) markers[i].x = -1;
    next_mark = 0;
}

fn void bounds() @export("AM_findMinMaxBoundaries")
{
    low = { MAX, MAX };
    high = { -MAX, -MAX };
    for (int i = 0; i < numvertexes; i++)
    {
        Point p = vertexes[i];
        if (p.x < low.x) { low.x = p.x; }
        else if (p.x > high.x) { high.x = p.x; }
        if (p.y < low.y) { low.y = p.y; }
        else if (p.y > high.y) { high.y = p.y; }
    }
    int x = divide(WIDTH*UNIT,high.x-low.x);
    int y = divide(HEIGHT*UNIT,high.y-low.y);
    minimum = x < y ? x : y;
    maximum = divide(HEIGHT*UNIT,32*UNIT);
}

fn int clamp(int n, int first, int last)
{
    if (n > last) return last;
    return n < first ? first : n;
}

fn void move() @export("AM_changeWindowLoc")
{
    if (pan.x || pan.y)
    {
        follow = false;
        previous.x = MAX;
    }
    center(clamp(view.x+pan.x+view.w/2,low.x,high.x),
           clamp(view.y+pan.y+view.h/2,low.y,high.y));
}

fn void init() @export("AM_initVariables")
{
    automapactive = 1;
    fb = video;
    previous.x = MAX;
    ticks = 0;
    light = 0;
    pan = {};
    zoom = UNIT;
    view.w = world(WIDTH);
    view.h = world(HEIGHT);
    local = &players[consoleplayer];
    if (!playeringame[consoleplayer])
    {
        local = &players[0];
        for (int i = 0; i < 4; i++)
        {
            if (!playeringame[i]) continue;
            local = &players[i];
            break;
        }
    }
    center(local.body.x,local.body.y);
    move();
    save();
    Event e = { 1, 0x616d6500, 0, 0, 0 };
    notify(&e);
}

fn void pictures(bool cache)
{
    char[9] name = { 'A','M','M','N','U','M','0',0,0 };
    for (int i = 0; i < 10; i++)
    {
        name[6] = (char)('0'+i);
        if (cache) { digits[i] = load(&name[0],1); }
        else { release(&name[0]); }
    }
}
fn void load_pics() @export("AM_loadPics") { pictures(true); }
fn void unload_pics() @export("AM_unloadPics") { pictures(false); }
fn void level_init() @export("AM_LevelInit")
{
    clear_marks();
    bounds();
    scale = divide(minimum,45875);
    if (scale > maximum) scale = minimum;
    inverse = divide(UNIT,scale);
}
fn void stop() @export("AM_Stop")
{
    unload_pics();
    automapactive = 0;
    Event e = { 0, 1, 0x616d7800, 0, 0 };
    notify(&e);
    stopped = true;
}
fn void start() @export("AM_Start")
{
    if (!stopped) stop();
    stopped = false;
    if (level != gamemap || episode != gameepisode)
    {
        level_init();
        level = gamemap;
        episode = gameepisode;
    }
    init();
    load_pics();
}

fn void rescale(int s)
{
    scale = s;
    inverse = divide(UNIT,s);
    resize();
}
fn void far() @export("AM_minOutWindowScale") { rescale(minimum); }
fn void near() @export("AM_maxOutWindowScale") { rescale(maximum); }
fn void change() @export("AM_changeWindowScale")
{
    int s = mul(scale,zoom);
    if (s < minimum) { far(); }
    else if (s > maximum) { near(); }
    else { rescale(s); }
}

fn int press(int k)
{
    if (k == key_map_east || k == key_map_west)
    {
        if (follow) return 0;
        pan.x = k == key_map_east ? world(4) : -world(4);
    }
    else if (k == key_map_north || k == key_map_south)
    {
        if (follow) return 0;
        pan.y = k == key_map_north ? world(4) : -world(4);
    }
    else if (k == key_map_zoomout) { zoom = 64250; }
    else if (k == key_map_zoomin) { zoom = 66846; }
    else if (k == key_map_toggle)
    {
        full = false;
        viewactive = 1;
        stop();
    }
    else if (k == key_map_maxzoom)
    {
        full = !full;
        if (full) { save(); far(); }
        else { restore(); }
    }
    else if (k == key_map_follow)
    {
        follow = !follow;
        previous.x = MAX;
        local.message = follow ? "Follow Mode ON" : "Follow Mode OFF";
    }
    else if (k == key_map_grid)
    {
        grid = !grid;
        local.message = grid ? "Grid ON" : "Grid OFF";
    }
    else if (k == key_map_mark)
    {
        format(&message[0],20,"Marked Spot %d",next_mark);
        local.message = &message[0];
        mark();
    }
    else if (k == key_map_clearmark)
    {
        clear_marks();
        local.message = "All Marks Cleared";
    }
    else { return 0; }
    return 1;
}

fn int respond(Event* e) @export("AM_Responder")
{
    int k = e.code;
    if (!automapactive)
    {
        if (e.kind || k != key_map_toggle) return 0;
        start();
        viewactive = 0;
        return 1;
    }
    if (!e.kind)
    {
        int used = press(k);
        if (!deathmatch && check(&cheat_amap,(char)e.key))
        {
            reveal = (reveal+1)%3;
            return 0;
        }
        return used;
    }
    if (e.kind == 1)
    {
        if (k == key_map_east || k == key_map_west) { if (!follow) pan.x = 0; }
        else if (k == key_map_north || k == key_map_south) { if (!follow) pan.y = 0; }
        else if (k == key_map_zoomout || k == key_map_zoomin) { zoom = UNIT; }
    }
    return 0;
}

fn void track() @export("AM_doFollowPlayer")
{
    Actor* m = local.body;
    if (previous.x == m.x && previous.y == m.y) return;
    center(world(pixels(m.x)),world(pixels(m.y)));
    previous = { m.x, m.y };
}
fn void pulse() @export("AM_updateLightLev")
{
    if (ticks <= next_tick) return;
    light = levels[phase];
    phase = (phase+1)%8;
    next_tick = ticks+6-ticks%6;
}
fn void tick() @export("AM_Ticker")
{
    if (!automapactive) return;
    ticks++;
    if (follow) track();
    if (zoom != UNIT) change();
    if (pan.x || pan.y) move();
}
fn void clear(int color) @export("AM_clearFB") { memset(fb,color,WIDTH*HEIGHT); }

fn int outside(int x, int y)
{
    int code = x < 0 ? 1 : (x >= WIDTH ? 2 : 0);
    if (y < 0) { code |= 8; }
    else if (y >= HEIGHT) { code |= 4; }
    return code;
}

fn int clip(Stroke* s, Stroke* f) @export("AM_clipMline")
{
    if ((s.x < view.x && s.u < view.x) || (s.y < view.y && s.v < view.y) ||
        (s.x > view.x+view.w && s.u > view.x+view.w) ||
        (s.y > view.y+view.h && s.v > view.y+view.h)) return 0;
    *f = { project_x(s.x), project_y(s.y), project_x(s.u), project_y(s.v) };
    while (true)
    {
        int a = outside(f.x,f.y);
        int b = outside(f.u,f.v);
        if (a & b) return 0;
        if (!(a | b)) return 1;
        int edge = a ? a : b;
        int dx = f.u-f.x;
        int dy = f.v-f.y;
        int x, y;
        if (edge & 12)
        {
            // The original clips against HEIGHT, then snaps to the last row.
            int row = edge & 8 ? 0 : HEIGHT;
            x = f.x+dx*(row-f.y)/dy;
            y = row ? HEIGHT-1 : 0;
        }
        else
        {
            x = edge & 2 ? WIDTH-1 : 0;
            y = f.y+dy*(x-f.x)/dx;
        }
        if (a) { f.x = x; f.y = y; }
        else { f.u = x; f.v = y; }
    }
}

fn void raster(Stroke* f, int color) @export("AM_drawFline")
{
    if (outside(f.x,f.y) | outside(f.u,f.v)) return;
    int x = f.x;
    int y = f.y;
    int dx = abs(f.u-x);
    int dy = abs(f.v-y);
    int sx = x > f.u ? -1 : 1;
    int sy = y > f.v ? -1 : 1;
    int err = dx-dy;
    while (true)
    {
        fb[y*WIDTH+x] = (char)color;
        if (x == f.u && y == f.v) return;
        int twice = 2*err;
        if (twice >= -dy) { err -= dy; x += sx; }
        if (twice <= dx) { err += dx; y += sy; }
    }
}
fn void draw(Stroke* s, int color) @export("AM_drawMline")
{
    Stroke f;
    if (clip(s,&f)) raster(&f,color);
}
fn void segment(int x, int y, int u, int v, int color)
{
    Stroke s = {x,y,u,v};
    draw(&s,color);
}

fn int first_line(int n, int origin)
{
    int rem = (n-origin)%BLOCK;
    return rem ? n+BLOCK-rem : n;
}
fn void draw_grid(int color) @export("AM_drawGrid")
{
    int right = view.x+view.w;
    int top = view.y+view.h;
    for (int x = first_line(view.x,bmaporgx); x < right; x += BLOCK)
        { segment(x,view.y,x,top,color); }
    for (int y = first_line(view.y,bmaporgy); y < top; y += BLOCK)
        { segment(view.x,y,right,y,color); }
}

fn int paint(Wall* w)
{
    if (!reveal && (w.flags & 128)) return -1;
    if (!reveal && !(w.flags & 256)) return local.powers[4] ? 99 : -1;
    if (!w.back) return 176+light;
    if (w.special == 39) return 184;
    if (w.flags & 32) return 176+light;
    if (w.front.floor != w.back.floor) return 64+light;
    if (w.front.ceiling != w.back.ceiling) return 231+light;
    return reveal ? 96+light : -1;
}
fn void walls() @export("AM_drawWalls")
{
    for (int i = 0; i < numlines; i++)
    {
        Wall* w = &lines[i];
        int color = paint(w);
        if (color >= 0) segment(w.a.x,w.a.y,w.b.x,w.b.y,color);
    }
}

fn void rotate(int* x, int* y, uint angle) @export("AM_rotate")
{
    uint i = angle >> 19;
    int c = finesine[i+2048];
    int s = finesine[i];
    int tmp = mul(*x,c)-mul(*y,s);
    *y = mul(*x,s)+mul(*y,c);
    *x = tmp;
}

fn void character(Stroke* shape, int n, int factor, uint angle,
                  int color, int x, int y) @export("AM_drawLineCharacter")
{
    for (int i = 0; i < n; i++)
    {
        Stroke s = shape[i];
        if (factor)
        {
            s.x = mul(factor,s.x);
            s.y = mul(factor,s.y);
            s.u = mul(factor,s.u);
            s.v = mul(factor,s.v);
        }
        if (angle)
        {
            rotate(&s.x,&s.y,angle);
            rotate(&s.u,&s.v,angle);
        }
        segment(s.x+x,s.y+y,s.u+x,s.v+y,color);
    }
}

fn void edge(Actor* m, int color, int x, int y, int u, int v)
{
    Stroke s = {x,y,u,v};
    character(&s,1,0,m.angle,color,m.x,m.y);
}

const int R = 128*UNIT/7;
fn void arrow(Actor* m, int color, bool detailed)
{
    int tail = -R+R/8;
    int h = detailed ? R/6 : R/4;
    edge(m,color,tail,0,R,0);
    for (int sign = 1; sign >= -1; sign -= 2)
    {
        edge(m,color,R,0,R-R/2,sign*h);
        edge(m,color,tail,0,-R-R/8,sign*h);
        edge(m,color,-R+3*R/8,0,tail,sign*h);
    }
    if (!detailed) return;
    edge(m,color,-R/2,0,-R/2,-h);
    edge(m,color,-R/2,-h,-R/2+h,-h);
    edge(m,color,-R/2+h,-h,-R/2+h,R/4);
    edge(m,color,-h,0,-h,-h);
    edge(m,color,-h,-h,0,-h);
    edge(m,color,0,-h,0,R/4);
    edge(m,color,h,R/4,h,-R/7);
    edge(m,color,h,-R/7,h+R/32,-R/7-R/32);
    edge(m,color,h+R/32,-R/7-R/32,h+R/10,-R/7);
}

fn void draw_players() @export("AM_drawPlayers")
{
    if (!netgame)
    {
        arrow(local.body,209,reveal != 0);
        return;
    }
    int[4] colors = {112,96,64,176};
    for (int i = 0; i < 4; i++)
    {
        Player* p = &players[i];
        if (!playeringame[i] || (deathmatch && !singledemo && p != local)) continue;
        arrow(p.body,p.powers[2] ? 246 : colors[i],false);
    }
}

fn void things(int color, int range) @export("AM_drawThings")
{
    Stroke[3] triangle = {
        {-32768,-45875,UNIT,0}, {UNIT,0,-32768,45875}, {-32768,45875,-32768,-45875}
    };
    for (int i = 0; i < numsectors; i++)
    {
        for (Actor* m = sectors[i].things; m; m = m.next)
            { character(&triangle[0],3,16*UNIT,m.angle,color+light,m.x,m.y); }
    }
}

fn void marks() @export("AM_drawMarks")
{
    for (int i = 0; i < 10; i++)
    {
        if (markers[i].x == -1) continue;
        int x = project_x(markers[i].x);
        int y = project_y(markers[i].y);
        if (x >= 0 && x <= WIDTH-5 && y >= 0 && y <= HEIGHT-6) patch(x,y,digits[i]);
    }
}
fn void aim(int color) @export("AM_drawCrosshair") { fb[WIDTH*(HEIGHT+1)/2] = (char)color; }
fn void render() @export("AM_Drawer")
{
    if (!automapactive) return;
    clear(0);
    if (grid) draw_grid(104);
    walls();
    draw_players();
    if (reveal == 2) things(112,16);
    aim(96);
    marks();
    dirty(0,0,WIDTH,HEIGHT);
}
