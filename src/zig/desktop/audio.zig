// SPDX-License-Identifier: GPL-2.0-or-later
const Effect = extern struct {
    tag: ?*anyopaque,
    name: [9]u8,
    priority: i32,
    link: ?*Effect,
    pitch: i32,
    volume: i32,
    usefulness: i32,
    lump: i32,
};
const Header = extern struct { kind: u16, rate: u16, count: u32 };
const Stream = extern struct { buffer: ?*anyopaque, processor: ?*anyopaque, rate: u32, bits: u32, channels: u32 };

extern fn W_CheckNumForName(key: [*]const u8) i32;
extern fn W_LumpLength(id: i32) i32;
extern fn W_ReadLump(id: i32, data: *anyopaque) void;
extern fn malloc(n: usize) ?*anyopaque;
extern fn free(p: *anyopaque) void;
extern fn M_CheckParm(name: [*:0]const u8) i32;
extern fn DesktopSmoke() i32;
extern fn DoomMusicFrame(left: *i32, right: *i32) void;
extern fn InitAudioDevice() void;
extern fn IsAudioDeviceReady() bool;
extern fn CloseAudioDevice() void;
extern fn SetAudioStreamBufferSizeDefault(n: i32) void;
extern fn rlLoadStream(s: *Stream, rate: u32, bits: u32, channels: u32) void;
extern fn rlStreamReady(s: *const Stream) i32;
extern fn rlStreamProcessed(s: *const Stream) i32;
extern fn rlStartStream(s: *const Stream) void;
extern fn rlSubmitStream(s: *const Stream, data: *const anyopaque, frames: i32) void;
extern fn rlReleaseStream(s: *const Stream) void;
extern fn SaveFileData(name: [*:0]const u8, data: *anyopaque, size: i32) bool;

const Voice = struct {
    data: ?[*]u8 = null,
    pos: usize = 24,
    end: usize = 0,
    rate: u32 = 0,
    phase: u32 = 0,
    left: i32 = 0,
    right: i32 = 0,

    fn stop(self: *Voice) void {
        if (self.data) |p| free(p);
        self.data = null;
    }

    fn volume(self: *Voice, level: i32, pan: i32) void {
        self.left = @divTrunc(level * (255 - pan), 128);
        self.right = @divTrunc(level * pan, 128);
    }
};

const rate = 22050;
var output: Stream = undefined;
var voices: [32]Voice = @splat(.{});
var samples: [2048]i16 = undefined;
var enabled = false;
var effects = false;
var saved = false;

export fn I_InitSound(_: i32) void {
    if (M_CheckParm("-nosound") != 0) return;
    effects = M_CheckParm("-nosfx") == 0;
    if (DesktopSmoke() != 0) {
        enabled = true;
        return;
    }
    InitAudioDevice();
    if (!IsAudioDeviceReady()) return;
    SetAudioStreamBufferSizeDefault(1024);
    rlLoadStream(&output, rate, 16, 2);
    if (rlStreamReady(&output) == 0) {
        CloseAudioDevice();
        return;
    }
    rlStartStream(&output);
    enabled = true;
}

export fn I_GetSfxLumpNum(s: *const Effect) i32 {
    const source = s.link orelse s;
    var key: [9]u8 = @splat(0);
    key[0] = 'D';
    key[1] = 'S';
    for (0..6) |i| key[i + 2] = source.name[i];
    return W_CheckNumForName(&key);
}

fn voice(channel: i32) ?*Voice {
    if (channel < 0 or channel >= voices.len) return null;
    return &voices[@intCast(channel)];
}

export fn I_StopSound(channel: i32) void {
    if (voice(channel)) |v| v.stop();
}

export fn I_SoundIsPlaying(channel: i32) i32 {
    const v = voice(channel) orelse return 0;
    return @intFromBool(v.data != null);
}

export fn I_UpdateSoundParams(channel: i32, volume: i32, pan: i32) void {
    if (voice(channel)) |v| v.volume(volume, pan);
}

export fn I_StartSound(s: *const Effect, channel: i32, volume: i32, pan: i32) i32 {
    if (!enabled or !effects or s.lump < 0) return -1;
    const v = voice(channel) orelse return -1;
    v.stop();
    const n = W_LumpLength(s.lump);
    if (n <= 40) return -1;
    const data = malloc(@intCast(n)) orelse return -1;
    W_ReadLump(s.lump, data);
    const h: *const Header = @ptrCast(@alignCast(data));
    if (h.kind != 3 or h.rate == 0 or h.count <= 32 or h.count > n - 8) {
        free(data);
        return -1;
    }
    // Skip the DMX header and 16 guard samples at each end.
    v.* = .{ .data = @ptrCast(data), .end = h.count - 8, .rate = h.rate };
    v.volume(volume, pan);
    return channel;
}

fn clip(n: i32) i16 {
    return @intCast(@max(-32768, @min(32767, n)));
}

fn mix() bool {
    var audible = false;
    for (0..1024) |i| {
        var left: i32 = 0;
        var right: i32 = 0;
        for (&voices) |*v| {
            const data = v.data orelse continue;
            const value = @as(i32, data[v.pos]) - 128;
            left += value * v.left;
            right += value * v.right;
            v.phase += v.rate;
            v.pos += v.phase / rate;
            v.phase %= rate;
            if (v.pos >= v.end) v.stop();
        }
        var ml: i32 = undefined;
        var mr: i32 = undefined;
        DoomMusicFrame(&ml, &mr);
        if (left != 0 or right != 0 or (!effects and (ml != 0 or mr != 0))) audible = true;
        samples[2 * i] = clip(left + ml);
        samples[2 * i + 1] = clip(right + mr);
    }
    return audible;
}

export fn I_UpdateSound() void {
    if (!enabled) return;
    if (DesktopSmoke() != 0) {
        if (mix() and !saved) saved = SaveFileData("sound.pcm", &samples, 4096);
        return;
    }
    for (0..2) |_| {
        if (rlStreamProcessed(&output) == 0) break;
        _ = mix();
        rlSubmitStream(&output, &samples, 1024);
    }
}

export fn I_ShutdownSound() void {
    if (!enabled) return;
    enabled = false;
    for (&voices) |*v| v.stop();
    if (DesktopSmoke() == 0) {
        rlReleaseStream(&output);
        CloseAudioDevice();
    }
}
export fn I_PrecacheSounds(_: ?*anyopaque, _: i32) void {}
