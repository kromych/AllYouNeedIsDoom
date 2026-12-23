// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
fn cstr(s: str) text = *(&s: *text);
export type event = struct { kind: int, code: int, key: int, axes: [2]int };
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: nullable *opaque, life: int, stats: [54]int, message: uintptr,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
type lump = struct {
	name: [8]u8, file: uintptr, position: uint, length: uint, cache: uintptr, next: uintptr,
};
export let savegamedir: nullable *[*]u8 = null;
export let iwadfile: nullable *[*]u8 = null;
export let devparm = 0;
export let nomonsters = 0;
export let respawnparm = 0;
export let fastparm = 0;
export let startskill = 0;
export let startepisode = 0;
export let startmap = 0;
export let autostart = 0;
export let startloadgame = 0;
export let advancedemo = 0;
export let storedemo = 0;
export let bfgedition = 0;
export let main_loop_started = 0;
export let wadfile: [1024]u8 = [0...];
export let mapdir: [1024]u8 = [0...];
export let show_endoom = 1;
export let wipegamestate = 3;
export let demosequence = 0;
export let pagetic = 0;
export let pagename: nullable *[*]u8 = null;
export let title: [128]u8 = [0...];

let players: [4]player;
let gamestate: int;
let gameaction: int;
let gametic: int;
let gamemode: int;
let gameversion: int;
let gamemission: int;
let gamedescription: text;
let consoleplayer: int;
let displayplayer: int;
let paused: int;
let inhelpscreens: int;
let menuactive: int;
let automapactive: int;
let viewactive: int;
let nodrawers: int;
let setsizeneeded: int;
let viewheight: int;
let scaledviewwidth: int;
let viewwindowx: int;
let viewwindowy: int;
let testcontrols: int;
let testcontrols_mousespeed: int;
let screenvisible: int;
let screensaver_mode: int;
let drone: int;
let netgame: int;
let demorecording: int;
let demoplayback: int;
let usergame: int;
let deathmatch: int;
let timelimit: int;
let singledemo: int;
let modifiedgame: int;
let forwardmove: [2]int;
let sidemove: [2]int;
let key_multi_msgplayer: [8]int;
let mouseSensitivity: int;
let sfxVolume: int;
let musicVolume: int;
let showMessages: int;
let screenblocks: int;
let detailLevel: int;
let snd_channels: int;
let vanilla_savegame_limit: int;
let vanilla_demo_limit: int;
let chat_macros: [10]text;
let myargc: int;
let myargv: *[*]text;
let configdir: text;
let numlumps: uint;
let lumpinfo: *[*]lump;
let DoomVersionKeys: [10]text;
let DoomVersionLabels: [10]text;
let DoomStartupText: [28]text;

@symbol("D_PopEvent") fn pop() nullable *event;
@symbol("M_Responder") fn menu_event(e: *event) int;
@symbol("G_Responder") fn game_event(e: *event) int;
@symbol("R_ExecuteSetViewSize") fn resize() void;
@symbol("wipe_StartScreen") fn start_wipe(x: int, y: int, w: int, h: int) int;
@symbol("wipe_EndScreen") fn end_wipe(x: int, y: int, w: int, h: int) int;
@symbol("wipe_ScreenWipe") fn melt(id: int, x: int, y: int, w: int, h: int, ticks: int) int;
@symbol("HU_Erase") fn erase() void;
@symbol("AM_Drawer") fn automap() void;
@symbol("ST_Drawer") fn bar(full: int, redraw: int) void;
@symbol("WI_Drawer") fn intermission() void;
@symbol("F_Drawer") fn finale() void;
@symbol("I_UpdateNoBlit") fn update() void;
@symbol("R_RenderPlayerView") fn render(p: *player) void;
@symbol("HU_Drawer") fn hud() void;
@symbol("I_SetPalette") fn palette(p: *opaque) void;
@symbol("R_FillBackScreen") fn backdrop() void;
@symbol("R_DrawViewBorder") fn border() void;
@symbol("V_DrawMouseSpeedBox") fn speed(n: int) void;
@symbol("V_DrawPatchDirect") fn direct(x: int, y: int, p: *opaque) void;
@symbol("V_DrawPatch") fn draw(x: int, y: int, p: *opaque) void;
@symbol("M_Drawer") fn menu() void;
@symbol("NetUpdate") fn net_update() void;
@symbol("I_FinishUpdate") fn present() void;
@symbol("I_GetTime") fn time() int;
@symbol("I_Sleep") fn sleep(ms: int) void;
@symbol("W_CacheLumpName") fn cache(name: text, tag: int) *opaque;
@symbol("W_CheckNumForName") fn find(name: text) int;

