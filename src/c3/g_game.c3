// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::game;

const int UNIT = 65536;
struct Point { short x, y, angle, kind, options; }
struct Sector { int floor, ceiling; short flat, sky; }
struct Info
{
    int id, spawn, health, see, greeting, wait, attack, pain, chance, hurt;
    int melee, missile, death, extreme, cry, speed, radius, height, mass;
    int damage, active_sound, flags, raise;
}
alias Action = fn void(Actor*);
struct State { int sprite, frame, tics; Action action; int next, x, y; }
struct Actor
{
    Actor* prev, next;
    Action action;
    int x, y, z;
    Actor* snext, sprev;
    uint angle;
    int sprite, frame;
    Actor* bnext, bprev;
    Sector** area;
    int floor, ceiling, radius, height, mx, my, mz, valid, kind;
    Info* stats;
    int tics;
    State* state;
    int flags, health, direction, moves;
    Actor* target;
    int reaction, threshold;
    Player* player;
    int last_look;
    Point start;
    Actor* tracer;
}
extern State[967] states;
extern Info[137] mobjinfo;
extern Point[4] playerstarts;
extern Point[10] deathmatchstarts;
extern Point* deathmatch_p;
extern fn void* memset(void* p, int value, usz n);
extern fn int check(Actor* m, int x, int y) @cname("P_CheckPosition");
extern fn Sector** subsector(int x, int y) @cname("R_PointInSubsector");
extern fn int random() @cname("P_Random");
extern fn void sound(Actor* m, int id) @cname("S_StartSound");
struct Score
{
    int active, kills, items, secrets, time;
    int[4] frags;
    int score;
}

struct Level
{
    int episode, secret, last, next;
    int kills, items, secrets, frags;
    int par, local;
    Score[4] players;
}
extern int key_right;
extern int key_left;
extern int key_up;
extern int key_down;
extern int key_strafeleft;
extern int key_straferight;
extern int key_fire;
extern int key_use;
extern int key_strafe;
extern fn int preference(int i, int fallback) @cname("DesktopPreference");
extern int key_speed;
extern int key_pause;
extern int dclick_use;
extern int mousebfire;
extern int mousebstrafe;
extern int mousebforward;
extern int mousebjump;
extern int mousebstrafeleft;
extern int mousebstraferight;
extern int mousebbackward;
extern int mousebuse;
extern int mousebprevweapon;
extern int mousebnextweapon;
extern int joybfire;
extern int joybstrafe;
extern int joybuse;
extern int joybspeed;
extern int joybstrafeleft;
extern int joybstraferight;
extern int joybjump;
extern int joybprevweapon;
extern int joybnextweapon;
extern int joybmenu;
extern int key_weapon1;
extern int key_weapon2;
extern int key_weapon3;
extern int key_weapon4;
extern int key_weapon5;
extern int key_weapon6;
extern int key_weapon7;
extern int key_weapon8;
extern int key_prevweapon;
extern int key_nextweapon;
extern int key_demo_quit;
extern int key_spy;
struct Event { int kind, code, key, x, y; }
extern fn void* fopen(char* path, char* mode);
extern fn int fclose(void* f);
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn usz strlen(char* text);
extern fn int copy(char* dst, char* src, usz n) @cname("M_StringCopy");
extern fn void format(char* dst, usz n, char* fmt, char* s) @cname("DoomFormatText");
extern fn char* filename(int i) @cname("P_SaveGameFile");
extern fn int time() @cname("I_GetTime");
extern fn void quit() @cname("I_Quit");

struct Command
{
    ichar forward, side;
    short turn;
    char chat, buttons, check, extra;
    int inventory, look;
}
struct Layer { void* state; int[3] values; }
struct Player
{
    Actor* body;
    int life;
    Command cmd;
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
    int extra, color, skin;
    Layer[2] layers;
    int secret;
}

int gameaction @export("gameaction");
int gamestate @export("gamestate");
int gameskill @export("gameskill");
int respawnmonsters @export("respawnmonsters");
int gameepisode @export("gameepisode");
int gamemap @export("gamemap");
int timelimit @export("timelimit");
int paused @export("paused");
int sendpause @export("sendpause");
int sendsave @export("sendsave");
int usergame @export("usergame");
int timingdemo @export("timingdemo");
int nodrawers @export("nodrawers");
int viewactive @export("viewactive");
int deathmatch @export("deathmatch");
int netgame @export("netgame");
int[4] playeringame @export("playeringame");
Player[4] players @export("players");
int consoleplayer @export("consoleplayer");
int displayplayer @export("displayplayer");
int levelstarttic @export("levelstarttic");
int totalkills @export("totalkills");
int totalitems @export("totalitems");
int totalsecret @export("totalsecret");
int demorecording @export("demorecording");
int longtics @export("longtics");
int lowres_turn @export("lowres_turn");
int demoplayback @export("demoplayback");
int netdemo @export("netdemo");
char* demobuffer @export("demobuffer");
char* demo_p @export("demo_p");
char* demoend @export("demoend");
int singledemo @export("singledemo");
int precache @export("precache") = 1;
int testcontrols @export("testcontrols");
int testcontrols_mousespeed @export("testcontrols_mousespeed");
Level wminfo @export("wminfo");
int[2] forwardmove @export("forwardmove") = {25,50};
int[2] sidemove @export("sidemove") = {24,40};
int[3] angleturn @export("angleturn") = {640,1280,320};
int mousex @export("mousex");
int mousey @export("mousey");
int bodyqueslot @export("bodyqueslot");
int vanilla_savegame_limit @export("vanilla_savegame_limit") = 1;
int vanilla_demo_limit @export("vanilla_demo_limit") = 1;

