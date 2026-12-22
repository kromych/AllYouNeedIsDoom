// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Patch = extern struct {
    width: i16,
    height: i16,
    left: i16,
    top: i16,
};
const Text = [*]const u8;
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: ?*anyopaque,
    life: i32,
    command: [16]u8,
    view: [4]i32,
    health: i32,
    armor: i32,
    protection: i32,
    powers: [6]i32,
    keys: [6]i32,
    backpack: i32,
    frags: [4]i32,
    ready: i32,
    pending: i32,
    owned: [9]i32,
    ammo: [4]i32,
    limits: [4]i32,
    attack: i32,
    used: i32,
    cheats: i32,
    refire: i32,
    kills: i32,
    items: i32,
    secrets: i32,
    message: ?Text,
    damage: i32,
    bonus_count: i32,
    attacker: ?*anyopaque,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
extern var players: [4]Player;
extern var gamemode: i32;
extern var netgame: i32;
extern fn W_CacheLumpName(name: Text, tag: i32) *Patch;
extern fn V_DrawPatch(x: i32, y: i32, p: ?*Patch) void;
extern fn S_StartSound(origin: ?*anyopaque, id: i32) void;
extern var gameversion: i32;
extern var consoleplayer: i32;
extern var automapactive: i32;
const Event = extern struct { kind: i32, code: i32, key: i32, x: i32, y: i32 };
extern var gamemission: i32;
extern fn G_DeferedInitNew(skill: i32, ep: i32, map: i32) void;
extern var joybmenu: i32;
extern var key_menu_activate: i32;
extern var key_menu_up: i32;
extern var key_menu_down: i32;
extern var key_menu_left: i32;
extern var key_menu_right: i32;
extern var key_menu_back: i32;
extern var key_menu_forward: i32;
extern var key_menu_confirm: i32;
extern var key_menu_abort: i32;
extern var key_menu_help: i32;
extern var key_menu_save: i32;
extern var key_menu_load: i32;
extern var key_menu_volume: i32;
extern var key_menu_detail: i32;
extern var key_menu_qsave: i32;
extern var key_menu_endgame: i32;
extern var key_menu_messages: i32;
extern var key_menu_qload: i32;
extern var key_menu_quit: i32;
extern var key_menu_gamma: i32;
extern var key_menu_incscreen: i32;
extern var key_menu_decscreen: i32;
extern var key_menu_screenshot: i32;
const Bytes = [*]u8;
const File = *anyopaque;
extern fn fopen(name: Text, mode: Text) ?File;
extern fn fclose(f: File) c_int;
extern fn fread(data: Bytes, width: usize, count: usize, f: File) usize;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn strlen(s: Text) usize;
extern fn toupper(c: i32) i32;

extern var chat_on: i32;
extern var message_dontfuckwithme: i32;
extern var hu_font: [63]*Patch;
extern var vanilla_keyboard_mapping: i32;
extern var usegamma: i32;
extern var sfxVolume: i32;
extern var musicVolume: i32;
extern var demoplayback: i32;
extern var testcontrols: i32;
extern var gametic: i32;
extern var devparm: i32;
extern var usergame: i32;
extern fn G_CanSave() i32;
extern fn DoomCheckFile(f: File) i32;
extern fn DoomDesktop() i32;
extern var doom1_endmsg: [8]Text;
extern var doom2_endmsg: [8]Text;
extern const DoomMenuText: [22]Text;
extern fn strcmp(a: Text, b: Text) i32;
extern fn M_StringCopy(dst: Bytes, src: Text, n: usize) i32;
extern fn DoomFormatText(dst: Bytes, n: usize, fmt: Text, s: Text) void;
extern fn P_SaveGameFile(i: i32) Text;
extern fn G_LoadGame(path: Text) void;
extern fn G_SaveGame(i: i32, name: Text) void;
extern fn G_ScreenShot() void;
extern fn D_StartTitle() void;
extern fn R_SetViewSize(blocks: i32, detail: i32) void;
extern fn I_SetPalette(p: *Patch) void;
extern fn S_SetSfxVolume(volume: i32) void;
extern fn S_SetMusicVolume(volume: i32) void;
extern fn I_WaitVBL(tics: i32) void;
extern fn I_GetTime() i32;
extern fn I_Quit() void;

