// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const close = 200 << 16;
const limit = 1200 << 16;
const center = 128;

const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    angle: u32,
};
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: ?*Actor,
    stats: [55]i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Song = extern struct {
    name: [*:0]const u8,
    lump: i32,
    data: ?*anyopaque,
    handle: ?*anyopaque,
};

const Effect = extern struct {
    tag: ?*anyopaque,
    name: [9]u8,
    priority: i32,
    link: ?*Effect,
    pitch: i32,
    volume: i32,
    usefulness: i32,
    lump: i32,
    channels: i32,
    driver: ?*anyopaque,

    fn level(self: *const Effect) ?i32 {
        if (self.link == null) return master;
        const vol = master + self.volume;
        if (vol < 1) return null;
        return @min(vol, master);
    }
};

const Channel = extern struct {
    sound: ?*Effect,
    origin: ?*Actor,
    handle: i32,

    fn clear(self: *Channel) void {
        const s = self.sound orelse return;
        if (I_SoundIsPlaying(self.handle) != 0) I_StopSound(self.handle);
        s.usefulness -= 1;
        self.sound = null;
    }
};

export var sfxVolume: i32 = 8;
export var musicVolume: i32 = 8;
export var snd_channels: i32 = 8;
var channels: [*]Channel = undefined;
var master: i32 = 0;
var paused = false;
var track: ?*Song = null;

extern var S_sfx: [109]Effect;
extern var S_music: [68]Song;
extern var players: [4]Player;
extern var consoleplayer: i32;
extern var gamemode: i32;
extern var gameepisode: i32;
extern var gamemap: i32;
extern var snd_musicdevice: i32;
extern var finesine: [10240]i32;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) [*]Channel;
extern fn I_AtExit(run: *const fn () callconv(.c) void, on_error: i32) void;
extern fn DoomErrorInt(format: [*:0]const u8, value: i32) noreturn;
extern fn I_PrecacheSounds(sounds: [*]Effect, count: i32) void;
extern fn I_StartSound(s: *Effect, index: i32, volume: i32, pan: i32) i32;
extern fn I_StopSound(handle: i32) void;
extern fn I_SoundIsPlaying(handle: i32) i32;
extern fn I_UpdateSound() void;
extern fn I_UpdateSoundParams(handle: i32, volume: i32, pan: i32) void;
extern fn I_GetSfxLumpNum(s: *Effect) i32;
extern fn I_ShutdownSound() void;
extern fn I_ShutdownMusic() void;
extern fn I_SetMusicVolume(n: i32) void;
extern fn I_PauseSong() void;
extern fn I_ResumeSong() void;
extern fn I_StopSong() void;
extern fn I_RegisterSong(data: ?*anyopaque, n: i32) ?*anyopaque;
extern fn I_UnRegisterSong(handle: ?*anyopaque) void;
extern fn I_PlaySong(handle: ?*anyopaque, looping: i32) void;
extern fn I_MusicIsPlaying() i32;
extern fn W_GetNumForName(name: [*]const u8) i32;
extern fn W_CacheLumpNum(lump: i32, tag: i32) *anyopaque;
extern fn W_LumpLength(lump: i32) i32;
extern fn W_ReleaseLumpNum(lump: i32) void;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;
extern fn FixedMul(a: i32, b: i32) i32;

fn slots() []Channel {
    return channels[0..@as(usize, @intCast(snd_channels))];
}

export fn S_SetSfxVolume(n: i32) void {
    if (n < 0 or n > 127) DoomErrorInt("Attempt to set sfx volume at %d", n);
    master = n;
}

export fn S_SetMusicVolume(n: i32) void {
    if (n < 0 or n > 127) DoomErrorInt("Attempt to set music volume at %d", n);
    I_SetMusicVolume(n);
}

export fn S_Shutdown() void {
    I_ShutdownSound();
    I_ShutdownMusic();
}

export fn S_Init(fx: i32, music: i32) void {
    I_PrecacheSounds(&S_sfx, S_sfx.len);
    S_SetSfxVolume(fx);
    S_SetMusicVolume(music);
    channels = Z_Malloc(snd_channels * @as(i32, @sizeOf(Channel)), 1, null);
    for (slots()) |*c| c.sound = null;
    paused = false;
    for (S_sfx[1..]) |*s| {
        s.lump = -1;
        s.usefulness = -1;
    }
    I_AtExit(&S_Shutdown, 1);
}

export fn S_StopSound(origin: ?*Actor) void {
    for (slots()) |*c| {
        if (c.sound != null and c.origin == origin) {
            c.clear();
            return;
        }
    }
}

fn choose(origin: ?*Actor, priority: i32) ?usize {
    for (slots(), 0..) |*c, i| {
        if (c.sound == null or (origin != null and c.origin == origin)) return i;
    }
    for (slots(), 0..) |*c, i| {
        if (c.sound.?.priority >= priority) return i;
    }
    return null;
}

