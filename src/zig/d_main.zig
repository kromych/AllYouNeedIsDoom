// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*]const u8;
const Event = extern struct { kind: i32, code: i32, key: i32, x: i32, y: i32 };
const Bytes = [*]u8;
const Task = *const fn () callconv(.c) void;
extern fn I_AtExit(callback: Task, on_error: c_int) void;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn M_StringCopy(dst: Bytes, src: Text, n: usize) i32;
extern fn DoomFormatText(dst: Bytes, n: usize, fmt: Text, s: Text) void;
extern fn P_SaveGameFile(i: i32) Text;
extern fn I_GetTime() i32;
extern fn W_CacheLumpName(name: Text, tag: i32) Bytes;
extern fn W_CheckNumForName(s: Text) i32;
extern fn M_CheckParm(s: Text) i32;
extern fn M_CheckParmWithArgs(s: Text, n: i32) i32;
extern fn DoomErrorText(fmt: Text, s: Text) noreturn;
extern fn strcmp(a: Text, b: Text) i32;
extern fn G_LoadGame(path: Text) void;
extern var gamemode: i32;
extern var gamemission: i32;
extern var gameversion: i32;
extern var automapactive: i32;
extern var gametic: i32;
extern var mouseSensitivity: i32;
extern var setsizeneeded: i32;
extern var myargv: [*]Text;

const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: ?*anyopaque,
    life: i32,
    stats: [54]i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Lump = extern struct { name: [8]u8, file: usize, position: u32, length: u32, cache: usize, next: usize };
export var savegamedir: ?Text = null;
export var iwadfile: ?Text = null;
export var devparm: i32 = 0;
export var nomonsters: i32 = 0;
export var respawnparm: i32 = 0;
export var fastparm: i32 = 0;
export var startskill: i32 = 0;
export var startepisode: i32 = 0;
export var startmap: i32 = 0;
export var autostart: i32 = 0;
export var startloadgame: i32 = 0;
export var advancedemo: i32 = 0;
export var storedemo: i32 = 0;
export var bfgedition: i32 = 0;
export var main_loop_started: i32 = 0;
export var wadfile: [1024]u8 = @splat(0);
export var mapdir: [1024]u8 = @splat(0);
export var show_endoom: i32 = 1;
export var wipegamestate: i32 = 3;
export var demosequence: i32 = 0;
export var pagetic: i32 = 0;
export var pagename: ?Text = null;
export var title: [128]u8 = @splat(0);

extern var players: [4]Player;
extern var gamestate: i32;
extern var gameaction: i32;
extern var gamedescription: Text;
extern var consoleplayer: i32;
extern var displayplayer: i32;
extern var paused: i32;
extern var inhelpscreens: i32;
extern var menuactive: i32;
extern var viewactive: i32;
extern var nodrawers: i32;
extern var viewheight: i32;
extern var scaledviewwidth: i32;
extern var viewwindowx: i32;
extern var viewwindowy: i32;
extern var testcontrols: i32;
extern var testcontrols_mousespeed: i32;
extern var screenvisible: i32;
extern var screensaver_mode: i32;
extern var drone: i32;
extern var netgame: i32;
extern var demorecording: i32;
extern var demoplayback: i32;
extern var usergame: i32;
extern var deathmatch: i32;
extern var timelimit: i32;
extern var singledemo: i32;
extern var modifiedgame: i32;
extern var forwardmove: [2]i32;
extern var sidemove: [2]i32;
extern var key_multi_msgplayer: [8]i32;
extern var sfxVolume: i32;
extern var musicVolume: i32;
extern var showMessages: i32;
extern var screenblocks: i32;
extern var detailLevel: i32;
extern var snd_channels: i32;
extern var vanilla_savegame_limit: i32;
extern var vanilla_demo_limit: i32;
extern var chat_macros: [10]Text;
extern var myargc: i32;
extern var configdir: Text;
extern var numlumps: u32;
extern var lumpinfo: [*]Lump;
extern var DoomVersionKeys: [10]Text;
extern var DoomVersionLabels: [10]Text;
extern var DoomStartupText: [28]Text;

