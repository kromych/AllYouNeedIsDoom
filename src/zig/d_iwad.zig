// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*]const u8;
const Game = extern struct {
    name: Text,
    mission: i32,
    mode: i32,
    title: Text,

    fn allowed(self: *const Game, mask: i32) bool {
        const bit = @as(i32, 1) << @as(u5, @intCast(self.mission));
        return mask & bit != 0;
    }
};

fn game(name: Text, mission: i32, mode: i32, title: Text) Game {
    return .{ .name = name, .mission = mission, .mode = mode, .title = title };
}

const catalog = [_]Game{
    game("doom2.wad", 1, 2, "Doom II"),
    game("plutonia.wad", 3, 2, "Final Doom: Plutonia Experiment"),
    game("tnt.wad", 2, 2, "Final Doom: TNT: Evilution"),
    game("doom.wad", 0, 3, "Doom"),
    game("doom1.wad", 0, 0, "Doom Shareware"),
    game("chex.wad", 4, 0, "Chex Quest"),
    game("hacx.wad", 5, 2, "Hacx"),
    game("freedm.wad", 1, 2, "FreeDM"),
    game("freedoom2.wad", 1, 2, "Freedoom: Phase 2"),
    game("freedoom1.wad", 0, 3, "Freedoom: Phase 1"),
    game("heretic.wad", 6, 3, "Heretic"),
    game("heretic1.wad", 6, 0, "Heretic Shareware"),
    game("hexen.wad", 7, 2, "Hexen"),
    game("strife1.wad", 8, 2, "Strife"),
};

extern var myargv: [*]Text;
extern fn M_CheckParmWithArgs(key: Text, n: i32) i32;
extern fn M_FileExists(name: Text) i32;
extern fn M_StringDuplicate(s: Text) [*]u8;
extern fn DoomPathSeparator() i32;
extern fn DoomJoin(parts: [*]const Text, n: usize) [*]u8;
extern fn strcasecmp(a: Text, b: Text) i32;
extern fn strrchr(s: Text, c: i32) ?Text;
extern fn malloc(bytes: usize) [*]?*const Game;
extern fn free(data: [*]u8) void;
extern fn DoomErrorText(format: [*:0]const u8, value: [*]const u8) noreturn;
extern fn puts(msg: Text) i32;
extern fn printf(msg: Text, ...) i32;

var game_dir: ?Text = null;
export fn D_SetGameDirectory(path: Text) void {
    game_dir = path;
}

extern fn DoomSearchPath(name: Text, dir: Text, paths: Text) ?Text;
fn beside(name: Text) ?Text {
    const dir = game_dir orelse return null;
    const parts = [_]Text{ dir, name };
    const path = DoomJoin(&parts, parts.len);
    if (M_FileExists(path) != 0) return path;
    free(path);
    return null;
}

export fn D_FindWADByName(name: Text) ?Text {
    if (name[0] == 0) return null;
    if (M_FileExists(name) != 0) return name;
    if (strrchr(name, '/') != null or strrchr(name, 92) != null or strrchr(name, ':') != null) return null;
    return beside(name) orelse DoomSearchPath(name, "DOOMWADDIR", "DOOMWADPATH");
}

export fn D_TryFindWADByName(name: Text) Text {
    return D_FindWADByName(name) orelse name;
}

fn identify(path: Text, mask: i32) i32 {
    const name = if (strrchr(path, DoomPathSeparator())) |last| last + 1 else path;
    for (&catalog) |*g| {
        if (g.allowed(mask) and strcasecmp(name, g.name) == 0) return g.mission;
    }
    return 9;
}

export fn D_FindIWAD(mask: i32, mission: *i32) ?Text {
    const pos = M_CheckParmWithArgs("-iwad", 1);
    if (pos == 0 and M_CheckParmWithArgs("-iwad", 0) != 0) DoomErrorText("%s requires a filename", "-iwad");
    if (pos != 0) {
        const name = myargv[@intCast(pos + 1)];
        const path = D_FindWADByName(name) orelse DoomErrorText("IWAD file '%s' not found!", name);
        mission.* = identify(path, mask);
        return path;
    }
    _ = puts("-iwad not specified, trying a few iwad names");
    for (&catalog) |*g| {
        if (!g.allowed(mask)) continue;
        _ = printf("Trying IWAD file:%s\n", g.name);
        if (M_FileExists(g.name) != 0) {
            mission.* = g.mission;
            return M_StringDuplicate(g.name);
        }
    }
    if (game_dir != null) {
        for (&catalog) |*g| {
            if (!g.allowed(mask)) continue;
            const path = beside(g.name) orelse continue;
            mission.* = g.mission;
            return path;
        }
    }
    return null;
}

export fn D_FindAllIWADs(mask: i32) [*]?*const Game {
    const list = malloc((catalog.len + 1) * @sizeOf(?*const Game));
    var count: usize = 0;
    for (&catalog) |*g| {
        if (g.allowed(mask) and M_FileExists(g.name) != 0) {
            list[count] = g;
            count += 1;
        }
    }
    list[count] = null;
    return list;
}

fn lookup(mission: i32, mode: ?i32) ?*const Game {
    for (&catalog) |*g| {
        if (g.mission == mission and (mode == null or mode.? == g.mode)) return g;
    }
    return null;
}

export fn D_SaveGameIWADName(mission: i32) Text {
    const g = lookup(mission, null) orelse return "unknown.wad";
    return g.name;
}

export fn D_SuggestIWADName(mission: i32, mode: i32) Text {
    const g = lookup(mission, mode) orelse return "unknown.wad";
    return g.name;
}

export fn D_SuggestGameName(mission: i32, mode: i32) Text {
    const g = lookup(mission, if (mode == 4) null else mode) orelse return "Unknown game?";
    return g.title;
}