// Map eight retains a minimum volume outside the usual clipping distance.
export fn DoomSpatial(ear: *Actor, src: *Actor, vol: *i32, pan: *i32) i32 {
    const dx: i32 = @bitCast(@abs(ear.x -% src.x));
    const dy: i32 = @bitCast(@abs(ear.y -% src.y));
    const distance = dx +% dy -% (@min(dx, dy) >> 1);
    if (gamemap != 8 and distance > limit) return 0;
    const angle = R_PointToAngle2(ear.x, ear.y, src.x, src.y);
    const relative = if (angle > ear.angle) angle - ear.angle else angle +% ~ear.angle;
    pan.* = center - (FixedMul(96 << 16, finesine[relative >> 19]) >> 16);
    if (distance < close) {
        vol.* = master;
    } else {
        const minimum: i32 = if (gamemap == 8) 15 else 0;
        const remaining = (limit - @min(distance, limit)) >> 16;
        vol.* = minimum + @divTrunc((master - minimum) * remaining, 1000);
    }
    return @intFromBool(vol.* > 0);
}

export fn S_StartSound(origin: ?*Actor, id: i32) void {
    if (id < 1 or id >= S_sfx.len) DoomErrorInt("Bad sfx #: %d", id);
    const sound = &S_sfx[@intCast(id)];
    var vol = sound.level() orelse return;
    var pan: i32 = center;
    if (origin) |src| {
        const ear = players[@intCast(consoleplayer)].body.?;
        if (ear != src) {
            if (DoomSpatial(ear, src, &vol, &pan) == 0) return;
            if (src.x == ear.x and src.y == ear.y) pan = center;
        }
    }
    S_StopSound(origin);
    const index = choose(origin, sound.priority) orelse return;
    const c = &channels[index];
    c.clear();
    c.sound = sound;
    c.origin = origin;
    sound.usefulness = if (sound.usefulness < 0) 1 else sound.usefulness + 1;
    if (sound.lump < 0) sound.lump = I_GetSfxLumpNum(sound);
    c.handle = I_StartSound(sound, @intCast(index), vol, pan);
}

export fn S_UpdateSounds(ear: ?*Actor) void {
    I_UpdateSound();
    for (slots()) |*c| {
        const sound = c.sound orelse continue;
        if (I_SoundIsPlaying(c.handle) == 0) {
            c.clear();
            continue;
        }
        var vol = sound.level() orelse {
            c.clear();
            continue;
        };
        var pan: i32 = center;
        if (c.origin != null and ear != c.origin) {
            if (DoomSpatial(ear.?, c.origin.?, &vol, &pan) != 0) {
                I_UpdateSoundParams(c.handle, vol, pan);
            } else c.clear();
        }
    }
}

export fn S_PauseSound() void {
    if (track != null and !paused) {
        I_PauseSong();
        paused = true;
    }
}

export fn S_ResumeSound() void {
    if (track != null and paused) {
        I_ResumeSong();
        paused = false;
    }
}

export fn S_MusicPlaying() i32 {
    return I_MusicIsPlaying();
}

export fn S_StopMusic() void {
    const song = track orelse return;
    if (paused) I_ResumeSong();
    I_StopSong();
    I_UnRegisterSong(song.handle);
    W_ReleaseLumpNum(song.lump);
    song.data = null;
    track = null;
}

export fn S_ChangeMusic(request: i32, looping: i32) void {
    const adlib = snd_musicdevice == 2 or snd_musicdevice == 3;
    const id = if (request == 29 and adlib) 32 else request;
    if (id <= 0 or id >= S_music.len) DoomErrorInt("Bad music number %d", id);
    const next = &S_music[@intCast(id)];
    if (track == next) return;
    S_StopMusic();
    if (next.lump == 0) {
        var key: [9]u8 = @splat(0);
        @memcpy(key[0..2], "d_");
        var i: usize = 0;
        while (i < 6 and next.name[i] != 0) : (i += 1) key[i + 2] = next.name[i];
        next.lump = W_GetNumForName(&key);
    }
    next.data = W_CacheLumpNum(next.lump, 1);
    next.handle = I_RegisterSong(next.data, W_LumpLength(next.lump));
    I_PlaySong(next.handle, looping);
    track = next;
}

export fn S_StartMusic(id: i32) void {
    S_ChangeMusic(id, 0);
}

export fn S_Start() void {
    for (slots()) |*c| c.clear();
    paused = false;
    const fourth = [_]i32{ 22, 20, 21, 5, 16, 13, 15, 14, 9 };
    const id = if (gamemode == 2) 32 + gamemap else if (gameepisode < 4)
        (gameepisode - 1) * 9 + gamemap
    else
        fourth[@intCast(gamemap - 1)];
    S_ChangeMusic(id, 1);
}
