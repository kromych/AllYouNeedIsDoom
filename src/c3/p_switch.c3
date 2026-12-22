// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::switches;

struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int[2] heights;
    short[5] data;
    int heard;
    void* target;
    int[4] bounds;
    Origin origin;
}
struct Line
{
    void*[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] side;
    int[4] bounds;
    int slope;
    Sector* front;
}
struct Side
{
    int dx, dy;
    short top, bottom, middle;
    Sector* sector;
}
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    void*[2] links;
    uint angle;
    int sprite, frame;
    void*[2] block;
    void* area;
    int[9] motion;
    void* info;
    int tics;
    void* state;
    int[4] status;
    void* target;
    int[2] reaction;
    void* player;
}
struct Button
{
    Line* wall;
    int part, texture, time;
    void* origin;
}

Button[16] buttonlist @export("buttonlist");
int[100] switchlist @export("switchlist");
int numswitches @export("numswitches");
extern Side* sides;
extern int gamemode;
extern fn int texture(char* name) @cname("R_TextureNumForName");
extern fn void sound(void* origin, int id) @cname("S_StartSound");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn void manual(Line* w, Actor* actor) @cname("EV_VerticalDoor");
extern fn int door(Line* w, int kind) @cname("EV_DoDoor");
extern fn int locked(Line* w, int kind, Actor* actor) @cname("EV_DoLockedDoor");
extern fn int floor(Line* w, int kind) @cname("EV_DoFloor");
extern fn int ceiling(Line* w, int kind) @cname("EV_DoCeiling");
extern fn int lift(Line* w, int kind, int amount) @cname("EV_DoPlat");
extern fn int stairs(Line* w, int kind) @cname("EV_BuildStairs");
extern fn int donut(Line* w) @cname("EV_DoDonut");
extern fn void light(Line* w, int level) @cname("EV_LightTurnOn");
extern fn void leave() @cname("G_ExitLevel");
extern fn void secret_exit() @cname("G_SecretExitLevel");

fn void pair(char* suffix)
{
    char[9] name = { 'S', 'W', '1', 0, 0, 0, 0, 0, 0 };
    for (int i = 0; suffix[i]; i++) name[i + 3] = suffix[i];
    switchlist[2 * numswitches] = texture(&name[0]);
    name[2] = '2';
    switchlist[2 * numswitches + 1] = texture(&name[0]);
    numswitches++;
}

fn void init() @export("P_InitSwitchList")
{
    numswitches = 0;
    pair("BRCOM"); pair("BRN1"); pair("BRN2"); pair("BRNGN"); pair("BROWN");
    pair("COMM"); pair("COMP"); pair("DIRT"); pair("EXIT"); pair("GRAY");
    pair("GRAY1"); pair("METAL"); pair("PIPE"); pair("SLAD"); pair("STARG");
    pair("STON1"); pair("STON2"); pair("STONE"); pair("STRTN");
    if (gamemode >= 1 && gamemode <= 3)
    {
        pair("BLUE"); pair("CMT"); pair("GARG"); pair("GSTON"); pair("HOT");
        pair("LION"); pair("SATYR"); pair("SKIN"); pair("VINE"); pair("WOOD");
    }
    if (gamemode == 2)
    {
        pair("PANEL"); pair("ROCK"); pair("MET2"); pair("WDMET"); pair("BRIK");
        pair("MOD1"); pair("ZIM"); pair("STON6"); pair("TEK"); pair("MARB"); pair("SKULL");
    }
    switchlist[2 * numswitches] = -1;
}

fn void start(Line* w, int part, int image, int time) @export("P_StartButton")
{
    Button* available = null;
    for (int i = 0; i < 16; i++)
    {
        Button* b = &buttonlist[i];
        if (b.time && b.wall == w) return;
        if (!b.time && !available) available = b;
    }
    if (!available) fail("P_StartButton: no button slots left!");
    *available = {w, part, image, time, &w.front.origin};
}

fn void change(Line* w, int again) @export("P_ChangeSwitchTexture")
{
    if (!again) w.special = 0;
    Side* s = &sides[w.side[0]];
    short*[3] parts = { &s.top, &s.middle, &s.bottom };
    for (int i = 0; i < 2 * numswitches; i++)
    {
        for (int j = 0; j < 3; j++)
        {
            if (*parts[j] != switchlist[i]) continue;
            sound(buttonlist[0].origin, w.special == 11 ? 24 : 23);
            *parts[j] = (short)switchlist[i ^ 1];
            if (again) start(w, j, switchlist[i], 35);
            return;
        }
    }
}

fn int use_line(Actor* a, Line* w, int from) @export("P_UseSpecialLine")
{
    int code = w.special;
    if (from && code != 124) return 0;
    if (!a.player)
    {
        if (w.flags & 32) return 0;
        if (code != 1 && (code < 32 || code > 34)) return 0;
    }
    int again;
    switch (code)
    {
        case 42:
        case 43:
        case 45:
        case 60..70:
        case 99:
        case 114..116:
        case 123:
        case 132:
        case 134:
        case 136:
        case 138:
        case 139: again = 1;
        default: again = 0;
    }
    int ok = 0;
    switch (code)
    {
        case 1:
        case 26..28:
        case 31..34:
        case 117:
        case 118: manual(w, a);
        case 7: ok = stairs(w, 0);
        case 127: ok = stairs(w, 1);
        case 9: ok = donut(w);
        case 11:
        case 51:
            change(w, 0);
            if (code == 11) { leave(); }
            else { secret_exit(); }
        case 14:
        case 67: ok = lift(w, 2, 32);
        case 15:
        case 66: ok = lift(w, 2, 24);
        case 20:
        case 68: ok = lift(w, 3, 0);
        case 21:
        case 62: ok = lift(w, 1, again);
        case 122:
        case 123: ok = lift(w, 4, 0);
        case 18:
        case 69: ok = floor(w, 4);
        case 23:
        case 60: ok = floor(w, 1);
        case 71:
        case 70: ok = floor(w, 2);
        case 55:
        case 65: ok = floor(w, 9);
        case 101:
        case 64: ok = floor(w, 3);
        case 102:
        case 45: ok = floor(w, 0);
        case 131:
        case 132: ok = floor(w, 10);
        case 140: ok = floor(w, 12);
        case 41:
        case 43: ok = ceiling(w, 0);
        case 49: ok = ceiling(w, 3);
        case 29:
        case 63: ok = door(w, 0);
        case 50:
        case 42: ok = door(w, 2);
        case 103:
        case 61: ok = door(w, 3);
        case 111:
        case 114: ok = door(w, 5);
        case 112:
        case 115: ok = door(w, 6);
        case 113:
        case 116: ok = door(w, 7);
        case 99:
        case 133..137: ok = locked(w, 6, a);
        case 138:
        case 139:
            light(w, code == 138 ? 255 : 35);
            ok = 1;
        default: break;
    }
    if (ok) change(w, again);
    return 1;
}
