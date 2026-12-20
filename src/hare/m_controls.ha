// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
def UP: int = 0xad;
def DOWN: int = 0xaf;
def LEFT: int = 0xac;
def RIGHT: int = 0xae;
def ENTER: int = 13;
def BACKSPACE: int = 127;
def PAGE_UP: int = 0xc9;
def PAGE_DOWN: int = 0xd1;
def INSERT: int = 0xd2;
def DELETE: int = 0xd3;
def HOME: int = 0xc7;
def END: int = 0xcf;

export let key_right: int = RIGHT;
export let key_left: int = LEFT;
export let key_up: int = UP;
export let key_down: int = DOWN;
export let key_strafeleft: int = 0xa0;
export let key_straferight: int = 0xa1;
export let key_fire: int = 0xa3;
export let key_use: int = 0xa2;
export let key_strafe: int = 0xb8;
export let key_speed: int = 0xb6;
export let key_pause: int = 0xff;
export let key_message_refresh: int = ENTER;
export let dclick_use: int = 1;

export let mousebfire: int = 0;
export let mousebstrafe: int = 1;
export let mousebforward: int = 2;
export let mousebjump: int = -1;
export let mousebstrafeleft: int = -1;
export let mousebstraferight: int = -1;
export let mousebbackward: int = -1;
export let mousebuse: int = -1;
export let mousebprevweapon: int = -1;
export let mousebnextweapon: int = -1;

export let joybfire: int = 0;
export let joybstrafe: int = 1;
export let joybuse: int = 3;
export let joybspeed: int = 2;
export let joybstrafeleft: int = -1;
export let joybstraferight: int = -1;
export let joybjump: int = -1;
export let joybprevweapon: int = -1;
export let joybnextweapon: int = -1;
export let joybmenu: int = -1;

@symbol("M_BindVariable") fn variable(name: *[*]u8, key: *int) void;
fn bind(name: str, key: *int) void = variable(*(&name: **[*]u8), key);

@symbol("DoomDesktop") fn desktop() int;
export @symbol("M_ApplyPlatformDefaults") fn defaults() void = {
	if (desktop() != 0) {
		mousebprevweapon = 3;
		mousebnextweapon = 4;
	};
};
export @symbol("M_BindBaseControls") fn base() void = {
	bind("key_right\0", &key_right);
	bind("key_left\0", &key_left);
	bind("key_up\0", &key_up);
	bind("key_down\0", &key_down);
	bind("key_strafeleft\0", &key_strafeleft);
	bind("key_straferight\0", &key_straferight);
	bind("key_fire\0", &key_fire);
	bind("key_use\0", &key_use);
	bind("key_strafe\0", &key_strafe);
	bind("key_speed\0", &key_speed);
	bind("mouseb_fire\0", &mousebfire);
	bind("mouseb_strafe\0", &mousebstrafe);
	bind("mouseb_forward\0", &mousebforward);
	bind("joyb_fire\0", &joybfire);
	bind("joyb_strafe\0", &joybstrafe);
	bind("joyb_use\0", &joybuse);
	bind("joyb_speed\0", &joybspeed);
	bind("joyb_menu_activate\0", &joybmenu);
	bind("joyb_strafeleft\0", &joybstrafeleft);
	bind("joyb_straferight\0", &joybstraferight);
	bind("mouseb_strafeleft\0", &mousebstrafeleft);
	bind("mouseb_straferight\0", &mousebstraferight);
	bind("mouseb_use\0", &mousebuse);
	bind("mouseb_backward\0", &mousebbackward);
	bind("dclick_use\0", &dclick_use);
	bind("key_pause\0", &key_pause);
	bind("key_message_refresh\0", &key_message_refresh);
};

export let key_flyup: int = PAGE_UP;
export let key_flydown: int = INSERT;
export let key_flycenter: int = HOME;
export let key_lookup: int = PAGE_DOWN;
export let key_lookdown: int = DELETE;
export let key_lookcenter: int = END;
export let key_invleft: int = '[';
export let key_invright: int = ']';
export let key_useartifact: int = ENTER;

export @symbol("M_BindHereticControls") fn heretic() void = {
	bind("key_flyup\0", &key_flyup);
	bind("key_flydown\0", &key_flydown);
	bind("key_flycenter\0", &key_flycenter);
	bind("key_lookup\0", &key_lookup);
	bind("key_lookdown\0", &key_lookdown);
	bind("key_lookcenter\0", &key_lookcenter);
	bind("key_invleft\0", &key_invleft);
	bind("key_invright\0", &key_invright);
	bind("key_useartifact\0", &key_useartifact);
};