extern fn D_PopEvent() ?*Event;
extern fn M_Responder(e: *Event) i32;
extern fn G_Responder(e: *Event) i32;
extern fn R_ExecuteSetViewSize() void;
extern fn wipe_StartScreen(x: i32, y: i32, w: i32, h: i32) i32;
extern fn wipe_EndScreen(x: i32, y: i32, w: i32, h: i32) i32;
extern fn wipe_ScreenWipe(id: i32, x: i32, y: i32, w: i32, h: i32, ticks: i32) i32;
extern fn HU_Erase() void;
extern fn AM_Drawer() void;
extern fn ST_Drawer(full: i32, redraw: i32) void;
extern fn WI_Drawer() void;
extern fn F_Drawer() void;
extern fn I_UpdateNoBlit() void;
extern fn R_RenderPlayerView(p: *Player) void;
extern fn HU_Drawer() void;
extern fn I_SetPalette(p: Bytes) void;
extern fn R_FillBackScreen() void;
extern fn R_DrawViewBorder() void;
extern fn V_DrawMouseSpeedBox(n: i32) void;
extern fn V_DrawPatchDirect(x: i32, y: i32, p: Bytes) void;
extern fn V_DrawPatch(x: i32, y: i32, p: Bytes) void;
extern fn M_Drawer() void;
extern fn NetUpdate() void;
extern fn I_FinishUpdate() void;
extern fn I_Sleep(ms: i32) void;

export fn D_ProcessEvents() void {
    if (storedemo != 0) return;
    while (D_PopEvent()) |e| {
        if (M_Responder(e) == 0) _ = G_Responder(e);
    }
}
export fn D_PageDrawer() void {
    V_DrawPatch(0, 0, W_CacheLumpName(pagename.?, 8));
}

extern var world_rows: usize;
extern fn DG_DropMouse() void;
fn transition() void {
    world_rows = 0;
    _ = wipe_EndScreen(0, 0, 320, 200);
    var last = I_GetTime() -% 1;
    while (true) {
        var delta: i32 = 0;
        while (delta <= 0) {
            delta = I_GetTime() -% last;
            I_Sleep(1);
        }
        last +%= delta;
        const done = wipe_ScreenWipe(1, 0, 0, 320, 200, delta);
        I_UpdateNoBlit();
        M_Drawer();
        I_FinishUpdate();
        if (done != 0) break;
    }
    DG_DropMouse();
}
var had_view = false;
var had_menu = false;
var had_help = false;
var fullscreen = false;
var previous: i32 = -1;
var borders: u8 = 0;

export fn D_Display() void {
    world_rows = 0;
    if (nodrawers != 0) return;
    if (setsizeneeded != 0) {
        R_ExecuteSetViewSize();
        previous = -1;
        borders = 3;
    }
    const wipe = gamestate != wipegamestate;
    if (wipe) _ = wipe_StartScreen(0, 0, 320, 200);
    switch (gamestate) {
        0 => if (gametic != 0) {
            HU_Erase();
            if (automapactive != 0) AM_Drawer();
            const redraw = wipe or (viewheight != 200 and fullscreen) or (had_help and inhelpscreens == 0);
            ST_Drawer(@intFromBool(viewheight == 200), @intFromBool(redraw));
            fullscreen = viewheight == 200;
        },
        1 => WI_Drawer(),
        2 => F_Drawer(),
        3 => D_PageDrawer(),
        else => {},
    }
    I_UpdateNoBlit();
    if (gamestate == 0 and automapactive == 0 and gametic != 0) R_RenderPlayerView(&players[@intCast(displayplayer)]);
    if (gamestate == 0 and gametic != 0) HU_Drawer();
    if (gamestate != previous and gamestate != 0) I_SetPalette(W_CacheLumpName("PLAYPAL", 8));
    if (gamestate == 0 and previous != 0) {
        had_view = false;
        R_FillBackScreen();
    }
    if (gamestate == 0 and automapactive == 0 and scaledviewwidth != 320) {
        if (menuactive != 0 or had_menu or !had_view) borders = 3;
        if (borders != 0) {
            R_DrawViewBorder();
            borders -= 1;
        }
    }
    if (testcontrols != 0) V_DrawMouseSpeedBox(testcontrols_mousespeed);
    had_menu = menuactive != 0;
    had_view = viewactive != 0;
    had_help = inhelpscreens != 0;
    previous = gamestate;
    wipegamestate = gamestate;
    if (paused != 0) {
        const y = if (automapactive != 0) 4 else viewwindowy + 4;
        V_DrawPatchDirect(viewwindowx + @divTrunc(scaledviewwidth - 68, 2), y, W_CacheLumpName("M_PAUSE", 8));
    }
    M_Drawer();
    NetUpdate();
    if (wipe) transition() else I_FinishUpdate();
}

