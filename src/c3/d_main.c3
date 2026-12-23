// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::startup;

struct Event { int kind, code, key, x, y; }
struct Layer { void* state; int[3] values; }
struct Player
{
    void* body;
    int life;
    int[54] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Lump
{
    char[8] name;
    void* file;
    uint position, length;
    void* cache;
    Lump* next;
}
alias Task = fn void();
alias Grab = fn int();

char* savegamedir @export("savegamedir");
char* iwadfile @export("iwadfile");
int devparm @export("devparm");
int nomonsters @export("nomonsters");
int respawnparm @export("respawnparm");
int fastparm @export("fastparm");
int startskill @export("startskill");
int startepisode @export("startepisode");
int startmap @export("startmap");
int autostart @export("autostart");
int startloadgame @export("startloadgame");
int advancedemo @export("advancedemo");
int storedemo @export("storedemo");
int bfgedition @export("bfgedition");
int main_loop_started @export("main_loop_started");
char[1024] wadfile @export("wadfile");
char[1024] mapdir @export("mapdir");
int show_endoom @export("show_endoom") = 1;
int wipegamestate @export("wipegamestate") = 3;
int demosequence @export("demosequence");
int pagetic @export("pagetic");
char* pagename @export("pagename");
char[128] title @export("title");

extern Player[4] players;
extern int gamestate;
extern int gameaction;
extern int gametic;
extern int gamemode;
extern int gameversion;
extern int gamemission;
extern char* gamedescription;
extern int consoleplayer;
extern int displayplayer;
extern int paused;
extern int inhelpscreens;
extern int menuactive;
extern int automapactive;
extern int viewactive;
extern int nodrawers;
extern int setsizeneeded;
extern int viewheight;
extern int scaledviewwidth;
extern int viewwindowx;
extern int viewwindowy;
extern int testcontrols;
extern int testcontrols_mousespeed;
extern int screenvisible;
extern int screensaver_mode;
extern int drone;
extern int netgame;
extern int demorecording;
extern int demoplayback;
extern int usergame;
extern int deathmatch;
extern int timelimit;
extern int singledemo;
extern int modifiedgame;
extern int[2] forwardmove;
extern int[2] sidemove;
extern int[8] key_multi_msgplayer;
extern int mouseSensitivity;
extern int sfxVolume;
extern int musicVolume;
extern int showMessages;
extern int screenblocks;
extern int detailLevel;
extern int snd_channels;
extern int vanilla_savegame_limit;
extern int vanilla_demo_limit;
extern char*[10] chat_macros;
extern int myargc;
extern char** myargv;
extern char* configdir;
extern uint numlumps;
extern Lump* lumpinfo;
extern char*[10] versions @cname("DoomVersionKeys");
extern char*[10] labels @cname("DoomVersionLabels");
extern char*[28] text @cname("DoomStartupText");

extern fn Event* pop() @cname("D_PopEvent");
extern fn int menu_event(Event* e) @cname("M_Responder");
extern fn int game_event(Event* e) @cname("G_Responder");
extern fn void resize() @cname("R_ExecuteSetViewSize");
extern fn int start_wipe(int x,int y,int w,int h) @cname("wipe_StartScreen");
extern fn int end_wipe(int x,int y,int w,int h) @cname("wipe_EndScreen");
extern fn int melt(int id,int x,int y,int w,int h,int ticks) @cname("wipe_ScreenWipe");
extern fn void erase() @cname("HU_Erase");
extern fn void automap() @cname("AM_Drawer");
extern fn void bar(int full,int redraw) @cname("ST_Drawer");
extern fn void intermission() @cname("WI_Drawer");
extern fn void finale() @cname("F_Drawer");
extern fn void update() @cname("I_UpdateNoBlit");
extern fn void render(Player* p) @cname("R_RenderPlayerView");
extern fn void hud() @cname("HU_Drawer");
extern fn void palette(void* p) @cname("I_SetPalette");
extern fn void backdrop() @cname("R_FillBackScreen");
extern fn void border() @cname("R_DrawViewBorder");
extern fn void speed(int n) @cname("V_DrawMouseSpeedBox");
extern fn void direct(int x,int y,void* p) @cname("V_DrawPatchDirect");
extern fn void draw(int x,int y,void* p) @cname("V_DrawPatch");
extern fn void menu() @cname("M_Drawer");
extern fn void net_update() @cname("NetUpdate");
extern fn void present() @cname("I_FinishUpdate");
extern fn int time() @cname("I_GetTime");
extern fn void sleep(int ms) @cname("I_Sleep");
extern fn void* cache(char* name,int tag) @cname("W_CacheLumpName");
extern fn int find(char* name) @cname("W_CheckNumForName");

fn void process_events() @export("D_ProcessEvents")
{
    if (storedemo) return;
    while (true)
    {
        Event* e = pop();
        if (!e) return;
        if (!menu_event(e)) game_event(e);
    }
}

fn void page() @export("D_PageDrawer") { draw(0,0,cache(pagename,8)); }

extern int world_rows;
extern fn void drop_mouse() @cname("DG_DropMouse");
fn void transition()
{
    world_rows = 0;
    end_wipe(0,0,320,200);
    int last = time()-1;
    while (true)
    {
        int delta = 0;
        while (delta <= 0)
        {
            delta = time()-last;
            sleep(1);
        }
        last += delta;
        int done = melt(1,0,0,320,200,delta);
        update();
        menu();
        present();
        if (done) break;
    }
    drop_mouse();
}

int had_view;
int had_menu;
int had_help;
bool fullscreen;
int previous = -1;
int borders;

fn void display() @export("D_Display")
{
    world_rows = 0;
    if (nodrawers) return;
    if (setsizeneeded)
    {
        resize();
        previous = -1;
        borders = 3;
    }
    bool wipe = gamestate != wipegamestate;
    if (wipe) start_wipe(0,0,320,200);
    switch (gamestate)
    {
        case 0:
            if (!gametic) break;
            erase();
            if (automapactive) automap();
            bool redraw = wipe || (viewheight != 200 && fullscreen) || (had_help && !inhelpscreens);
            bar((int)(viewheight == 200),(int)redraw);
            fullscreen = viewheight == 200;
        case 1: intermission();
        case 2: finale();
        case 3: page();
        default: break;
    }
    update();
    if (!gamestate && !automapactive && gametic) render(&players[displayplayer]);
    if (!gamestate && gametic) hud();
    if (gamestate != previous && gamestate) palette(cache("PLAYPAL",8));
    if (!gamestate && previous)
    {
        had_view = 0;
        backdrop();
    }
    if (!gamestate && !automapactive && scaledviewwidth != 320)
    {
        if (menuactive || had_menu || !had_view) borders = 3;
        if (borders)
        {
            border();
            borders--;
        }
    }
    if (testcontrols) speed(testcontrols_mousespeed);
    had_menu = menuactive;
    had_view = viewactive;
    had_help = inhelpscreens;
    previous = wipegamestate = gamestate;
    if (paused)
    {
        int y = automapactive ? 4 : viewwindowy+4;
        direct(viewwindowx+(scaledviewwidth-68)/2,y,cache("M_PAUSE",8));
    }
    menu();
    net_update();
    if (wipe) { transition(); }
    else { present(); }
}


extern fn void defaults() @cname("M_ApplyPlatformDefaults");
extern fn void video_options() @cname("I_BindVideoVariables");
extern fn void joystick_options() @cname("I_BindJoystickVariables");
extern fn void sound_options() @cname("I_BindSoundVariables");
extern fn void base_keys() @cname("M_BindBaseControls");
extern fn void weapon_keys() @cname("M_BindWeaponControls");
extern fn void map_keys() @cname("M_BindMapControls");
extern fn void menu_keys() @cname("M_BindMenuControls");
extern fn void chat_keys(int n) @cname("M_BindChatControls");
extern fn void bind(char* name,void* p) @cname("M_BindVariable");
extern fn void format_int(char* buf,usz n,char* fmt,int i) @cname("DoomFormatInt");

fn void bind_variables() @export("D_BindVariables")
{
    defaults();
    video_options();
    joystick_options();
    sound_options();
    base_keys();
    weapon_keys();
    map_keys();
    menu_keys();
    chat_keys(4);
    key_multi_msgplayer[0] = 'g';
    key_multi_msgplayer[1] = 'i';
    key_multi_msgplayer[2] = 'b';
    key_multi_msgplayer[3] = 'r';
    bind("mouse_sensitivity",&mouseSensitivity);
    bind("sfx_volume",&sfxVolume);
    bind("music_volume",&musicVolume);
    bind("show_messages",&showMessages);
    bind("screenblocks",&screenblocks);
    bind("detaillevel",&detailLevel);
    bind("snd_channels",&snd_channels);
    bind("vanilla_savegame_limit",&vanilla_savegame_limit);
    bind("vanilla_demo_limit",&vanilla_demo_limit);
    bind("show_endoom",&show_endoom);
    char[12] key;
    for (int i = 0; i < 10; i++)
    {
        format_int(&key[0],12,"chatmacro%i",i);
        bind(&key[0],&chat_macros[i]);
    }
}

fn int grab() @export("D_GrabMouseCallback")
{
    return (int)(!drone && !menuactive && !paused && !gamestate && !demoplayback && !advancedemo);
}

extern fn void start_frame() @cname("I_StartFrame");
extern fn void run_tics() @cname("TryRunTics");
extern fn void sounds(void* m) @cname("S_UpdateSounds");
extern fn void record() @cname("G_BeginRecording");
extern fn void window(char* name) @cname("I_SetWindowTitle");
extern fn void video_args() @cname("I_GraphicsCheckCommandLine");
extern fn void set_grab(Grab f) @cname("I_SetGrabMouseCallback");
extern fn void graphics() @cname("I_InitGraphics");
extern fn void disk() @cname("I_EnableLoadingDisk");
extern fn void restore() @cname("V_RestoreBuffer");
extern fn void start_loop() @cname("D_StartGameLoop");
extern fn int puts(char* s);

fn void tick() @export("doomgeneric_Tick")
{
    start_frame();
    run_tics();
    sounds(players[consoleplayer].body);
    if (screenvisible) display();
}

fn void game_loop() @export("D_DoomLoop")
{
    if (bfgedition && (demorecording || gameaction == 5 || netgame)) puts(text[0]);
    if (demorecording) record();
    main_loop_started = 1;
    run_tics();
    window(gamedescription);
    video_args();
    set_grab(&grab);
    graphics();
    disk();
    restore();
    resize();
    start_loop();
    if (testcontrols) wipegamestate = gamestate;
    tick();
}


extern fn void music(int id) @cname("S_StartMusic");
extern fn void play(char* name) @cname("G_DeferedPlayDemo");
extern fn int strcasecmp(char* a,char* b);
extern fn int strncasecmp(char* a,char* b,usz n);
extern fn int strcmp(char* a,char* b);
extern fn int option(char* name) @cname("M_CheckParm");
extern fn int argument(char* name,int n) @cname("M_CheckParmWithArgs");
extern fn void fail(char* fmt,...) @cname("I_Error");
extern fn void error_text(char* fmt,char* s) @cname("DoomErrorText");
extern fn void print_text(char* fmt,char* s) @cname("DoomPrintText");
extern fn void print_pair(char* fmt,char* a,char* b) @cname("DoomPrintPair");

fn void advance() @export("D_AdvanceDemo") { advancedemo = 1; }

fn void page_tick() @export("D_PageTicker")
{
    if (--pagetic < 0) advance();
}

fn void start_title() @export("D_StartTitle")
{
    gameaction = 0;
    demosequence = -1;
    advance();
}

fn void show_title()
{
    pagetic = gamemode == 2 ? 385 : 170;
    gamestate = 3;
    pagename = "TITLEPIC";
    music(gamemode == 2 ? 66 : 29);
}

fn void next_demo() @export("D_DoAdvanceDemo")
{
    players[consoleplayer].life = 0;
    advancedemo = usergame = paused = gameaction = 0;
    int count = gameversion == 6 || gameversion == 7 ? 7 : 6;
    demosequence = (demosequence+1)%count;
    switch (demosequence)
    {
        case 0: show_title();
        case 1: play("demo1");
        case 2:
            pagetic = 200;
            gamestate = 3;
            pagename = "CREDIT";
        case 3: play("demo2");
        case 4:
            if (gamemode == 2) { show_title(); }
            else
            {
                gamestate = 3;
                pagetic = 200;
                pagename = gamemode == 3 ? "CREDIT" : "HELP2";
            }
        case 5: play("demo3");
        case 6: play("demo4");
        default: break;
    }
    if (bfgedition && pagename && !strcasecmp(pagename,"TITLEPIC") && find("titlepic") < 0)
    {
        pagename = "INTERPIC";
    }
}

fn bool original() { return gamemission == 0 || gamemission == 4; }

fn void identify() @export("D_IdentifyVersion")
{
    if (gamemission == 9)
    {
        for (uint i = 0; i < numlumps; i++)
        {
            char* name = &lumpinfo[i].name[0];
            if (!strncasecmp(name,"MAP01",8)) { gamemission = 1; break; }
            if (!strncasecmp(name,"E1M1",8)) { gamemission = 0; break; }
        }
        if (gamemission == 9) fail(text[22]);
    }
    if (original())
    {
        gamemode = find("E4M1") > 0 ? 3 : (find("E3M1") > 0 ? 1 : 0);
        return;
    }
    gamemode = 2;
    int p = argument("-pack",1);
    if (!p) return;
    char* pack = myargv[p+1];
    char*[3] names = {"doom2","tnt","plutonia"};
    for (int i = 0; i < 3; i++)
    {
        if (!strcasecmp(pack,names[i]))
        {
            gamemission = i+1;
            return;
        }
    }
    puts(text[23]);
    error_text(text[25],pack);
}

fn void describe() @export("D_SetGameDescription")
{
    bool freedoom = find("FREEDOOM") >= 0;
    gamedescription = "Unknown";
    if (original())
    {
        if (freedoom) { gamedescription = "Freedoom: Phase 1"; }
        else if (gamemode == 3) { gamedescription = "The Ultimate DOOM"; }
        else if (gamemode == 1) { gamedescription = "DOOM Registered"; }
        else if (!gamemode) { gamedescription = "DOOM Shareware"; }
    }
    else if (freedoom)
    {
        gamedescription = find("FREEDM") >= 0 ? "FreeDM" : "Freedoom: Phase 2";
    }
    else
    {
        switch (gamemission)
        {
            case 1: case 5: gamedescription = "DOOM 2: Hell on Earth";
            case 2: gamedescription = "DOOM 2: TNT - Evilution";
            case 3: gamedescription = "DOOM 2: Plutonia Experiment";
            default: break;
        }
    }
}

fn void version()
{
    int p = argument("-gameversion",1);
    if (p)
    {
        char* arg = myargv[p+1];
        int i = 1;
        while (i < 10 && strcmp(arg,versions[i])) i++;
        if (i == 10)
        {
            puts(text[24]);
            for (int j = 1; j < 10; j++) print_pair("\t%s (%s)\n",versions[j],labels[j]);
            error_text(text[26],arg);
        }
        gameversion = i;
    }
    else if (gamemission == 4) { gameversion = 9; }
    else if (gamemission == 5) { gameversion = 5; }
    else if (gamemode == 3) { gameversion = 6; }
    else if (gamemode == 2 && gamemission != 1) { gameversion = 7; }
    else { gameversion = 4; }
    if (gameversion < 6 && gamemode == 3) gamemode = 1;
    if (gameversion < 7 && gamemode == 2 && (gamemission == 2 || gamemission == 3))
    {
        gamemission = 1;
    }
}

fn void print_version() @export("PrintGameVersion")
{
    if (gameversion > 0 && gameversion < 10) print_text(text[27],labels[gameversion]);
}

// The pinned engine disables DeHackEd replacements.
fn void banners() @export("PrintDehackedBanners") {}

extern fn void endoom(void* p) @cname("I_Endoom");
extern fn void exit(int code);
extern fn void at_exit(Task run,int errors) @cname("I_AtExit");
extern fn void banner(char* msg) @cname("I_PrintBanner");
extern fn void zone() @cname("Z_Init");
extern fn void dots(int on) @cname("I_DisplayFPSDots");
extern fn int separator() @cname("DoomPathSeparator");
extern fn void config(char* path) @cname("M_SetConfigDir");
extern fn void print_int(char* fmt,int value) @cname("DoomPrintInt");
extern fn void video() @cname("V_Init");
extern fn void filenames(char* a,char* b) @cname("M_SetConfigFilenames");
extern fn void load_config() @cname("M_LoadDefaults");
extern fn void save_config() @cname("M_SaveDefaults");
extern fn char* iwad(int mask,int* mission) @cname("D_FindIWAD");
extern fn void* add_file(char* name) @cname("W_AddFile");
extern fn void verify(int mission) @cname("W_CheckCorrectIWAD");
extern fn int parse_wads() @cname("W_ParseCommandLine");
extern fn int ends(char* name,char* suffix) @cname("M_StringEndsWith");
extern fn int copy(char* dst,char* src,usz n) @cname("M_StringCopy");
extern fn void format(char* buf,usz n,char* fmt,char* arg) @cname("DoomFormatText");
extern fn int check_demo() @cname("G_CheckDemoStatus");
extern fn void index_wad() @cname("W_GenerateHashTable");
extern fn char* saves(char* name) @cname("M_GetSaveGameDir");
extern fn char* iwad_name(int id) @cname("D_SaveGameIWADName");
extern fn void divider() @cname("I_PrintDivider");
extern fn void startup_banner(char* msg) @cname("I_PrintStartupBanner");

fn void farewell()
{
    if (!show_endoom || !main_loop_started || screensaver_mode || option("-testcontrols") > 0) return;
    endoom(cache("ENDOOM",1));
    exit(0);
}

fn void finish_demo() { check_demo(); }

fn bool add(char* name)
{
    print_text(" adding %s\n",name);
    return add_file(name) != null;
}

fn bool has_value(int i)
{
    if (i >= myargc) return false;
    char* s = myargv[i];
    return s[0] != '-' || (s[1] >= '0' && s[1] <= '9');
}

fn int number(int p, int offset, int low, int high)
{
    if (p+offset >= myargc) error_text("Missing number for %s", myargv[p]);
    char* s = myargv[p+offset];
    int n = 0;
    for (int i = 0; s[i]; i++)
    {
        int digit = (int)s[i] - '0';
        if (digit < 0 || digit > 9 || n*10 + digit > high)
        {
            error_text("Invalid number for %s", myargv[p]);
        }
        n = n*10 + digit;
    }
    if (!*s || n < low) error_text("Invalid number for %s", myargv[p]);
    return n;
}

fn void turbo_scale()
{
    int p = option("-turbo");
    if (!p) return;
    int scale = has_value(p+1) ? number(p,1,0,1000000) : 200;
    if (scale < 10) scale = 10;
    if (scale > 400) scale = 400;
    print_int("turbo scale: %i%%\n",scale);
    for (int i = 0; i < 2; i++)
    {
        forwardmove[i] = forwardmove[i]*scale/100;
        sidemove[i] = sidemove[i]*scale/100;
    }
}


char[9] demo;

fn void load_demo()
{
    int p = argument("-playdemo",1);
    if (!p) p = argument("-timedemo",1);
    if (!p) return;
    char* name = myargv[p+1];
    char[256] path;
    if (ends(name,".lmp")) { copy(&path[0],name,256); }
    else { format(&path[0],256,"%s.lmp",name); }
    if (add(&path[0]) && numlumps)
    {
        for (int i = 0; i < 8; i++) demo[i] = lumpinfo[numlumps-1].name[i];
        demo[8] = 0;
    }
    else { copy(&demo[0],name,9); }
    print_text("Playing demo %s.\n",&path[0]);
}

fn void check_modified()
{
    if (gamemode == 0) fail(text[20]);
    if (gamemode != 1) return;
    char*[23] required = {
        "e2m1","e2m2","e2m3","e2m4","e2m5","e2m6","e2m7","e2m8","e2m9",
        "e3m1","e3m3","e3m3","e3m4","e3m5","e3m6","e3m7","e3m8","e3m9",
        "dphoof","bfgga0","heada1","cybra1","spida1d1"
    };
    for (int i = 0; i < 23; i++)
    {
        if (find(required[i]) < 0) fail(text[21]);
    }
}


fn void load_files(bool cdrom)
{
    iwadfile = iwad(63,&gamemission);
    if (!iwadfile) fail(text[3]);
    modifiedgame = 0;
    puts(text[9]);
    add(iwadfile);
    verify(0);
    identify();
    version();
    if (find("dmenupic") >= 0)
    {
        puts(text[10]);
        bfgedition = 1;
    }
    modifiedgame = parse_wads();
    load_demo();
    at_exit(&finish_demo,1);
    index_wad();
    describe();
    savegamedir = cdrom ? configdir : saves(iwad_name(gamemission));
    if (modifiedgame) check_modified();
    if (find("SS_START") >= 0)
    {
        divider();
        puts(text[1]);
    }
    startup_banner(gamedescription);
    if (find("FREEDOOM") >= 0 && find("FREEDM") < 0)
    {
        puts(text[2]);
        divider();
    }
}

fn void options()
{
    startskill = 2;
    startepisode = startmap = 1;
    autostart = 0;
    int p = option("-skill");
    if (p)
    {
        startskill = number(p,1,1,5)-1;
        autostart = 1;
    }
    int episodes = gamemode == 0 || gamemode == 2 ? 1 : (gameversion < 6 ? 3 : 9);
    p = option("-episode");
    if (p)
    {
        startepisode = number(p,1,1,episodes);
        autostart = 1;
    }
    p = option("-timer");
    timelimit = p ? number(p,1,0,1000000) : 0;
    if (option("-avg")) timelimit = 20;
    p = option("-warp");
    if (p)
    {
        if (gamemode == 2) { startmap = number(p,1,1,32); }
        else
        {
            startepisode = number(p,1,1,episodes);
            if (has_value(p+2)) startmap = number(p,2,1,9);
        }
        autostart = 1;
    }
    if (option("-testcontrols") > 0)
    {
        startepisode = startmap = autostart = testcontrols = 1;
    }
    p = option("-loadgame");
    startloadgame = p ? number(p,1,0,5) : -1;
}

extern fn void check_saver() @cname("I_CheckIsScreensaver");
extern fn void timer() @cname("I_InitTimer");
extern fn void joystick() @cname("I_InitJoystick");
extern fn void init_sound(int use_prefix) @cname("I_InitSound");
extern fn void init_music() @cname("I_InitMusic");
extern fn void connect() @cname("D_ConnectNetGame");
extern fn void init_menu() @cname("M_Init");
extern fn void init_render() @cname("R_Init");
extern fn void init_play() @cname("P_Init");
extern fn void init_mixer(int sfx,int songs) @cname("S_Init");
extern fn void check_net() @cname("D_CheckNetGame");
extern fn void init_hud() @cname("HU_Init");
extern fn void init_bar() @cname("ST_Init");
extern fn void stats() @cname("StatDump");
extern fn void record_demo(char* name) @cname("G_RecordDemo");
extern fn void time_demo(char* name) @cname("G_TimeDemo");
extern fn char* saved(int index) @cname("P_SaveGameFile");
extern fn void load(char* name) @cname("G_LoadGame");
extern fn void new_game(int skill,int ep,int map) @cname("G_InitNew");

fn void launch()
{
    if (gamemode == 2 && find("map01") < 0) storedemo = 1;
    if (argument("-statdump",1))
    {
        at_exit(&stats,1);
        puts(text[19]);
    }
    int p = argument("-record",1);
    if (p)
    {
        record_demo(myargv[p+1]);
        autostart = 1;
    }
    if (argument("-playdemo",1))
    {
        singledemo = 1;
        play(&demo[0]);
    }
    else if (argument("-timedemo",1)) { time_demo(&demo[0]); }
    else
    {
        if (startloadgame >= 0) load(saved(startloadgame));
        if (gameaction != 3)
        {
            if (autostart || netgame) { new_game(startskill,startepisode,startmap); }
            else { start_title(); }
        }
    }
    game_loop();
}

fn void doom_main() @export("D_DoomMain")
{
    at_exit(&farewell,0);
    banner("Doom Generic 0.1");
    puts(text[4]);
    zone();
    nomonsters = option("-nomonsters");
    respawnparm = option("-respawn");
    fastparm = option("-fast");
    devparm = option("-devparm");
    dots(devparm);
    if (option("-deathmatch")) deathmatch = 1;
    if (option("-altdeath")) deathmatch = 2;
    if (devparm) puts(text[5]);
    bool cdrom = separator() == 92 && option("-cdrom");
    if (cdrom)
    {
        puts(text[6]);
        config("c:\\doomdata\\");
    }
    else { config(null); }
    turbo_scale();
    puts(text[7]);
    video();
    puts(text[8]);
    filenames("default.cfg","doomgenericdoom.cfg");
    bind_variables();
    load_config();
    at_exit(&save_config,0);
    load_files(cdrom);
    puts(text[11]);
    check_saver();
    timer();
    joystick();
    init_sound(1);
    init_music();
    connect();
    options();
    puts(text[12]);
    init_menu();
    print_text("%s",text[13]);
    init_render();
    puts(text[14]);
    init_play();
    puts(text[15]);
    init_mixer(sfxVolume*8,musicVolume*8);
    puts(text[16]);
    check_net();
    print_version();
    puts(text[17]);
    init_hud();
    puts(text[18]);
    init_bar();
    launch();
}