export let key_jump: int = '/';
export let key_arti_all: int = BACKSPACE;
export let key_arti_health: int = 92;
export let key_arti_poisonbag: int = '0';
export let key_arti_blastradius: int = '9';
export let key_arti_teleport: int = '8';
export let key_arti_teleportother: int = '7';
export let key_arti_egg: int = '6';
export let key_arti_invulnerability: int = '5';

export @symbol("M_BindHexenControls") fn hexen() void = {
	bind("key_jump\0", &key_jump);
	bind("mouseb_jump\0", &mousebjump);
	bind("joyb_jump\0", &joybjump);
	bind("key_arti_all\0", &key_arti_all);
	bind("key_arti_health\0", &key_arti_health);
	bind("key_arti_poisonbag\0", &key_arti_poisonbag);
	bind("key_arti_blastradius\0", &key_arti_blastradius);
	bind("key_arti_teleport\0", &key_arti_teleport);
	bind("key_arti_teleportother\0", &key_arti_teleportother);
	bind("key_arti_egg\0", &key_arti_egg);
	bind("key_arti_invulnerability\0", &key_arti_invulnerability);
};

export let key_usehealth: int = 'h';
export let key_invquery: int = 'q';
export let key_mission: int = 'w';
export let key_invpop: int = 'z';
export let key_invkey: int = 'k';
export let key_invhome: int = HOME;
export let key_invend: int = END;
export let key_invuse: int = ENTER;
export let key_invdrop: int = BACKSPACE;

export @symbol("M_BindStrifeControls") fn strife() void = {
	key_message_refresh = '/';
	key_jump = 'a';
	key_lookup = PAGE_UP;
	key_lookdown = PAGE_DOWN;
	key_invleft = INSERT;
	key_invright = DELETE;
	bind("key_jump\0", &key_jump);
	bind("key_lookUp\0", &key_lookup);
	bind("key_lookDown\0", &key_lookdown);
	bind("key_invLeft\0", &key_invleft);
	bind("key_invRight\0", &key_invright);
	bind("key_useHealth\0", &key_usehealth);
	bind("key_invquery\0", &key_invquery);
	bind("key_mission\0", &key_mission);
	bind("key_invPop\0", &key_invpop);
	bind("key_invKey\0", &key_invkey);
	bind("key_invHome\0", &key_invhome);
	bind("key_invEnd\0", &key_invend);
	bind("key_invUse\0", &key_invuse);
	bind("key_invDrop\0", &key_invdrop);
	bind("mouseb_jump\0", &mousebjump);
	bind("joyb_jump\0", &joybjump);
};

export let key_weapon1: int = '1';
export let key_weapon2: int = '2';
export let key_weapon3: int = '3';
export let key_weapon4: int = '4';
export let key_weapon5: int = '5';
export let key_weapon6: int = '6';
export let key_weapon7: int = '7';
export let key_weapon8: int = '8';
export let key_prevweapon: int = 0;
export let key_nextweapon: int = 0;

export @symbol("M_BindWeaponControls") fn weapons() void = {
	bind("key_weapon1\0", &key_weapon1);
	bind("key_weapon2\0", &key_weapon2);
	bind("key_weapon3\0", &key_weapon3);
	bind("key_weapon4\0", &key_weapon4);
	bind("key_weapon5\0", &key_weapon5);
	bind("key_weapon6\0", &key_weapon6);
	bind("key_weapon7\0", &key_weapon7);
	bind("key_weapon8\0", &key_weapon8);
	bind("key_prevweapon\0", &key_prevweapon);
	bind("key_nextweapon\0", &key_nextweapon);
	bind("joyb_prevweapon\0", &joybprevweapon);
	bind("joyb_nextweapon\0", &joybnextweapon);
	bind("mouseb_prevweapon\0", &mousebprevweapon);
	bind("mouseb_nextweapon\0", &mousebnextweapon);
};

export let key_map_north: int = UP;
export let key_map_south: int = DOWN;
export let key_map_east: int = RIGHT;
export let key_map_west: int = LEFT;
export let key_map_zoomin: int = '=';
export let key_map_zoomout: int = '-';
export let key_map_toggle: int = 9;
export let key_map_maxzoom: int = '0';
export let key_map_follow: int = 'f';
export let key_map_grid: int = 'g';
export let key_map_mark: int = 'm';
export let key_map_clearmark: int = 'c';