export var mouseSensitivity: i32 = 5;
export var showMessages: i32 = 1;
export var detailLevel: i32 = 0;
export var screenblocks: i32 = 10;
export var quickSaveSlot: i32 = -1;
export var inhelpscreens: i32 = 0;
export var menuactive: i32 = 0;
export var whichSkull: i16 = 0;
export var skullAnimCounter: i16 = 0;

const Page = enum { main, episode, skill, options, sound, load, save, help, more };
var page: Page = .main;
var item: usize = 0;
var episode: i32 = 0;
var last = [9]usize{ 0, 0, 2, 0, 0, 0, 0, 0, 0 };
var help_x: i32 = 280;
var help_y: i32 = 185;
var editing = false;
var choosing_quickload = false;
var slot: usize = 0;
var cursor: usize = 0;
var names: [6][24]u8 = undefined;
var old: [24]u8 = undefined;
var present: [6]bool = undefined;
var question: i32 = -1;
var message: Text = undefined;
var prompt: [160]u8 = undefined;
var mouse_wait: i32 = 0;
var joy_wait: i32 = 0;
var dx: i32 = 0;
var dy: i32 = 0;

fn int(i: usize) i32 {
    return @intCast(i);
}
fn index(n: i32) usize {
    return @intCast(n);
}

fn select(p: Page) void {
    choosing_quickload = false;
    page = p;
    item = last[@backingInt(p)];
}

fn back() void {
    if (page == .main) return;
    switch (page) {
        .skill => select(if (gamemode == 2) .main else .episode),
        .sound => select(.options),
        .more => select(.help),
        else => select(.main),
    }
    S_StartSound(null, 23);
}

fn rows() usize {
    return switch (page) {
        .main => if (gamemode == 2) 5 else 6,
        .episode => if (gameversion < 6) 3 else 4,
        .skill => 5,
        .options => 8,
        .sound => 4,
        .load, .save => 6,
        .help, .more => 1,
    };
}

fn keys() Text {
    return switch (page) {
        .main => if (gamemode == 2) "nolsq" else "nolsrq",
        .episode => "ktit",
        .skill => "ihhun",
        .options => "emgs\x00m\x00s",
        .sound => "s\x00m\x00",
        .load, .save => "123456",
        else => "",
    };
}

fn status() i32 {
    if (page == .load and !present[item]) return 0;
    if (page == .options) {
        if (item == 4 or item == 6) return -1;
        if (item == 3 or item == 5) return 2;
    }
    if (page == .sound) return if (item & 1 != 0) -1 else 2;
    return 1;
}

export fn M_Init() void {
    select(.main);
    menuactive = 0;
    whichSkull = 0;
    skullAnimCounter = 10;
    question = -1;
    quickSaveSlot = -1;
}

export fn M_Ticker() void {
    skullAnimCounter -= 1;
    if (skullAnimCounter <= 0) {
        whichSkull ^= 1;
        skullAnimCounter = 8;
    }
}

export fn M_StartControlPanel() void {
    if (menuactive != 0) return;
    menuactive = 1;
    select(.main);
}

export fn M_ClearMenus() void {
    menuactive = 0;
}

fn ask(n: i32) void {
    question = n;
    menuactive = 1;
    message = DoomMenuText[index(n)];
    if (n == 3 or n == 6) {
        DoomFormatText(&prompt, 80, message, &names[index(quickSaveSlot)]);
        message = &prompt;
    } else if (n == 14) {
        const i = index(@mod(gametic, 8));
        const line = if (gamemission == 0 or gamemission == 4) doom1_endmsg[i] else doom2_endmsg[i];
        DoomFormatText(&prompt, 160, message, line);
        message = &prompt;
    }
}

fn slots() void {
    for (0..6) |i| {
        present[i] = false;
        if (fopen(P_SaveGameFile(int(i)), "rb")) |f| {
            defer _ = fclose(f);
            present[i] = DoomCheckFile(f) != 0 and fread(&names[i], 1, 24, f) == 24;
            names[i][23] = 0;
        }
        if (!present[i]) _ = M_StringCopy(&names[i], DoomMenuText[0], 24);
    }
}

fn saveSlot(i: usize) void {
    G_SaveGame(int(i), &names[i]);
    M_ClearMenus();
    if (quickSaveSlot == -2) quickSaveSlot = int(i);
}