export @symbol("D_ProcessEvents") fn process_events() void = {
	if (storedemo != 0) return;
	for (true) {
		const next = pop();
		if (next == null) return;
		const e = next: *event;
		if (menu_event(e) == 0) game_event(e);
	};
};

export @symbol("D_PageDrawer") fn page() void = {
	draw(0, 0, cache(pagename: text, 8));
};


let had_view = 0;
let had_menu = 0;
let had_help = 0;
let fullscreen = false;
let previous = -1;
let borders = 0;

let world_rows: int;
@symbol("DG_DropMouse") fn drop_mouse() void;
fn transition() void = {
	world_rows = 0;
	end_wipe(0, 0, 320, 200);
	let last = time()-1;
	for (true) {
		let delta = 0;
		for (delta <= 0) {
			delta = time()-last;
			sleep(1);
		};
		last += delta;
		const finished = melt(1, 0, 0, 320, 200, delta);
		update();
		menu();
		present();
		if (finished != 0) break;
	};
	drop_mouse();
};

export @symbol("D_Display") fn display() void = {
	world_rows = 0;
	if (nodrawers != 0) return;
	if (setsizeneeded != 0) {
		resize();
		previous = -1;
		borders = 3;
	};
	const wipe = gamestate != wipegamestate;
	if (wipe) start_wipe(0, 0, 320, 200);
	switch (gamestate) {
	case 0 =>
		if (gametic != 0) {
			erase();
			if (automapactive != 0) automap();
			const redraw = wipe || (viewheight != 200 && fullscreen)
				|| (had_help != 0 && inhelpscreens == 0);
			bar(flag(viewheight == 200), flag(redraw));
			fullscreen = viewheight == 200;
		};
	case 1 => intermission();
	case 2 => finale();
	case 3 => page();
	case => void;
	};
	update();
	if (gamestate == 0 && automapactive == 0 && gametic != 0)
		render(&players[displayplayer]);
	if (gamestate == 0 && gametic != 0) hud();
	if (gamestate != previous && gamestate != 0)
		palette(cache(cstr("PLAYPAL\0"), 8));
	if (gamestate == 0 && previous != 0) {
		had_view = 0;
		backdrop();
	};
	if (gamestate == 0 && automapactive == 0 && scaledviewwidth != 320) {
		if (menuactive != 0 || had_menu != 0 || had_view == 0) borders = 3;
		if (borders != 0) {
			border();
			borders -= 1;
		};
	};
	if (testcontrols != 0) speed(testcontrols_mousespeed);
	had_menu = menuactive;
	had_view = viewactive;
	had_help = inhelpscreens;
	previous = gamestate;
	wipegamestate = gamestate;
	if (paused != 0) {
		const y = if (automapactive != 0) 4 else viewwindowy+4;
		direct(viewwindowx+(scaledviewwidth-68)/2, y, cache(cstr("M_PAUSE\0"), 8));
	};
	menu();
	net_update();
	if (wipe) transition() else present();
};

@symbol("M_ApplyPlatformDefaults") fn defaults() void;
@symbol("I_BindVideoVariables") fn video_options() void;
@symbol("I_BindJoystickVariables") fn joystick_options() void;
@symbol("I_BindSoundVariables") fn sound_options() void;
@symbol("M_BindBaseControls") fn base_keys() void;
@symbol("M_BindWeaponControls") fn weapon_keys() void;
@symbol("M_BindMapControls") fn map_keys() void;
@symbol("M_BindMenuControls") fn menu_keys() void;
@symbol("M_BindChatControls") fn chat_keys(count: int) void;
@symbol("M_BindVariable") fn bind(name: text, p: *opaque) void;
@symbol("DoomFormatInt") fn format_int(buf: text, n: size, fmt: text, i: int) void;

