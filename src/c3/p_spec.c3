// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::specials;

const int UNIT = 65536;
struct Cycle { bool wall; int base, count; }
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short flat, sky, light, special, tag;
    int heard;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    void* things;
    void* action;
    int count;
    Line** walls;
}
struct Line
{
    void*[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] faces;
    int[4] bounds;
    int slope;
    Sector* front, back;
    int valid;
    void* data;
}
struct Side { int dx, dy; short top, bottom, middle; Sector* area; }
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    void*[2] links;
    uint angle;
    int sprite, frame;
    void*[2] block;
    Sector** area;
    int[8] motion;
    int kind;
    void* info;
    int tics;
    void* state;
    int[4] status;
    void* target;
    int[2] reaction;
    Player* player;
}
struct Player
{
    Actor* body;
    char[36] view;
    int health;
    int[2] armor;
    int[6] powers;
    char[128] inventory;
    int cheats;
    int[3] stats;
    int secrets;
    char* message;
}
struct Button { Line* wall; int part, texture, time; void* origin; }
alias Tick = fn void(Floor*);
struct Floor
{
    void*[2] link;
    Tick tick;
    int kind, crush;
    Sector* area;
    int direction, special;
    short texture;
    int dest, speed;
}

Cycle[22] cycles;
int count;
extern int leveltime;
extern int timelimit;
extern int deathmatch;
extern int totalsecret;
extern Line* lines;
extern int numlines;
extern Sector* sectors;
extern int numsectors;
extern Side* sides;
extern int* texturetranslation;
extern int* flattranslation;
extern Button[16] buttonlist;
extern void*[30] activeceilings;
extern void*[30] activeplats;
extern int numflats;
extern char** myargv;
int timer @export("levelTimer");
int remaining @export("levelTimeCount");
short numlinespecials @export("numlinespecials");
Line*[64] linespeciallist @export("linespeciallist");

extern fn int desktop() @cname("DoomDesktop");
extern int showMessages;
extern fn int has_texture(char* s) @cname("R_CheckTextureNumForName");
extern fn int has_flat(char* s) @cname("R_CheckFlatNumForName");
extern fn int texture(char* s) @cname("R_TextureNumForName");
extern fn int flat(char* s) @cname("R_FlatNumForName");
extern fn void fail(char* s, ...) @cname("I_Error");
extern fn void bad_cycle(char* s, char* first, char* last) @cname("DoomErrorPair");
extern fn void report(char* s, int value) @cname("DoomErrorInt");
extern fn void warn(char* s, int value) @cname("DoomWarnInt");
extern fn int door(Line* w, int kind) @cname("EV_DoDoor");
extern fn int floor(Line* w, int kind) @cname("EV_DoFloor");
extern fn int ceiling(Line* w, int kind) @cname("EV_DoCeiling");
extern fn int lift(Line* w, int kind, int amount) @cname("EV_DoPlat");
extern fn int stairs(Line* w, int kind) @cname("EV_BuildStairs");
extern fn void light(Line* w, int value) @cname("EV_LightTurnOn");
extern fn void pulse(Line* w) @cname("EV_StartLightStrobing");
extern fn void dark(Line* w) @cname("EV_TurnTagLightsOff");
extern fn void stop_lift(Line* w) @cname("EV_StopPlat");
extern fn int stop_roof(Line* w) @cname("EV_CeilingCrushStop");
extern fn int teleport(Line* w, int from, Actor* m) @cname("EV_Teleport");
extern fn void leave() @cname("G_ExitLevel");
extern fn void secret() @cname("G_SecretExitLevel");
extern fn void change(Line* w, int again) @cname("P_ChangeSwitchTexture");
extern fn void hurt(Actor* m, Actor* cause, Actor* source, int amount) @cname("P_DamageMobj");
extern fn int random() @cname("P_Random");
extern fn void sound(void* p, int id) @cname("S_StartSound");
extern fn void flash(Sector* s) @cname("P_SpawnLightFlash");
extern fn void strobe(Sector* s, int dark, int sync) @cname("P_SpawnStrobeFlash");
extern fn void glow(Sector* s) @cname("P_SpawnGlowingLight");
extern fn void flicker(Sector* s) @cname("P_SpawnFireFlicker");
extern fn void close_later(Sector* s) @cname("P_SpawnDoorCloseIn30");
extern fn void raise_later(Sector* s, int index) @cname("P_SpawnDoorRaiseIn5Mins");
extern fn Floor* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void tick(Floor* f) @cname("T_MoveFloor");
extern fn void add(Floor* f) @cname("P_AddThinker");
extern fn int option(char* s, int count) @cname("M_CheckParmWithArgs");
extern fn int number(char* s, int* n) @cname("M_StrToInt");
extern fn void* memset(void* p, int value, usz n);

