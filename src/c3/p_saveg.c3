// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::saves;

alias Action = fn void(Node*);
struct Node { Node* prev, next; Action action; }
struct State
{
    int sprite, frame, tics;
    void* action;
    int next, x, y;
}
struct Layer { State* image; int tics, x, y; }
struct Player
{
    Actor* body;
    int life;
    char[4] movement;
    char chat, buttons, check;
    char[9] extra;
    int[50] stats;
    char* message;
    int damage, bonus;
    Actor* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Info { int[23] fields; }
struct Actor
{
    Node link;
    int x, y, z;
    Actor* snext, sprev;
    uint angle;
    int sprite, frame;
    Actor* bnext, bprev;
    Sector** area;
    int floor, ceiling, radius, height, mx, my, mz, valid, kind;
    Info* info;
    int tics;
    State* image;
    int flags, health, direction, moves;
    Actor* target;
    int reaction, threshold;
    Player* player;
    int last_look;
    short[5] start;
    Actor* tracer;
}
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short flat, sky, light, special, tag;
    int heard;
    Actor* target;
    int[4] bounds;
    Origin origin;
    int valid;
    Actor* things;
    Node* action;
    int count;
    void* lines;
}
struct Line
{
    void*[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] faces;
    int[4] bounds;
    int slope;
    void*[2] areas;
    int valid;
    void* data;
}
struct Side { int dx, dy; short top, bottom, middle; Sector* area; }
struct Mover { Node link; int kind; Sector* area; int[7] fields; }
struct Door { Node link; int kind; Sector* area; int[5] fields; }
struct Effect { Node link; Sector* area; int[10] fields; }
struct Flash { Node link; Sector* area; int[5] fields; }
struct Glow { Node link; Sector* area; int[3] fields; }
struct Floor
{
    Node link;
    int kind, crush;
    Sector* area;
    int direction, special;
    short texture;
    int dest, speed;
}

void* save_stream @export("save_stream");
int savegame_error @export("savegame_error");
extern char* savegamedir;
char* temporary;
char* filename;
usz capacity;
extern int gameskill;
extern int gameepisode;
extern int gamemap;
extern int leveltime;
extern int[4] playeringame;
extern Player[4] players;
extern State[967] states;
extern Info[137] mobjinfo;
extern int numsectors;
extern Sector* sectors;
extern int numlines;
extern Line* lines;
extern Side* sides;
extern Node thinkercap;
extern Node*[30] activeceilings;

extern fn char* malloc(usz n);
extern fn usz strlen(char* s);
extern fn int strncmp(char* a, char* b, usz n);
extern fn void* memcpy(void* dst, void* src, usz n);
extern fn void* memset(void* p, int value, usz n);
extern fn sz ftell(void* f);
extern fn usz fread(void* p, usz width, usz n, void* f);
extern fn usz fwrite(void* p, usz width, usz n, void* f);
extern fn void warn(char* msg, int n) @cname("DoomWarnInt");
extern fn void format(char* p, usz n, char* fmt, int value) @cname("DoomFormatInt");
extern fn char* join(char** parts, usz n) @cname("DoomJoin");
extern fn int version() @cname("G_VanillaVersionCode");
extern fn void fail(char* msg, int n) @cname("DoomErrorInt");
extern fn void* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(Node* t) @cname("Z_Free");
extern fn void position(Actor* m) @cname("P_SetThingPosition");
extern fn void remove(Actor* m) @cname("P_RemoveMobj");
extern fn void init() @cname("P_InitThinkers");
extern fn void add(Node* t) @cname("P_AddThinker");
extern fn void ceiling(Node* t) @cname("P_AddActiveCeiling");
extern fn void platform(Node* t) @cname("P_AddActivePlat");
extern fn void tick(Node* t) @cname("P_MobjThinker");
extern fn void roof(Node* t) @cname("T_MoveCeiling");
extern fn void door(Node* t) @cname("T_VerticalDoor");
extern fn void floor(Node* t) @cname("T_MoveFloor");
extern fn void lift(Node* t) @cname("T_PlatRaise");
extern fn void flash(Node* t) @cname("T_LightFlash");
extern fn void strobe(Node* t) @cname("T_StrobeFlash");
extern fn void glow(Node* t) @cname("T_Glow");

fn char* temp() @export("P_TempSaveGameFile")
{
    if (!temporary)
    {
        char*[2] parts = { savegamedir, "temp.dsg" };
        temporary = join(&parts[0], 2);
    }
    return temporary;
}

fn char* slot(int n) @export("P_SaveGameFile")
{
    usz prefix = strlen(savegamedir);
    if (capacity < prefix+32)
    {
        capacity = prefix+32;
        filename = malloc(capacity);
    }
    memcpy(filename, savegamedir, prefix);
    format(filename+prefix, 32, "doomsav%d.dsg", n);
    return filename;
}