extern int gamemode;
extern int gamemission;
extern int gameversion;
extern int wipegamestate;
extern int automapactive;
extern int respawnparm;
extern int fastparm;
extern int nomonsters;
extern int singletics;
extern int leveltime;
extern int gametic;
extern int ticdup;
extern Command* netcmds;
extern int mouseSensitivity;
extern int skyflatnum;
extern int skytexture;
extern int setsizeneeded;
extern int[4] maxammo;
extern int rndindex;
extern int[10240] finesine;
extern int[4096] finetangent;
extern void* save_stream;
extern int savegame_error;
extern char** myargv;
extern char*[4] player_names;

int old_state;
bool[4] turbo;
char[80] notice;
char[128][4] consistency;
Actor*[32] bodies;
bool secret_exit;
int pending_skill;
int pending_ep;
int pending_map;
char[4096] savename;
char[32] description;
int slot;
char* demo_name;
char* play_name;
int start_time;
bool[256] keys;
int mouse;
int joy;
int joy_x;
int joy_y;
int joy_side;
int turn_held;
short carry;
int next_weapon;
struct Click { bool held; int age, times; }
Click move_click;
Click strafe_click;

extern fn void setup(int ep,int map,int mask,int skill) @cname("P_SetupLevel");
extern fn void spawn_player(Point* start) @cname("P_SpawnPlayer");
extern fn Actor* spawn(int x,int y,int z,int kind) @cname("P_SpawnMobj");
extern fn void remove_actor(Actor* m) @cname("P_RemoveMobj");
extern fn void reset_random() @cname("M_ClearRandom");
extern fn int flat(char* name) @cname("R_FlatNumForName");
extern fn int texture(char* name) @cname("R_TextureNumForName");
extern fn void resize() @cname("R_ExecuteSetViewSize");
extern fn void backdrop() @cname("R_FillBackScreen");
extern fn void pause() @cname("S_PauseSound");
extern fn void resume() @cname("S_ResumeSound");
extern fn void panel() @cname("M_StartControlPanel");
extern fn char chat() @cname("HU_dequeueChatChar");
extern fn int hud_event(Event* e) @cname("HU_Responder");
extern fn int bar_event(Event* e) @cname("ST_Responder");
extern fn int map_event(Event* e) @cname("AM_Responder");
extern fn int finale_event(Event* e) @cname("F_Responder");
extern fn void simulate() @cname("P_Ticker");
extern fn void bar_tick() @cname("ST_Ticker");
extern fn void map_tick() @cname("AM_Ticker");
extern fn void hud_tick() @cname("HU_Ticker");
extern fn void stats_tick() @cname("WI_Ticker");
extern fn void finale_tick() @cname("F_Ticker");
extern fn void page_tick() @cname("D_PageTicker");
extern fn void advance() @cname("D_AdvanceDemo");
extern fn void stop_map() @cname("AM_Stop");
extern fn void finale() @cname("F_StartFinale");
extern fn void intermission(Level* wb) @cname("WI_Start");
extern fn void end_stats() @cname("WI_End");
extern fn void record_stats(Level* wb) @cname("StatCopy");
extern fn void capture(char* pattern) @cname("V_ScreenShot");
extern fn void check_heap() @cname("Z_CheckHeap");
extern fn char* zone(int n,int tag,void* owner) @cname("Z_Malloc");
extern fn void release(char* p) @cname("Z_Free");
extern fn char* lump(char* name,int tag) @cname("W_CacheLumpName");
extern fn int find(char* name) @cname("W_CheckNumForName");
extern fn int lump_length(int n) @cname("W_LumpLength");
extern fn void drop(char* name) @cname("W_ReleaseLumpName");
extern fn int option(char* name) @cname("M_CheckParm");
extern fn int argument(char* name,int n) @cname("M_CheckParmWithArgs");
extern fn int write(char* name,char* bytes,int n) @cname("M_WriteFile");
extern fn char* temporary(char* path) @cname("DoomTempPath");
extern fn int seal(void* f) @cname("DoomSealFile");
extern fn int valid_file(void* f) @cname("DoomCheckFile");
extern fn void load_result(int success) @cname("M_LoadResult");
extern fn void title_screen() @cname("D_StartTitle");
extern fn void advance_title() @cname("D_DoAdvanceDemo");
extern fn void free(void* p);
extern fn int puts(char* s);
extern fn sz ftell(void* f);
extern fn int remove(char* path);
extern fn int replace(char* old, char* path) @cname("DoomReplaceFile");
extern fn void* memcpy(void* dst,void* src,usz n);
extern fn int atoi(char* p);
extern fn int read_header() @cname("P_ReadSaveGameHeader");
extern fn int read_end() @cname("P_ReadSaveGameEOF");
extern fn void write_header(char* desc) @cname("P_WriteSaveGameHeader");
extern fn void write_end() @cname("P_WriteSaveGameEOF");
extern fn void save_players() @cname("P_ArchivePlayers");
extern fn void save_world() @cname("P_ArchiveWorld");
extern fn void save_thinkers() @cname("P_ArchiveThinkers");
extern fn void save_specials() @cname("P_ArchiveSpecials");
extern fn void load_players() @cname("P_UnArchivePlayers");
extern fn void load_world() @cname("P_UnArchiveWorld");
extern fn void load_thinkers() @cname("P_UnArchiveThinkers");
extern fn void load_specials() @cname("P_UnArchiveSpecials");
extern fn void error_int(char* fmt,int n) @cname("DoomErrorInt");
extern fn void error_text(char* fmt,char* s) @cname("DoomErrorText");
extern fn void error_numbers(char* fmt,int a,int b,int c) @cname("DoomErrorXYZ");
extern fn void format_pair(char* p,usz n,char* fmt,int a,int b) @cname("DoomFormatPair");
extern fn void warning(int v,int expected,char* desc) @cname("DoomDemoWarning");
extern fn void report(int tics,int elapsed,float fps) @cname("DoomReportTime");

