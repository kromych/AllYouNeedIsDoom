// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
type kind = enum { NUMBER, STRING, KEY, REAL };
type setting = struct {
	name: [32]u8, field: kind, address: nullable *opaque,
};
let settings: [195]setting = [setting { ... }...];
let used = 0z;

let scan: [128]u8 = [
	0, 27, 49, 50, 51, 52, 53, 54,
	55, 56, 57, 48, 45, 61, 127, 9,
	113, 119, 101, 114, 116, 121, 117, 105,
	111, 112, 91, 93, 13, 0x9d, 97, 115,
	100, 102, 103, 104, 106, 107, 108, 59,
	39, 96, 0xb6, 92, 122, 120, 99, 118,
	98, 110, 109, 44, 46, 47, 0xb6, 42,
	0xb8, 32, 0xba, 0xbb, 0xbc, 0xbd, 0xbe, 0xbf,
	0xc0, 0xc1, 0xc2, 0xc3, 0xc4, 0xff, 0xc6, 0xc7,
	0xad, 0xc9, 45, 0xac, 53, 0xae, 43, 0xcf,
	0xaf, 0xd1, 0xd2, 0xd3, 0, 0, 0, 0xd7,
	0xd8, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0xd9, 0,
];

@symbol("strcmp") fn compare(a: text, b: text) int;
@symbol("atof") fn atof(s: text) f64;
@symbol("DoomScanInt") fn parse(s: text, format: text, out: *int) int;
@symbol("M_StringDuplicate") fn duplicate(s: text) text;
@symbol("I_Error") fn fail(msg: text, ...) never;
fn cstr(s: str) text = *(&s: *text);

// A setting can be known before the corresponding device is installed.
fn add(field: kind, names: str) void = {
	const p = cstr(names);
	let start = 0z;
	for (let i = 0z; i <= len(names); i += 1) {
		if (i < len(names) && p[i] != 32) continue;
		const v = &settings[used];
		v.field = field;
		for (let j = start; j < i; j += 1) v.name[j-start] = p[j];
		used += 1;
		start = i+1;
	};
};

fn init() void = {
	add(kind::NUMBER, "mouse_sensitivity sfx_volume music_volume show_talk voice_volume show_messages");
	add(kind::NUMBER, "use_mouse mouseb_fire mouseb_strafe mouseb_forward mouseb_jump use_joystick");
	add(kind::NUMBER, "joyb_fire joyb_strafe joyb_use joyb_speed joyb_jump screenblocks screensize detaillevel");
	add(kind::NUMBER, "snd_channels snd_musicdevice snd_sfxdevice snd_sbport snd_sbirq snd_sbdma snd_mport");
	add(kind::NUMBER, "usegamma messageson comport graphical_startup autoadjust_video_settings fullscreen");
	add(kind::NUMBER, "aspect_ratio_correct startup_delay screen_width screen_height screen_bpp grabmouse novert");
	add(kind::NUMBER, "mouse_threshold snd_samplerate snd_cachesize snd_maxslicetime_ms show_endoom png_screenshots");
	add(kind::NUMBER, "vanilla_savegame_limit vanilla_demo_limit vanilla_keyboard_mapping joystick_index");
	add(kind::NUMBER, "joystick_x_axis joystick_x_invert joystick_y_axis joystick_y_invert joystick_strafe_axis joystick_strafe_invert");
	add(kind::NUMBER, "joystick_physical_button0 joystick_physical_button1 joystick_physical_button2 joystick_physical_button3");
	add(kind::NUMBER, "joystick_physical_button4 joystick_physical_button5 joystick_physical_button6 joystick_physical_button7");
	add(kind::NUMBER, "joystick_physical_button8 joystick_physical_button9 joyb_strafeleft joyb_straferight joyb_menu_activate");
	add(kind::NUMBER, "joyb_prevweapon joyb_nextweapon mouseb_strafeleft mouseb_straferight mouseb_use mouseb_backward");
	add(kind::NUMBER, "mouseb_prevweapon mouseb_nextweapon dclick_use opl_io_port");
	add(kind::STRING, "savedir back_flat nickname chatmacro0 chatmacro1 chatmacro2 chatmacro3 chatmacro4");
	add(kind::STRING, "chatmacro5 chatmacro6 chatmacro7 chatmacro8 chatmacro9 snd_musiccmd video_driver window_position");
	add(kind::REAL, "mouse_acceleration");
	add(kind::KEY, "key_right key_left key_up key_down key_strafeleft key_straferight key_useHealth key_jump");
	add(kind::KEY, "key_flyup key_flydown key_flycenter key_lookup key_lookdown key_lookcenter key_invquery key_mission");
	add(kind::KEY, "key_invPop key_invKey key_invHome key_invEnd key_invleft key_invright key_invLeft key_invRight");
	add(kind::KEY, "key_useartifact key_invUse key_invDrop key_lookUp key_lookDown key_fire key_use key_strafe key_speed");
	add(kind::KEY, "key_pause key_menu_activate key_menu_up key_menu_down key_menu_left key_menu_right key_menu_back");
	add(kind::KEY, "key_menu_forward key_menu_confirm key_menu_abort key_menu_help key_menu_save key_menu_load");
	add(kind::KEY, "key_menu_volume key_menu_detail key_menu_qsave key_menu_endgame key_menu_messages key_menu_qload");
	add(kind::KEY, "key_menu_quit key_menu_gamma key_spy key_menu_incscreen key_menu_decscreen key_menu_screenshot");
	add(kind::KEY, "key_map_toggle key_map_north key_map_south key_map_east key_map_west key_map_zoomin key_map_zoomout");
	add(kind::KEY, "key_map_maxzoom key_map_follow key_map_grid key_map_mark key_map_clearmark");
	add(kind::KEY, "key_weapon1 key_weapon2 key_weapon3 key_weapon4 key_weapon5 key_weapon6 key_weapon7 key_weapon8");
	add(kind::KEY, "key_prevweapon key_nextweapon key_arti_all key_arti_health key_arti_poisonbag key_arti_blastradius");
	add(kind::KEY, "key_arti_teleport key_arti_teleportother key_arti_egg key_arti_invulnerability key_message_refresh");
	add(kind::KEY, "key_demo_quit key_multi_msg key_multi_msgplayer1 key_multi_msgplayer2 key_multi_msgplayer3");
	add(kind::KEY, "key_multi_msgplayer4 key_multi_msgplayer5 key_multi_msgplayer6 key_multi_msgplayer7 key_multi_msgplayer8");
};