fn void transfer(bool load, void* p, usz n)
{
    if (savegame_error) return;
    usz count = load ? fread(p, 1, n, save_stream) : fwrite(p, 1, n, save_stream);
    if (count == n) return;
    savegame_error = 1;
    if (load) { warn("saveg_read8: Unexpected end of file while reading save game\n", 0); }
    else { warn("saveg_write8: Error while writing save game\n", 0); }
}

fn int read_byte()
{
    char c = 0;
    transfer(true, &c, 1);
    return c;
}

fn void emit(int value)
{
    char c = (char)value;
    transfer(false, &c, 1);
}

fn void pad(bool load)
{
    int zeros = 0;
    transfer(load, &zeros, (usz)(-ftell(save_stream) & 3));
}

fn int header(bool load, char* description)
{
    char[24] title;
    char[16] expected, tag;
    memset(&title, 0, 24);
    if (!load)
    {
        usz n = strlen(description);
        memcpy(&title, description, n < 24 ? n : 24);
    }
    transfer(load, &title, 24);
    memset(&expected, 0, 16);
    format(&expected[0], 16, "version %i", version());
    tag = expected;
    transfer(load, &tag, 16);
    if (savegame_error || strncmp(&expected[0], &tag[0], 16)) return 0;
    if (load)
    {
        gameskill = read_byte();
        gameepisode = read_byte();
        gamemap = read_byte();
        for (int i = 0; i < 4; i++) playeringame[i] = read_byte();
        int high = read_byte();
        int mid = read_byte();
        leveltime = (high << 16) | (mid << 8) | read_byte();
    }
    else
    {
        emit(gameskill);
        emit(gameepisode);
        emit(gamemap);
        for (int i = 0; i < 4; i++) emit(playeringame[i]);
        emit(leveltime >> 16);
        emit(leveltime >> 8);
        emit(leveltime);
    }
    return !savegame_error ? 1 : 0;
}

fn void write_header(char* desc) @export("P_WriteSaveGameHeader") { header(false, desc); }
fn int read_header() @export("P_ReadSaveGameHeader") => header(true, null);
fn void write_end() @export("P_WriteSaveGameEOF") { emit(29); }
fn int read_end() @export("P_ReadSaveGameEOF") => read_byte() == 29 ? 1 : 0;

// DOS pointers occupy four bytes. They are never valid on load.
fn void address(bool load, void* p)
{
    transfer(load, p, 4);
    if (load) memset(p, 0, usz::size);
}

fn void image(bool load, State** p, bool weapon)
{
    int n = !load && *p ? (int)(*p - &states[0]) : 0;
    transfer(load, &n, 4);
    if (!load) return;
    if (n < 0 || n >= 967) fail("Invalid savegame state %i", n);
    *p = weapon && !n ? null : &states[n];
}

fn void heroes(bool load)
{
    for (int i = 0; i < 4; i++)
    {
        if (!playeringame[i]) continue;
        Player* p = &players[i];
        pad(load);
        address(load, &p.body);
        transfer(load, &p.life, 8);
        ushort check = p.check;
        transfer(load, &check, 2);
        p.check = (char)check;
        transfer(load, &p.chat, 2);
        transfer(load, &p.stats, 200);
        address(load, &p.message);
        transfer(load, &p.damage, 8);
        address(load, &p.attacker);
        transfer(load, &p.colors, 12);
        for (int j = 0; j < 2; j++)
        {
            image(load, &p.layers[j].image, true);
            transfer(load, &p.layers[j].tics, 12);
        }
        transfer(load, &p.secret, 4);
    }
}
fn void save_players() @export("P_ArchivePlayers") { heroes(false); }
fn void load_players() @export("P_UnArchivePlayers") { heroes(true); }

fn void height(bool load, int* p)
{
    short h = (short)(*p >> 16);
    transfer(load, &h, 2);
    if (load) *p = (int)h << 16;
}

fn void world(bool load)
{
    for (int i = 0; i < numsectors; i++)
    {
        Sector* s = &sectors[i];
        height(load, &s.floor);
        height(load, &s.ceiling);
        transfer(load, &s.flat, 10);
        if (load)
        {
            s.action = null;
            s.target = null;
        }
    }
    for (int i = 0; i < numlines; i++)
    {
        Line* w = &lines[i];
        transfer(load, &w.flags, 6);
        for (int j = 0; j < 2; j++)
        {
            if (w.faces[j] < 0) continue;
            Side* face = &sides[w.faces[j]];
            height(load, &face.dx);
            height(load, &face.dy);
            transfer(load, &face.top, 6);
        }
    }
}
fn void save_world() @export("P_ArchiveWorld") { world(false); }
fn void load_world() @export("P_UnArchiveWorld") { world(true); }

fn bool thinker(bool load, Node* t)
{
    address(load, &t.prev);
    address(load, &t.next);
    uint active = (uint)(usz)t.action;
    transfer(load, &active, 4);
    return active != 0;
}

