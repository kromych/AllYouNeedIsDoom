// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::loop;

const int BACKUP = 128;
struct Command
{
    int movement;
    char chat, buttons, check, extra;
    int inventory, look;
}
struct Batch
{
    Command[8] commands;
    int[8] active;
}
alias Task = fn void();
alias Build = fn void(Command*, int);
alias Run = fn void(Command*, int*);
struct Hooks
{
    Task events;
    Build build;
    Run run;
    Task menu;
}
struct Connection
{
    int mode, mission, low_res, observer, capacity, freedoom;
    char[20] wad, patch;
    int player_class;
}
struct Settings
{
    int dup, extra;
    int deathmatch, episode, no_monsters, fast, respawn;
    int map, skill, version, low_res;
    int sync;
    int limit, save, random;
    int count, local;
    int[8] classes;
}

extern int drone;
extern int net_client_connected;
extern fn int millis() @cname("I_GetTimeMS");
extern fn int ticks() @cname("I_GetTime");
extern fn void sleep_ms(int n) @cname("I_Sleep");
extern fn void poll() @cname("I_StartTic");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn void at_exit(Task callback, int on_error) @cname("I_AtExit");
extern fn int puts(char* msg);

int gametic @export("gametic");
int ticdup @export("ticdup");
int singletics @export("singletics");
int offsetms @export("offsetms");
int lasttime @export("lasttime");
Hooks* hooks;
Batch[BACKUP] ring;
int made, received, single_class, previous, skip;
int[8] playing;
bool new_sync = true;
int frame, old_count;
bool[4] ahead;

fn void register_loop(Hooks* h) @export("D_RegisterLoopCallbacks")
{
    hooks = h;
}

fn void quit() @export("D_QuitNetGame") {}

fn int connect(Connection* info) @export("D_InitNetGame")
{
    at_exit(&quit, 1);
    single_class = info.player_class;
    return 0;
}

fn void start(Settings* s, void* ready) @export("D_StartNetGame")
{
    s.local = 0;
    s.count = 1;
    s.classes[0] = single_class;
    s.sync = 0;
    s.extra = 1;
    s.dup = 1;
    ticdup = s.dup;
    new_sync = false;
}

fn int now()
{
    int ms = millis();
    if (new_sync) ms += offsetms / 65536;
    return ms * 35 / 1000 / ticdup;
}

fn void begin() @export("D_StartGameLoop")
{
    lasttime = now();
}

fn bool build()
{
    int current = gametic / ticdup;
    poll();
    hooks.events();
    hooks.menu();
    if (drone) return false;
    int limit = new_sync ? (net_client_connected ? 9 : 3) : 5;
    if (made - current >= limit) return false;

    Command cmd = {};
    hooks.build(&cmd, made);
    Batch* slot = &ring[made % BACKUP];
    slot.commands[0] = cmd;
    slot.active[0] = 1;
    made++;
    return true;
}

fn void update() @export("NetUpdate")
{
    if (singletics) return;
    int time = now();
    int count = time - lasttime - skip;
    lasttime = time;
    skip = count < 0 ? -count : 0;
    for (; count > 0; count--)
    {
        if (!build()) break;
    }
}

fn void receive(Command* cmds, int* mask) @export("D_ReceiveTic")
{
    if (!cmds && !mask)
    {
        if (drone) fail("Disconnected from server in drone mode.");
        puts("Disconnected from server.");
        return;
    }
    Batch* slot = &ring[received % BACKUP];
    for (int i = drone ? 0 : 1; i < 8; i++)
    {
        slot.commands[i] = cmds[i];
        slot.active[i] = mask[i];
    }
    received++;
}

fn void synchronize()
{
    frame++;
    if (playing[0]) return;
    for (int i = 1; i < 8; i++)
    {
        if (!playing[i]) continue;
        if (made <= received) lasttime--;
        ahead[frame & 3] = old_count > received;
        old_count = made;
        if (ahead[0] && ahead[1] && ahead[2] && ahead[3]) skip = 1;
        return;
    }
}

fn bool active()
{
    if (!drone) return true;
    if (!net_client_connected) return false;
    for (int i = 0; i < 8; i++)
    {
        if (playing[i]) return true;
    }
    return false;
}