fn loadSlot(i: i32) void {
    G_LoadGame(P_SaveGameFile(i));
    M_ClearMenus();
}

fn quickSave() void {
    if (usergame == 0 or G_CanSave() == 0) return S_StartSound(null, 34);
    if (quickSaveSlot >= 0) return ask(3);
    M_StartControlPanel();
    slots();
    select(.save);
    quickSaveSlot = -2;
}

fn quickLoad() void {
    if (netgame != 0) return ask(4);
    if (quickSaveSlot >= 0) return ask(6);
    if (DoomDesktop() == 0) return ask(5);
    M_StartControlPanel();
    loadMenu();
    choosing_quickload = true;
}

export fn M_LoadResult(success: i32) void {
    if (choosing_quickload and success != 0) quickSaveSlot = int(last[@backingInt(Page.load)]);
    choosing_quickload = false;
}

fn answer(key: i32) i32 {
    const n = question;
    const confirm = n == 3 or n == 6 or n == 8 or n == 13 or n == 14;
    if (confirm and key != 32 and key != 27 and key != key_menu_confirm and key != key_menu_abort) return 0;
    question = -1;
    if (key == key_menu_confirm) {
        switch (n) {
            3 => {
                saveSlot(index(quickSaveSlot));
                S_StartSound(null, 24);
            },
            6 => {
                loadSlot(quickSaveSlot);
                S_StartSound(null, 24);
            },
            8 => G_DeferedInitNew(4, episode + 1, 1),
            13 => {
                last[@backingInt(page)] = item;
                M_ClearMenus();
                D_StartTitle();
            },
            14 => {
                if (netgame == 0) {
                    const first = [8]i32{ 57, 26, 27, 31, 35, 36, 38, 52 };
                    const second = [8]i32{ 80, 93, 95, 31, 56, 72, 78, 52 };
                    const i = index((gametic >> 2) & 7);
                    S_StartSound(null, if (gamemode == 2) second[i] else first[i]);
                    I_WaitVBL(105);
                }
                I_Quit();
            },
            else => {},
        }
    }
    M_ClearMenus();
    S_StartSound(null, 24);
    return 1;
}

fn width(s: Text) i32 {
    var w: i32 = 0;
    var i: usize = 0;
    while (s[i] != 0) : (i += 1) {
        const c = toupper(s[i]) - 33;
        w += if (c < 0 or c >= 63) 4 else @as(i32, hu_font[index(c)].width);
    }
    return w;
}

fn edit(key: i32, ch: i32) void {
    const s = &names[slot];
    switch (key) {
        127 => {
            if (cursor > 0) {
                cursor -= 1;
                s[cursor] = 0;
            }
        },
        27 => {
            editing = false;
            names[slot] = old;
        },
        13 => {
            editing = false;
            if (s[0] != 0) saveSlot(slot);
        },
        else => {
            const c = toupper(if (vanilla_keyboard_mapping != 0) key else ch);
            if (c >= 32 and c <= 95 and cursor < 23 and width(s) < 176) {
                s[cursor] = @intCast(c);
                cursor += 1;
                s[cursor] = 0;
            }
        },
    }
}

fn loadMenu() void {
    if (netgame != 0) return ask(1);
    select(.load);
    slots();
}
fn saveMenu() void {
    if (usergame == 0 or G_CanSave() == 0) return ask(2);
    select(.save);
    slots();
}
fn endGame() void {
    if (usergame == 0) return S_StartSound(null, 34);
    ask(if (netgame != 0) 12 else 13);
}

fn messages() void {
    showMessages = 1 - showMessages;
    players[index(consoleplayer)].message = DoomMenuText[index(10 + showMessages)];
    message_dontfuckwithme = 1;
}

fn detail() void {
    detailLevel = 1 - detailLevel;
    R_SetViewSize(screenblocks, detailLevel);
    players[index(consoleplayer)].message = DoomMenuText[index(15 + detailLevel)];
}

