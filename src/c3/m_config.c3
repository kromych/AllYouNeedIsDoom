// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later
module doom::config;

enum Kind { NUMBER, TEXT, KEY, REAL }
struct Setting
{
    char[32] name;
    Kind kind;
    void* location;
}
Setting[195] settings;
int used;
char* configdir @export("configdir");
char* main_name;
char* extra_name;
char* main_file;
char* extra_file;

const char[128] SCAN = {
    0, 27, '1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=', 127, 9,
    'q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p', '[', ']', 13, 0x9d, 'a', 's',
    'd', 'f', 'g', 'h', 'j', 'k', 'l', ';', 39, 96, 0xb6, 92, 'z', 'x', 'c', 'v',
    'b', 'n', 'm', ',', '.', '/', 0xb6, '*', 0xb8, 32, 0xba, 0xbb, 0xbc, 0xbd, 0xbe, 0xbf,
    0xc0, 0xc1, 0xc2, 0xc3, 0xc4, 0xff, 0xc6, 0xc7, 0xad, 0xc9, '-', 0xac, '5', 0xae, '+', 0xcf,
    0xaf, 0xd1, 0xd2, 0xd3, 0, 0, 0, 0xd7, 0xd8, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xd9, 0
};

extern char** myargv;
extern fn int strcmp(char* a, char* b);
extern fn double atof(char* s);
extern fn int parse(char* s, char* format, int* result) @cname("DoomScanInt");
extern fn char* duplicate(char* s) @cname("M_StringDuplicate");
extern fn void fail(char* msg, char* text) @cname("DoomErrorText");
extern fn char* malloc(usz n);
extern fn int printf(char* msg, ...);
extern fn void mkdir(char* dir) @cname("M_MakeDirectory");
extern fn int option(char* key, int count) @cname("M_CheckParmWithArgs");
extern fn char* join(char** parts, usz count) @cname("DoomJoin");
extern fn int separator() @cname("DoomPathSeparator");

fn void add(Kind kind, char* names)
{
    while (*names)
    {
        Setting* item = &settings[used++];
        item.kind = kind;
        int i = 0;
        while (*names && *names != ' ') item.name[i++] = *names++;
        if (*names) ++names;
    }
}

fn void register_settings() @init
{
    add(NUMBER, "mouse_sensitivity sfx_volume music_volume show_talk voice_volume show_messages");
    add(NUMBER, "use_mouse mouseb_fire mouseb_strafe mouseb_forward mouseb_jump use_joystick");
    add(NUMBER, "joyb_fire joyb_strafe joyb_use joyb_speed joyb_jump screenblocks screensize detaillevel");
    add(NUMBER, "snd_channels snd_musicdevice snd_sfxdevice snd_sbport snd_sbirq snd_sbdma snd_mport");
    add(NUMBER, "usegamma messageson comport graphical_startup autoadjust_video_settings fullscreen");
    add(NUMBER, "aspect_ratio_correct startup_delay screen_width screen_height screen_bpp grabmouse novert");
    add(NUMBER, "mouse_threshold snd_samplerate snd_cachesize snd_maxslicetime_ms show_endoom png_screenshots");
    add(NUMBER, "vanilla_savegame_limit vanilla_demo_limit vanilla_keyboard_mapping joystick_index");
    add(NUMBER, "joystick_x_axis joystick_x_invert joystick_y_axis joystick_y_invert joystick_strafe_axis joystick_strafe_invert");
    add(NUMBER, "joystick_physical_button0 joystick_physical_button1 joystick_physical_button2 joystick_physical_button3");
    add(NUMBER, "joystick_physical_button4 joystick_physical_button5 joystick_physical_button6 joystick_physical_button7");
    add(NUMBER, "joystick_physical_button8 joystick_physical_button9 joyb_strafeleft joyb_straferight joyb_menu_activate");
    add(NUMBER, "joyb_prevweapon joyb_nextweapon mouseb_strafeleft mouseb_straferight mouseb_use mouseb_backward");
    add(NUMBER, "mouseb_prevweapon mouseb_nextweapon dclick_use opl_io_port");
    add(TEXT, "savedir back_flat nickname chatmacro0 chatmacro1 chatmacro2 chatmacro3 chatmacro4");
    add(TEXT, "chatmacro5 chatmacro6 chatmacro7 chatmacro8 chatmacro9 snd_musiccmd video_driver window_position");
    add(REAL, "mouse_acceleration");
    add(KEY, "key_right key_left key_up key_down key_strafeleft key_straferight key_useHealth key_jump");
    add(KEY, "key_flyup key_flydown key_flycenter key_lookup key_lookdown key_lookcenter key_invquery key_mission");
    add(KEY, "key_invPop key_invKey key_invHome key_invEnd key_invleft key_invright key_invLeft key_invRight");
    add(KEY, "key_useartifact key_invUse key_invDrop key_lookUp key_lookDown key_fire key_use key_strafe key_speed");
    add(KEY, "key_pause key_menu_activate key_menu_up key_menu_down key_menu_left key_menu_right key_menu_back");
    add(KEY, "key_menu_forward key_menu_confirm key_menu_abort key_menu_help key_menu_save key_menu_load");
    add(KEY, "key_menu_volume key_menu_detail key_menu_qsave key_menu_endgame key_menu_messages key_menu_qload");
    add(KEY, "key_menu_quit key_menu_gamma key_spy key_menu_incscreen key_menu_decscreen key_menu_screenshot");
    add(KEY, "key_map_toggle key_map_north key_map_south key_map_east key_map_west key_map_zoomin key_map_zoomout");
    add(KEY, "key_map_maxzoom key_map_follow key_map_grid key_map_mark key_map_clearmark");
    add(KEY, "key_weapon1 key_weapon2 key_weapon3 key_weapon4 key_weapon5 key_weapon6 key_weapon7 key_weapon8");
    add(KEY, "key_prevweapon key_nextweapon key_arti_all key_arti_health key_arti_poisonbag key_arti_blastradius");
    add(KEY, "key_arti_teleport key_arti_teleportother key_arti_egg key_arti_invulnerability key_message_refresh");
    add(KEY, "key_demo_quit key_multi_msg key_multi_msgplayer1 key_multi_msgplayer2 key_multi_msgplayer3");
    add(KEY, "key_multi_msgplayer4 key_multi_msgplayer5 key_multi_msgplayer6 key_multi_msgplayer7 key_multi_msgplayer8");
}

