// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::finale;

const int STORY = 0;
const int ART = 1;
const int CAST = 2;
const int CACHE = 8;
const int LEVEL = 5;
const int HERO_ATTACK = 154;

struct State
{
    int sprite, frame, tics;
    void* action;
    int next, misc1, misc2;
}
struct Actor
{
    int id, spawn, health, see, greeting, wait, attack, pain, chance, hurt;
    int melee, missile, death, extreme, cry;
    int[8] traits;
}
struct Frame { int rotate; short[8] lumps; char[8] flips; }
struct Sprite { int count; Frame* frames; }
struct Layer { void* state; int[3] values; }
struct Player
{
    void* body;
    int life;
    char[5] motion;
    char buttons;
    char[10] command;
    int[50] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Patch { short width, height, left, top; int[32767] columns; }

extern char*[22] stories @cname("DoomFinaleText");
extern char*[17] names @cname("DoomCastNames");
extern State[967] states;
extern Actor[137] mobjinfo;
extern Player[4] players;
extern Sprite* sprites;
extern int firstspritelump;
extern Patch*[63] hu_font;
extern char* video @cname("I_VideoBuffer");
extern int gamemode;
extern int gamemission;
extern int gameversion;
extern int gameepisode;
extern int gamemap;
extern int gameaction;
extern int gamestate;
extern int wipegamestate;
extern int viewactive;
extern int automapactive;
extern fn void music(int id, int loop) @cname("S_ChangeMusic");
extern fn void play_once(int id) @cname("S_StartMusic");
extern fn void sound(void* from, int id) @cname("S_StartSound");
extern fn void* load(char* name, int tag) @cname("W_CacheLumpName");
extern fn char* cache_flat(char* name) @cname("R_CacheFlat");
extern fn Patch* lump(int n, int tag) @cname("W_CacheLumpNum");
extern fn void mark(int x, int y, int w, int h) @cname("V_MarkRect");
extern fn void draw(int x, int y, Patch* p) @cname("V_DrawPatch");
extern fn void mirror(int x, int y, Patch* p) @cname("V_DrawPatchFlipped");
extern fn usz strlen(char* s);
extern fn int toupper(int ch);
extern fn void* memcpy(void* dest, void* src, usz n);

int finalestage @export("finalestage");
uint finalecount @export("finalecount");
char* finaletext @export("finaletext");
char* finaleflat @export("finaleflat");
int castnum @export("castnum");
int casttics @export("casttics");
State* caststate @export("caststate");
int castdeath @export("castdeath");
int castframes @export("castframes");
int castonmelee @export("castonmelee");
int castattacking @export("castattacking");
const int[17] ORDER = { 1, 2, 10, 11, 12, 18, 14, 17, 15, 20, 22, 5, 8, 3, 19, 21, 0 };

fn void start() @export("F_StartFinale")
{
    gameaction = 0;
    gamestate = 2;
    viewactive = automapactive = 0;
    int mission = gamemission;
    if (mission == 4) mission = 0;
    if (mission == 5) mission = 1;
    if (mission == 0)
    {
        music(31, 1);
        char*[4] floors = { "FLOOR4_8", "SFLR6_1", "MFLR8_4", "MFLR8_3" };
        if (gamemap == (gameversion == 9 ? 5 : 8) && gameepisode >= 1 && gameepisode <= 4)
        {
            finaletext = stories[gameepisode-1];
            finaleflat = floors[gameepisode-1];
        }
    }
    else
    {
        music(65, 1);
        int[6] maps = { 6, 11, 20, 30, 15, 31 };
        char*[6] floors = { "SLIME16", "RROCK14", "RROCK07", "RROCK17", "RROCK13", "RROCK19" };
        foreach (i, map : maps)
        {
            if (mission < 1 || mission > 3 || gamemap != map) continue;
            finaletext = stories[4 + (mission-1)*6 + (int)i];
            finaleflat = floors[i];
        }
    }
    finalestage = STORY;
    finalecount = 0;
}

fn Actor* member() => &mobjinfo[ORDER[castnum]];
fn void effect(int id) { if (id) sound(null, id); }

fn void start_cast() @export("F_StartCast")
{
    wipegamestate = -1;
    castnum = 0;
    caststate = &states[member().see];
    casttics = caststate.tics;
    castdeath = 0;
    finalestage = CAST;
    castframes = castonmelee = castattacking = 0;
    music(63, 1);
}

fn int attack_sound(int id)
{
    switch (id)
    {
        case HERO_ATTACK: return 4;
        case 185: return 1;
        case 218:
        case 417..419:
        case 616..617: return 2;
        case 256: return 54;
        case 336: return 56;
        case 338: return 53;
        case 340: return 107;
        case 377:
        case 380:
        case 383:
        case 505:
        case 538:
        case 567: return 16;
        case 454: return 55;
        case 486: return 52;
        case 590:
        case 710: return 51;
        case 648: return 8;
        case 685:
        case 687:
        case 689: return 14;
        default: return 0;
    }
}

fn void end_attack()
{
    castattacking = 0;
    castframes = 0;
    caststate = &states[member().see];
}

fn void cast_tick() @export("F_CastTicker")
{
    if (--casttics > 0) return;
    if (caststate.tics == -1 || !caststate.next)
    {
        castnum = (castnum + 1) % (int)ORDER.len;
        castdeath = 0;
        effect(member().greeting);
        caststate = &states[member().see];
        castframes = 0;
    }
    else if (caststate == &states[HERO_ATTACK])
    {
        end_attack();
    }
    else
    {
        int next = caststate.next;
        caststate = &states[next];
        ++castframes;
        effect(attack_sound(next));
    }

    Actor* a = member();
    if (castframes == 12)
    {
        castattacking = 1;
        int attack = castonmelee ? a.melee : a.missile;
        castonmelee ^= 1;
        if (!attack) attack = castonmelee ? a.melee : a.missile;
        caststate = &states[attack];
    }
    if (castattacking && (castframes == 24 || caststate == &states[a.see])) end_attack();
    casttics = caststate.tics == -1 ? 15 : caststate.tics;
}

fn int cast_key(int* kind) @export("F_CastResponder")
{
    if (*kind != 0) return 0;
    if (castdeath) return 1;
    castdeath = 1;
    Actor* a = member();
    caststate = &states[a.death];
    casttics = caststate.tics;
    castframes = castattacking = 0;
    effect(a.cry);
    return 1;
}

fn int respond(int* kind) @export("F_Responder") => finalestage == CAST ? cast_key(kind) : 0;

fn void tick() @export("F_Ticker")
{
    if (gamemode == 2 && finalecount > 50)
    {
        foreach (&p : players)
        {
            if (!p.buttons) continue;
            if (gamemap == 30) { start_cast(); }
            else { gameaction = 8; }
            break;
        }
    }
    ++finalecount;
    if (finalestage == CAST)
    {
        cast_tick();
        return;
    }
    if (gamemode != 2 && finalestage == STORY && finalecount > strlen(finaletext)*3+250)
    {
        finalecount = 0;
        finalestage = ART;
        wipegamestate = -1;
        if (gameepisode == 3) play_once(30);
    }
}

fn Patch* glyph(char ch)
{
    int i = toupper(ch) - '!';
    if (i < 0 || i >= 63) return null;
    return hu_font[i];
}

fn void story() @export("F_TextWrite")
{
    char* flat = cache_flat(finaleflat);
    for (int y = 0; y < 200; ++y)
    {
        char* row = flat + (y % 64) * 64;
        for (int x = 0; x < 320; x += 64) memcpy(video + y*320 + x, row, 64);
    }
    mark(0, 0, 320, 200);
    int x = 10;
    int y = 10;
    int count = ((int)finalecount - 10) / 3;
    for (int i = 0; i < count && finaletext[i]; ++i)
    {
        char ch = finaletext[i];
        if (ch == '\n')
        {
            x = 10;
            y += 11;
            continue;
        }
        Patch* p = glyph(ch);
        if (!p)
        {
            x += 4;
            continue;
        }
        if (x + p.width > 320) break;
        draw(x, y, p);
        x += p.width;
    }
}

fn void caption(char* name) @export("F_CastPrint")
{
    int x = 0;
    for (int pass = 0; pass < 2; ++pass)
    {
        if (pass) x = 160 - x/2;
        for (char* s = name; *s; ++s)
        {
            Patch* p = glyph(*s);
            if (p && pass) draw(x, 180, p);
            x += p ? (int)p.width : 4;
        }
    }
}

fn void draw_cast() @export("F_CastDrawer")
{
    draw(0, 0, load("BOSSBACK", CACHE));
    caption(names[castnum]);
    Sprite* sprite = &sprites[caststate.sprite];
    int index = caststate.frame & 0x7fff;
    if (index >= sprite.count) return;
    Frame* frame = &sprite.frames[index];
    Patch* p = lump(firstspritelump + frame.lumps[0], CACHE);
    if (frame.flips[0]) { mirror(160, 170, p); }
    else { draw(160, 170, p); }
}

fn void column(int x, Patch* patch, int col) @export("F_DrawPatchCol")
{
    char* post = (char*)patch + patch.columns[col];
    while (post[0] != 255)
    {
        int top = post[0];
        int count = post[1];
        for (int i = 0; i < count && top+i < 200; ++i)
        {
            video[x + (top+i)*320] = post[3+i];
        }
        post += (sz)(count+4);
    }
}

// The two halves of the scroll can have different amounts of extra artwork.
fn int page_start(Patch* p) => p.width > 320 ? (p.width - 320) / 2 : 0;

int last_stage;
fn void panorama() @export("F_BunnyScroll")
{
    Patch* left = load("PFUB2", LEVEL);
    Patch* right = load("PFUB1", LEVEL);
    int left_start = page_start(left);
    int right_start = page_start(right);
    mark(0, 0, 320, 200);
    int shift = 320 - ((int)finalecount-230)/2;
    if (shift > 320) shift = 320;
    if (shift < 0) shift = 0;
    for (int x = 0; x < 320; ++x)
    {
        int col = x + shift;
        if (col < 320) { column(x, left, left_start + col); }
        else { column(x, right, right_start + col - 320); }
    }
    if (finalecount < 1130) return;
    int stage = 0;
    if (finalecount < 1180)
    {
        last_stage = 0;
    }
    else
    {
        stage = (int)((finalecount-1180)/5);
        if (stage > 6) stage = 6;
        if (stage > last_stage)
        {
            effect(1);
            last_stage = stage;
        }
    }
    char[5] name = { 'E', 'N', 'D', (char)('0'+stage), 0 };
    draw(108, 68, load(&name[0], CACHE));
}

fn void artwork()
{
    char* name;
    switch (gameepisode)
    {
        case 1: name = gamemode == 3 ? "CREDIT" : "HELP2";
        case 2: name = "VICTORY2";
        case 3: panorama(); return;
        case 4: name = "ENDPIC";
        default: return;
    }
    draw(0, 0, load(name, CACHE));
}

fn void render() @export("F_Drawer")
{
    switch (finalestage)
    {
        case STORY: story();
        case ART: artwork();
        case CAST: draw_cast();
    }
}
