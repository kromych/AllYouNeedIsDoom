// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
module doom::controls;

const int UP = 0xad;
const int DOWN = 0xaf;
const int LEFT = 0xac;
const int RIGHT = 0xae;
const int ENTER = 13;
const int BACKSPACE = 127;
const int PAGE_UP = 0xc9;
const int PAGE_DOWN = 0xd1;
const int INSERT = 0xd2;
const int DELETE = 0xd3;
const int HOME = 0xc7;
const int END = 0xcf;

extern fn void bind(char* name, int* key) @cname("M_BindVariable");

int key_right @export = RIGHT;
int key_left @export = LEFT;
int key_up @export = UP;
int key_down @export = DOWN;
int key_strafeleft @export = 0xa0;
int key_straferight @export = 0xa1;
int key_fire @export = 0xa3;
int key_use @export = 0xa2;
int key_strafe @export = 0xb8;
int key_speed @export = 0xb6;
int key_pause @export = 0xff;
int key_message_refresh @export = ENTER;
int dclick_use @export = 1;

int mousebfire @export = 0;
int mousebstrafe @export = 1;
int mousebforward @export = 2;
int mousebjump @export = -1;
int mousebstrafeleft @export = -1;
int mousebstraferight @export = -1;
int mousebbackward @export = -1;
int mousebuse @export = -1;
int mousebprevweapon @export = -1;
int mousebnextweapon @export = -1;

int joybfire @export = 0;
int joybstrafe @export = 1;
int joybuse @export = 3;
int joybspeed @export = 2;
int joybstrafeleft @export = -1;
int joybstraferight @export = -1;
int joybjump @export = -1;
int joybprevweapon @export = -1;
int joybnextweapon @export = -1;
int joybmenu @export = -1;

extern fn int desktop() @cname("DoomDesktop");
fn void defaults() @export("M_ApplyPlatformDefaults")
{
    if (desktop())
    {
        mousebprevweapon = 3;
        mousebnextweapon = 4;
    }
}

fn void base() @export("M_BindBaseControls")
{
    bind("key_right", &key_right);
    bind("key_left", &key_left);
    bind("key_up", &key_up);
    bind("key_down", &key_down);
    bind("key_strafeleft", &key_strafeleft);
    bind("key_straferight", &key_straferight);
    bind("key_fire", &key_fire);
    bind("key_use", &key_use);
    bind("key_strafe", &key_strafe);
    bind("key_speed", &key_speed);
    bind("mouseb_fire", &mousebfire);
    bind("mouseb_strafe", &mousebstrafe);
    bind("mouseb_forward", &mousebforward);
    bind("joyb_fire", &joybfire);
    bind("joyb_strafe", &joybstrafe);
    bind("joyb_use", &joybuse);
    bind("joyb_speed", &joybspeed);
    bind("joyb_menu_activate", &joybmenu);
    bind("joyb_strafeleft", &joybstrafeleft);
    bind("joyb_straferight", &joybstraferight);
    bind("mouseb_strafeleft", &mousebstrafeleft);
    bind("mouseb_straferight", &mousebstraferight);
    bind("mouseb_use", &mousebuse);
    bind("mouseb_backward", &mousebbackward);
    bind("dclick_use", &dclick_use);
    bind("key_pause", &key_pause);
    bind("key_message_refresh", &key_message_refresh);
}

int key_flyup @export = PAGE_UP;
int key_flydown @export = INSERT;
int key_flycenter @export = HOME;
int key_lookup @export = PAGE_DOWN;
int key_lookdown @export = DELETE;
int key_lookcenter @export = END;
int key_invleft @export = '[';
int key_invright @export = ']';
int key_useartifact @export = ENTER;

fn void heretic() @export("M_BindHereticControls")
{
    bind("key_flyup", &key_flyup);
    bind("key_flydown", &key_flydown);
    bind("key_flycenter", &key_flycenter);
    bind("key_lookup", &key_lookup);
    bind("key_lookdown", &key_lookdown);
    bind("key_lookcenter", &key_lookcenter);
    bind("key_invleft", &key_invleft);
    bind("key_invright", &key_invright);
    bind("key_useartifact", &key_useartifact);
}