fn Setting* lookup(char* name)
{
    foreach (&v : settings)
    {
        if (!strcmp(&v.name[0], name)) return v;
    }
    fail("Unknown configuration variable: '%s'", name);
    return null;
}

fn void bind(char* name, void* location) @export("M_BindVariable")
{
    lookup(name).location = location;
}

fn int set(char* name, char* value) @export("M_SetVariable")
{
    Setting* v = lookup(name);
    if (!v.location) return 0;
    switch (v.kind)
    {
        case TEXT: *(char**)v.location = duplicate(value);
        case REAL: *(float*)v.location = (float)atof(value);
        case NUMBER:
        case KEY:
            int n = 0;
            if (value[0] == '0' && value[1] == 'x') { parse(value+2, "%x", &n); }
            else { parse(value, "%i", &n); }
            if (v.kind == KEY) n = n >= 0 && n < 128 ? (int)SCAN[n] : 0;
            *(int*)v.location = n;
    }
    return 1;
}

fn int integer(char* name) @export("M_GetIntVariable")
{
    Setting* v = lookup(name);
    return v.location && v.kind == NUMBER ? *(int*)v.location : 0;
}

fn float real(char* name) @export("M_GetFloatVariable")
{
    Setting* v = lookup(name);
    return v.location && v.kind == REAL ? *(float*)v.location : 0.0f;
}

fn char* string(char* name) @export("M_GetStrVariable")
{
    Setting* v = lookup(name);
    return v.location && v.kind == TEXT ? *(char**)v.location : null;
}

fn void filenames(char* main, char* extra) @export("M_SetConfigFilenames")
{
    main_name = main;
    extra_name = extra;
}

// The pinned build selects paths but disables config file I/O.
fn void save() @export("M_SaveDefaults") {}
fn void alternate(char* main, char* extra) @export("M_SaveDefaultsAlternate") {}

fn char* path(char* name)
{
    char*[2] parts = { configdir, name };
    return join(&parts[0], 2);
}

extern fn char* preferences() @cname("DoomPreferencesPath");
fn void load() @export("M_LoadDefaults")
{
    char* settings = preferences();
    if (settings)
    {
        printf("Preferences in %s\n", settings);
        return;
    }
    int pos = option("-config", 1);
    main_file = pos ? myargv[pos+1] : path(main_name);
    if (pos) printf("\tdefault file: %s\n", main_file);
    printf("saving config in %s\n", main_file);
    pos = option("-extraconfig", 1);
    extra_file = pos ? myargv[pos+1] : path(extra_name);
    if (pos) printf("        extra configuration file: %s\n", extra_file);
}

fn void directory(char* dir) @export("M_SetConfigDir")
{
    if (!dir)
    {
        dir = malloc(2);
        dir[0] = '.';
        dir[1] = 0;
    }
    configdir = dir;
    if (preferences()) return;
    if (*dir) printf("Using %s for configuration and saves\n", dir);
    mkdir(dir);
}

extern fn char* profile(char* name) @cname("DoomSaveDirectory");
extern int vanilla_savegame_limit;
fn char* save_directory(char* iwad) @export("M_GetSaveGameDir")
{
    char* desktop = profile(iwad);
    if (desktop)
    {
        vanilla_savegame_limit = option("-vanilla-save-limit", 0);
        return desktop;
    }
    if (!*configdir) return duplicate(configdir);
    char[2] sep = { (char)separator(), 0 };
    char*[3] parts = { configdir, &sep[0], ".savegame/" };
    char* dir = join(&parts[0], 3);
    mkdir(dir);
    printf("Using %s for savegames\n", dir);
    return dir;
}
