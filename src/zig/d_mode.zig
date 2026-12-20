// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const doom = 0;
const doom2 = 1;
const tnt = 2;
const plutonia = 3;
const chex = 4;
const hacx = 5;
const heretic = 6;
const hexen = 7;
const strife = 8;

const shareware = 0;
const registered = 1;
const commercial = 2;
const retail = 3;

fn maps(mission: c_int, mode: c_int, episode: c_int) c_int {
    if (episode < 1) return 0;
    if (mission == doom or mission == heretic) {
        return switch (mode) {
            shareware => if (episode == 1) 9 else 0,
            registered => if (episode <= 3) 9 else if (mission == heretic and episode == 4) 1 else 0,
            retail => if (episode <= 4) 9 else if (mission == heretic) switch (episode) {
                5 => 9,
                6 => 3,
                else => 0,
            } else 0,
            else => 0,
        };
    }
    if (episode != 1) return 0;
    if (mission == chex) return if (mode == shareware) 5 else 0;
    if (mode != commercial) return 0;
    return switch (mission) {
        doom2, tnt, plutonia, hacx => 32,
        hexen => 60,
        strife => 34,
        else => 0,
    };
}

export fn D_ValidGameMode(mission: c_int, mode: c_int) c_int {
    return @intFromBool(maps(mission, mode, 1) > 0);
}

export fn D_ValidEpisodeMap(mission: c_int, mode: c_int, episode: c_int, map: c_int) c_int {
    return @intFromBool(map > 0 and map <= maps(mission, mode, episode));
}

export fn D_GetNumEpisodes(mission: c_int, mode: c_int) c_int {
    var count: c_int = 0;
    while (maps(mission, mode, count + 1) != 0) count += 1;
    return count;
}

export fn D_ValidGameVersion(mission: c_int, version: c_int) c_int {
    return @intFromBool(switch (mission) {
        doom...hacx => version >= 4 and version <= 9,
        heretic => version == 10,
        hexen => version == 11,
        strife => version == 12 or version == 13,
        else => false,
    });
}

export fn D_IsEpisodeMap(mission: c_int) c_int {
    return @intFromBool(mission == doom or mission == heretic or mission == chex);
}

export fn D_GameMissionString(mission: c_int) [*:0]const u8 {
    const names = [_][*:0]const u8{
        "doom", "doom2", "tnt", "plutonia", "chex", "hacx", "heretic", "hexen", "strife",
    };
    if (mission < 0 or mission > strife) return "none";
    return names[@intCast(mission)];
}

// Game identity before IWAD detection.
export var gamemode: c_int = 4; // indetermined
export var gamemission: c_int = doom;
export var gameversion: c_int = 8; // exe_final2
export var gamedescription: ?[*:0]u8 = null;
export var modifiedgame: c_int = 0;