export @symbol("D_BindVariables") fn bind_variables() void = {
	defaults();
	video_options();
	joystick_options();
	sound_options();
	base_keys();
	weapon_keys();
	map_keys();
	menu_keys();
	chat_keys(4);
	key_multi_msgplayer[0] = 'g': int;
	key_multi_msgplayer[1] = 'i': int;
	key_multi_msgplayer[2] = 'b': int;
	key_multi_msgplayer[3] = 'r': int;
	bind(cstr("mouse_sensitivity\0"), &mouseSensitivity);
	bind(cstr("sfx_volume\0"), &sfxVolume);
	bind(cstr("music_volume\0"), &musicVolume);
	bind(cstr("show_messages\0"), &showMessages);
	bind(cstr("screenblocks\0"), &screenblocks);
	bind(cstr("detaillevel\0"), &detailLevel);
	bind(cstr("snd_channels\0"), &snd_channels);
	bind(cstr("vanilla_savegame_limit\0"), &vanilla_savegame_limit);
	bind(cstr("vanilla_demo_limit\0"), &vanilla_demo_limit);
	bind(cstr("show_endoom\0"), &show_endoom);
	let key: [12]u8 = [0...];
	for (let i = 0; i < 10; i += 1) {
		format_int(&key, 12, cstr("chatmacro%i\0"), i);
		bind(&key, &chat_macros[i]);
	};
};

export @symbol("D_GrabMouseCallback") fn grab() int =
	flag(drone == 0 && menuactive == 0 && paused == 0 && gamestate == 0
		&& demoplayback == 0 && advancedemo == 0);

@symbol("I_StartFrame") fn start_frame() void;
@symbol("TryRunTics") fn run_tics() void;
@symbol("S_UpdateSounds") fn sounds(listener: nullable *opaque) void;
@symbol("G_BeginRecording") fn record() void;
@symbol("I_SetWindowTitle") fn window(name: text) void;
@symbol("I_GraphicsCheckCommandLine") fn video_args() void;
@symbol("I_SetGrabMouseCallback") fn set_grab(f: *fn() int) void;
@symbol("I_InitGraphics") fn graphics() void;
@symbol("I_EnableLoadingDisk") fn disk() void;
@symbol("V_RestoreBuffer") fn restore() void;
@symbol("D_StartGameLoop") fn start_loop() void;
@symbol("puts") fn puts(s: text) int;

export @symbol("doomgeneric_Tick") fn tick() void = {
	start_frame();
	run_tics();
	sounds(players[consoleplayer].body);
	if (screenvisible != 0) display();
};

export @symbol("D_DoomLoop") fn game_loop() void = {
	if (bfgedition != 0 && (demorecording != 0 || gameaction == 5 || netgame != 0))
		puts(DoomStartupText[0]);
	if (demorecording != 0) record();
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
	if (testcontrols != 0) wipegamestate = gamestate;
	tick();
};

fn flag(value: bool) int = if (value) 1 else 0;

@symbol("S_StartMusic") fn music(id: int) void;
@symbol("G_DeferedPlayDemo") fn play(name: text) void;
@symbol("strcasecmp") fn compare_ci(a: text, b: text) int;
@symbol("strncasecmp") fn prefix_ci(a: text, b: text, n: size) int;
@symbol("strcmp") fn compare(a: text, b: text) int;
@symbol("M_CheckParm") fn option(name: text) int;
@symbol("M_CheckParmWithArgs") fn argument(name: text, n: int) int;
@symbol("I_Error") fn fail(fmt: text, ...) never;
@symbol("DoomPrintText") fn print_text(fmt: text, s: text) void;
@symbol("DoomPrintPair") fn print_pair(fmt: text, a: text, b: text) void;

export @symbol("D_AdvanceDemo") fn advance() void = {
	advancedemo = 1;
};

export @symbol("D_PageTicker") fn page_tick() void = {
	pagetic -= 1;
	if (pagetic < 0) advance();
};

export @symbol("D_StartTitle") fn start_title() void = {
	gameaction = 0;
	demosequence = -1;
	advance();
};

