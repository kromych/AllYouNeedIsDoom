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

int key_right @export("key_right") = RIGHT;
int key_left @export("key_left") = LEFT;
int key_up @export("key_up") = UP;
int key_down @export("key_down") = DOWN;
int key_strafeleft @export("key_strafeleft") = 0xa0;
int key_straferight @export("key_straferight") = 0xa1;
int key_fire @export("key_fire") = 0xa3;
int key_use @export("key_use") = 0xa2;
int key_strafe @export("key_strafe") = 0xb8;
int key_speed @export("key_speed") = 0xb6;
int key_pause @export("key_pause") = 0xff;
int key_message_refresh @export("key_message_refresh") = ENTER;
int dclick_use @export("dclick_use") = 1;

int mousebfire @export("mousebfire") = 0;
int mousebstrafe @export("mousebstrafe") = 1;
int mousebforward @export("mousebforward") = 2;
int mousebjump @export("mousebjump") = -1;
int mousebstrafeleft @export("mousebstrafeleft") = -1;
int mousebstraferight @export("mousebstraferight") = -1;
int mousebbackward @export("mousebbackward") = -1;
int mousebuse @export("mousebuse") = -1;
int mousebprevweapon @export("mousebprevweapon") = -1;
int mousebnextweapon @export("mousebnextweapon") = -1;

int joybfire @export("joybfire") = 0;
int joybstrafe @export("joybstrafe") = 1;
int joybuse @export("joybuse") = 3;
int joybspeed @export("joybspeed") = 2;
int joybstrafeleft @export("joybstrafeleft") = -1;
int joybstraferight @export("joybstraferight") = -1;
int joybjump @export("joybjump") = -1;
int joybprevweapon @export("joybprevweapon") = -1;
int joybnextweapon @export("joybnextweapon") = -1;
int joybmenu @export("joybmenu") = -1;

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

int key_flyup @export("key_flyup") = PAGE_UP;
int key_flydown @export("key_flydown") = INSERT;
int key_flycenter @export("key_flycenter") = HOME;
int key_lookup @export("key_lookup") = PAGE_DOWN;
int key_lookdown @export("key_lookdown") = DELETE;
int key_lookcenter @export("key_lookcenter") = END;
int key_invleft @export("key_invleft") = '[';
int key_invright @export("key_invright") = ']';
int key_useartifact @export("key_useartifact") = ENTER;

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

int key_jump @export("key_jump") = '/';
int key_arti_all @export("key_arti_all") = BACKSPACE;
int key_arti_health @export("key_arti_health") = 92;
int key_arti_poisonbag @export("key_arti_poisonbag") = '0';
int key_arti_blastradius @export("key_arti_blastradius") = '9';
int key_arti_teleport @export("key_arti_teleport") = '8';
int key_arti_teleportother @export("key_arti_teleportother") = '7';
int key_arti_egg @export("key_arti_egg") = '6';
int key_arti_invulnerability @export("key_arti_invulnerability") = '5';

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

int key_usehealth @export("key_usehealth") = 'h';
int key_invquery @export("key_invquery") = 'q';
int key_mission @export("key_mission") = 'w';
int key_invpop @export("key_invpop") = 'z';
int key_invkey @export("key_invkey") = 'k';
int key_invhome @export("key_invhome") = HOME;
int key_invend @export("key_invend") = END;
int key_invuse @export("key_invuse") = ENTER;
int key_invdrop @export("key_invdrop") = BACKSPACE;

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

int key_weapon1 @export("key_weapon1") = '1';
int key_weapon2 @export("key_weapon2") = '2';
int key_weapon3 @export("key_weapon3") = '3';
int key_weapon4 @export("key_weapon4") = '4';
int key_weapon5 @export("key_weapon5") = '5';
int key_weapon6 @export("key_weapon6") = '6';
int key_weapon7 @export("key_weapon7") = '7';
int key_weapon8 @export("key_weapon8") = '8';
int key_prevweapon @export("key_prevweapon");
int key_nextweapon @export("key_nextweapon");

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

int key_map_north @export("key_map_north") = UP;
int key_map_south @export("key_map_south") = DOWN;
int key_map_east @export("key_map_east") = RIGHT;
int key_map_west @export("key_map_west") = LEFT;
int key_map_zoomin @export("key_map_zoomin") = '=';
int key_map_zoomout @export("key_map_zoomout") = '-';
int key_map_toggle @export("key_map_toggle") = 9;
int key_map_maxzoom @export("key_map_maxzoom") = '0';
int key_map_follow @export("key_map_follow") = 'f';
int key_map_grid @export("key_map_grid") = 'g';
int key_map_mark @export("key_map_mark") = 'm';
int key_map_clearmark @export("key_map_clearmark") = 'c';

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

int key_menu_activate @export("key_menu_activate") = 27;
int key_menu_up @export("key_menu_up") = UP;
int key_menu_down @export("key_menu_down") = DOWN;
int key_menu_left @export("key_menu_left") = LEFT;
int key_menu_right @export("key_menu_right") = RIGHT;
int key_menu_back @export("key_menu_back") = BACKSPACE;
int key_menu_forward @export("key_menu_forward") = ENTER;
int key_menu_confirm @export("key_menu_confirm") = 'y';
int key_menu_abort @export("key_menu_abort") = 'n';
int key_menu_help @export("key_menu_help") = 0xbb;
int key_menu_save @export("key_menu_save") = 0xbc;
int key_menu_load @export("key_menu_load") = 0xbd;
int key_menu_volume @export("key_menu_volume") = 0xbe;
int key_menu_detail @export("key_menu_detail") = 0xbf;
int key_menu_qsave @export("key_menu_qsave") = 0xc0;
int key_menu_endgame @export("key_menu_endgame") = 0xc1;
int key_menu_messages @export("key_menu_messages") = 0xc2;
int key_menu_qload @export("key_menu_qload") = 0xc3;
int key_menu_quit @export("key_menu_quit") = 0xc4;
int key_menu_gamma @export("key_menu_gamma") = 0xd7;
int key_menu_incscreen @export("key_menu_incscreen") = '=';
int key_menu_decscreen @export("key_menu_decscreen") = '-';
int key_menu_screenshot @export("key_menu_screenshot");
int key_demo_quit @export("key_demo_quit") = 'q';
int key_spy @export("key_spy") = 0xd8;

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

int key_multi_msg @export("key_multi_msg") = 't';
int[8] key_multi_msgplayer @export("key_multi_msgplayer");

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