extern fn M_ApplyPlatformDefaults() void;
extern fn I_BindVideoVariables() void;
extern fn I_BindJoystickVariables() void;
extern fn I_BindSoundVariables() void;
extern fn M_BindBaseControls() void;
extern fn M_BindWeaponControls() void;
extern fn M_BindMapControls() void;
extern fn M_BindMenuControls() void;
extern fn M_BindChatControls(count: i32) void;
extern fn M_BindVariable(name: Text, p: *anyopaque) void;
extern fn DoomFormatInt(buf: Bytes, n: usize, fmt: Text, i: i32) void;

export fn D_BindVariables() void {
    M_ApplyPlatformDefaults();
    I_BindVideoVariables();
    I_BindJoystickVariables();
    I_BindSoundVariables();
    M_BindBaseControls();
    M_BindWeaponControls();
    M_BindMapControls();
    M_BindMenuControls();
    M_BindChatControls(4);
    key_multi_msgplayer[0] = 'g';
    key_multi_msgplayer[1] = 'i';
    key_multi_msgplayer[2] = 'b';
    key_multi_msgplayer[3] = 'r';
    M_BindVariable("mouse_sensitivity", &mouseSensitivity);
    M_BindVariable("sfx_volume", &sfxVolume);
    M_BindVariable("music_volume", &musicVolume);
    M_BindVariable("show_messages", &showMessages);
    M_BindVariable("screenblocks", &screenblocks);
    M_BindVariable("detaillevel", &detailLevel);
    M_BindVariable("snd_channels", &snd_channels);
    M_BindVariable("vanilla_savegame_limit", &vanilla_savegame_limit);
    M_BindVariable("vanilla_demo_limit", &vanilla_demo_limit);
    M_BindVariable("show_endoom", &show_endoom);
    var key: [12]u8 = undefined;
    for (0..10) |i| {
        DoomFormatInt(&key, key.len, "chatmacro%i", @intCast(i));
        M_BindVariable(&key, @ptrCast(&chat_macros[i]));
    }
}

export fn D_GrabMouseCallback() i32 {
    return @intFromBool(drone == 0 and menuactive == 0 and paused == 0 and gamestate == 0 and demoplayback == 0 and advancedemo == 0);
}

extern fn I_StartFrame() void;
extern fn TryRunTics() void;
extern fn S_UpdateSounds(listener: ?*anyopaque) void;
extern fn G_BeginRecording() void;
extern fn I_SetWindowTitle(name: Text) void;
extern fn I_GraphicsCheckCommandLine() void;
extern fn I_SetGrabMouseCallback(f: *const fn () callconv(.c) i32) void;
extern fn I_InitGraphics() void;
extern fn I_EnableLoadingDisk() void;
extern fn V_RestoreBuffer() void;
extern fn D_StartGameLoop() void;
extern fn puts(s: Text) i32;

export fn doomgeneric_Tick() void {
    I_StartFrame();
    TryRunTics();
    S_UpdateSounds(players[@intCast(consoleplayer)].body);
    if (screenvisible != 0) D_Display();
}
export fn D_DoomLoop() void {
    if (bfgedition != 0 and (demorecording != 0 or gameaction == 5 or netgame != 0)) _ = puts(DoomStartupText[0]);
    if (demorecording != 0) G_BeginRecording();
    main_loop_started = 1;
    TryRunTics();
    I_SetWindowTitle(gamedescription);
    I_GraphicsCheckCommandLine();
    I_SetGrabMouseCallback(&D_GrabMouseCallback);
    I_InitGraphics();
    I_EnableLoadingDisk();
    V_RestoreBuffer();
    R_ExecuteSetViewSize();
    D_StartGameLoop();
    if (testcontrols != 0) wipegamestate = gamestate;
    doomgeneric_Tick();
}