fn show_title() void = {
	pagetic = if (gamemode == 2) 385 else 170;
	gamestate = 3;
	pagename = cstr("TITLEPIC\0");
	music(if (gamemode == 2) 66 else 29);
};

export @symbol("D_DoAdvanceDemo") fn next_demo() void = {
	players[consoleplayer].life = 0;
	advancedemo = 0;
	usergame = 0;
	paused = 0;
	gameaction = 0;
	const count = if (gameversion == 6 || gameversion == 7) 7 else 6;
	demosequence = (demosequence+1)%count;
	switch (demosequence) {
	case 0 => show_title();
	case 1 => play(cstr("demo1\0"));
	case 2 =>
		pagetic = 200;
		gamestate = 3;
		pagename = cstr("CREDIT\0");
	case 3 => play(cstr("demo2\0"));
	case 4 =>
		if (gamemode == 2) show_title() else {
			gamestate = 3;
			pagetic = 200;
			pagename = if (gamemode == 3) cstr("CREDIT\0") else cstr("HELP2\0");
		};
	case 5 => play(cstr("demo3\0"));
	case 6 => play(cstr("demo4\0"));
	case => void;
	};
	if (bfgedition != 0 && pagename != null && compare_ci(pagename: text, cstr("TITLEPIC\0")) == 0
		&& find(cstr("titlepic\0")) < 0) pagename = cstr("INTERPIC\0");
};


fn original() bool = gamemission == 0 || gamemission == 4;

export @symbol("D_IdentifyVersion") fn identify() void = {
	if (gamemission == 9) {
		for (let i = 0u; i < numlumps; i += 1) {
			const name = &lumpinfo[i].name;
			if (prefix_ci(name, cstr("MAP01\0"), 8) == 0) {
				gamemission = 1;
				break;
			};
			if (prefix_ci(name, cstr("E1M1\0"), 8) == 0) {
				gamemission = 0;
				break;
			};
		};
		if (gamemission == 9) fail(DoomStartupText[22]);
	};
	if (original()) {
		gamemode = if (find(cstr("E4M1\0")) > 0) 3
			else if (find(cstr("E3M1\0")) > 0) 1 else 0;
		return;
	};
	gamemode = 2;
	const i = argument(cstr("-pack\0"), 1);
	if (i == 0) return;
	const pack = myargv[i+1];
	const names: [3]str = ["doom2\0", "tnt\0", "plutonia\0"];
	for (let j = 0; j < 3; j += 1) {
		if (compare_ci(pack, cstr(names[j])) == 0) {
			gamemission = j+1;
			return;
		};
	};
	puts(DoomStartupText[23]);
	fail(DoomStartupText[25], pack);
};

export @symbol("D_SetGameDescription") fn describe() void = {
	const freedoom = find(cstr("FREEDOOM\0")) >= 0;
	gamedescription = cstr("Unknown\0");
	if (original()) {
		if (freedoom) gamedescription = cstr("Freedoom: Phase 1\0")
		else if (gamemode == 3) gamedescription = cstr("The Ultimate DOOM\0")
		else if (gamemode == 1) gamedescription = cstr("DOOM Registered\0")
		else if (gamemode == 0) gamedescription = cstr("DOOM Shareware\0");
	} else if (freedoom) {
		gamedescription = if (find(cstr("FREEDM\0")) >= 0)
			cstr("FreeDM\0") else cstr("Freedoom: Phase 2\0");
	} else switch (gamemission) {
	case 1, 5 => gamedescription = cstr("DOOM 2: Hell on Earth\0");
	case 2 => gamedescription = cstr("DOOM 2: TNT - Evilution\0");
	case 3 => gamedescription = cstr("DOOM 2: Plutonia Experiment\0");
	case => void;
	};
};

