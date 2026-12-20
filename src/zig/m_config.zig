// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*]const u8;
const Kind = enum { number, key, string, real };
const Setting = struct {
    name: [32]u8 = @splat(0),
    kind: Kind = .number,
    location: ?*anyopaque = null,
};

var settings: [195]Setting = @splat(.{});
var used: usize = 0;
const scan = [128]u8{
    0,    27,   '1',  '2',  '3',  '4',  '5',  '6',  '7',  '8',  '9',  '0',  '-',  '=',  127,  9,
    'q',  'w',  'e',  'r',  't',  'y',  'u',  'i',  'o',  'p',  '[',  ']',  13,   0x9d, 'a',  's',
    'd',  'f',  'g',  'h',  'j',  'k',  'l',  ';',  39,   96,   0xb6, 92,   'z',  'x',  'c',  'v',
    'b',  'n',  'm',  ',',  '.',  '/',  0xb6, '*',  0xb8, 32,   0xba, 0xbb, 0xbc, 0xbd, 0xbe, 0xbf,
    0xc0, 0xc1, 0xc2, 0xc3, 0xc4, 0xff, 0xc6, 0xc7, 0xad, 0xc9, '-',  0xac, '5',  0xae, '+',  0xcf,
    0xaf, 0xd1, 0xd2, 0xd3, 0,    0,    0,    0xd7, 0xd8, 0,    0,    0,    0,    0,    0,    0,
    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,
    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0,    0xd9, 0,
};

extern fn strcmp(a: Text, b: Text) i32;
extern fn atof(s: Text) f64;
extern fn DoomScanInt(s: Text, format: Text, n: *i32) i32;
extern fn M_StringDuplicate(s: Text) Text;
extern fn DoomErrorText(format: Text, value: Text) noreturn;

fn add(kind: Kind, names: []const u8) void {
    var start: usize = 0;
    for (0..names.len + 1) |i| {
        if (i < names.len and names[i] != ' ') continue;
        const item = &settings[used];
        @memcpy(item.name[0 .. i - start], names[start..i]);
        item.kind = kind;
        used += 1;
        start = i + 1;
    }
}

fn register() void {
    add(.number, "mouse_sensitivity sfx_volume music_volume show_talk voice_volume show_messages");
    add(.number, "use_mouse mouseb_fire mouseb_strafe mouseb_forward mouseb_jump use_joystick");
    add(.number, "joyb_fire joyb_strafe joyb_use joyb_speed joyb_jump screenblocks screensize detaillevel");
    add(.number, "snd_channels snd_musicdevice snd_sfxdevice snd_sbport snd_sbirq snd_sbdma snd_mport");
    add(.number, "usegamma messageson comport graphical_startup autoadjust_video_settings fullscreen");
    add(.number, "aspect_ratio_correct startup_delay screen_width screen_height screen_bpp grabmouse novert");
    add(.number, "mouse_threshold snd_samplerate snd_cachesize snd_maxslicetime_ms show_endoom png_screenshots");
    add(.number, "vanilla_savegame_limit vanilla_demo_limit vanilla_keyboard_mapping joystick_index");
    add(.number, "joystick_x_axis joystick_x_invert joystick_y_axis joystick_y_invert joystick_strafe_axis joystick_strafe_invert");
    add(.number, "joystick_physical_button0 joystick_physical_button1 joystick_physical_button2 joystick_physical_button3");
    add(.number, "joystick_physical_button4 joystick_physical_button5 joystick_physical_button6 joystick_physical_button7");
    add(.number, "joystick_physical_button8 joystick_physical_button9 joyb_strafeleft joyb_straferight joyb_menu_activate");
    add(.number, "joyb_prevweapon joyb_nextweapon mouseb_strafeleft mouseb_straferight mouseb_use mouseb_backward");
    add(.number, "mouseb_prevweapon mouseb_nextweapon dclick_use opl_io_port");
    add(.string, "savedir back_flat nickname chatmacro0 chatmacro1 chatmacro2 chatmacro3 chatmacro4");
    add(.string, "chatmacro5 chatmacro6 chatmacro7 chatmacro8 chatmacro9 snd_musiccmd video_driver window_position");
    add(.real, "mouse_acceleration");
    add(.key, "key_right key_left key_up key_down key_strafeleft key_straferight key_useHealth key_jump");
    add(.key, "key_flyup key_flydown key_flycenter key_lookup key_lookdown key_lookcenter key_invquery key_mission");
    add(.key, "key_invPop key_invKey key_invHome key_invEnd key_invleft key_invright key_invLeft key_invRight");
    add(.key, "key_useartifact key_invUse key_invDrop key_lookUp key_lookDown key_fire key_use key_strafe key_speed");
    add(.key, "key_pause key_menu_activate key_menu_up key_menu_down key_menu_left key_menu_right key_menu_back");
    add(.key, "key_menu_forward key_menu_confirm key_menu_abort key_menu_help key_menu_save key_menu_load");
    add(.key, "key_menu_volume key_menu_detail key_menu_qsave key_menu_endgame key_menu_messages key_menu_qload");
    add(.key, "key_menu_quit key_menu_gamma key_spy key_menu_incscreen key_menu_decscreen key_menu_screenshot");
    add(.key, "key_map_toggle key_map_north key_map_south key_map_east key_map_west key_map_zoomin key_map_zoomout");
    add(.key, "key_map_maxzoom key_map_follow key_map_grid key_map_mark key_map_clearmark");
    add(.key, "key_weapon1 key_weapon2 key_weapon3 key_weapon4 key_weapon5 key_weapon6 key_weapon7 key_weapon8");
    add(.key, "key_prevweapon key_nextweapon key_arti_all key_arti_health key_arti_poisonbag key_arti_blastradius");
    add(.key, "key_arti_teleport key_arti_teleportother key_arti_egg key_arti_invulnerability key_message_refresh");
    add(.key, "key_demo_quit key_multi_msg key_multi_msgplayer1 key_multi_msgplayer2 key_multi_msgplayer3");
    add(.key, "key_multi_msgplayer4 key_multi_msgplayer5 key_multi_msgplayer6 key_multi_msgplayer7 key_multi_msgplayer8");
}