extern fn S_StartMusic(id: i32) void;
extern fn G_DeferedPlayDemo(name: Text) void;
extern fn strcasecmp(a: Text, b: Text) i32;
extern fn strncasecmp(a: Text, b: Text, n: usize) i32;
extern fn DoomPrintText(fmt: Text, s: Text) void;
extern fn DoomPrintPair(fmt: Text, a: Text, b: Text) void;

export fn D_AdvanceDemo() void {
    advancedemo = 1;
}
export fn D_PageTicker() void {
    pagetic -%= 1;
    if (pagetic < 0) D_AdvanceDemo();
}
export fn D_StartTitle() void {
    gameaction = 0;
    demosequence = -1;
    D_AdvanceDemo();
}
fn showTitle() void {
    pagetic = if (gamemode == 2) 385 else 170;
    gamestate = 3;
    pagename = "TITLEPIC";
    S_StartMusic(if (gamemode == 2) 66 else 29);
}
export fn D_DoAdvanceDemo() void {
    players[@intCast(consoleplayer)].life = 0;
    advancedemo = 0;
    usergame = 0;
    paused = 0;
    gameaction = 0;
    const count: i32 = if (gameversion == 6 or gameversion == 7) 7 else 6;
    demosequence = @rem(demosequence + 1, count);
    switch (demosequence) {
        0 => showTitle(),
        1 => G_DeferedPlayDemo("demo1"),
        2 => {
            pagetic = 200;
            gamestate = 3;
            pagename = "CREDIT";
        },
        3 => G_DeferedPlayDemo("demo2"),
        4 => if (gamemode == 2) showTitle() else {
            gamestate = 3;
            pagetic = 200;
            pagename = if (gamemode == 3) "CREDIT" else "HELP2";
        },
        5 => G_DeferedPlayDemo("demo3"),
        6 => G_DeferedPlayDemo("demo4"),
        else => {},
    }
    if (bfgedition != 0 and pagename != null and strcasecmp(pagename.?, "TITLEPIC") == 0 and W_CheckNumForName("titlepic") < 0) pagename = "INTERPIC";
}

fn original() bool {
    return gamemission == 0 or gamemission == 4;
}

export fn D_IdentifyVersion() void {
    if (gamemission == 9) {
        for (0..numlumps) |i| {
            const name = &lumpinfo[i].name;
            if (strncasecmp(name, "MAP01", 8) == 0) {
                gamemission = 1;
                break;
            }
            if (strncasecmp(name, "E1M1", 8) == 0) {
                gamemission = 0;
                break;
            }
        }
        if (gamemission == 9) I_Error(DoomStartupText[22]);
    }
    if (original()) {
        gamemode = if (W_CheckNumForName("E4M1") > 0) 3 else if (W_CheckNumForName("E3M1") > 0) 1 else 0;
        return;
    }
    gamemode = 2;
    const p = M_CheckParmWithArgs("-pack", 1);
    if (p == 0) return;
    const pack = myargv[@intCast(p + 1)];
    const names = [_]Text{ "doom2", "tnt", "plutonia" };
    for (0..3) |i| {
        if (strcasecmp(pack, names[i]) == 0) {
            gamemission = @intCast(i + 1);
            return;
        }
    }
    _ = puts(DoomStartupText[23]);
    DoomErrorText(DoomStartupText[25], pack);
}
export fn D_SetGameDescription() void {
    const freedoom = W_CheckNumForName("FREEDOOM") >= 0;
    if (original()) {
        gamedescription = if (freedoom) "Freedoom: Phase 1" else switch (gamemode) {
            3 => "The Ultimate DOOM",
            1 => "DOOM Registered",
            0 => "DOOM Shareware",
            else => "Unknown",
        };
    } else if (freedoom) {
        gamedescription = if (W_CheckNumForName("FREEDM") >= 0) "FreeDM" else "Freedoom: Phase 2";
    } else {
        gamedescription = switch (gamemission) {
            1, 5 => "DOOM 2: Hell on Earth",
            2 => "DOOM 2: TNT - Evilution",
            3 => "DOOM 2: Plutonia Experiment",
            else => "Unknown",
        };
    }
}
fn version() void {
    const p = M_CheckParmWithArgs("-gameversion", 1);
    if (p != 0) {
        const arg = myargv[@intCast(p + 1)];
        var i: usize = 1;
        while (i < 10 and strcmp(arg, DoomVersionKeys[i]) != 0) i += 1;
        if (i == 10) {
            _ = puts(DoomStartupText[24]);
            for (1..10) |j| DoomPrintPair("\t%s (%s)\n", DoomVersionKeys[j], DoomVersionLabels[j]);
            DoomErrorText(DoomStartupText[26], arg);
        }
        gameversion = @intCast(i);
    } else {
        gameversion = switch (gamemission) {
            4 => 9,
            5 => 5,
            else => if (gamemode == 3) 6 else if (gamemode == 2 and gamemission != 1) 7 else 4,
        };
    }
    if (gameversion < 6 and gamemode == 3) gamemode = 1;
    if (gameversion < 7 and gamemode == 2 and (gamemission == 2 or gamemission == 3)) gamemission = 1;
}
export fn PrintGameVersion() void {
    if (gameversion > 0 and gameversion < 10) DoomPrintText(DoomStartupText[27], DoomVersionLabels[@intCast(gameversion)]);
}
// DeHackEd replacements are disabled in the pinned build.
export fn PrintDehackedBanners() void {}