fn version() void = {
	const p = argument(cstr("-gameversion\0"), 1);
	if (p != 0) {
		const arg = myargv[p+1];
		let i = 1;
		for (i < 10 && compare(arg, DoomVersionKeys[i]) != 0) i += 1;
		if (i == 10) {
			puts(DoomStartupText[24]);
			for (let j = 1; j < 10; j += 1)
				print_pair(cstr("\t%s (%s)\n\0"), DoomVersionKeys[j], DoomVersionLabels[j]);
			fail(DoomStartupText[26], arg);
		};
		gameversion = i;
	} else if (gamemission == 4) gameversion = 9
	else if (gamemission == 5) gameversion = 5
	else if (gamemode == 3) gameversion = 6
	else if (gamemode == 2 && gamemission != 1) gameversion = 7
	else gameversion = 4;
	if (gameversion < 6 && gamemode == 3) gamemode = 1;
	if (gameversion < 7 && gamemode == 2 && (gamemission == 2 || gamemission == 3))
		gamemission = 1;
};

export @symbol("PrintGameVersion") fn print_version() void = {
	if (gameversion > 0 && gameversion < 10)
		print_text(DoomStartupText[27], DoomVersionLabels[gameversion]);
};

// No replacement strings in the pinned engine.
export @symbol("PrintDehackedBanners") fn banners() void = void;

@symbol("I_Endoom") fn endoom(p: *opaque) void;
@symbol("exit") fn exit(code: int) never;
@symbol("I_AtExit") fn at_exit(run: *fn() void, errors: int) void;
@symbol("I_PrintBanner") fn banner(msg: text) void;
@symbol("Z_Init") fn zone() void;
@symbol("I_DisplayFPSDots") fn dots(on: int) void;
@symbol("DoomPathSeparator") fn separator() int;
@symbol("M_SetConfigDir") fn config(path: nullable *[*]u8) void;
@symbol("DoomPrintInt") fn print_int(fmt: text, value: int) void;
@symbol("V_Init") fn video() void;
@symbol("M_SetConfigFilenames") fn filenames(a: text, b: text) void;
@symbol("M_LoadDefaults") fn load_config() void;
@symbol("M_SaveDefaults") fn save_config() void;
@symbol("D_FindIWAD") fn iwad(mask: int, mission: *int) nullable *[*]u8;
@symbol("W_AddFile") fn add_file(name: text) nullable *opaque;
@symbol("W_CheckCorrectIWAD") fn verify(mission: int) void;
@symbol("W_ParseCommandLine") fn parse_wads() int;
@symbol("M_StringEndsWith") fn ends(name: text, suffix: text) int;
@symbol("M_StringCopy") fn copy(dst: text, src: text, n: size) int;
@symbol("DoomFormatText") fn format(buf: text, n: size, fmt: text, arg: text) void;
@symbol("G_CheckDemoStatus") fn check_demo() int;
@symbol("W_GenerateHashTable") fn index_wad() void;
@symbol("M_GetSaveGameDir") fn saves(name: text) text;
@symbol("D_SaveGameIWADName") fn iwad_name(id: int) text;
@symbol("I_PrintDivider") fn divider() void;
@symbol("I_PrintStartupBanner") fn startup(msg: text) void;

fn farewell() void = {
	if (show_endoom == 0 || main_loop_started == 0 || screensaver_mode != 0
		|| option(cstr("-testcontrols\0")) > 0) return;
	endoom(cache(cstr("ENDOOM\0"), 1));
	exit(0);
};

fn finish_demo() void = { check_demo(); };

fn add(name: text) bool = {
	print_text(cstr(" adding %s\n\0"), name);
	return add_file(name) != null;
};

fn has_value(i: int) bool = {
	if (i >= myargc) return false;
	const s = myargv[i];
	return s[0] != '-' || (s[1] >= '0' && s[1] <= '9');
};

fn number(p: int, step: int, low: int, high: int) int = {
	if (p+step >= myargc) fail(cstr("Missing number for %s\0"), myargv[p]);
	const s = myargv[p+step];
	let n = 0;
	for (let j = 0; s[j] != 0; j += 1) {
		const digit = s[j]: int - 48;
		if (digit < 0 || digit > 9 || n*10 + digit > high)
			fail(cstr("Invalid number for %s\0"), myargv[p]);
		n = n*10 + digit;
	};
	if (s[0] == 0 || n < low) fail(cstr("Invalid number for %s\0"), myargv[p]);
	return n;
};

