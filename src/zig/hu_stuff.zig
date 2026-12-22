// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const enter = 13;
const escape = 27;
const broadcast = 5;
const timeout = 4 * 35;
const Text = [*]const u8;
const Glyph = extern struct { width: i16, height: i16 };
const Font = [*]*const Glyph;
const Line = extern struct {
    x: i32,
    y: i32,
    font: Font,
    first: i32,
    text: [81]u8,
    len: i32,
    dirty: i32,
};
const History = extern struct {
    rows: [4]Line,
    height: i32,
    current: i32,
    on: *const i32,
    visible: i32,
};
const Prompt = extern struct { row: Line, margin: i32, on: *const i32, visible: i32 };
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: usize,
    life: i32,
    movement: [4]u8,
    chat: u8,
    command: [11]u8,
    stats: [50]i32,
    message: ?Text,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Event = extern struct { kind: i32, code: i32, key: i32, x: i32, y: i32 };

extern var chat_macros: [10]Text;
extern var player_names: [4]Text;
extern var mapnames: [45]Text;
extern var mapnames_commercial: [96]Text;
extern var players: [4]Player;
extern var playeringame: [4]i32;
extern var consoleplayer: i32;
extern var gamemode: i32;
extern var gamemission: i32;
extern var gameversion: i32;
extern var gameepisode: i32;
extern var gamemap: i32;
extern var automapactive: i32;
extern var netgame: i32;
extern var showMessages: i32;
extern var key_message_refresh: i32;
extern var key_multi_msg: i32;
extern var key_multi_msgplayer: [8]i32;

extern fn W_CacheLumpName(name: Text, tag: i32) *const Glyph;
extern fn S_StartSound(origin: ?*anyopaque, id: i32) void;
extern fn M_StringCopy(dest: [*]u8, src: Text, size: usize) i32;
extern fn HUlib_initTextLine(l: *Line, x: i32, y: i32, font: Font, first: i32) void;
extern fn HUlib_addCharToTextLine(l: *Line, ch: u8) i32;
extern fn HUlib_initSText(s: *History, x: i32, y: i32, h: i32, font: Font, first: i32, on: *const i32) void;
extern fn HUlib_addMessageToSText(s: *History, prefix: ?Text, body: Text) void;
extern fn HUlib_initIText(p: *Prompt, x: i32, y: i32, font: Font, first: i32, on: *const i32) void;
extern fn HUlib_keyInIText(p: *Prompt, ch: u8) i32;
extern fn HUlib_resetIText(p: *Prompt) void;
extern fn HUlib_drawTextLine(l: *Line, cursor: i32) void;
extern fn HUlib_drawSText(s: *History) void;
extern fn HUlib_drawIText(p: *Prompt) void;
extern fn HUlib_eraseTextLine(l: *Line) void;
extern fn HUlib_eraseSText(s: *History) void;
extern fn HUlib_eraseIText(p: *Prompt) void;

export var hu_font: [63]*const Glyph = undefined;
export var chat_char: u8 = 0;
export var chat_on: i32 = 0;
export var message_dontfuckwithme: i32 = 0;
var local: *Player = undefined;
var messages: History = undefined;
var title: Line = undefined;
var chat: Prompt = undefined;
var incoming: [4]Prompt = undefined;
var recipient: [4]u8 = @splat(0);
var active = false;
var locked = false;
var hidden: i32 = 0;
var visible: i32 = 0;
var remaining: i32 = 0;

export fn HU_Init() void {
    var name = [9]u8{ 'S', 'T', 'C', 'F', 'N', '0', '0', '0', 0 };
    for (0..hu_font.len) |i| {
        name[6] = @intCast('0' + (33 + i) / 10);
        name[7] = @intCast('0' + (33 + i) % 10);
        hu_font[i] = W_CacheLumpName(&name, 1);
    }
}

fn levelName() Text {
    if (gamemap < 1) return "Unknown level";
    const m: usize = @intCast(gamemap - 1);
    if (gameversion == 9 and m < mapnames.len) return mapnames[m];
    if (m >= 32) return "Unknown level";
    switch (gamemission) {
        0, 4 => {
            const index = (gameepisode - 1) * 9 + gamemap - 1;
            if (index >= 0 and index < mapnames.len) return mapnames[@intCast(index)];
        },
        1, 5 => return mapnames_commercial[m],
        2 => return mapnames_commercial[m + 64],
        3 => return mapnames_commercial[m + 32],
        else => {},
    }
    return "Unknown level";
}

export fn HU_Stop() void {
    active = false;
}

export fn HU_Start() void {
    if (active) HU_Stop();
    local = &players[@intCast(consoleplayer)];
    visible = 0;
    message_dontfuckwithme = 0;
    locked = false;
    chat_on = 0;
    const h: i32 = hu_font[0].height;
    HUlib_initSText(&messages, 0, 0, 1, &hu_font, '!', &visible);
    HUlib_initTextLine(&title, 0, 167 - h, &hu_font, '!');
    const name = levelName();
    var i: usize = 0;
    while (name[i] != 0) : (i += 1) _ = HUlib_addCharToTextLine(&title, name[i]);
    HUlib_initIText(&chat, 0, h + 1, &hu_font, '!', &chat_on);
    for (&incoming) |*p| HUlib_initIText(p, 0, 0, &hu_font, 0, &hidden);
    active = true;
}