extern fn I_Endoom(p: Bytes) void;
extern fn exit(code: i32) noreturn;
extern fn I_PrintBanner(msg: Text) void;
extern fn Z_Init() void;
extern fn I_DisplayFPSDots(on: i32) void;
extern fn DoomPathSeparator() i32;
extern fn M_SetConfigDir(path: ?Text) void;
extern fn DoomPrintInt(fmt: Text, i: i32) void;
extern fn V_Init() void;
extern fn M_SetConfigFilenames(a: Text, b: Text) void;
extern fn M_LoadDefaults() void;
extern fn M_SaveDefaults() void;
extern fn D_FindIWAD(mask: i32, mission: *i32) ?Text;
extern fn W_AddFile(name: Text) ?*anyopaque;
extern fn W_CheckCorrectIWAD(mission: i32) void;
extern fn W_ParseCommandLine() i32;
extern fn M_StringEndsWith(name: Text, suffix: Text) i32;
extern fn G_CheckDemoStatus() i32;
extern fn W_GenerateHashTable() void;
extern fn M_GetSaveGameDir(name: Text) Text;
extern fn D_SaveGameIWADName(id: i32) Text;
extern fn I_PrintDivider() void;
extern fn I_PrintStartupBanner(name: Text) void;

fn farewell() callconv(.c) void {
    if (show_endoom == 0 or main_loop_started == 0 or screensaver_mode != 0 or M_CheckParm("-testcontrols") > 0) return;
    I_Endoom(W_CacheLumpName("ENDOOM", 1));
    exit(0);
}
fn finishDemo() callconv(.c) void {
    _ = G_CheckDemoStatus();
}
fn add(name: Text) bool {
    DoomPrintText(" adding %s\n", name);
    return W_AddFile(name) != null;
}
fn turboScale() void {
    const p = M_CheckParm("-turbo");
    if (p == 0) return;
    const n: i32 = if (hasValue(p + 1)) number(p, 1, 0, 1_000_000) else 200;
    const scale = @min(400, @max(10, n));
    DoomPrintInt("turbo scale: %i%%\n", scale);
    for (0..2) |i| {
        forwardmove[i] = @divTrunc(forwardmove[i] * scale, 100);
        sidemove[i] = @divTrunc(sidemove[i] * scale, 100);
    }
}

var demo: [9]u8 = @splat(0);