int key_jump @export = '/';
int key_arti_all @export = BACKSPACE;
int key_arti_health @export = 92;
int key_arti_poisonbag @export = '0';
int key_arti_blastradius @export = '9';
int key_arti_teleport @export = '8';
int key_arti_teleportother @export = '7';
int key_arti_egg @export = '6';
int key_arti_invulnerability @export = '5';

fn void hexen() @export("M_BindHexenControls")
{
    bind("key_jump", &key_jump);
    bind("mouseb_jump", &mousebjump);
    bind("joyb_jump", &joybjump);
    bind("key_arti_all", &key_arti_all);
    bind("key_arti_health", &key_arti_health);
    bind("key_arti_poisonbag", &key_arti_poisonbag);
    bind("key_arti_blastradius", &key_arti_blastradius);
    bind("key_arti_teleport", &key_arti_teleport);
    bind("key_arti_teleportother", &key_arti_teleportother);
    bind("key_arti_egg", &key_arti_egg);
    bind("key_arti_invulnerability", &key_arti_invulnerability);
}

int key_usehealth @export = 'h';
int key_invquery @export = 'q';
int key_mission @export = 'w';
int key_invpop @export = 'z';
int key_invkey @export = 'k';
int key_invhome @export = HOME;
int key_invend @export = END;
int key_invuse @export = ENTER;
int key_invdrop @export = BACKSPACE;

fn void strife() @export("M_BindStrifeControls")
{
    key_message_refresh = '/';
    key_jump = 'a';
    key_lookup = PAGE_UP;
    key_lookdown = PAGE_DOWN;
    key_invleft = INSERT;
    key_invright = DELETE;
    bind("key_jump", &key_jump);
    bind("key_lookUp", &key_lookup);
    bind("key_lookDown", &key_lookdown);
    bind("key_invLeft", &key_invleft);
    bind("key_invRight", &key_invright);
    bind("key_useHealth", &key_usehealth);
    bind("key_invquery", &key_invquery);
    bind("key_mission", &key_mission);
    bind("key_invPop", &key_invpop);
    bind("key_invKey", &key_invkey);
    bind("key_invHome", &key_invhome);
    bind("key_invEnd", &key_invend);
    bind("key_invUse", &key_invuse);
    bind("key_invDrop", &key_invdrop);
    bind("mouseb_jump", &mousebjump);
    bind("joyb_jump", &joybjump);
}

int key_weapon1 @export = '1';
int key_weapon2 @export = '2';
int key_weapon3 @export = '3';
int key_weapon4 @export = '4';
int key_weapon5 @export = '5';
int key_weapon6 @export = '6';
int key_weapon7 @export = '7';
int key_weapon8 @export = '8';
int key_prevweapon @export;
int key_nextweapon @export;

fn void weapons() @export("M_BindWeaponControls")
{
    bind("key_weapon1", &key_weapon1);
    bind("key_weapon2", &key_weapon2);
    bind("key_weapon3", &key_weapon3);
    bind("key_weapon4", &key_weapon4);
    bind("key_weapon5", &key_weapon5);
    bind("key_weapon6", &key_weapon6);
    bind("key_weapon7", &key_weapon7);
    bind("key_weapon8", &key_weapon8);
    bind("key_prevweapon", &key_prevweapon);
    bind("key_nextweapon", &key_nextweapon);
    bind("joyb_prevweapon", &joybprevweapon);
    bind("joyb_nextweapon", &joybnextweapon);
    bind("mouseb_prevweapon", &mousebprevweapon);
    bind("mouseb_nextweapon", &mousebnextweapon);
}