fn slide(v: *i32, delta: i32, min: i32, max: i32) void {
    if ((delta < 0 and v.* > min) or (delta > 0 and v.* < max)) v.* += delta;
}
fn sizeView(delta: i32) void {
    slide(&screenblocks, delta, 3, 11);
    R_SetViewSize(screenblocks, detailLevel);
}
fn adjust(delta: i32) void {
    if (page == .sound) {
        if (item == 0) {
            slide(&sfxVolume, delta, 0, 15);
            S_SetSfxVolume(8 * sfxVolume);
        } else {
            slide(&musicVolume, delta, 0, 15);
            S_SetMusicVolume(8 * musicVolume);
        }
    } else if (item == 3) {
        sizeView(delta);
    } else slide(&mouseSensitivity, delta, 0, 9);
}

fn choose() void {
    switch (page) {
        .main => switch (item) {
            0 => {
                if (netgame != 0 and demoplayback == 0) return ask(7);
                select(if (gamemode == 2 or gameversion == 9) .skill else .episode);
            },
            1 => select(.options),
            2 => loadMenu(),
            3 => saveMenu(),
            4 => if (gamemode == 2) ask(14) else select(.help),
            else => ask(14),
        },
        .episode => {
            if (gamemode == 0 and item != 0) {
                ask(9);
                return select(.help);
            }
            episode = if (gamemode == 1 and item > 2) 0 else int(item);
            select(.skill);
        },
        .skill => {
            if (item == 4) return ask(8);
            G_DeferedInitNew(int(item), episode + 1, 1);
            M_ClearMenus();
        },
        .options => switch (item) {
            0 => endGame(),
            1 => messages(),
            2 => detail(),
            7 => select(.sound),
            else => {},
        },
        .load => loadSlot(int(item)),
        .save => {
            slot = item;
            editing = true;
            old = names[slot];
            if (strcmp(&names[slot], DoomMenuText[0]) == 0) names[slot][0] = 0;
            cursor = strlen(&names[slot]);
        },
        .help => select(if (gameversion <= 4 and gamemode != 2) .more else .main),
        .more => select(.main),
        .sound => {},
    }
}

fn shortcut(key: i32) i32 {
    if (key == key_menu_decscreen or key == key_menu_incscreen) {
        if (automapactive != 0 or chat_on != 0) return 0;
        sizeView(if (key == key_menu_decscreen) -1 else 1);
        S_StartSound(null, 22);
        return 1;
    }
    if (key == key_menu_help) {
        M_StartControlPanel();
        select(if (gamemode == 3) .more else .help);
        item = 0;
    } else if (key == key_menu_save or key == key_menu_load) {
        M_StartControlPanel();
        S_StartSound(null, 23);
        if (key == key_menu_save) saveMenu() else loadMenu();
        return 1;
    } else if (key == key_menu_volume) {
        M_StartControlPanel();
        select(.sound);
        item = 0;
    } else if (key == key_menu_detail) {
        detail();
    } else if (key == key_menu_messages) {
        messages();
    } else if (key == key_menu_gamma) {
        usegamma = @mod(usegamma + 1, 5);
        players[index(consoleplayer)].message = DoomMenuText[index(17 + usegamma)];
        I_SetPalette(W_CacheLumpName("PLAYPAL", 8));
        return 1;
    } else if (key == key_menu_activate) {
        M_StartControlPanel();
    } else {
        if (key != key_menu_qsave and key != key_menu_qload and key != key_menu_endgame and key != key_menu_quit) return 0;
        S_StartSound(null, 23);
        if (key == key_menu_qsave) quickSave() else if (key == key_menu_qload) quickLoad() else if (key == key_menu_endgame) endGame() else ask(14);
        return 1;
    }
    S_StartSound(null, 23);
    return 1;
}

fn translate(e: *const Event) i32 {
    if (e.kind == 0) return e.code;
    var key: i32 = -1;
    const now = I_GetTime();
    if (e.kind == 3 and joy_wait < now) {
        if (e.x != 0) {
            key = if (e.x < 0) key_menu_up else key_menu_down;
            joy_wait = now + 5;
        }
        if (e.key != 0) {
            key = if (e.key < 0) key_menu_left else key_menu_right;
            joy_wait = now + 2;
        }
        if (e.code & 3 != 0) {
            key = if (e.code & 2 != 0) key_menu_back else key_menu_forward;
            joy_wait = now + 5;
        }
        if (joybmenu >= 0 and joybmenu < 32 and e.code & (@as(i32, 1) << @intCast(joybmenu)) != 0) {
            key = key_menu_activate;
            joy_wait = now + 5;
        }
    } else if (e.kind == 2 and mouse_wait < now) {
        dx += e.key;
        dy += e.x;
        if (dy < -30 or dy > 30) {
            key = if (dy < 0) key_menu_down else key_menu_up;
            dy = 0;
            mouse_wait = now + 5;
        }
        if (dx < -30 or dx > 30) {
            key = if (dx < 0) key_menu_left else key_menu_right;
            dx = 0;
            mouse_wait = now + 5;
        }
        if (e.code & 3 != 0) {
            key = if (e.code & 2 != 0) key_menu_back else key_menu_forward;
            mouse_wait = now + 15;
        }
    }
    return key;
}

