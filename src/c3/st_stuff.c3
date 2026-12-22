// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::status;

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

extern fn void copy(int sx, int sy, char* src, int w, int h, int x, int y) @cname("V_CopyRect");
extern fn void draw(int x, int y, Patch* image) @cname("V_DrawPatch");
extern fn Patch* lump(char* name, int tag) @cname("W_CacheLumpName");
struct Cheat
{
    char[25] sequence;
    usz original_len;
    int parameters;
    usz matched;
    int read;
    char[5] buffer;
}

struct Sector { int floor, ceiling; short floor_pic, ceiling_pic, light, special; }
struct Info
{
    int id, spawn, health, see, greeting, wait, attack, pain, chance, hurt;
    int melee, missile, death, extreme, cry, speed, radius, height, mass;
}
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    Actor* next, prev;
    uint angle;
    int sprite, frame;
    Actor* block_next, block_prev;
    Sector** area;
    int floor, ceiling, radius, height, mx, my, mz, valid, kind;
    Info* stats;
    int tics;
    void* state;
    int flags, health, direction, moves;
    Actor* target;
    int reaction, threshold;
    Player* player;
}
struct Layer { void* state; int[3] values; }
struct Player
{
    Actor* body;
    int life;
    char[16] command;
    int view, height, delta, bob, health, armor, protection;
    int[6] powers, keys;
    int backpack;
    int[4] frags;
    int ready, pending;
    int[9] owned;
    int[4] ammo, limits;
    int attack, used, cheats, refire, kills, items, secrets;
    char* message;
    int damage, bonus;
    Actor* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Weapon { int ammo, up, down, ready, attack, flash; }
extern Player[4] players;
extern Weapon[9] weaponinfo;
extern int gameskill;
extern int gamemode;
extern int gameversion;
extern int netgame;
extern int deathmatch;
extern int consoleplayer;
extern int automapactive;

struct Event { int kind, code, key, x, y; }
extern int gamemission;
extern char*[12] notices @cname("DoomStatusText");
char* st_backing_screen @export("st_backing_screen");
Cheat cheat_mus @export("cheat_mus") = { .sequence = "idmus", .original_len = 5, .parameters = 2 };
Cheat cheat_god @export("cheat_god") = { .sequence = "iddqd", .original_len = 5 };
Cheat cheat_ammo @export("cheat_ammo") = { .sequence = "idkfa", .original_len = 5 };
Cheat cheat_ammonokey @export("cheat_ammonokey") = { .sequence = "idfa", .original_len = 4 };
Cheat cheat_noclip @export("cheat_noclip") = { .sequence = "idspispopd", .original_len = 10 };
Cheat cheat_commercial_noclip @export("cheat_commercial_noclip") = { .sequence = "idclip", .original_len = 6 };
Cheat[7] cheat_powerup @export("cheat_powerup") = {
    { .sequence = "idbeholdv", .original_len = 9 },
    { .sequence = "idbeholds", .original_len = 9 },
    { .sequence = "idbeholdi", .original_len = 9 },
    { .sequence = "idbeholdr", .original_len = 9 },
    { .sequence = "idbeholda", .original_len = 9 },
    { .sequence = "idbeholdl", .original_len = 9 },
    { .sequence = "idbehold", .original_len = 8 }
};
Cheat cheat_choppers @export("cheat_choppers") = { .sequence = "idchoppers", .original_len = 10 };
Cheat cheat_clev @export("cheat_clev") = { .sequence = "idclev", .original_len = 6, .parameters = 2 };
Cheat cheat_mypos @export("cheat_mypos") = { .sequence = "idmypos", .original_len = 7 };

Player* local;
bool first;
bool stopped = true;
int playpal;
int palette;
int visible;
int solo;
int weapons_on;
int frags_on;
Patch* bar;
Patch*[10] tall;
Patch*[10] small;
Patch* sign;
Patch*[6] keys;
Patch*[42] faces;
Patch* backdrop;
Patch* panel;
Patch*[2][6] arms;
Number ready;
Number frags;
Percent health;
Percent armor;
Indicator background;
Icon[6] weapons;
Icon face;
Icon[3] boxes;
Number[4] ammo;
Number[4] limits;
int score;
int old_health = -1;
int[9] owned;
int duration;
int expression;
int[3] key_slots;
int roll;
int priority;
int attack = -1;
int empty = 1994;
char[52] position;

extern fn void init_lib() @cname("STlib_init");
extern fn void init_num(Number* n, int x, int y, Patch** digits,
                        int* value, int* on, int width) @cname("STlib_initNum");
extern fn void init_percent(Percent* p, int x, int y, Patch** digits,
                            int* value, int* on, Patch* image) @cname("STlib_initPercent");
extern fn void init_icon(Icon* i, int x, int y, Patch** images,
                         int* value, int* on) @cname("STlib_initMultIcon");
extern fn void init_indicator(Indicator* i, int x, int y, Patch* image,
                              int* value, int* on) @cname("STlib_initBinIcon");
extern fn void redraw(Number* n, int refresh) @cname("STlib_updateNum");
extern fn void update_percent(Percent* p, int refresh) @cname("STlib_updatePercent");
extern fn void update_icon(Icon* i, int refresh) @cname("STlib_updateMultIcon");
extern fn void update_indicator(Indicator* b, int refresh) @cname("STlib_updateBinIcon");
extern fn int find(char* name) @cname("W_GetNumForName");
extern fn char* cache(int n, int tag) @cname("W_CacheLumpNum");
extern fn void release(char* name) @cname("W_ReleaseLumpName");
extern fn void set_palette(char* p) @cname("I_SetPalette");
extern fn char* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void use_buffer(char* p) @cname("V_UseBuffer");
extern fn void restore() @cname("V_RestoreBuffer");
extern fn void format(char* p, usz n, char* fmt, int i) @cname("DoomFormatInt");
extern fn void show(char* p, usz n, char* fmt, uint a, uint b, uint c) @cname("DoomFormatHex3");
extern fn uint bearing(int x, int y, int u, int v) @cname("R_PointToAngle2");
extern fn int random() @cname("M_Random");
extern fn int check(Cheat* c, char key) @cname("cht_CheckCheat");
extern fn void params(Cheat* c, char* out) @cname("cht_GetParam");
extern fn void music(int track, int loop) @cname("S_ChangeMusic");
extern fn int power(Player* p, int i) @cname("P_GivePower");
extern fn void warp(int skill, int ep, int map) @cname("G_DeferedInitNew");

fn void refresh_bar() @export("ST_refreshBackground")
{
    if (!visible) return;
    use_buffer(st_backing_screen);
    draw(0,0,bar);
    if (netgame) draw(143,0,backdrop);
    restore();
    copy(0,0,st_backing_screen,320,32,0,168);
}

fn void give(bool all)
{
    local.armor = 200;
    local.protection = 2;
    for (int i = 0; i < 9; i++) local.owned[i] = 1;
    local.ammo = local.limits;
    if (all)
    {
        for (int i = 0; i < 6; i++) local.keys[i] = 1;
    }
    local.message = notices[all ? 3 : 2];
}

fn void track()
{
    char[3] buf;
    params(&cheat_mus,&buf[0]);
    int a = buf[0]-48;
    int b = buf[1]-48;
    local.message = notices[4];
    if (gamemode == 2 || gameversion < 6)
    {
        int n = a*10+b;
        if (n > 35) { local.message = notices[5]; }
        else { music(32+n,1); }
    }
    else
    {
        int n = (a-1)*9+b-1;
        if (n > 31) { local.message = notices[5]; }
        else { music(n+1,1); }
    }
}

fn void change_level()
{
    char[3] buf;
    params(&cheat_clev,&buf[0]);
    int ep = buf[0]-48;
    int map = buf[1]-48;
    if (gamemode == 2)
    {
        map += ep*10;
        ep = 1;
    }
    if (gameversion == 9) ep = 1;
    if (ep < 1 || map < 1) return;
    switch (gamemode)
    {
        case 0: if (ep > 1 || map > 9) return;
        case 1: if (ep > 3 || map > 9) return;
        case 2: if (ep > 1 || map > 40) return;
        case 3: if (ep > 4 || map > 9) return;
        default: break;
    }
    local.message = notices[11];
    warp(gameskill,ep,map);
}

fn void cheats(char ch)
{
    Cheat* clip = gamemission == 0 || gamemission == 4 ? &cheat_noclip : &cheat_commercial_noclip;
    if (check(&cheat_god,ch))
    {
        local.cheats ^= 2;
        if (local.cheats & 2)
        {
            if (local.body) local.body.health = 100;
            local.health = 100;
            local.message = notices[0];
        }
        else { local.message = notices[1]; }
    }
    else if (check(&cheat_ammonokey,ch)) { give(false); }
    else if (check(&cheat_ammo,ch)) { give(true); }
    else if (check(&cheat_mus,ch)) { track(); }
    else if (check(clip,ch))
    {
        local.cheats ^= 1;
        local.message = notices[local.cheats & 1 ? 6 : 7];
    }

    for (int i = 0; i < 6; i++)
    {
        if (!check(&cheat_powerup[i],ch)) continue;
        if (!local.powers[i]) { power(local,i); }
        else { local.powers[i] = i == 1 ? 0 : 1; }
        local.message = notices[8];
    }
    if (check(&cheat_powerup[6],ch)) { local.message = notices[9]; }
    else if (check(&cheat_choppers,ch))
    {
        local.owned[7] = 1;
        local.powers[0] = 1;
        local.message = notices[10];
    }
    else if (check(&cheat_mypos,ch))
    {
        Actor* m = players[consoleplayer].body;
        show(&position[0],52,"ang=0x%x;x,y=(0x%x,0x%x)",m.angle,(uint)m.x,(uint)m.y);
        local.message = &position[0];
    }
}
fn int god_mode() @export("ST_GodMode") => (players[consoleplayer].cheats >> 1) & 1;

fn int respond(Event* e) @export("ST_Responder")
{
    if (e.kind == 1 && e.code == 0x616d6500) first = true;
    if (!e.kind && !netgame)
    {
        char ch = (char)e.key;
        if (gameskill != 4) cheats(ch);
        if (check(&cheat_clev,ch)) change_level();
    }
    return 0;
}

fn int pain() @export("ST_calcPainOffset")
{
    int hp = local.health > 100 ? 100 : local.health;
    return 8*((100-hp)*5/101);
}
fn void show_face(int rank, int index, int time)
{
    priority = rank;
    expression = index;
    duration = time;
}

fn int direction(Actor* t)
{
    Actor* m = local.body;
    uint angle = bearing(m.x,m.y,t.x,t.y);
    uint diff = angle > m.angle ? angle-m.angle : m.angle-angle;
    if (diff < 0x20000000) return 7;
    bool right = angle > m.angle ? diff > 0x80000000 : diff <= 0x80000000;
    return right ? 3 : 4;
}

fn void update_face() @export("ST_updateFaceWidget")
{
    if (!local.health) show_face(9,41,1);
    if (priority < 9 && local.bonus)
    {
        bool grin = false;
        for (int i = 0; i < 9; i++)
        {
            if (owned[i] != local.owned[i]) grin = true;
        }
        owned = local.owned;
        if (grin) show_face(8,pain()+6,70);
    }
    if (priority < 8 && local.damage)
    {
        Actor* hit = local.attacker;
        // Preserve the original sign of the change in health.
        bool ouch = local.health-old_health > 20;
        if (hit && hit != local.body) { show_face(7,pain()+(ouch ? 5 : direction(hit)),35); }
        else if (priority < 7) { show_face(ouch ? 7 : 6,pain()+(ouch ? 5 : 7),35); }
    }
    if (priority < 6)
    {
        if (!local.attack) { attack = -1; }
        else if (attack == -1) { attack = 70; }
        else if (!--attack)
        {
            show_face(5,pain()+7,1);
            attack = 1;
        }
    }
    if (priority < 5 && ((local.cheats & 2) || local.powers[0])) show_face(4,40,1);
    if (!duration) show_face(0,pain()+roll%3,17);
    duration--;
}

fn int* ammunition()
{
    int kind = weaponinfo[local.ready].ammo;
    return kind == 5 ? &empty : &local.ammo[kind];
}
fn void visibility()
{
    weapons_on = deathmatch ? 0 : visible;
    frags_on = deathmatch ? visible : 0;
}

fn void update() @export("ST_updateWidgets")
{
    ready.value = ammunition();
    ready.data = local.ready;
    for (int i = 0; i < 3; i++)
    {
        key_slots[i] = local.keys[i+3] ? i+3 : (local.keys[i] ? i : -1);
    }
    update_face();
    solo = deathmatch ? 0 : 1;
    visibility();
    score = 0;
    for (int i = 0; i < 4; i++)
    {
        score += i == consoleplayer ? -local.frags[i] : local.frags[i];
    }
}
fn void tick() @export("ST_Ticker")
{
    roll = random();
    update();
    old_health = local.health;
}
fn void tint() @export("ST_doPaletteStuff")
{
    int count = local.damage;
    if (local.powers[1])
    {
        int red = 12-(local.powers[1]>>6);
        if (red > count) count = red;
    }
    int n = 0;
    if (count)
    {
        n = 1+((count+7)>>3);
        if (n > 8) n = 8;
        if (gameversion == 9) n = 13;
    }
    else if (local.bonus)
    {
        n = 9+((local.bonus+7)>>3);
        if (n > 12) n = 12;
    }
    else if (local.powers[3] > 128 || (local.powers[3] & 8)) { n = 13; }
    if (palette == n) return;
    palette = n;
    set_palette(cache(playpal,8)+768*n);
}

fn void widgets(int refresh) @export("ST_drawWidgets")
{
    visibility();
    redraw(&ready,refresh);
    for (int i = 0; i < 4; i++)
    {
        redraw(&ammo[i],refresh);
        redraw(&limits[i],refresh);
    }
    update_percent(&health,refresh);
    update_percent(&armor,refresh);
    update_indicator(&background,refresh);
    for (int i = 0; i < 6; i++) update_icon(&weapons[i],refresh);
    update_icon(&face,refresh);
    for (int i = 0; i < 3; i++) update_icon(&boxes[i],refresh);
    redraw(&frags,refresh);
}
fn void repaint() @export("ST_doRefresh")
{
    first = false;
    refresh_bar();
    widgets(1);
}
fn void changes() @export("ST_diffDraw") { widgets(0); }
fn void render(int full, int refresh) @export("ST_Drawer")
{
    visible = !full || automapactive ? 1 : 0;
    tint();
    if (first || refresh) { repaint(); }
    else { changes(); }
}

fn Patch* graphic(char* name, bool keep)
{
    if (keep) return lump(name,1);
    release(name);
    return null;
}
fn Patch* numbered(char* pattern, int i, bool keep)
{
    char[9] name;
    format(&name[0],9,pattern,i);
    return graphic(&name[0],keep);
}
fn void graphics(bool keep)
{
    for (int i = 0; i < 10; i++)
    {
        tall[i] = numbered("STTNUM%d",i,keep);
        small[i] = numbered("STYSNUM%d",i,keep);
    }
    sign = graphic("STTPRCNT",keep);
    for (int i = 0; i < 6; i++) keys[i] = numbered("STKEYS%d",i,keep);
    panel = graphic("STARMS",keep);
    for (int i = 0; i < 6; i++)
    {
        arms[i][0] = numbered("STGNUM%d",i+2,keep);
        arms[i][1] = small[i+2];
    }
    backdrop = numbered("STFB%d",consoleplayer,keep);
    bar = graphic("STBAR",keep);
    for (int i = 0; i < 5; i++)
    {
        int base = i*8;
        for (int j = 0; j < 3; j++) faces[base+j] = numbered("STFST%02d",10*i+j,keep);
        faces[base+3] = numbered("STFTR%d0",i,keep);
        faces[base+4] = numbered("STFTL%d0",i,keep);
        faces[base+5] = numbered("STFOUCH%d",i,keep);
        faces[base+6] = numbered("STFEVL%d",i,keep);
        faces[base+7] = numbered("STFKILL%d",i,keep);
    }
    faces[40] = graphic("STFGOD0",keep);
    faces[41] = graphic("STFDEAD0",keep);
}

fn void load_graphics() @export("ST_loadGraphics") { graphics(true); }
fn void unload_graphics() @export("ST_unloadGraphics") { graphics(false); }
fn void load_data() @export("ST_loadData")
{
    playpal = find("PLAYPAL");
    load_graphics();
}
fn void unload_data() @export("ST_unloadData") { unload_graphics(); }

fn void init_data() @export("ST_initData")
{
    first = true;
    local = &players[consoleplayer];
    visible = 1;
    expression = 0;
    palette = -1;
    old_health = -1;
    owned = local.owned;
    key_slots = {-1,-1,-1};
    init_lib();
}

fn void create() @export("ST_createWidgets")
{
    init_num(&ready,44,171,&tall[0],ammunition(),&visible,3);
    ready.data = local.ready;
    init_percent(&health,90,171,&tall[0],&local.health,&visible,sign);
    init_indicator(&background,104,168,panel,&solo,&visible);
    for (int i = 0; i < 6; i++)
    {
        init_icon(&weapons[i],111+i%3*12,172+i/3*10,&arms[i][0],&local.owned[i+1],&weapons_on);
    }
    init_num(&frags,138,171,&tall[0],&score,&frags_on,2);
    init_icon(&face,143,168,&faces[0],&expression,&visible);
    init_percent(&armor,221,171,&tall[0],&local.armor,&visible,sign);
    for (int i = 0; i < 3; i++)
    {
        init_icon(&boxes[i],239,171+i*10,&keys[0],&key_slots[i],&visible);
    }
    int[4] rows = {173,179,191,185};
    for (int i = 0; i < 4; i++)
    {
        init_num(&ammo[i],288,rows[i],&small[0],&local.ammo[i],&visible,3);
        init_num(&limits[i],314,rows[i],&small[0],&local.limits[i],&visible,3);
    }
}
fn void start() @export("ST_Start")
{
    if (!stopped) stop();
    init_data();
    create();
    stopped = false;
}
fn void stop() @export("ST_Stop")
{
    if (stopped) return;
    set_palette(cache(playpal,8));
    stopped = true;
}
fn void init() @export("ST_Init")
{
    load_data();
    st_backing_screen = zone(320*32,1,null);
}