fn void run() @export("TryRunTics")
{
    int entered = ticks() / ticdup;
    int elapsed = entered - previous;
    previous = entered;
    if (singletics) { build(); }
    else { update(); }

    int low = made;
    int count = low - gametic / ticdup;
    if (!new_sync)
    {
        if (elapsed < count - 1) { count = elapsed + 1; }
        else if (elapsed < count) { count = elapsed; }
        if (net_client_connected) synchronize();
    }
    if (count < 1) count = 1;
    while (!active() || low < gametic / ticdup + count)
    {
        update();
        low = made;
        if (low < gametic / ticdup) fail("TryRunTics: lowtic < gametic");
        if (ticks() / ticdup > entered) return;
        sleep_ms(1);
    }

    for (; count > 0; count--)
    {
        if (!active()) return;
        Batch* slot = &ring[(gametic / ticdup) % BACKUP];
        if (!net_client_connected)
        {
            for (int j = 1; j < 8; j++) slot.active[j] = 0;
        }
        for (int i = 0; i < ticdup; i++)
        {
            if (gametic / ticdup > low) fail("gametic>lowtic");
            playing = slot.active;
            hooks.run(&slot.commands[0], &slot.active[0]);
            gametic++;
            for (int j = 0; j < 8; j++)
            {
                Command* cmd = &slot.commands[j];
                cmd.chat = 0;
                if (cmd.buttons & 128) cmd.buttons = 0;
            }
        }
        update();
    }
}

// The game uses the first four command slots.
struct Layer { void* state; int[3] values; }
struct Player
{
    void* body;
    int[55] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
extern Player[4] players;
extern int[4] playeringame;
extern int gamemode;
extern int gamemission;
extern int gameversion;
extern uint viewangleoffset;
extern int consoleplayer;
extern int deathmatch;
extern int startepisode;
extern int startmap;
extern int startskill;
extern int startloadgame;
extern int lowres_turn;
extern int nomonsters;
extern int fastparm;
extern int respawnparm;
extern int timelimit;
extern int netgame;
extern int autostart;
extern int demorecording;
extern int demoplayback;
extern int advancedemo;
Command* netcmds @export("netcmds");
char[80] notice;

extern fn int option(char* key) @cname("M_CheckParm");
extern fn int copy(char* dst, char* src, usz length) @cname("M_StringCopy");
extern fn void checksum(char* digest) @cname("W_Checksum");
extern fn int lookup(char* name) @cname("W_CheckNumForName");
extern fn void process() @cname("D_ProcessEvents");
extern fn void sample(Command* cmd, int tic) @cname("G_BuildTiccmd");
extern fn int check_demo() @cname("G_CheckDemoStatus");
extern fn void advance() @cname("D_DoAdvanceDemo");
extern fn void tick_game() @cname("G_Ticker");
extern fn void tick_menu() @cname("M_Ticker");
extern fn void describe(int skill, int mode, int map, int episode, int player, int count) @cname("DoomPlayerLog");
extern fn void minutes(int n) @cname("DoomTimeLimitLog");

fn void play(Command* commands, int* mask)
{
    for (int i = 0; i < 4; i++)
    {
        if (demoplayback || !playeringame[i] || mask[i]) continue;
        copy(&notice[0], "Player 1 left the game", notice.len);
        notice[7] += (char)i;
        playeringame[i] = 0;
        players[consoleplayer].message = &notice[0];
        if (demorecording) check_demo();
    }
    netcmds = commands;
    if (advancedemo) advance();
    tick_game();
}

Hooks actions = { &process, &sample, &play, &tick_menu };
fn int reduced() => option("-record") && !option("-longtics") ? 1 : 0;

fn void setup() @export("D_ConnectNetGame")
{
    Connection info = { .mode = gamemode, .mission = gamemission, .capacity = 4, .low_res = reduced() };
    if (option("-left"))
    {
        viewangleoffset = 0x40000000;
        info.observer = 1;
    }
    if (option("-right"))
    {
        viewangleoffset = 0xc0000000;
        info.observer = 1;
    }
    checksum(&info.wad[0]);
    info.freedoom = lookup("FREEDOOM") >= 0 ? 1 : 0;
    netgame = connect(&info);
    if (option("-solo-net")) netgame = 1;
}

fn void launch() @export("D_CheckNetGame")
{
    if (netgame) autostart = 1;
    register_loop(&actions);
    Settings s = {
        .deathmatch = deathmatch, .episode = startepisode, .map = startmap,
        .skill = startskill, .save = startloadgame, .version = gameversion,
        .no_monsters = nomonsters, .fast = fastparm, .respawn = respawnparm,
        .limit = timelimit, .low_res = reduced()
    };
    start(&s, null);
    deathmatch = s.deathmatch;
    startepisode = s.episode;
    startmap = s.map;
    startskill = s.skill;
    startloadgame = s.save;
    lowres_turn = s.low_res;
    nomonsters = s.no_monsters;
    fastparm = s.fast;
    respawnparm = s.respawn;
    timelimit = s.limit;
    consoleplayer = s.local;
    if (lowres_turn)
    {
        puts("NOTE: Turning resolution is reduced; this is probably because there is a client recording a Vanilla demo.");
    }
    for (int i = 0; i < 4; i++) playeringame[i] = i < s.count ? 1 : 0;
    describe(startskill, deathmatch, startmap, startepisode, consoleplayer + 1, s.count);
    if (timelimit <= 0 || !deathmatch) return;
    if (timelimit == 20 && option("-avg"))
    {
        puts("Austin Virtual Gaming: Levels will end after 20 minutes");
    }
    else
    {
        minutes(timelimit);
    }
}