fn bool down(int key) { return key >= 0 && key < 256 && keys[key]; }
fn bool button(int mask,int i) { return i >= 0 && i < 32 && (mask & (1 << i)) != 0; }
fn int axis(int n) { return n < 0 ? -1 : (n > 0 ? 1 : 0); }
fn int clamp(int n,int max) { return n < -max ? -max : (n > max ? max : n); }

fn bool available(Player* p,int weapon)
{
    if (weapon == 8 && (gamemission == 0 || gamemission == 4)) return false;
    if ((weapon == 5 || weapon == 6) && !gamemission && !gamemode) return false;
    if (!weapon && p.owned[7] && !p.powers[1]) return false;
    return p.owned[weapon] != 0;
}

fn int weapon_key()
{
    if (!gamestate && next_weapon)
    {
        int[9] order = {0,7,1,2,8,3,4,5,6};
        Player* p = &players[consoleplayer];
        int current = p.pending == 10 ? p.ready : p.pending;
        int i = 0;
        while (i < 9 && order[i] != current) i++;
        for (int step = 0; step < 9; step++)
        {
            i = (i+9+next_weapon)%9;
            if (available(p,order[i])) break;
        }
        return order[i] == 7 ? 0 : (order[i] == 8 ? 2 : order[i]);
    }
    int[8] bindings = {key_weapon1,key_weapon2,key_weapon3,key_weapon4,
                       key_weapon5,key_weapon6,key_weapon7,key_weapon8};
    for (int i = 0; i < 8; i++)
    {
        if (down(bindings[i])) return i;
    }
    return -1;
}

fn bool double_click(Click* c,bool pressed)
{
    if (pressed != c.held && c.age > 1)
    {
        c.held = pressed;
        if (pressed) c.times++;
        if (c.times == 2)
        {
            c.times = 0;
            return true;
        }
        c.age = 0;
    }
    else
    {
        c.age += ticdup;
        if (c.age > 20)
        {
            c.times = 0;
            c.held = false;
        }
    }
    return false;
}

fn int checksum(Command* cmd) @export("G_CmdChecksum")
{
    int* words = (int*)cmd;
    return words[0]+words[1]+words[2];
}