fn lookup(name: text) *setting = {
	if (used == 0) init();
	for (let i = 0z; i < used; i += 1)
		if (compare(&settings[i].name, name) == 0) return &settings[i];
	fail(cstr("Unknown configuration variable: '%s'\0"), name);
};

export @symbol("M_BindVariable") fn bind(name: text, addr: *opaque) void = {
	const v = lookup(name);
	v.address = addr;
};

export @symbol("M_SetVariable") fn set(name: text, value: text) int = {
	const v = lookup(name);
	if (v.address == null) return 0;
	const p = v.address as *opaque;
	switch (v.field) {
	case kind::STRING => *(p: *text) = duplicate(value);
	case kind::REAL => *(p: *f32) = atof(value): f32;
	case =>
		let n = 0;
		if (value[0] == '0' && value[1] == 'x')
			parse(&value[2]: text, cstr("%x\0"), &n)
		else parse(value, cstr("%i\0"), &n);
		if (v.field == kind::KEY) n = if (n >= 0 && n < 128) scan[n]: int else 0;
		*(p: *int) = n;
	};
	return 1;
};

export @symbol("M_GetIntVariable") fn integer(name: text) int = {
	const v = lookup(name);
	if (v.field != kind::NUMBER || v.address == null) return 0;
	return *((v.address as *opaque): *int);
};

export @symbol("M_GetFloatVariable") fn real(name: text) f32 = {
	const v = lookup(name);
	if (v.field != kind::REAL || v.address == null) return 0.0;
	return *((v.address as *opaque): *f32);
};

export @symbol("M_GetStrVariable") fn string(name: text) nullable *[*]u8 = {
	const v = lookup(name);
	if (v.field != kind::STRING || v.address == null) return null;
	return *((v.address as *opaque): *nullable *[*]u8);
};

export let configdir: text = 0: uintptr: text;
let myargv: *[*]text;
let main_name: text = 0: uintptr: text;
let extra_name: text = 0: uintptr: text;
let main_file: text = 0: uintptr: text;
let extra_file: text = 0: uintptr: text;
@symbol("malloc") fn allocate(n: size) text;
@symbol("printf") fn print(msg: text, ...) int;
@symbol("M_MakeDirectory") fn mkdir(path: text) void;
@symbol("M_CheckParmWithArgs") fn option(key: text, count: int) int;
@symbol("DoomJoin") fn join(parts: *[*]text, count: size) text;
@symbol("DoomPathSeparator") fn separator() int;

export @symbol("M_SetConfigFilenames") fn filenames(main: text, extra: text) void = {
	main_name = main;
	extra_name = extra;
};

// The pinned build selects paths but disables config file I/O.
export @symbol("M_SaveDefaults") fn save() void = void;
export @symbol("M_SaveDefaultsAlternate") fn alternate(main: text, extra: text) void = {
	_ = main;
	_ = extra;
};
fn path(name: text) text = {
	const parts: [2]text = [configdir, name];
	return join(&parts, 2);
};

@symbol("DoomPreferencesPath") fn preferences() nullable *[*]u8;
export @symbol("M_LoadDefaults") fn load() void = {
	const settings = preferences();
	if (settings != null) {
		print(cstr("Preferences in %s\n\0"), settings as *[*]u8);
		return;
	};
	const main = option(cstr("-config\0"), 1);
	if (main > 0) {
		main_file = myargv[main+1];
		print(cstr("\tdefault file: %s\n\0"), main_file);
	} else main_file = path(main_name);
	print(cstr("saving config in %s\n\0"), main_file);
	const extra = option(cstr("-extraconfig\0"), 1);
	if (extra > 0) {
		extra_file = myargv[extra+1];
		print(cstr("        extra configuration file: %s\n\0"), extra_file);
	} else extra_file = path(extra_name);
};

export @symbol("M_SetConfigDir") fn directory(dir: nullable *[*]u8) void = {
	if (dir == null) {
		configdir = allocate(2);
		configdir[0] = '.';
		configdir[1] = 0;
	} else configdir = dir as *[*]u8;
	if (preferences() != null) return;
	if (configdir[0] != 0) print(cstr("Using %s for configuration and saves\n\0"), configdir);
	mkdir(configdir);
};

@symbol("DoomSaveDirectory") fn profile(iwad: text) nullable *[*]u8;
let vanilla_savegame_limit: int;
export @symbol("M_GetSaveGameDir") fn save_directory(iwad: text) text = {
	const desktop = profile(iwad);
	if (desktop != null) {
		vanilla_savegame_limit = option(cstr("-vanilla-save-limit\0"), 0);
		return desktop as *[*]u8;
	};
	if (configdir[0] == 0) return duplicate(configdir);
	const sep: [2]u8 = [separator(): u8, 0];
	const parts: [3]text = [configdir, &sep, cstr(".savegame/\0")];
	const dir = join(&parts, 3);
	mkdir(dir);
	print(cstr("Using %s for savegames\n\0"), dir);
	return dir;
};