export fn M_Responder(e: *const Event) i32 {
    if (testcontrols != 0) {
        if (e.kind == 4 or (e.kind == 0 and (e.code == key_menu_activate or e.code == key_menu_quit))) {
            I_Quit();
            return 1;
        }
        return 0;
    }
    if (e.kind == 4) {
        if (menuactive != 0 and question == 14) return answer(key_menu_confirm);
        S_StartSound(null, 23);
        ask(14);
        return 1;
    }
    const ch = if (e.kind == 0) e.key else 0;
    const key = translate(e);
    if (key == -1) return 0;
    if (editing) {
        edit(key, ch);
        return 1;
    }
    if (question >= 0) return answer(key);
    if ((devparm != 0 and key == key_menu_help) or (key != 0 and key == key_menu_screenshot)) {
        G_ScreenShot();
        return 1;
    }
    if (menuactive == 0) return shortcut(key);
    const n = rows();
    if (key == key_menu_down or key == key_menu_up) {
        const step: usize = if (key == key_menu_down) 1 else n - 1;
        while (true) {
            item = (item + step) % n;
            S_StartSound(null, 19);
            if (status() != -1) break;
        }
    } else if (key == key_menu_left or key == key_menu_right) {
        if (status() == 2) {
            S_StartSound(null, 22);
            adjust(if (key == key_menu_left) -1 else 1);
        }
    } else if (key == key_menu_forward) {
        const kind = status();
        if (kind > 0) {
            last[@backingInt(page)] = item;
            if (kind == 2) adjust(1) else choose();
            S_StartSound(null, if (kind == 2) 22 else 1);
        }
    } else if (key == key_menu_activate) {
        last[@backingInt(page)] = item;
        M_ClearMenus();
        S_StartSound(null, 24);
    } else if (key == key_menu_back) {
        last[@backingInt(page)] = item;
        back();
    } else {
        if (ch == 0 and key != 255 and key != 186 and key != 197 and key != 198) return 0;
        const letters = keys();
        for (1..n + 1) |i| {
            const j = (item + i) % n;
            if (letters[j] == ch) {
                item = j;
                S_StartSound(null, 19);
                return 1;
            }
        }
        return 0;
    }
    return 1;
}

fn write(left: i32, top: i32, s: Text) void {
    var x = left;
    var y = top;
    var i: usize = 0;
    while (s[i] != 0) : (i += 1) {
        if (s[i] == '\n') {
            x = left;
            y += 12;
            continue;
        }
        const c = toupper(s[i]) - 33;
        if (c < 0 or c >= 63) {
            x += 4;
            continue;
        }
        const glyph = hu_font[index(c)];
        if (x + glyph.width > 320) break;
        V_DrawPatch(x, y, glyph);
        x += glyph.width;
    }
}

fn dialog() void {
    var lines: i32 = 1;
    var i: usize = 0;
    while (message[i] != 0) : (i += 1) {
        if (message[i] == '\n') lines += 1;
    }
    const h: i32 = hu_font[0].height;
    var y: i32 = 100 - @divTrunc(lines * h, 2);
    var line: [80]u8 = undefined;
    i = 0;
    while (message[i] != 0) {
        var n: usize = 0;
        while (message[i] != 0 and message[i] != '\n' and n < 79) {
            line[n] = message[i];
            i += 1;
            n += 1;
        }
        if (message[i] == '\n') i += 1;
        line[n] = 0;
        write(160 - @divTrunc(width(&line), 2), y, &line);
        y += h;
    }
}

fn pic(x: i32, y: i32, name: Text) void {
    V_DrawPatch(x, y, W_CacheLumpName(name, 8));
}