fn void build(Command* cmd,int tic) @export("G_BuildTiccmd")
{
    memset(cmd,0,16);
    cmd.check = consistency[consoleplayer][tic%128];
    bool held = button(mouse,mousebstrafe) || button(joy,joybstrafe);
    bool strafe = down(key_strafe) || held;
    bool fast = key_speed >= 256 || joybspeed >= 20 || down(key_speed) || button(joy,joybspeed);
    int speed = (int)fast ^ preference(17,0);
    if (joy_x || down(key_right) || down(key_left)) { turn_held += ticdup; }
    else { turn_held = 0; }
    int dx = axis(joy_x)+(int)down(key_right)-(int)down(key_left);
    int side = strafe ? dx*sidemove[speed] : 0;
    int turn = strafe ? 0 : -dx*angleturn[turn_held < 6 ? 2 : speed];
    int forward = ((int)down(key_up)-(int)down(key_down)-axis(joy_y))*forwardmove[speed];
    if (down(key_strafeleft) || button(joy,joybstrafeleft) || button(mouse,mousebstrafeleft)
        || joy_side < 0) side -= sidemove[speed];
    if (down(key_straferight) || button(joy,joybstraferight) || button(mouse,mousebstraferight)
        || joy_side > 0) side += sidemove[speed];
    cmd.chat = chat();
    if (down(key_fire) || button(mouse,mousebfire) || button(joy,joybfire)) cmd.buttons |= 1;
    if (down(key_use) || button(mouse,mousebuse) || button(joy,joybuse))
    {
        cmd.buttons |= 2;
        move_click.times = 0;
    }
    int weapon = weapon_key();
    if (weapon >= 0) cmd.buttons |= (char)(4 | (weapon << 3));
    next_weapon = 0;
    bool moving = button(mouse,mousebforward);
    if (moving) forward += forwardmove[speed];
    if (button(mouse,mousebbackward)) forward -= forwardmove[speed];
    if (dclick_use)
    {
        if (double_click(&move_click,moving)) cmd.buttons |= 2;
        if (double_click(&strafe_click,held)) cmd.buttons |= 2;
    }
    forward += mousey;
    if (strafe) { side += 2*mousex; }
    else { turn -= 8*mousex; }
    if (!mousex) testcontrols_mousespeed = 0;
    mousex = 0;
    mousey = 0;
    cmd.forward = (ichar)clamp(forward,forwardmove[1]);
    cmd.side = (ichar)clamp(side,forwardmove[1]);
    if (sendpause) { sendpause = 0; cmd.buttons = 129; }
    if (sendsave) { sendsave = 0; cmd.buttons = (char)(130 | (slot << 2)); }
    cmd.turn = (short)turn;
    if (lowres_turn)
    {
        short desired = (short)(cmd.turn+carry);
        cmd.turn = (short)((desired+128) & 0xff00);
        carry = (short)(desired-cmd.turn);
    }
}

fn void buttons(int previous,int current,int n,int back,int ahead)
{
    int edge = current & ~previous;
    for (int i = 0; i < n; i++)
    {
        if (!button(edge,i)) continue;
        if (i == back) { next_weapon = -1; }
        else if (i == ahead) { next_weapon = 1; }
    }
}

fn int respond(Event* e) @export("G_Responder")
{
    int code = e.code;
    if (!gamestate && !e.kind && code == key_spy && (singledemo || !deathmatch))
    {
        while (true)
        {
            displayplayer = (displayplayer+1)%4;
            if (playeringame[displayplayer] || displayplayer == consoleplayer) break;
        }
        return 1;
    }
    if (!gameaction && !singledemo && (demoplayback || gamestate == 3))
    {
        if (!e.kind || ((e.kind == 2 || e.kind == 3) && code))
        {
            panel();
            return 1;
        }
        return 0;
    }
    if (!gamestate && (hud_event(e) || bar_event(e) || map_event(e))) return 1;
    if (gamestate == 2 && finale_event(e)) return 1;
    switch (e.kind)
    {
        case 0:
            if (code == key_prevweapon) { next_weapon = -1; }
            else if (code == key_nextweapon) { next_weapon = 1; }
            if (code == key_pause) { sendpause = 1; }
            else if (code >= 0 && code < 256) { keys[code] = true; }
        case 1:
            if (code >= 0 && code < 256) keys[code] = false;
            return 0;
        case 2:
            if (testcontrols) testcontrols_mousespeed = e.key < 0 ? -e.key : e.key;
            buttons(mouse,code,8,mousebprevweapon,mousebnextweapon);
            mouse = code & 255;
            mousex = e.key*(mouseSensitivity+5)/10;
            mousey = e.x*(mouseSensitivity+5)/10;
        case 3:
            buttons(joy,code,20,joybprevweapon,joybnextweapon);
            joy = code & 0xfffff;
            joy_x = e.key;
            joy_y = e.x;
            joy_side = e.y;
        default: return 0;
    }
    return 1;
}

fn void reborn(int i) @export("G_PlayerReborn")
{
    Player* p = &players[i];
    int[4] counts = p.frags;
    int kills = p.kills;
    int items = p.items;
    int secrets = p.secrets;
    memset(p,0,Player::size);
    p.frags = counts;
    p.kills = kills;
    p.items = items;
    p.secrets = secrets;
    p.used = 1;
    p.attack = 1;
    p.health = 100;
    p.ready = 1;
    p.pending = 1;
    p.owned[0] = 1;
    p.owned[1] = 1;
    p.ammo[0] = 50;
    p.limits = maxammo;
}

fn void init_player(int i) @export("G_InitPlayer") { reborn(i); }