fn lookup(name: Text) *Setting {
    if (used == 0) register();
    for (settings[0..used]) |*item| {
        if (strcmp(&item.name, name) == 0) return item;
    }
    DoomErrorText("Unknown configuration variable: '%s'", name);
}

export fn M_BindVariable(name: Text, location: *anyopaque) void {
    lookup(name).location = location;
}

export fn M_SetVariable(name: Text, value: Text) i32 {
    const item = lookup(name);
    const p = item.location orelse return 0;
    switch (item.kind) {
        .string => {
            const text: *Text = @ptrCast(@alignCast(p));
            text.* = M_StringDuplicate(value);
        },
        .real => {
            const number: *f32 = @ptrCast(@alignCast(p));
            number.* = @floatCast(atof(value));
        },
        .key, .number => {
            var n: i32 = 0;
            if (value[0] == '0' and value[1] == 'x') {
                _ = DoomScanInt(value + 2, "%x", &n);
            } else {
                _ = DoomScanInt(value, "%i", &n);
            }
            if (item.kind == .key) n = if (n >= 0 and n < scan.len) scan[@intCast(n)] else 0;
            const number: *i32 = @ptrCast(@alignCast(p));
            number.* = n;
        },
    }
    return 1;
}

export fn M_GetIntVariable(name: Text) i32 {
    const item = lookup(name);
    if (item.kind != .number) return 0;
    const p: *i32 = @ptrCast(@alignCast(item.location orelse return 0));
    return p.*;
}
export fn M_GetFloatVariable(name: Text) f32 {
    const item = lookup(name);
    if (item.kind != .real) return 0;
    const p: *f32 = @ptrCast(@alignCast(item.location orelse return 0));
    return p.*;
}
export fn M_GetStrVariable(name: Text) ?Text {
    const item = lookup(name);
    if (item.kind != .string) return null;
    const p: *?Text = @ptrCast(@alignCast(item.location orelse return null));
    return p.*;
}

extern var myargv: [*]Text;
extern fn printf(fmt: Text, ...) i32;
extern fn M_MakeDirectory(path: Text) void;
extern fn M_CheckParmWithArgs(name: Text, count: i32) i32;
extern fn DoomJoin(parts: [*]const Text, n: usize) [*]u8;
extern fn DoomPathSeparator() i32;
extern fn malloc(size: usize) [*]u8;

export var configdir: Text = undefined;
var main_name: Text = undefined;
var extra_name: Text = undefined;
var main_file: Text = undefined;
var extra_file: Text = undefined;

export fn M_SetConfigFilenames(main: Text, extra: Text) void {
    main_name = main;
    extra_name = extra;
}

// File I/O is disabled for this configuration of doomgeneric.
export fn M_SaveDefaults() void {}
export fn M_SaveDefaultsAlternate(_: Text, _: Text) void {}
fn path(name: Text) Text {
    const parts = [2]Text{ configdir, name };
    return DoomJoin(&parts, parts.len);
}
extern fn DoomPreferencesPath() ?Text;
export fn M_LoadDefaults() void {
    if (DoomPreferencesPath()) |profile_path| {
        _ = printf("Preferences in %s\n", profile_path);
        return;
    }
    const main = M_CheckParmWithArgs("-config", 1);
    if (main > 0) {
        main_file = myargv[@intCast(main + 1)];
        _ = printf("\tdefault file: %s\n", main_file);
    } else main_file = path(main_name);
    _ = printf("saving config in %s\n", main_file);
    const extra = M_CheckParmWithArgs("-extraconfig", 1);
    if (extra > 0) {
        extra_file = myargv[@intCast(extra + 1)];
        _ = printf("        extra configuration file: %s\n", extra_file);
    } else extra_file = path(extra_name);
}

export fn M_SetConfigDir(dir: ?Text) void {
    if (dir) |name| {
        configdir = name;
    } else {
        const buffer = malloc(2);
        buffer[0] = '.';
        buffer[1] = 0;
        configdir = buffer;
    }
    if (DoomPreferencesPath() != null) return;
    if (configdir[0] != 0) _ = printf("Using %s for configuration and saves\n", configdir);
    M_MakeDirectory(configdir);
}

extern fn DoomSaveDirectory(name: Text) ?Text;
extern var vanilla_savegame_limit: i32;

export fn M_GetSaveGameDir(iwad: Text) Text {
    if (DoomSaveDirectory(iwad)) |desktop| {
        vanilla_savegame_limit = M_CheckParmWithArgs("-vanilla-save-limit", 0);
        return desktop;
    }
    if (configdir[0] == 0) return M_StringDuplicate(configdir);
    const sep = [2]u8{ @intCast(DoomPathSeparator()), 0 };
    const parts = [3]Text{ configdir, &sep, ".savegame/" };
    const dir = DoomJoin(&parts, parts.len);
    M_MakeDirectory(dir);
    _ = printf("Using %s for savegames\n", dir);
    return dir;
}