fn loadDemo() void {
    var p = M_CheckParmWithArgs("-playdemo", 1);
    if (p == 0) p = M_CheckParmWithArgs("-timedemo", 1);
    if (p == 0) return;
    const name = myargv[@intCast(p + 1)];
    var path: [256]u8 = undefined;
    if (M_StringEndsWith(name, ".lmp") != 0) {
        _ = M_StringCopy(&path, name, path.len);
    } else {
        DoomFormatText(&path, path.len, "%s.lmp", name);
    }
    if (add(&path) and numlumps > 0) {
        for (0..8) |i| demo[i] = lumpinfo[numlumps - 1].name[i];
        demo[8] = 0;
    } else {
        _ = M_StringCopy(&demo, name, demo.len);
    }
    DoomPrintText("Playing demo %s.\n", &path);
}
fn checkModified() void {
    if (gamemode == 0) I_Error(DoomStartupText[20]);
    if (gamemode != 1) return;
    const required = [_]Text{
        "e2m1",   "e2m2",   "e2m3",   "e2m4",   "e2m5",     "e2m6", "e2m7", "e2m8", "e2m9",
        "e3m1",   "e3m3",   "e3m3",   "e3m4",   "e3m5",     "e3m6", "e3m7", "e3m8", "e3m9",
        "dphoof", "bfgga0", "heada1", "cybra1", "spida1d1",
    };
    for (required) |name| {
        if (W_CheckNumForName(name) < 0) I_Error(DoomStartupText[21]);
    }
}
fn loadFiles(cdrom: bool) void {
    iwadfile = D_FindIWAD(63, &gamemission);
    if (iwadfile == null) I_Error(DoomStartupText[3]);
    modifiedgame = 0;
    _ = puts(DoomStartupText[9]);
    _ = add(iwadfile.?);
    W_CheckCorrectIWAD(0);
    D_IdentifyVersion();
    version();
    if (W_CheckNumForName("dmenupic") >= 0) {
        _ = puts(DoomStartupText[10]);
        bfgedition = 1;
    }
    modifiedgame = W_ParseCommandLine();
    loadDemo();
    I_AtExit(&finishDemo, 1);
    W_GenerateHashTable();
    D_SetGameDescription();
    savegamedir = if (cdrom) configdir else M_GetSaveGameDir(D_SaveGameIWADName(gamemission));
    if (modifiedgame != 0) checkModified();
    if (W_CheckNumForName("SS_START") >= 0) {
        I_PrintDivider();
        _ = puts(DoomStartupText[1]);
    }
    I_PrintStartupBanner(gamedescription);
    if (W_CheckNumForName("FREEDOOM") >= 0 and W_CheckNumForName("FREEDM") < 0) {
        _ = puts(DoomStartupText[2]);
        I_PrintDivider();
    }
}

fn hasValue(i: i32) bool {
    if (i >= myargc) return false;
    const s = myargv[@intCast(i)];
    return s[0] != '-' or (s[1] >= '0' and s[1] <= '9');
}

fn number(p: i32, offset: i32, low: i32, high: i32) i32 {
    const name = myargv[@intCast(p)];
    if (p + offset >= myargc) I_Error("Missing number for %s", name);
    const s = myargv[@intCast(p + offset)];
    var n: i32 = 0;
    var j: usize = 0;
    while (s[j] != 0) : (j += 1) {
        const digit = @as(i32, s[j]) - '0';
        if (digit < 0 or digit > 9 or n * 10 + digit > high) I_Error("Invalid number for %s", name);
        n = n * 10 + digit;
    }
    if (j == 0 or n < low) I_Error("Invalid number for %s", name);
    return n;
}

fn options() void {
    startskill = 2;
    startepisode = 1;
    startmap = 1;
    autostart = 0;
    var p = M_CheckParm("-skill");
    if (p != 0) {
        startskill = number(p, 1, 1, 5) - 1;
        autostart = 1;
    }
    const episodes: i32 = if (gamemode == 0 or gamemode == 2) 1 else if (gameversion < 6) 3 else 9;
    p = M_CheckParm("-episode");
    if (p != 0) {
        startepisode = number(p, 1, 1, episodes);
        autostart = 1;
    }
    p = M_CheckParm("-timer");
    timelimit = if (p != 0) number(p, 1, 0, 1_000_000) else 0;
    if (M_CheckParm("-avg") != 0) timelimit = 20;
    p = M_CheckParm("-warp");
    if (p != 0) {
        if (gamemode == 2) {
            startmap = number(p, 1, 1, 32);
        } else {
            startepisode = number(p, 1, 1, episodes);
            if (hasValue(p + 2)) startmap = number(p, 2, 1, 9);
        }
        autostart = 1;
    }
    if (M_CheckParm("-testcontrols") > 0) {
        startepisode = 1;
        startmap = 1;
        autostart = 1;
        testcontrols = 1;
    }
    p = M_CheckParm("-loadgame");
    startloadgame = if (p != 0) number(p, 1, 0, 5) else -1;
}

