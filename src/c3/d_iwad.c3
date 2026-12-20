// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::catalog;

struct Game { char* name; int mission, mode; char* title; }
const int UNKNOWN = 9;
const int ANY_MODE = 4;
Game[14] catalog;

fn void add(int slot, char* name, int mission, int mode, char* title)
{
    catalog[slot] = { name, mission, mode, title };
}

fn void install() @init
{
    add(0, "doom2.wad", 1, 2, "Doom II");
    add(1, "plutonia.wad", 3, 2, "Final Doom: Plutonia Experiment");
    add(2, "tnt.wad", 2, 2, "Final Doom: TNT: Evilution");
    add(3, "doom.wad", 0, 3, "Doom");
    add(4, "doom1.wad", 0, 0, "Doom Shareware");
    add(5, "chex.wad", 4, 0, "Chex Quest");
    add(6, "hacx.wad", 5, 2, "Hacx");
    add(7, "freedm.wad", 1, 2, "FreeDM");
    add(8, "freedoom2.wad", 1, 2, "Freedoom: Phase 2");
    add(9, "freedoom1.wad", 0, 3, "Freedoom: Phase 1");
    add(10, "heretic.wad", 6, 3, "Heretic");
    add(11, "heretic1.wad", 6, 0, "Heretic Shareware");
    add(12, "hexen.wad", 7, 2, "Hexen");
    add(13, "strife1.wad", 8, 2, "Strife");
}

extern char** myargv;
extern fn int option(char* key, int n) @cname("M_CheckParmWithArgs");
extern fn int exists(char* name) @cname("M_FileExists");
extern fn char* duplicate(char* s) @cname("M_StringDuplicate");
extern fn int separator() @cname("DoomPathSeparator");
extern fn char* join(char** parts, usz count) @cname("DoomJoin");
extern fn int strcasecmp(char* a, char* b);
extern fn char* strrchr(char* s, int c);
extern fn void* malloc(usz bytes);
extern fn void free(void* data);
extern fn void report_text(char* format, char* value) @cname("DoomErrorText");
extern fn int puts(char* msg);
extern fn int printf(char* msg, ...);

fn bool Game.allowed(&self, int mask) => (mask & (1 << self.mission)) != 0;

char* game_dir;
fn void set_directory(char* path) @export("D_SetGameDirectory")
{
    game_dir = path;
}

extern fn char* search(char* name, char* dir, char* paths) @cname("DoomSearchPath");
fn char* beside(char* name)
{
    if (!game_dir) return null;
    char*[2] parts = { game_dir, name };
    char* path = join(&parts[0], 2);
    if (exists(path)) return path;
    free(path);
    return null;
}

fn char* find(char* name) @export("D_FindWADByName")
{
    if (!*name) return null;
    if (exists(name)) return name;
    if (strrchr(name, '/') || strrchr(name, 92) || strrchr(name, ':')) return null;
    char* path = beside(name);
    return path ? path : search(name, "DOOMWADDIR", "DOOMWADPATH");
}

fn char* try_find(char* name) @export("D_TryFindWADByName")
{
    char* path = find(name);
    return path ? path : name;
}

fn int identify(char* path, int mask)
{
    char* last = strrchr(path, separator());
    char* name = last ? last+1 : path;
    foreach (&game : catalog)
    {
        if (game.allowed(mask) && !strcasecmp(name, game.name)) return game.mission;
    }
    return UNKNOWN;
}

fn char* find_game(int mask, int* mission) @export("D_FindIWAD")
{
    int pos = option("-iwad", 1);
    if (!pos && option("-iwad", 0)) report_text("%s requires a filename", "-iwad");
    if (pos)
    {
        char* path = find(myargv[pos+1]);
        if (!path) report_text("IWAD file '%s' not found!", myargv[pos+1]);
        *mission = identify(path, mask);
        return path;
    }
    puts("-iwad not specified, trying a few iwad names");
    foreach (&game : catalog)
    {
        if (!game.allowed(mask)) continue;
        printf("Trying IWAD file:%s\n", game.name);
        if (exists(game.name))
        {
            *mission = game.mission;
            return duplicate(game.name);
        }
    }
    if (game_dir)
    {
        foreach (&game : catalog)
        {
            if (!game.allowed(mask)) continue;
            char* path = beside(game.name);
            if (!path) continue;
            *mission = game.mission;
            return path;
        }
    }
    return null;
}

fn Game** all(int mask) @export("D_FindAllIWADs")
{
    Game** list = malloc((catalog.len+1) * (Game*).sizeof);
    int count = 0;
    foreach (&game : catalog)
    {
        if (game.allowed(mask) && exists(game.name)) list[count++] = game;
    }
    list[count] = null;
    return list;
}

fn char* suggest(int mission, int mode, bool title)
{
    foreach (game : catalog)
    {
        if (game.mission == mission && (mode < 0 || game.mode == mode))
        {
            return title ? game.title : game.name;
        }
    }
    return title ? "Unknown game?" : "unknown.wad";
}

fn char* save_name(int mission) @export("D_SaveGameIWADName") => suggest(mission, -1, false);
fn char* filename(int mission, int mode) @export("D_SuggestIWADName") => suggest(mission, mode, false);
fn char* title(int mission, int mode) @export("D_SuggestGameName")
    => suggest(mission, mode == ANY_MODE ? -1 : mode, true);
