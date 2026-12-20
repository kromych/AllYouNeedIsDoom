// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
const up = 0xad;
const down = 0xaf;
const left = 0xac;
const right = 0xae;
const enter = 13;
const backspace = 127;
const page_up = 0xc9;
const page_down = 0xd1;
const insert = 0xd2;
const delete = 0xd3;
const home = 0xc7;
const end = 0xcf;

extern fn M_BindVariable(name: [*:0]const u8, key: *i32) void;

fn keys(comptime names: anytype) void {
    inline for (names) |name| M_BindVariable(name, &@field(@This(), name));
}

export var key_right: i32 = right;
export var key_left: i32 = left;
export var key_up: i32 = up;
export var key_down: i32 = down;
export var key_strafeleft: i32 = 0xa0;
export var key_straferight: i32 = 0xa1;
export var key_fire: i32 = 0xa3;
export var key_use: i32 = 0xa2;
export var key_strafe: i32 = 0xb8;
export var key_speed: i32 = 0xb6;
export var key_pause: i32 = 0xff;
export var key_message_refresh: i32 = enter;
export var dclick_use: i32 = 1;

export var mousebfire: i32 = 0;
export var mousebstrafe: i32 = 1;
export var mousebforward: i32 = 2;
export var mousebjump: i32 = -1;
export var mousebstrafeleft: i32 = -1;
export var mousebstraferight: i32 = -1;
export var mousebbackward: i32 = -1;
export var mousebuse: i32 = -1;
export var mousebprevweapon: i32 = -1;
export var mousebnextweapon: i32 = -1;

export var joybfire: i32 = 0;
export var joybstrafe: i32 = 1;
export var joybuse: i32 = 3;
export var joybspeed: i32 = 2;
export var joybstrafeleft: i32 = -1;
export var joybstraferight: i32 = -1;
export var joybjump: i32 = -1;
export var joybprevweapon: i32 = -1;
export var joybnextweapon: i32 = -1;
export var joybmenu: i32 = -1;

extern fn DoomDesktop() i32;
export fn M_ApplyPlatformDefaults() void {
    if (DoomDesktop() != 0) {
        mousebprevweapon = 3;
        mousebnextweapon = 4;
    }
}

export fn M_BindBaseControls() void {
    keys(.{ "key_right", "key_left", "key_up", "key_down", "key_strafeleft", "key_straferight" });
    keys(.{ "key_fire", "key_use", "key_strafe", "key_speed" });
    M_BindVariable("mouseb_fire", &mousebfire);
    M_BindVariable("mouseb_strafe", &mousebstrafe);
    M_BindVariable("mouseb_forward", &mousebforward);
    M_BindVariable("joyb_fire", &joybfire);
    M_BindVariable("joyb_strafe", &joybstrafe);
    M_BindVariable("joyb_use", &joybuse);
    M_BindVariable("joyb_speed", &joybspeed);
    M_BindVariable("joyb_menu_activate", &joybmenu);
    M_BindVariable("joyb_strafeleft", &joybstrafeleft);
    M_BindVariable("joyb_straferight", &joybstraferight);
    M_BindVariable("mouseb_strafeleft", &mousebstrafeleft);
    M_BindVariable("mouseb_straferight", &mousebstraferight);
    M_BindVariable("mouseb_use", &mousebuse);
    M_BindVariable("mouseb_backward", &mousebbackward);
    keys(.{ "dclick_use", "key_pause", "key_message_refresh" });
}

export var key_flyup: i32 = page_up;
export var key_flydown: i32 = insert;
export var key_flycenter: i32 = home;
export var key_lookup: i32 = page_down;
export var key_lookdown: i32 = delete;
export var key_lookcenter: i32 = end;
export var key_invleft: i32 = '[';
export var key_invright: i32 = ']';
export var key_useartifact: i32 = enter;

export fn M_BindHereticControls() void {
    keys(.{ "key_flyup", "key_flydown", "key_flycenter" });
    keys(.{ "key_lookup", "key_lookdown", "key_lookcenter" });
    keys(.{ "key_invleft", "key_invright", "key_useartifact" });
}

export var key_jump: i32 = '/';
export var key_arti_all: i32 = backspace;
export var key_arti_health: i32 = '\\';
export var key_arti_poisonbag: i32 = '0';
export var key_arti_blastradius: i32 = '9';
export var key_arti_teleport: i32 = '8';
export var key_arti_teleportother: i32 = '7';
export var key_arti_egg: i32 = '6';
export var key_arti_invulnerability: i32 = '5';

export fn M_BindHexenControls() void {
    M_BindVariable("key_jump", &key_jump);
    M_BindVariable("mouseb_jump", &mousebjump);
    M_BindVariable("joyb_jump", &joybjump);
    keys(.{ "key_arti_all", "key_arti_health", "key_arti_poisonbag", "key_arti_blastradius" });
    keys(.{ "key_arti_teleport", "key_arti_teleportother", "key_arti_egg", "key_arti_invulnerability" });
}

export var key_usehealth: i32 = 'h';
export var key_invquery: i32 = 'q';
export var key_mission: i32 = 'w';
export var key_invpop: i32 = 'z';
export var key_invkey: i32 = 'k';
export var key_invhome: i32 = home;
export var key_invend: i32 = end;
export var key_invuse: i32 = enter;
export var key_invdrop: i32 = backspace;