extern fn I_CheckIsScreensaver() void;
extern fn I_InitTimer() void;
extern fn I_InitJoystick() void;
extern fn I_InitSound(prefix: i32) void;
extern fn I_InitMusic() void;
extern fn D_ConnectNetGame() void;
extern fn M_Init() void;
extern fn R_Init() void;
extern fn P_Init() void;
extern fn S_Init(sfx: i32, music: i32) void;
extern fn D_CheckNetGame() void;
extern fn HU_Init() void;
extern fn ST_Init() void;
extern fn StatDump() void;
extern fn G_RecordDemo(name: Text) void;
extern fn G_TimeDemo(name: Text) void;
extern fn G_InitNew(skill: i32, ep: i32, map: i32) void;

fn launch() void {
    if (gamemode == 2 and W_CheckNumForName("map01") < 0) storedemo = 1;
    if (M_CheckParmWithArgs("-statdump", 1) != 0) {
        I_AtExit(&StatDump, 1);
        _ = puts(DoomStartupText[19]);
    }
    const p = M_CheckParmWithArgs("-record", 1);
    if (p != 0) {
        G_RecordDemo(myargv[@intCast(p + 1)]);
        autostart = 1;
    }
    if (M_CheckParmWithArgs("-playdemo", 1) != 0) {
        singledemo = 1;
        G_DeferedPlayDemo(&demo);
    } else if (M_CheckParmWithArgs("-timedemo", 1) != 0) {
        G_TimeDemo(&demo);
    } else {
        if (startloadgame >= 0) G_LoadGame(P_SaveGameFile(startloadgame));
        if (gameaction != 3) {
            if (autostart != 0 or netgame != 0) G_InitNew(startskill, startepisode, startmap) else D_StartTitle();
        }
    }
    D_DoomLoop();
}

export fn D_DoomMain() void {
    I_AtExit(&farewell, 0);
    I_PrintBanner("Doom Generic 0.1");
    _ = puts(DoomStartupText[4]);
    Z_Init();
    nomonsters = M_CheckParm("-nomonsters");
    respawnparm = M_CheckParm("-respawn");
    fastparm = M_CheckParm("-fast");
    devparm = M_CheckParm("-devparm");
    I_DisplayFPSDots(devparm);
    if (M_CheckParm("-deathmatch") != 0) deathmatch = 1;
    if (M_CheckParm("-altdeath") != 0) deathmatch = 2;
    if (devparm != 0) _ = puts(DoomStartupText[5]);
    const cdrom = DoomPathSeparator() == 92 and M_CheckParm("-cdrom") != 0;
    if (cdrom) {
        _ = puts(DoomStartupText[6]);
        M_SetConfigDir("c:\\doomdata\\");
    } else {
        M_SetConfigDir(null);
    }
    turboScale();
    _ = puts(DoomStartupText[7]);
    V_Init();
    _ = puts(DoomStartupText[8]);
    M_SetConfigFilenames("default.cfg", "doomgenericdoom.cfg");
    D_BindVariables();
    M_LoadDefaults();
    I_AtExit(&M_SaveDefaults, 0);
    loadFiles(cdrom);
    _ = puts(DoomStartupText[11]);
    I_CheckIsScreensaver();
    I_InitTimer();
    I_InitJoystick();
    I_InitSound(1);
    I_InitMusic();
    D_ConnectNetGame();
    options();
    _ = puts(DoomStartupText[12]);
    M_Init();
    DoomPrintText("%s", DoomStartupText[13]);
    R_Init();
    _ = puts(DoomStartupText[14]);
    P_Init();
    _ = puts(DoomStartupText[15]);
    S_Init(sfxVolume * 8, musicVolume * 8);
    _ = puts(DoomStartupText[16]);
    D_CheckNetGame();
    PrintGameVersion();
    _ = puts(DoomStartupText[17]);
    HU_Init();
    _ = puts(DoomStartupText[18]);
    ST_Init();
    launch();
}
