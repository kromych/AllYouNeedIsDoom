// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::modes;

const int DOOM = 0;
const int CHEX = 4;
const int HACX = 5;
const int HERETIC = 6;
const int HEXEN = 7;
const int STRIFE = 8;
const int SHAREWARE = 0;
const int REGISTERED = 1;
const int COMMERCIAL = 2;
const int RETAIL = 3;

fn int maps(int mission, int mode, int episode)
{
    if (episode < 1) return 0;
    if (mission == DOOM || mission == HERETIC)
    {
        switch (mode)
        {
            case SHAREWARE: return episode == 1 ? 9 : 0;
            case REGISTERED:
                if (episode <= 3) return 9;
                return mission == HERETIC && episode == 4 ? 1 : 0;
            case RETAIL:
                if (episode <= 4) return 9;
                if (mission == HERETIC && episode == 5) return 9;
                return mission == HERETIC && episode == 6 ? 3 : 0;
            default: return 0;
        }
    }
    if (episode != 1) return 0;
    if (mission == CHEX) return mode == SHAREWARE ? 5 : 0;
    if (mode != COMMERCIAL) return 0;
    if (mission >= 1 && mission <= HACX) return 32;
    if (mission == HEXEN) return 60;
    if (mission == STRIFE) return 34;
    return 0;
}

fn int valid_mode(int mission, int mode) @export("D_ValidGameMode") =>
    maps(mission, mode, 1) > 0 ? 1 : 0;

fn int valid_map(int mission, int mode, int episode, int map) @export("D_ValidEpisodeMap") =>
    map > 0 && map <= maps(mission, mode, episode) ? 1 : 0;

fn int episodes(int mission, int mode) @export("D_GetNumEpisodes")
{
    int count = 0;
    while (maps(mission, mode, count + 1)) count++;
    return count;
}

fn int valid_version(int mission, int version) @export("D_ValidGameVersion")
{
    switch (mission)
    {
        case DOOM..HACX: return version >= 4 && version <= 9 ? 1 : 0;
        case HERETIC: return version == 10 ? 1 : 0;
        case HEXEN: return version == 11 ? 1 : 0;
        case STRIFE: return version == 12 || version == 13 ? 1 : 0;
        default: return 0;
    }
}

fn int episodic(int mission) @export("D_IsEpisodeMap") =>
    mission == DOOM || mission == HERETIC || mission == CHEX ? 1 : 0;

fn char* name(int mission) @export("D_GameMissionString")
{
    // A static string pointer array miscompiles in badc 9364c1c5.
    // See tests/c3-string-array for the reduced case.
    switch (mission)
    {
        case DOOM: return "doom";
        case 1: return "doom2";
        case 2: return "tnt";
        case 3: return "plutonia";
        case CHEX: return "chex";
        case HACX: return "hacx";
        case HERETIC: return "heretic";
        case HEXEN: return "hexen";
        case STRIFE: return "strife";
        default: return "none";
    }
}

// Game identity before IWAD detection.
int gamemode @export("gamemode") = 4; // indetermined
int gamemission @export("gamemission") = DOOM;
int gameversion @export("gameversion") = 8; // exe_final2
char* gamedescription @export("gamedescription");
int modifiedgame @export("modifiedgame");