int key_map_north @export = UP;
int key_map_south @export = DOWN;
int key_map_east @export = RIGHT;
int key_map_west @export = LEFT;
int key_map_zoomin @export = '=';
int key_map_zoomout @export = '-';
int key_map_toggle @export = 9;
int key_map_maxzoom @export = '0';
int key_map_follow @export = 'f';
int key_map_grid @export = 'g';
int key_map_mark @export = 'm';
int key_map_clearmark @export = 'c';

fn void automap() @export("M_BindMapControls")
{
    bind("key_map_north", &key_map_north);
    bind("key_map_south", &key_map_south);
    bind("key_map_east", &key_map_east);
    bind("key_map_west", &key_map_west);
    bind("key_map_zoomin", &key_map_zoomin);
    bind("key_map_zoomout", &key_map_zoomout);
    bind("key_map_toggle", &key_map_toggle);
    bind("key_map_maxzoom", &key_map_maxzoom);
    bind("key_map_follow", &key_map_follow);
    bind("key_map_grid", &key_map_grid);
    bind("key_map_mark", &key_map_mark);
    bind("key_map_clearmark", &key_map_clearmark);
}

int key_menu_activate @export = 27;
int key_menu_up @export = UP;
int key_menu_down @export = DOWN;
int key_menu_left @export = LEFT;
int key_menu_right @export = RIGHT;
int key_menu_back @export = BACKSPACE;
int key_menu_forward @export = ENTER;
int key_menu_confirm @export = 'y';
int key_menu_abort @export = 'n';
int key_menu_help @export = 0xbb;
int key_menu_save @export = 0xbc;
int key_menu_load @export = 0xbd;
int key_menu_volume @export = 0xbe;
int key_menu_detail @export = 0xbf;
int key_menu_qsave @export = 0xc0;
int key_menu_endgame @export = 0xc1;
int key_menu_messages @export = 0xc2;
int key_menu_qload @export = 0xc3;
int key_menu_quit @export = 0xc4;
int key_menu_gamma @export = 0xd7;
int key_menu_incscreen @export = '=';
int key_menu_decscreen @export = '-';
int key_menu_screenshot @export;
int key_demo_quit @export = 'q';
int key_spy @export = 0xd8;

fn void menu() @export("M_BindMenuControls")
{
    bind("key_menu_activate", &key_menu_activate);
    bind("key_menu_up", &key_menu_up);
    bind("key_menu_down", &key_menu_down);
    bind("key_menu_left", &key_menu_left);
    bind("key_menu_right", &key_menu_right);
    bind("key_menu_back", &key_menu_back);
    bind("key_menu_forward", &key_menu_forward);
    bind("key_menu_confirm", &key_menu_confirm);
    bind("key_menu_abort", &key_menu_abort);
    bind("key_menu_help", &key_menu_help);
    bind("key_menu_save", &key_menu_save);
    bind("key_menu_load", &key_menu_load);
    bind("key_menu_volume", &key_menu_volume);
    bind("key_menu_detail", &key_menu_detail);
    bind("key_menu_qsave", &key_menu_qsave);
    bind("key_menu_endgame", &key_menu_endgame);
    bind("key_menu_messages", &key_menu_messages);
    bind("key_menu_qload", &key_menu_qload);
    bind("key_menu_quit", &key_menu_quit);
    bind("key_menu_gamma", &key_menu_gamma);
    bind("key_menu_incscreen", &key_menu_incscreen);
    bind("key_menu_decscreen", &key_menu_decscreen);
    bind("key_menu_screenshot", &key_menu_screenshot);
    bind("key_demo_quit", &key_demo_quit);
    bind("key_spy", &key_spy);
}

int key_multi_msg @export = 't';
int[8] key_multi_msgplayer @export;

fn void chat(uint players) @export("M_BindChatControls")
{
    bind("key_multi_msg", &key_multi_msg);
    char[21] name = "key_multi_msgplayer1";
    for (uint i = 0; i < players && i < 8; ++i)
    {
        name[19] = (char)('1' + i);
        bind(&name[0], &key_multi_msgplayer[i]);
    }
}