fn void animate(bool wall, char* first, char* last)
{
    int base = wall ? has_texture(first) : has_flat(first);
    if (base == -1) return;
    int n = (wall ? texture(last) : flat(last)) - base + 1;
    if (n < 2) bad_cycle("P_InitPicAnims: bad cycle from %s to %s", first, last);
    cycles[count++] = {wall, base, n};
}

fn void init() @export("P_InitPicAnims")
{
    count = 0;
    animate(false, "NUKAGE1", "NUKAGE3");
    animate(false, "FWATER1", "FWATER4");
    animate(false, "SWATER1", "SWATER4");
    animate(false, "LAVA1", "LAVA4");
    animate(false, "BLOOD1", "BLOOD3");
    animate(false, "RROCK05", "RROCK08");
    animate(false, "SLIME01", "SLIME04");
    animate(false, "SLIME05", "SLIME08");
    animate(false, "SLIME09", "SLIME12");
    animate(true, "BLODGR1", "BLODGR4");
    animate(true, "SLADRIP1", "SLADRIP3");
    animate(true, "BLODRIP1", "BLODRIP4");
    animate(true, "FIREWALA", "FIREWALL");
    animate(true, "GSTFONT1", "GSTFONT3");
    animate(true, "FIRELAV3", "FIRELAVA");
    animate(true, "FIREMAG1", "FIREMAG3");
    animate(true, "FIREBLU1", "FIREBLU2");
    animate(true, "ROCKRED1", "ROCKRED3");
    animate(true, "BFALL1", "BFALL4");
    animate(true, "SFALL1", "SFALL4");
    animate(true, "WFALL1", "WFALL4");
    animate(true, "DBRAIN1", "DBRAIN4");
}

fn Side* face(int s, int i, int n) @export("getSide") => &sides[sectors[s].walls[i].faces[n]];
fn Sector* room(int s, int i, int n) @export("getSector") => face(s, i, n).area;
fn int two_sided(int s, int i) @export("twoSided") => sectors[s].walls[i].flags & 4;

fn Sector* neighbor(Line* w, Sector* s) @export("getNextSector")
{
    if (!(w.flags & 4)) return null;
    return w.front == s ? w.back : w.front;
}

fn int tagged(Line* w, int after) @export("P_FindSectorFromLineTag")
{
    for (int i = after+1; i < numsectors; i++)
    {
        if (sectors[i].tag == w.tag) return i;
    }
    return -1;
}

enum Field { GROUND, ROOF, LIGHT }
fn int extreme(Sector* s, Field field, bool high, int value)
{
    for (int i = 0; i < s.count; i++)
    {
        Sector* other = neighbor(s.walls[i], s);
        if (!other) continue;
        int n = field == GROUND ? other.floor : field == ROOF ? other.ceiling : other.light;
        if (high ? n > value : n < value) value = n;
    }
    return value;
}
fn int low_floor(Sector* s) @export("P_FindLowestFloorSurrounding") => extreme(s, GROUND, false, s.floor);
fn int high_floor(Sector* s) @export("P_FindHighestFloorSurrounding") => extreme(s, GROUND, true, -500*UNIT);
fn int low_roof(Sector* s) @export("P_FindLowestCeilingSurrounding") => extreme(s, ROOF, false, 2147483647);
fn int high_roof(Sector* s) @export("P_FindHighestCeilingSurrounding") => extreme(s, ROOF, true, 0);
fn int dimmest(Sector* s, int max) @export("P_FindMinSurroundingLight") => extreme(s, LIGHT, false, max);