fn void entity(bool load, Actor* m)
{
    thinker(load, &m.link);
    transfer(load, &m.x, 12);
    address(load, &m.snext);
    address(load, &m.sprev);
    transfer(load, &m.angle, 12);
    address(load, &m.bnext);
    address(load, &m.bprev);
    address(load, &m.area);
    transfer(load, &m.floor, 36);
    address(load, &m.info);
    transfer(load, &m.tics, 4);
    image(load, &m.image, false);
    transfer(load, &m.flags, 16);
    address(load, &m.target);
    transfer(load, &m.reaction, 8);
    int id = !load && m.player ? (int)(m.player - &players[0])+1 : 0;
    transfer(load, &id, 4);
    if (load && id > 0)
    {
        if (id > 4) fail("Invalid savegame player %i", id);
        m.player = &players[id-1];
        m.player.body = m;
    }
    transfer(load, &m.last_look, 14);
    address(load, &m.tracer);
}

fn void* fresh(usz n) => memset(zone((int)n, 5, null), 0, n);

fn void save_thinkers() @export("P_ArchiveThinkers")
{
    for (Node* t = thinkercap.next; t != &thinkercap; t = t.next)
    {
        if (t.action != &tick) continue;
        emit(1);
        pad(false);
        entity(false, (Actor*)t);
    }
    emit(0);
}

fn void load_thinkers() @export("P_UnArchiveThinkers")
{
    Node* t = thinkercap.next;
    while (t != &thinkercap)
    {
        Node* next = t.next;
        if (t.action == &tick) { remove((Actor*)t); }
        else { release(t); }
        t = next;
    }
    init();
    while (!savegame_error)
    {
        int tag = read_byte();
        if (!tag) return;
        if (tag != 1) fail("Unknown tclass %i in savegame", tag);
        pad(true);
        Actor* m = fresh(Actor::size);
        entity(true, m);
        if (savegame_error) return;
        if (m.kind < 0 || m.kind >= 137) fail("Invalid savegame actor %i", m.kind);
        position(m);
        m.info = &mobjinfo[m.kind];
        m.floor = (*m.area).floor;
        m.ceiling = (*m.area).ceiling;
        m.link.action = &tick;
        add(&m.link);
    }
}

fn Action action(int tag)
{
    switch (tag)
    {
        case 0: return &roof;
        case 1: return &door;
        case 2: return &floor;
        case 3: return &lift;
        case 4: return &flash;
        case 5: return &strobe;
        default: return &glow;
    }
}

fn int classify(Node* t)
{
    if (!t.action)
    {
        for (int i = 0; i < 30; i++)
        {
            if (activeceilings[i] == t) return 0;
        }
    }
    else
    {
        for (int i = 0; i < 7; i++)
        {
            if (action(i) == t.action) return i;
        }
    }
    return -1;
}

fn void room(bool load, Sector** p)
{
    int n = load ? 0 : (int)(*p - sectors);
    transfer(load, &n, 4);
    if (!load) return;
    if (n < 0 || n >= numsectors) fail("Invalid savegame sector %i", n);
    *p = &sectors[n];
}

fn void special(bool load, Node* t, int tag)
{
    bool running = thinker(load, t);
    if (tag == 2)
    {
        Floor* f = (Floor*)t;
        transfer(load, &f.kind, 8);
        room(load, &f.area);
        transfer(load, &f.direction, 10);
        transfer(load, &f.dest, 8);
        if (load) f.area.action = t;
    }
    else if (tag < 2)
    {
        Mover* m = (Mover*)t;
        transfer(load, &m.kind, 4);
        room(load, &m.area);
        transfer(load, &m.fields, tag == 0 ? 28 : 20);
        if (load) m.area.action = t;
    }
    else
    {
        Effect* e = (Effect*)t;
        room(load, &e.area);
        transfer(load, &e.fields, tag == 3 ? 40 : tag == 6 ? 12 : 20);
        if (load && tag == 3) e.area.action = t;
    }
    if (load && !savegame_error)
    {
        if (running || (tag != 0 && tag != 3)) t.action = action(tag);
        add(t);
        if (tag == 0) ceiling(t);
        if (tag == 3) platform(t);
    }
}

fn void save_specials() @export("P_ArchiveSpecials")
{
    for (Node* t = thinkercap.next; t != &thinkercap; t = t.next)
    {
        int tag = classify(t);
        if (tag < 0) continue;
        emit(tag);
        pad(false);
        special(false, t, tag);
    }
    emit(7);
}

fn void load_specials() @export("P_UnArchiveSpecials")
{
    usz[7] sizes = {
        Mover::size, Door::size, Floor::size, Effect::size, Flash::size, Flash::size, Glow::size
    };
    while (!savegame_error)
    {
        int tag = read_byte();
        if (tag == 7 || savegame_error) return;
        if (tag > 7) fail("P_UnarchiveSpecials:Unknown tclass %i in savegame", tag);
        pad(true);
        special(true, fresh(sizes[tag]), tag);
    }
}