fn int spot(int i,Point* start) @export("G_CheckSpot")
{
    int x = (int)start.x*UNIT;
    int y = (int)start.y*UNIT;
    Actor* body = players[i].body;
    if (!body)
    {
        for (int j = 0; j < i; j++)
        {
            Actor* m = players[j].body;
            if (m && m.x == x && m.y == y) return 0;
        }
        return 1;
    }
    if (!check(body,x,y)) return 0;
    int n = bodyqueslot%32;
    if (bodyqueslot >= 32) remove_actor(bodies[n]);
    bodies[n] = body;
    bodyqueslot++;
    Sector* area = *subsector(x,y);
    int angle = ((int)start.angle/45)*1024;
    int dx;
    int dy;
    // Emulate the signed index into the original adjacent trigonometric tables.
    switch (angle)
    {
        case 0: case 1024: case 2048: case 3072:
            dx = finesine[angle+2048]; dy = finesine[angle];
        case 4096: case 5120:
            dx = finetangent[angle-2048]; dy = finetangent[angle-4096];
        case 6144: case 7168:
            dx = finesine[angle-6144]; dy = finetangent[angle-4096];
        default: error_int("G_CheckSpot: unexpected angle %d\n",angle); return 0;
    }
    Actor* fog = spawn(x+20*dx,y+20*dy,area.floor,39);
    if (players[consoleplayer].view != 1) sound(fog,35);
    return 1;
}

fn void death_spawn(int i) @export("G_DeathMatchSpawnPlayer")
{
    int n = (int)(((usz)deathmatch_p-(usz)&deathmatchstarts[0])/10);
    if (n < 4) error_int("Only %i deathmatch spots, 4 required",n);
    for (int j = 0; j < 20; j++)
    {
        Point* start = &deathmatchstarts[random()%n];
        if (spot(i,start))
        {
            start.kind = (short)(i+1);
            spawn_player(start);
            return;
        }
    }
    spawn_player(&playerstarts[i]);
}

fn void respawn(int i) @export("G_DoReborn")
{
    if (!netgame) { gameaction = 1; return; }
    players[i].body.player = null;
    if (deathmatch) { death_spawn(i); return; }
    if (spot(i,&playerstarts[i])) { spawn_player(&playerstarts[i]); return; }
    for (int j = 0; j < 4; j++)
    {
        Point* start = &playerstarts[j];
        if (spot(i,start))
        {
            start.kind = (short)(i+1);
            spawn_player(start);
            start.kind = (short)(j+1);
            return;
        }
    }
    spawn_player(&playerstarts[i]);
}

fn void sky()
{
    int n = gameepisode;
    if (gamemode == 2) n = gamemap < 12 ? 1 : (gamemap < 21 ? 2 : 3);
    switch (n)
    {
        case 2: skytexture = texture("SKY2");
        case 3: skytexture = texture("SKY3");
        case 4: skytexture = texture("SKY4");
        default: skytexture = texture("SKY1");
    }
}

fn void load_level() @export("G_DoLoadLevel")
{
    skyflatnum = flat("F_SKY1");
    if (gamemode == 2 && (gameversion == 8 || gameversion == 9)) sky();
    levelstarttic = gametic;
    if (!wipegamestate) wipegamestate = -1;
    gamestate = 0;
    for (int i = 0; i < 4; i++)
    {
        turbo[i] = false;
        if (playeringame[i] && players[i].life == 1) players[i].life = 2;
        for (int j = 0; j < 4; j++) players[i].frags[j] = 0;
    }
    setup(gameepisode,gamemap,0,gameskill);
    displayplayer = consoleplayer;
    gameaction = 0;
    check_heap();
    for (int i = 0; i < 256; i++) keys[i] = false;
    joy_x = joy_y = joy_side = 0;
    mousex = mousey = 0;
    sendpause = sendsave = paused = 0;
    mouse = joy = 0;
    if (testcontrols) players[consoleplayer].message = "Press escape to quit.";
}

fn void init_new(int skill,int ep,int map) @export("G_InitNew")
{
    if (paused) { paused = 0; resume(); }
    if (skill > 4) skill = 4;
    if (gameversion >= 6)
    {
        if (!ep) ep = 4;
    }
    else if (ep < 1) { ep = 1; }
    else if (ep > 3) { ep = 3; }
    if (!gamemode && ep > 1) ep = 1;
    if (map < 1) map = 1;
    if (map > 9 && gamemode != 2) map = 9;
    reset_random();
    respawnmonsters = skill == 4 || respawnparm ? 1 : 0;
    bool fast = fastparm || (skill == 4 && gameskill != 4);
    if (fast || (skill != 4 && gameskill == 4))
    {
        for (int i = 477; i <= 489; i++)
        {
            if (fast) { states[i].tics >>= 1; }
            else { states[i].tics <<= 1; }
        }
        mobjinfo[16].speed = fast ? 20*UNIT : 15*UNIT;
        mobjinfo[32].speed = fast ? 20*UNIT : 10*UNIT;
        mobjinfo[31].speed = mobjinfo[32].speed;
    }
    for (int i = 0; i < 4; i++) players[i].life = 2;
    usergame = 1;
    paused = demoplayback = automapactive = 0;
    viewactive = 1;
    gameepisode = ep;
    gamemap = map;
    gameskill = skill;
    sky();
    load_level();
}

fn void reset_session()
{
    demoplayback = netdemo = netgame = deathmatch = 0;
    for (int i = 1; i < 4; i++) playeringame[i] = 0;
    respawnparm = fastparm = nomonsters = consoleplayer = 0;
}