fn int next_floor(Sector* s, int current) @export("P_FindNextHighestFloor")
{
    int best = current;
    int threshold = current;
    int found = 0;
    for (int i = 0; i < s.count; i++)
    {
        Sector* other = neighbor(s.walls[i], s);
        if (!other || other.floor <= threshold) continue;
        // Vanilla overwrote the threshold on its 22nd match.
        if (found == 21) threshold = other.floor;
        if (found == 22) fail("Sector with more than 22 adjoining sectors. Vanilla will crash here");
        if (!found || other.floor < best) best = other.floor;
        found++;
    }
    return best;
}

fn bool monster_can_cross(int kind, int code)
{
    if (kind == 16 || (kind >= 31 && kind <= 35)) return false;
    switch (code)
    {
        case 4:
        case 10:
        case 39:
        case 88:
        case 97:
        case 125:
        case 126: return true;
        default: return false;
    }
}

fn void cross(int i, int from, Actor* m) @export("P_CrossSpecialLine")
{
    Line* w = &lines[i];
    int code = w.special;
    if (!m.player && !monster_can_cross(m.kind, code)) return;
    switch (code)
    {
        case 2:
        case 86: door(w, 3);
        case 3:
        case 75: door(w, 2);
        case 4:
        case 90: door(w, 0);
        case 5:
        case 91: floor(w, 3);
        case 6:
        case 77: ceiling(w, 4);
        case 8: stairs(w, 0);
        case 10:
        case 88: lift(w, 1, 0);
        case 12:
        case 80: light(w, 0);
        case 13:
        case 81: light(w, 255);
        case 16:
        case 76: door(w, 1);
        case 17: pulse(w);
        case 19:
        case 83: floor(w, 0);
        case 22:
        case 95: lift(w, 3, 0);
        case 25:
        case 73: ceiling(w, 3);
        case 30:
        case 96: floor(w, 5);
        case 35:
        case 79: light(w, 35);
        case 36:
        case 98: floor(w, 2);
        case 37:
        case 84: floor(w, 6);
        case 38:
        case 82: floor(w, 1);
        case 39:
        case 97: teleport(w, from, m);
        case 40:
            ceiling(w, 1);
            floor(w, 1);
        case 44:
        case 72: ceiling(w, 2);
        case 52: leave(); return;
        case 53:
        case 87: lift(w, 0, 0);
        case 54:
        case 89: stop_lift(w);
        case 56:
        case 94: floor(w, 9);
        case 57:
        case 74: stop_roof(w);
        case 58:
        case 92: floor(w, 7);
        case 59:
        case 93: floor(w, 8);
        case 100: stairs(w, 1);
        case 104: dark(w);
        case 108:
        case 105: door(w, 5);
        case 109:
        case 106: door(w, 6);
        case 110:
        case 107: door(w, 7);
        case 119:
        case 128: floor(w, 4);
        case 121:
        case 120: lift(w, 4, 0);
        case 124: secret(); return;
        case 125:
        case 126:
            if (m.player) return;
            teleport(w, from, m);
        case 130:
        case 129: floor(w, 10);
        case 141: ceiling(w, 5);
        default: return;
    }
    switch (code)
    {
        case 72..98:
        case 105..107:
        case 120:
        case 126:
        case 128:
        case 129: return;
        default: w.special = 0;
    }
}

fn void shoot(Actor* m, Line* w) @export("P_ShootSpecialLine")
{
    if (!m.player && w.special != 46) return;
    switch (w.special)
    {
        case 24:
            floor(w, 3);
            change(w, 0);
        case 46:
            door(w, 3);
            change(w, 1);
        case 47:
            lift(w, 3, 0);
            change(w, 0);
    }
}

fn void hazard(Player* p) @export("P_PlayerInSpecialSector")
{
    Actor* m = p.body;
    Sector* s = *m.area;
    if (m.z != s.floor) return;
    bool suit = p.powers[3] != 0;
    bool due = !(leveltime & 31);
    switch (s.special)
    {
        case 5:
        case 7:
            if (!suit && due) hurt(m, null, null, s.special == 5 ? 10 : 5);
        case 4:
        case 16:
            if ((!suit || random() < 5) && due) hurt(m, null, null, 20);
        case 9:
            p.secrets++;
            if (desktop() && showMessages && !p.message) p.message = "A secret is revealed!";
            s.special = 0;
        case 11:
            p.cheats &= ~2;
            if (due) hurt(m, null, null, 20);
            if (p.health <= 10) leave();
        default: report("P_PlayerInSpecialSector: unknown special %i", s.special);
    }
}