fn slider(x: i32, y: i32, n: i32, value: i32) void {
    pic(x, y, "M_THERML");
    for (0..index(n)) |i| pic(x + 8 * (int(i) + 1), y, "M_THERMM");
    pic(x + 8 * (n + 1), y, "M_THERMR");
    pic(x + 8 * (value + 1), y, "M_THERMO");
}

fn drawSlots() void {
    pic(72, 28, if (page == .load) "M_LOADG" else "M_SAVEG");
    for (0..6) |i| {
        const y = 54 + 16 * int(i);
        pic(72, y + 7, "M_LSLEFT");
        for (0..24) |j| pic(80 + 8 * int(j), y + 7, "M_LSCNTR");
        pic(272, y + 7, "M_LSRGHT");
        write(80, y, &names[i]);
    }
    if (page == .save and editing) write(80 + width(&names[slot]), 54 + 16 * int(slot), "_");
}

fn help() void {
    inhelpscreens = 1;
    if (page == .more) return pic(0, 0, "HELP1");
    help_x = 330;
    help_y = 175;
    switch (gameversion) {
        1, 2, 3, 4, 5 => {
            if (gamemode == 2) {
                help_y = 165;
                pic(0, 0, "HELP");
            } else {
                help_x = 280;
                help_y = 185;
                pic(0, 0, "HELP2");
            }
        },
        6, 9 => pic(0, 0, "HELP1"),
        7, 8 => pic(0, 0, "HELP"),
        else => I_Error("Unhandled game version"),
    }
}

fn cursorAt(x: i32, y: i32) void {
    pic(x - 32, y - 5 + 16 * int(item), if (whichSkull == 0) "M_SKULL1" else "M_SKULL2");
}

export fn M_Drawer() void {
    inhelpscreens = 0;
    if (question >= 0) return dialog();
    if (menuactive == 0) return;
    switch (page) {
        .main => {
            const y: i32 = if (gamemode == 2) 72 else 64;
            pic(94, 2, "M_DOOM");
            pic(97, y, "M_NGAME");
            pic(97, y + 16, "M_OPTION");
            pic(97, y + 32, "M_LOADG");
            pic(97, y + 48, "M_SAVEG");
            if (rows() == 6) pic(97, y + 64, "M_RDTHIS");
            pic(97, y + 16 * (int(rows()) - 1), "M_QUITG");
            cursorAt(97, y);
        },
        .episode => {
            pic(54, 38, "M_EPISOD");
            pic(48, 63, "M_EPI1");
            pic(48, 79, "M_EPI2");
            pic(48, 95, "M_EPI3");
            if (rows() == 4) pic(48, 111, "M_EPI4");
            cursorAt(48, 63);
        },
        .skill => {
            pic(96, 14, "M_NEWG");
            pic(54, 38, "M_SKILL");
            pic(48, 63, "M_JKILL");
            pic(48, 79, "M_ROUGH");
            pic(48, 95, "M_HURT");
            pic(48, 111, "M_ULTRA");
            pic(48, 127, "M_NMARE");
            cursorAt(48, 63);
        },
        .options => {
            pic(108, 15, "M_OPTTTL");
            pic(235, 69, if (detailLevel == 0) "M_GDHIGH" else "M_GDLOW");
            pic(180, 53, if (showMessages == 0) "M_MSGOFF" else "M_MSGON");
            slider(60, 133, 10, mouseSensitivity);
            slider(60, 101, 9, screenblocks - 3);
            pic(60, 37, "M_ENDGAM");
            pic(60, 53, "M_MESSG");
            pic(60, 69, "M_DETAIL");
            pic(60, 85, "M_SCRNSZ");
            pic(60, 117, "M_MSENS");
            pic(60, 149, "M_SVOL");
            cursorAt(60, 37);
        },
        .sound => {
            pic(60, 38, "M_SVOL");
            slider(80, 80, 16, sfxVolume);
            slider(80, 112, 16, musicVolume);
            pic(80, 64, "M_SFXVOL");
            pic(80, 96, "M_MUSVOL");
            cursorAt(80, 64);
        },
        .load, .save => {
            drawSlots();
            cursorAt(80, 54);
        },
        .help => {
            help();
            cursorAt(help_x, help_y);
        },
        .more => {
            help();
            cursorAt(330, 175);
        },
    }
}