fn void defer_new(int skill,int ep,int map) @export("G_DeferedInitNew")
{
    pending_skill = skill;
    pending_ep = ep;
    pending_map = map;
    gameaction = 2;
}

fn void new_game() @export("G_DoNewGame")
{
    reset_session();
    init_new(pending_skill,pending_ep,pending_map);
    gameaction = 0;
}

fn void screenshot() @export("G_ScreenShot") { gameaction = 9; }

fn void exit_level() @export("G_ExitLevel")
{
    secret_exit = false;
    gameaction = 6;
}

fn void secret_level() @export("G_SecretExitLevel")
{
    secret_exit = gamemode != 2 || find("map31") >= 0;
    gameaction = 6;
}

fn void finish_player(int i) @export("G_PlayerFinishLevel")
{
    Player* p = &players[i];
    for (int j = 0; j < 6; j++)
    {
        p.powers[j] = 0;
        p.keys[j] = 0;
    }
    p.body.flags &= ~0x40000;
    p.extra = p.color = p.damage = p.bonus = 0;
}

int[9][3] times = {
    {30,75,120,90,165,180,180,30,165},
    {90,90,90,120,90,360,240,30,170},
    {90,45,90,150,90,90,165,30,135}
};
int[32] sequel = {
    30,90,120,120,90,150,120,120,270,90,210,150,150,150,210,150,
    420,150,210,150,240,150,180,150,150,300,330,420,300,180,120,30
};

fn int par_time()
{
    if (gamemode == 2) return gamemap >= 1 && gamemap <= 32 ? sequel[gamemap-1]*35 : 0;
    if (gameepisode >= 4) return sequel[gamemap]*35;
    return times[gameepisode-1][gamemap-1]*35;
}

fn int destination()
{
    if (gamemode == 2)
    {
        if (secret_exit)
        {
            if (gamemap == 15) return 30;
            if (gamemap == 31) return 31;
            return wminfo.next;
        }
        if (gamemap == 31 || gamemap == 32) return 15;
    }
    else
    {
        if (secret_exit) return 8;
        if (gamemap == 9)
        {
            // Zero-based returns for DOOM, SIGIL and SIGIL II.
            int[6] exits = {3,5,6,2,6,3};
            if (gameepisode >= 1 && gameepisode <= 6) return exits[gameepisode-1];
            return 7;
        }
    }
    return gamemap;
}

fn void completed() @export("G_DoCompleted")
{
    gameaction = 0;
    for (int i = 0; i < 4; i++)
    {
        if (playeringame[i]) finish_player(i);
    }
    if (automapactive) stop_map();
    if (gamemode != 2)
    {
        if (gamemap == 8 || (gameversion == 9 && gamemap == 5))
        {
            if (gameepisode > 4)
            {
                title_screen();
                advance_title();
                return;
            }
            gameaction = 7;
            return;
        }
        if (gamemap == 9)
        {
            for (int i = 0; i < 4; i++) players[i].secret = 1;
        }
    }
    wminfo.secret = players[consoleplayer].secret;
    wminfo.episode = gameepisode-1;
    wminfo.last = gamemap-1;
    wminfo.next = destination();
    wminfo.kills = totalkills;
    wminfo.items = totalitems;
    wminfo.secrets = totalsecret;
    wminfo.frags = 0;
    wminfo.par = par_time();
    wminfo.local = consoleplayer;
    for (int i = 0; i < 4; i++)
    {
        Player* p = &players[i];
        Score* s = &wminfo.players[i];
        s.active = playeringame[i];
        s.kills = p.kills;
        s.items = p.items;
        s.secrets = p.secrets;
        s.time = leveltime;
        s.frags = p.frags;
    }
    gamestate = 1;
    viewactive = automapactive = 0;
    record_stats(&wminfo);
    intermission(&wminfo);
}

fn void world_done() @export("G_WorldDone")
{
    gameaction = 8;
    if (secret_exit) players[consoleplayer].secret = 1;
    if (gamemode != 2) return;
    switch (gamemap)
    {
        case 6: case 11: case 20: case 30: finale();
        case 15: case 31: if (secret_exit) finale();
        default: break;
    }
}

fn void next_level() @export("G_DoWorldDone")
{
    gamestate = 0;
    gamemap = wminfo.next+1;
    load_level();
    gameaction = 0;
    viewactive = 1;
}

fn void load_game(char* path) @export("G_LoadGame")
{
    copy(&savename[0],path,4096);
    gameaction = 3;
}

fn void restore() @export("G_DoLoadGame")
{
    gameaction = 0;
    save_stream = fopen(&savename[0],"rb");
    savegame_error = 0;
    if (!save_stream || !valid_file(save_stream) || !read_header())
    {
        if (save_stream) fclose(save_stream);
        save_stream = null;
        load_result(0);
        puts("Save unavailable or incompatible.");
        if (usergame) { players[consoleplayer].message = "Save unavailable."; }
        else { title_screen(); advance_title(); }
        return;
    }
    int t = leveltime;
    init_new(gameskill,gameepisode,gamemap);
    leveltime = t;
    load_players();
    load_world();
    load_thinkers();
    load_specials();
    if (!read_end()) fail("Bad savegame");
    fclose(save_stream);
    save_stream = null;
    if (setsizeneeded) resize();
    backdrop();
    load_result(1);
}