export fn HU_Drawer() void {
    HUlib_drawSText(&messages);
    HUlib_drawIText(&chat);
    if (automapactive != 0) HUlib_drawTextLine(&title, 0);
}

export fn HU_Erase() void {
    HUlib_eraseSText(&messages);
    HUlib_eraseIText(&chat);
    HUlib_eraseTextLine(&title);
}

fn refresh() void {
    visible = 1;
    remaining = timeout;
}

fn receive(i: usize, ch: u8) void {
    if (ch <= broadcast) {
        recipient[i] = ch;
        return;
    }
    const input = &incoming[i];
    if (HUlib_keyInIText(input, ch) == 0 or ch != enter) return;
    if (input.row.len > 0 and (recipient[i] == broadcast or recipient[i] == consoleplayer + 1)) {
        HUlib_addMessageToSText(&messages, player_names[i], &input.row.text);
        refresh();
        locked = true;
        S_StartSound(null, if (gamemode == 2) 108 else 87);
    }
    HUlib_resetIText(input);
}

export fn HU_Ticker() void {
    if (remaining > 0) {
        remaining -= 1;
        if (remaining == 0) {
            visible = 0;
            locked = false;
        }
    }
    if (local.message) |s| {
        if (message_dontfuckwithme != 0 or (showMessages != 0 and !locked)) {
            HUlib_addMessageToSText(&messages, null, s);
            local.message = null;
            refresh();
            locked = message_dontfuckwithme != 0;
            message_dontfuckwithme = 0;
        }
    }
    if (netgame == 0) return;
    for (&players, 0..) |*player, i| {
        if (i == consoleplayer or playeringame[i] == 0 or player.chat == 0) continue;
        receive(i, player.chat);
        player.chat = 0;
    }
}

var queue: [128]u8 = undefined;
var head: usize = 0;
var tail: usize = 0;
var attempts: i32 = 0;
var alt = false;
var last: [81]u8 = undefined;

export fn HU_queueChatChar(ch: u8) void {
    const next = (head + 1) % queue.len;
    if (next == tail) {
        local.message = "[Message unsent]";
        return;
    }
    queue[head] = ch;
    head = next;
}

export fn HU_dequeueChatChar() u8 {
    if (head == tail) return 0;
    const ch = queue[tail];
    tail = (tail + 1) % queue.len;
    return ch;
}

fn talkToSelf() Text {
    attempts += 1;
    if (attempts < 3) return "You mumble to yourself";
    if (attempts < 6) return "Who's there?";
    if (attempts < 9) return "You scare yourself";
    if (attempts < 32) return "You start to rave";
    return "You've lost it...";
}

fn beginChat(to: u8) i32 {
    chat_on = 1;
    HUlib_resetIText(&chat);
    HU_queueChatChar(to);
    return 1;
}

fn finish(s: Text) void {
    chat_on = 0;
    _ = M_StringCopy(&last, s, last.len);
    local.message = &last;
}

export fn HU_Responder(ev: *const Event) i32 {
    if (ev.code == 0xb6) return 0;
    if (ev.code == 0xb8) {
        alt = ev.kind == 0;
        return 0;
    }
    if (ev.kind != 0) return 0;
    if (chat_on == 0) {
        if (ev.code == key_message_refresh) {
            refresh();
            return 1;
        }
        if (netgame == 0) return 0;
        if (ev.key == key_multi_msg) return beginChat(broadcast);
        var count: i32 = 0;
        for (playeringame) |present| count += present;
        if (count <= 2) return 0;
        for (playeringame, 0..) |present, i| {
            if (ev.key != key_multi_msgplayer[i]) continue;
            if (i == consoleplayer) {
                local.message = talkToSelf();
            } else if (present != 0) return beginChat(@intCast(i + 1));
        }
        return 0;
    }
    if (alt) {
        const n: u8 = @truncate(@as(u32, @bitCast(ev.code -% '0')));
        if (n > 9) return 0;
        const message = chat_macros[n];
        HU_queueChatChar(enter);
        var i: usize = 0;
        while (message[i] != 0) : (i += 1) HU_queueChatChar(message[i]);
        HU_queueChatChar(enter);
        finish(message);
        return 1;
    }
    const ch: u8 = @truncate(@as(u32, @bitCast(ev.key)));
    const used = HUlib_keyInIText(&chat, ch);
    if (used != 0) HU_queueChatChar(ch);
    if (ch == enter and chat.row.len > 0) {
        finish(&chat.row.text);
    } else if (ch == escape or ch == enter) chat_on = 0;
    return used;
}