export @symbol("M_BindMapControls") fn automap() void = {
	bind("key_map_north\0", &key_map_north);
	bind("key_map_south\0", &key_map_south);
	bind("key_map_east\0", &key_map_east);
	bind("key_map_west\0", &key_map_west);
	bind("key_map_zoomin\0", &key_map_zoomin);
	bind("key_map_zoomout\0", &key_map_zoomout);
	bind("key_map_toggle\0", &key_map_toggle);
	bind("key_map_maxzoom\0", &key_map_maxzoom);
	bind("key_map_follow\0", &key_map_follow);
	bind("key_map_grid\0", &key_map_grid);
	bind("key_map_mark\0", &key_map_mark);
	bind("key_map_clearmark\0", &key_map_clearmark);
};

export let key_menu_activate: int = 27;
export let key_menu_up: int = UP;
export let key_menu_down: int = DOWN;
export let key_menu_left: int = LEFT;
export let key_menu_right: int = RIGHT;
export let key_menu_back: int = BACKSPACE;
export let key_menu_forward: int = ENTER;
export let key_menu_confirm: int = 'y';
export let key_menu_abort: int = 'n';
export let key_menu_help: int = 0xbb;
export let key_menu_save: int = 0xbc;
export let key_menu_load: int = 0xbd;
export let key_menu_volume: int = 0xbe;
export let key_menu_detail: int = 0xbf;
export let key_menu_qsave: int = 0xc0;
export let key_menu_endgame: int = 0xc1;
export let key_menu_messages: int = 0xc2;
export let key_menu_qload: int = 0xc3;
export let key_menu_quit: int = 0xc4;
export let key_menu_gamma: int = 0xd7;
export let key_menu_incscreen: int = '=';
export let key_menu_decscreen: int = '-';
export let key_menu_screenshot: int = 0;
export let key_demo_quit: int = 'q';
export let key_spy: int = 0xd8;

export @symbol("M_BindMenuControls") fn menu() void = {
	bind("key_menu_activate\0", &key_menu_activate);
	bind("key_menu_up\0", &key_menu_up);
	bind("key_menu_down\0", &key_menu_down);
	bind("key_menu_left\0", &key_menu_left);
	bind("key_menu_right\0", &key_menu_right);
	bind("key_menu_back\0", &key_menu_back);
	bind("key_menu_forward\0", &key_menu_forward);
	bind("key_menu_confirm\0", &key_menu_confirm);
	bind("key_menu_abort\0", &key_menu_abort);
	bind("key_menu_help\0", &key_menu_help);
	bind("key_menu_save\0", &key_menu_save);
	bind("key_menu_load\0", &key_menu_load);
	bind("key_menu_volume\0", &key_menu_volume);
	bind("key_menu_detail\0", &key_menu_detail);
	bind("key_menu_qsave\0", &key_menu_qsave);
	bind("key_menu_endgame\0", &key_menu_endgame);
	bind("key_menu_messages\0", &key_menu_messages);
	bind("key_menu_qload\0", &key_menu_qload);
	bind("key_menu_quit\0", &key_menu_quit);
	bind("key_menu_gamma\0", &key_menu_gamma);
	bind("key_menu_incscreen\0", &key_menu_incscreen);
	bind("key_menu_decscreen\0", &key_menu_decscreen);
	bind("key_menu_screenshot\0", &key_menu_screenshot);
	bind("key_demo_quit\0", &key_demo_quit);
	bind("key_spy\0", &key_spy);
};

export let key_multi_msg: int = 't';
export let key_multi_msgplayer: [8]int = [0...];

export @symbol("M_BindChatControls") fn chat(players: uint) void = {
	bind("key_multi_msg\0", &key_multi_msg);
	const names: [8]str = [
		"key_multi_msgplayer1\0", "key_multi_msgplayer2\0",
		"key_multi_msgplayer3\0", "key_multi_msgplayer4\0",
		"key_multi_msgplayer5\0", "key_multi_msgplayer6\0",
		"key_multi_msgplayer7\0", "key_multi_msgplayer8\0",
	];
	for (let i = 0z; i < players: size && i < len(names); i += 1)
		bind(names[i], &key_multi_msgplayer[i]);
};