fn int can_save() @export("G_CanSave")
{
    Player* p = &players[consoleplayer];
    return (int)(gamestate == 0 && (netgame || (p.life == 0 && p.health > 0)));
}

fn void save_game(int i,char* name) @export("G_SaveGame")
{
    slot = i;
    copy(&description[0],name,32);
    sendsave = 1;
}

fn void save() @export("G_DoSaveGame")
{
    gameaction = 0;
    if (!can_save()) return;
    char* path = filename(slot);
    char* temp = temporary(path);
    players[consoleplayer].message = "Save failed.";
    save_stream = fopen(temp,"w+b");
    if (!save_stream)
    {
        free(temp);
        puts("Cannot create save file.");
        return;
    }
    savegame_error = 0;
    write_header(&description[0]);
    save_players();
    save_world();
    save_thinkers();
    save_specials();
    write_end();
    bool fits = !vanilla_savegame_limit || ftell(save_stream) <= 0x2c000;
    bool complete = !savegame_error && fits && seal(save_stream);
    int status = fclose(save_stream);
    save_stream = null;
    if (!complete || status || replace(temp,path))
    {
        remove(temp);
        free(temp);
        puts("Save failed. Previous slot unchanged.");
        return;
    }
    free(temp);
    description[0] = 0;
    players[consoleplayer].message = "game saved.";
    backdrop();
}

fn int version() @export("G_VanillaVersionCode")
{
    if (gameversion == 0) fail("Doom 1.2 does not have a version code!");
    if (gameversion >= 1 && gameversion <= 3) return 105+gameversion;
    return 109;
}

fn void version_warning(int n)
{
    char[16] buf;
    char* desc;
    switch (n)
    {
        case 104: desc = "v1.4";
        case 105: desc = "v1.5";
        case 106: desc = "v1.6/v1.666";
        case 107: desc = "v1.7/v1.7a";
        case 108: desc = "v1.8";
        case 109: desc = "v1.9";
        default:
            if (n <= 4) { desc = "v1.0/v1.1/v1.2"; }
            else
            {
                format_pair(&buf[0],16,"%i.%i (unknown)",n/100,n%100);
                desc = &buf[0];
            }
    }
    warning(n,version(),desc);
}

fn void record(char* name) @export("G_RecordDemo")
{
    usergame = 0;
    usz n = strlen(name)+5;
    demo_name = zone((int)n,1,null);
    format(demo_name,n,"%s.lmp",name);
    int i = argument("-maxdemo",1);
    int bytes = i ? atoi(myargv[i+1])*1024 : 0x20000;
    if (bytes < 32) fail("Invalid demo buffer size");
    demobuffer = zone(bytes,1,null);
    demoend = demobuffer+bytes;
    demorecording = 1;
}

fn void begin() @export("G_BeginRecording")
{
    longtics = option("-longtics") ? 1 : 0;
    lowres_turn = 1-longtics;
    demobuffer[0] = longtics ? 111 : (char)version();
    demobuffer[1] = (char)gameskill;
    demobuffer[2] = (char)gameepisode;
    demobuffer[3] = (char)gamemap;
    demobuffer[4] = (char)deathmatch;
    demobuffer[5] = (char)respawnparm;
    demobuffer[6] = (char)fastparm;
    demobuffer[7] = (char)nomonsters;
    demobuffer[8] = (char)consoleplayer;
    for (int i = 0; i < 4; i++) demobuffer[9+i] = (char)playeringame[i];
    demo_p = demobuffer+13;
}

fn void defer_demo(char* name) @export("G_DeferedPlayDemo")
{
    play_name = name;
    gameaction = 5;
}

fn void time_demo(char* name) @export("G_TimeDemo")
{
    nodrawers = option("-nodraw");
    timingdemo = 1;
    singletics = 1;
    defer_demo(name);
}

fn void play() @export("G_DoPlayDemo")
{
    gameaction = 0;
    demobuffer = lump(play_name,1);
    int n = lump_length(find(play_name));
    if (n < 13) fail("Truncated demo header");
    demoend = demobuffer+n;
    int v = demobuffer[0];
    if (v == version()) { longtics = 0; }
    else if (v == 111) { longtics = 1; }
    else { version_warning(v); }
    deathmatch = demobuffer[4];
    respawnparm = demobuffer[5];
    fastparm = demobuffer[6];
    nomonsters = demobuffer[7];
    consoleplayer = demobuffer[8];
    if (consoleplayer >= 4) fail("Invalid demo player");
    for (int i = 0; i < 4; i++) playeringame[i] = demobuffer[9+i];
    demo_p = demobuffer+13;
    if (playeringame[1] || option("-solo-net") > 0 || option("-netdemo") > 0)
    {
        netgame = 1;
        netdemo = 1;
    }
    precache = 0;
    init_new(demobuffer[1],demobuffer[2],demobuffer[3]);
    precache = 1;
    start_time = time();
    usergame = 0;
    demoplayback = 1;
}