export fn M_BindStrifeControls() void {
    key_message_refresh = '/';
    key_jump = 'a';
    key_lookup = page_up;
    key_lookdown = page_down;
    key_invleft = insert;
    key_invright = delete;
    M_BindVariable("key_jump", &key_jump);
    M_BindVariable("key_lookUp", &key_lookup);
    M_BindVariable("key_lookDown", &key_lookdown);
    M_BindVariable("key_invLeft", &key_invleft);
    M_BindVariable("key_invRight", &key_invright);
    M_BindVariable("key_useHealth", &key_usehealth);
    keys(.{ "key_invquery", "key_mission" });
    M_BindVariable("key_invPop", &key_invpop);
    M_BindVariable("key_invKey", &key_invkey);
    M_BindVariable("key_invHome", &key_invhome);
    M_BindVariable("key_invEnd", &key_invend);
    M_BindVariable("key_invUse", &key_invuse);
    M_BindVariable("key_invDrop", &key_invdrop);
    M_BindVariable("mouseb_jump", &mousebjump);
    M_BindVariable("joyb_jump", &joybjump);
}

export var key_weapon1: i32 = '1';
export var key_weapon2: i32 = '2';
export var key_weapon3: i32 = '3';
export var key_weapon4: i32 = '4';
export var key_weapon5: i32 = '5';
export var key_weapon6: i32 = '6';
export var key_weapon7: i32 = '7';
export var key_weapon8: i32 = '8';
export var key_prevweapon: i32 = 0;
export var key_nextweapon: i32 = 0;

export fn M_BindWeaponControls() void {
    keys(.{ "key_weapon1", "key_weapon2", "key_weapon3", "key_weapon4" });
    keys(.{ "key_weapon5", "key_weapon6", "key_weapon7", "key_weapon8" });
    keys(.{ "key_prevweapon", "key_nextweapon" });
    M_BindVariable("joyb_prevweapon", &joybprevweapon);
    M_BindVariable("joyb_nextweapon", &joybnextweapon);
    M_BindVariable("mouseb_prevweapon", &mousebprevweapon);
    M_BindVariable("mouseb_nextweapon", &mousebnextweapon);
}

export var key_map_north: i32 = up;
export var key_map_south: i32 = down;
export var key_map_east: i32 = right;
export var key_map_west: i32 = left;
export var key_map_zoomin: i32 = '=';
export var key_map_zoomout: i32 = '-';
export var key_map_toggle: i32 = 9;
export var key_map_maxzoom: i32 = '0';
export var key_map_follow: i32 = 'f';
export var key_map_grid: i32 = 'g';
export var key_map_mark: i32 = 'm';
export var key_map_clearmark: i32 = 'c';

export fn M_BindMapControls() void {
    keys(.{ "key_map_north", "key_map_south", "key_map_east", "key_map_west" });
    keys(.{ "key_map_zoomin", "key_map_zoomout", "key_map_toggle", "key_map_maxzoom" });
    keys(.{ "key_map_follow", "key_map_grid", "key_map_mark", "key_map_clearmark" });
}

export var key_menu_activate: i32 = 27;
export var key_menu_up: i32 = up;
export var key_menu_down: i32 = down;
export var key_menu_left: i32 = left;
export var key_menu_right: i32 = right;
export var key_menu_back: i32 = backspace;
export var key_menu_forward: i32 = enter;
export var key_menu_confirm: i32 = 'y';
export var key_menu_abort: i32 = 'n';
export var key_menu_help: i32 = 0xbb;
export var key_menu_save: i32 = 0xbc;
export var key_menu_load: i32 = 0xbd;
export var key_menu_volume: i32 = 0xbe;
export var key_menu_detail: i32 = 0xbf;
export var key_menu_qsave: i32 = 0xc0;
export var key_menu_endgame: i32 = 0xc1;
export var key_menu_messages: i32 = 0xc2;
export var key_menu_qload: i32 = 0xc3;
export var key_menu_quit: i32 = 0xc4;
export var key_menu_gamma: i32 = 0xd7;
export var key_menu_incscreen: i32 = '=';
export var key_menu_decscreen: i32 = '-';
export var key_menu_screenshot: i32 = 0;
export var key_demo_quit: i32 = 'q';
export var key_spy: i32 = 0xd8;

export fn M_BindMenuControls() void {
    keys(.{ "key_menu_activate", "key_menu_up", "key_menu_down", "key_menu_left", "key_menu_right" });
    keys(.{ "key_menu_back", "key_menu_forward", "key_menu_confirm", "key_menu_abort" });
    keys(.{ "key_menu_help", "key_menu_save", "key_menu_load", "key_menu_volume", "key_menu_detail" });
    keys(.{ "key_menu_qsave", "key_menu_endgame", "key_menu_messages", "key_menu_qload" });
    keys(.{ "key_menu_quit", "key_menu_gamma", "key_menu_incscreen", "key_menu_decscreen" });
    keys(.{ "key_menu_screenshot", "key_demo_quit", "key_spy" });
}

export var key_multi_msg: i32 = 't';
export var key_multi_msgplayer: [8]i32 = @splat(0);

export fn M_BindChatControls(players: u32) void {
    M_BindVariable("key_multi_msg", &key_multi_msg);
    var name = "key_multi_msgplayer1".*;
    for (0..@min(players, key_multi_msgplayer.len)) |i| {
        name[19] = '1' + @as(u8, @intCast(i));
        M_BindVariable(&name, &key_multi_msgplayer[i]);
    }
}