fn turbo_scale() void = {
	const p = option(cstr("-turbo\0"));
	if (p == 0) return;
	let scale = if (has_value(p+1)) number(p,1,0,1000000) else 200;
	if (scale < 10) scale = 10;
	if (scale > 400) scale = 400;
	print_int(cstr("turbo scale: %i%%\n\0"), scale);
	for (let i = 0; i < 2; i += 1) {
		forwardmove[i] = forwardmove[i]*scale/100;
		sidemove[i] = sidemove[i]*scale/100;
	};
};


let demo: [9]u8 = [0...];

fn load_demo() void = {
	let p = argument(cstr("-playdemo\0"), 1);
	if (p == 0) p = argument(cstr("-timedemo\0"), 1);
	if (p == 0) return;
	const name = myargv[p+1];
	let path: [256]u8 = [0...];
	if (ends(name, cstr(".lmp\0")) != 0) copy(&path, name, 256)
	else format(&path, 256, cstr("%s.lmp\0"), name);
	if (add(&path) && numlumps > 0) {
		const last = &lumpinfo[numlumps-1].name;
		for (let i = 0; i < 8; i += 1) demo[i] = (*last)[i];
		demo[8] = 0;
	} else copy(&demo, name, 9);
	print_text(cstr("Playing demo %s.\n\0"), &path);
};

fn check_modified() void = {
	if (gamemode == 0) fail(DoomStartupText[20]);
	if (gamemode != 1) return;
	const required: [23]str = [
		"e2m1\0", "e2m2\0", "e2m3\0", "e2m4\0", "e2m5\0", "e2m6\0", "e2m7\0", "e2m8\0", "e2m9\0",
		"e3m1\0", "e3m3\0", "e3m3\0", "e3m4\0", "e3m5\0", "e3m6\0", "e3m7\0", "e3m8\0", "e3m9\0",
		"dphoof\0", "bfgga0\0", "heada1\0", "cybra1\0", "spida1d1\0",
	];
	for (let i = 0; i < 23; i += 1)
		if (find(cstr(required[i])) < 0) fail(DoomStartupText[21]);
};

fn load_files(cdrom: bool) void = {
	iwadfile = iwad(63, &gamemission);
	if (iwadfile == null) fail(DoomStartupText[3]);
	modifiedgame = 0;
	puts(DoomStartupText[9]);
	add(iwadfile: text);
	verify(0);
	identify();
	version();
	if (find(cstr("dmenupic\0")) >= 0) {
		puts(DoomStartupText[10]);
		bfgedition = 1;
	};
	modifiedgame = parse_wads();
	load_demo();
	at_exit(&finish_demo, 1);
	index_wad();
	describe();
	savegamedir = if (cdrom) configdir else saves(iwad_name(gamemission));
	if (modifiedgame != 0) check_modified();
	if (find(cstr("SS_START\0")) >= 0) {
		divider();
		puts(DoomStartupText[1]);
	};
	startup(gamedescription);
	if (find(cstr("FREEDOOM\0")) >= 0 && find(cstr("FREEDM\0")) < 0) {
		puts(DoomStartupText[2]);
		divider();
	};
};


fn options() void = {
	startskill = 2;
	startepisode = 1;
	startmap = 1;
	autostart = 0;
	let p = option(cstr("-skill\0"));
	if (p != 0) {
		startskill = number(p,1,1,5)-1;
		autostart = 1;
	};
	const episodes = if (gamemode == 0 || gamemode == 2) 1 else if (gameversion < 6) 3 else 9;
	p = option(cstr("-episode\0"));
	if (p != 0) {
		startepisode = number(p,1,1,episodes);
		autostart = 1;
	};
	p = option(cstr("-timer\0"));
	timelimit = if (p > 0) number(p,1,0,1000000) else 0;
	if (option(cstr("-avg\0")) != 0) timelimit = 20;
	p = option(cstr("-warp\0"));
	if (p != 0) {
		if (gamemode == 2) startmap = number(p,1,1,32) else {
			startepisode = number(p,1,1,episodes);
			if (has_value(p+2)) startmap = number(p,2,1,9);
		};
		autostart = 1;
	};
	if (option(cstr("-testcontrols\0")) > 0) {
		startepisode = 1;
		startmap = 1;
		autostart = 1;
		testcontrols = 1;
	};
	p = option(cstr("-loadgame\0"));
	startloadgame = if (p != 0) number(p,1,0,5) else -1;
};