fn void update() @export("P_UpdateSpecials")
{
    if (timer == 1 && !--remaining) leave();
    for (int i = 0; i < count; i++)
    {
        Cycle* a = &cycles[i];
        int* dest = a.wall ? texturetranslation : flattranslation;
        for (int j = a.base; j < a.base + a.count; j++)
        {
            dest[j] = a.base + (leveltime/8 + j) % a.count;
        }
    }
    for (int i = 0; i < numlinespecials; i++)
    {
        Line* w = linespeciallist[i];
        if (w.special == 48) sides[w.faces[0]].dx += UNIT;
    }
    for (int i = 0; i < 16; i++)
    {
        Button* b = &buttonlist[i];
        if (!b.time || --b.time) continue;
        Side* s = &sides[b.wall.faces[0]];
        switch (b.part)
        {
            case 0: s.top = (short)b.texture;
            case 1: s.middle = (short)b.texture;
            case 2: s.bottom = (short)b.texture;
        }
        sound(&b.origin, 23);
        memset(b, 0, Button::size);
    }
}

bool configured;
int fallback_height;
int fallback_flat = 22;

fn void donut_defaults()
{
    if (configured) return;
    configured = true;
    int p = option("-donut", 2);
    if (p <= 0) return;
    number(myargv[p+1], &fallback_height);
    number(myargv[p+2], &fallback_flat);
    if (fallback_flat >= numflats)
    {
        warn("DonutOverrun: The second parameter for \"-donut\" switch should be greater than 0 and less than number of flats (%d). Using default value (22) instead. \n", numflats);
        fallback_flat = 22;
    }
}

fn void attach(Sector* s, int direction, int dest, short pic)
{
    Floor* f = zone(Floor::size, 6, null);
    add(f);
    s.action = f;
    f.tick = &tick;
    f.kind = direction == 1 ? 11 : 0;
    f.crush = 0;
    f.direction = direction;
    f.area = s;
    f.speed = UNIT/2;
    if (direction == 1)
    {
        f.texture = pic;
        f.special = 0;
    }
    f.dest = dest;
}

fn int donut(Line* w) @export("EV_DoDonut")
{
    int result = 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        Sector* pillar = &sectors[i];
        if (pillar.action) continue;
        result = 1;
        Sector* ring = neighbor(pillar.walls[0], pillar);
        if (!ring)
        {
            warn("EV_DoDonut: linedef had no second sidedef! Unexpected behavior may occur in Vanilla Doom. \n", 0);
            break;
        }
        for (int j = 0; j < ring.count; j++)
        {
            Sector* other = ring.walls[j].back;
            if (other == pillar) continue;
            if (!other)
            {
                warn("EV_DoDonut: WARNING: emulating buffer overrun due to NULL back sector. Unexpected behavior may occur in Vanilla Doom.\n", 0);
                donut_defaults();
            }
            int h = other ? other.floor : fallback_height;
            short pic = other ? other.flat : (short)fallback_flat;
            attach(ring, 1, h, pic);
            attach(pillar, -1, h, 0);
            break;
        }
    }
    return result;
}

fn void spawn() @export("P_SpawnSpecials")
{
    timer = timelimit > 0 && deathmatch ? 1 : 0;
    if (timer) remaining = timelimit * 60 * 35;
    for (int i = 0; i < numsectors; i++)
    {
        Sector* s = &sectors[i];
        switch (s.special)
        {
            case 1: flash(s);
            case 2: strobe(s, 15, 0);
            case 3: strobe(s, 35, 0);
            case 4:
                strobe(s, 15, 0);
                s.special = 4;
            case 8: glow(s);
            case 9: totalsecret++;
            case 10: close_later(s);
            case 12: strobe(s, 35, 1);
            case 13: strobe(s, 15, 1);
            case 14: raise_later(s, i);
            case 17: flicker(s);
        }
    }
    numlinespecials = 0;
    for (int i = 0; i < numlines; i++)
    {
        if (lines[i].special != 48) continue;
        if (numlinespecials >= 64) fail("Too many scrolling wall linedefs! (Vanilla limit is 64)");
        linespeciallist[numlinespecials++] = &lines[i];
    }
    memset(&activeceilings, 0, 30*usz::size);
    memset(&activeplats, 0, 30*usz::size);
    memset(&buttonlist, 0, 16*Button::size);
}