fn int check_demo() @export("G_CheckDemoStatus")
{
    if (timingdemo)
    {
        int elapsed = time()-start_time;
        timingdemo = 0;
        demoplayback = 0;
        report(gametic,elapsed,(float)gametic*35.0f/(float)elapsed);
    }
    if (demoplayback)
    {
        drop(play_name);
        reset_session();
        if (singledemo) { quit(); }
        else { advance(); }
        return 1;
    }
    if (demorecording)
    {
        demo_p[0] = 128;
        demo_p++;
        write(demo_name,demobuffer,(int)(demo_p-demobuffer));
        release(demobuffer);
        demorecording = 0;
        error_text("Demo %s recorded",demo_name);
    }
    return 0;
}

fn void read_command(Command* cmd) @export("G_ReadDemoTiccmd")
{
    int left = (int)(demoend-demo_p);
    if (left <= 0 || demo_p[0] == 128)
    {
        check_demo();
        return;
    }
    int n = 4+longtics;
    if (left < n) fail("Truncated demo command");
    cmd.forward = (ichar)demo_p[0];
    cmd.side = (ichar)demo_p[1];
    cmd.turn = (short)((int)demo_p[n-2] << 8);
    if (longtics) cmd.turn |= (short)demo_p[2];
    cmd.buttons = demo_p[n-1];
    demo_p += n;
}

fn void write_command(Command* cmd) @export("G_WriteDemoTiccmd")
{
    if (down(key_demo_quit)) check_demo();
    int n = 4+longtics;
    demo_p[0] = (char)cmd.forward;
    demo_p[1] = (char)cmd.side;
    if (longtics) demo_p[2] = (char)cmd.turn;
    demo_p[n-2] = (char)(cmd.turn >> 8);
    demo_p[n-1] = cmd.buttons;
    if (demoend-demo_p < 16)
    {
        if (vanilla_demo_limit) { check_demo(); return; }
        int capacity = (int)(demoend-demobuffer);
        char* p = zone(2*capacity,1,null);
        memcpy(p,demobuffer,(usz)capacity);
        demo_p = p+(demo_p-demobuffer);
        release(demobuffer);
        demobuffer = p;
        demoend = p+2*capacity;
    }
    read_command(cmd);
}

fn void run_actions()
{
    while (gameaction)
    {
        switch (gameaction)
        {
            case 1: load_level();
            case 2: new_game();
            case 3: restore();
            case 4: save();
            case 5: play();
            case 6: completed();
            case 7: finale();
            case 8: next_level();
            case 9:
                capture("DOOM%02i.%s");
                players[consoleplayer].message = "screen shot";
                gameaction = 0;
            default: fail("Invalid game action");
        }
    }
}

fn void run_command(int i,int index)
{
    Player* p = &players[i];
    Command* cmd = &p.cmd;
    *cmd = netcmds[i];
    if (demoplayback) read_command(cmd);
    if (demorecording) write_command(cmd);
    if (cmd.forward > 50) turbo[i] = true;
    if (!(gametic & 31) && (gametic >> 5)%4 == i && turbo[i])
    {
        format(&notice[0],80,"%s is turbo!",player_names[i]);
        players[consoleplayer].message = &notice[0];
        turbo[i] = false;
    }
    if (netgame && !netdemo && gametic%ticdup == 0)
    {
        int expected = consistency[i][index];
        if (gametic > 128 && cmd.check != expected)
        {
            error_numbers("consistency failure (%i should be %i)",cmd.check,expected,0);
        }
        consistency[i][index] = (char)(p.body ? p.body.x : rndindex);
    }
}

fn void tick() @export("G_Ticker")
{
    for (int i = 0; i < 4; i++)
    {
        if (playeringame[i] && players[i].life == 2) respawn(i);
    }
    run_actions();
    int index = (gametic/ticdup)%128;
    for (int i = 0; i < 4; i++)
    {
        if (playeringame[i]) run_command(i,index);
    }
    for (int i = 0; i < 4; i++)
    {
        int flags = players[i].cmd.buttons;
        if (!playeringame[i] || !(flags & 128)) continue;
        switch (flags & 3)
        {
            case 1:
                paused ^= 1;
                if (paused) { pause(); }
                else { resume(); }
            case 2:
                if (!description[0]) copy(&description[0],"NET GAME",32);
                slot = (flags & 28) >> 2;
                gameaction = 4;
            default: break;
        }
    }
    if (old_state == 1 && gamestate != 1) end_stats();
    old_state = gamestate;
    switch (gamestate)
    {
        case 0: simulate(); bar_tick(); map_tick(); hud_tick();
        case 1: stats_tick();
        case 2: finale_tick();
        case 3: page_tick();
        default: break;
    }
}