@symbol("I_CheckIsScreensaver") fn check_saver() void;
@symbol("I_InitTimer") fn timer() void;
@symbol("I_InitJoystick") fn joystick() void;
@symbol("I_InitSound") fn init_sound(use_prefix: int) void;
@symbol("I_InitMusic") fn init_music() void;
@symbol("D_ConnectNetGame") fn connect() void;
@symbol("M_Init") fn init_menu() void;
@symbol("R_Init") fn init_render() void;
@symbol("P_Init") fn init_play() void;
@symbol("S_Init") fn init_mixer(sfx: int, songs: int) void;
@symbol("D_CheckNetGame") fn check_net() void;
@symbol("HU_Init") fn init_hud() void;
@symbol("ST_Init") fn init_bar() void;
@symbol("StatDump") fn stats() void;
@symbol("G_RecordDemo") fn record_demo(name: text) void;
@symbol("G_TimeDemo") fn time_demo(name: text) void;
@symbol("P_SaveGameFile") fn saved(index: int) text;
@symbol("G_LoadGame") fn load(name: text) void;
@symbol("G_InitNew") fn new_game(skill: int, ep: int, map: int) void;

fn launch() void = {
	if (gamemode == 2 && find(cstr("map01\0")) < 0) storedemo = 1;
	if (argument(cstr("-statdump\0"), 1) != 0) {
		at_exit(&stats, 1);
		puts(DoomStartupText[19]);
	};
	const p = argument(cstr("-record\0"), 1);
	if (p != 0) {
		record_demo(myargv[p+1]);
		autostart = 1;
	};
	if (argument(cstr("-playdemo\0"), 1) != 0) {
		singledemo = 1;
		play(&demo);
	} else if (argument(cstr("-timedemo\0"), 1) != 0) {
		time_demo(&demo);
	} else {
		if (startloadgame >= 0) load(saved(startloadgame));
		if (gameaction != 3) {
			if (autostart != 0 || netgame != 0)
				new_game(startskill, startepisode, startmap)
			else start_title();
		};
	};
	game_loop();
};

export @symbol("D_DoomMain") fn doom_main() void = {
	at_exit(&farewell, 0);
	banner(cstr("Doom Generic 0.1\0"));
	puts(DoomStartupText[4]);
	zone();
	nomonsters = option(cstr("-nomonsters\0"));
	respawnparm = option(cstr("-respawn\0"));
	fastparm = option(cstr("-fast\0"));
	devparm = option(cstr("-devparm\0"));
	dots(devparm);
	if (option(cstr("-deathmatch\0")) != 0) deathmatch = 1;
	if (option(cstr("-altdeath\0")) != 0) deathmatch = 2;
	if (devparm != 0) puts(DoomStartupText[5]);
	const cdrom = separator() == 92 && option(cstr("-cdrom\0")) != 0;
	if (cdrom) {
		puts(DoomStartupText[6]);
		config(cstr("c:\\doomdata\\\0"));
	} else config(null);
	turbo_scale();
	puts(DoomStartupText[7]);
	video();
	puts(DoomStartupText[8]);
	filenames(cstr("default.cfg\0"), cstr("doomgenericdoom.cfg\0"));
	bind_variables();
	load_config();
	at_exit(&save_config, 0);
	load_files(cdrom);
	puts(DoomStartupText[11]);
	check_saver();
	timer();
	joystick();
	init_sound(1);
	init_music();
	connect();
	options();
	puts(DoomStartupText[12]);
	init_menu();
	print_text(cstr("%s\0"), DoomStartupText[13]);
	init_render();
	puts(DoomStartupText[14]);
	init_play();
	puts(DoomStartupText[15]);
	init_mixer(sfxVolume*8, musicVolume*8);
	puts(DoomStartupText[16]);
	check_net();
	print_version();
	puts(DoomStartupText[17]);
	init_hud();
	puts(DoomStartupText[18]);
	init_bar();
	launch();
};
