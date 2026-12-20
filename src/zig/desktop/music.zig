// SPDX-License-Identifier: GPL-2.0-or-later
extern fn M_CheckParm(key: [*:0]const u8) i32;
extern fn W_CheckNumForName(key: [*]const u8) i32;
extern fn W_LumpLength(id: i32) i32;
extern fn W_CacheLumpNum(id: i32, tag: i32) [*]const u8;
extern fn W_ReleaseLumpNum(id: i32) void;

const Event = struct { time: i32, status: i32, a: i32, b: i32 };
const Track = struct { first: usize, end: usize };
var events: [32768]Event = undefined;
var order: [32768]usize = undefined;
var count: usize = 0;
var duration: i32 = 0;
var cursor: usize = 0;
var frame: i32 = 0;
var bias_left: i32 = 0;
var bias_right: i32 = 0;
var active = false;
var paused = false;
var looping = false;
var volume: i32 = 64;
var bank_id: i32 = -1;
var bank: [*]const u8 = undefined;

// Limit each reader to one chunk, including the variable-length fields.
const Reader = struct {
    data: [*]const u8,
    pos: usize = 0,
    end: usize,

    fn take(self: *Reader, n: usize) ?i32 {
        if (n > self.end - self.pos) return null;
        var x: i32 = 0;
        for (0..n) |_| {
            if (x >= 8388608) return null;
            x = x * 256 + self.data[self.pos];
            self.pos += 1;
        }
        return x;
    }

    fn variable(self: *Reader) ?i32 {
        var x: i32 = 0;
        for (0..4) |_| {
            const b = self.take(1) orelse return null;
            x = x * 128 + (b & 127);
            if (b < 128) return x;
        }
        return null;
    }

    fn track(self: *Reader) bool {
        var tick: i32 = 0;
        var running: i32 = 0;
        while (self.pos < self.end) {
            const delta = self.variable() orelse return false;
            if (delta > 16000000 - tick or count == events.len) return false;
            tick += delta;
            var st = self.take(1) orelse return false;
            var a: i32 = 0;
            var b: i32 = 0;
            if (st >= 240) {
                if (st != 255 and st != 240 and st != 247) return false;
                const tag = if (st == 255) self.take(1) orelse return false else 0;
                const n: usize = @intCast(self.variable() orelse return false);
                if (n > self.end - self.pos) return false;
                if (tag == 81) {
                    if (n != 3) return false;
                    a = self.take(3) orelse return false;
                    if (a == 0) return false;
                } else self.pos += n;
                running = 0;
                st = 0;
                if (tag == 47) {
                    if (n != 0) return false;
                    self.pos = self.end;
                }
            } else {
                if (st < 128) {
                    if (running == 0) return false;
                    a = st;
                    st = running;
                } else {
                    running = st;
                    a = self.take(1) orelse return false;
                }
                if (st < 192 or st >= 224) b = self.take(1) orelse return false;
                if (a > 127 or b > 127) return false;
            }
            events[count] = .{ .time = tick, .status = st, .a = a, .b = b };
            count += 1;
        }
        return true;
    }
};

fn musWord(data: [*]const u8, pos: usize) usize {
    return @as(usize, data[pos]) + 256 * @as(usize, data[pos + 1]);
}

fn decodeMus(data: [*]const u8, n: usize) bool {
    const controls = [15]i32{ 0, 32, 1, 7, 10, 11, 91, 93, 64, 67, 120, 123, 126, 127, 121 };
    if (n < 16) return false;
    const span = musWord(data, 4);
    const start = musWord(data, 6);
    if (start < 16 + 2 * musWord(data, 12) or start > n or span > n - start) return false;
    if (musWord(data, 8) > 15 or musWord(data, 10) > 15) return false;
    var r = Reader{ .data = data, .pos = start, .end = start + span };
    var velocities: [16]i32 = @splat(127);
    var ticks: i64 = 0;
    count = 0;
    duration = 0;
    while (r.pos < r.end) {
        const desc = r.take(1) orelse return false;
        const kind = (desc >> 4) & 7;
        if (kind == 6) return count != 0 and duration != 0;
        if (count == events.len) return false;
        // Reserve MIDI channel 9 for MUS percussion (channel 15).
        const src = desc & 15;
        const ch: i32 = if (src == 15) 9 else if (src >= 9) src + 1 else src;
        const index: usize = @intCast(ch);
        var a = r.take(1) orelse return false;
        var b: i32 = 0;
        var status: i32 = undefined;
        switch (kind) {
            0 => {
                if (a > 127) return false;
                status = 0x80;
            },
            1 => {
                if (a >= 128) {
                    const v = r.take(1) orelse return false;
                    if (v > 127) return false;
                    velocities[index] = v;
                    a -= 128;
                }
                b = velocities[index];
                status = 0x90;
            },
            2 => {
                b = a >> 1;
                a = (a & 1) * 64;
                status = 0xe0;
            },
            3 => {
                if (a < 10 or a > 14) return false;
                a = controls[@intCast(a)];
                status = 0xb0;
            },
            4 => {
                const value = r.take(1) orelse return false;
                if (a > 9) return false;
                if (a == 0) {
                    if (value > 127) return false;
                    a = value;
                    status = 0xc0;
                } else {
                    a = controls[@intCast(a)];
                    b = @min(value, 127);
                    status = 0xb0;
                }
            },
            else => return false,
        }
        events[count] = .{ .time = duration, .status = status + ch, .a = a, .b = b };
        order[count] = count;
        count += 1;
        // Time advances after each group. Only round absolute sample times.
        if (desc & 128 != 0) {
            ticks += r.variable() orelse return false;
            const stamp = @divTrunc(ticks * 22050, 140);
            if (stamp > 2000000000) return false;
            duration = @intCast(stamp);
        }
    }
    return false;
}

fn decode(data: [*]const u8, n: usize) bool {
    var r = Reader{ .data = data, .end = n };
    const magic = r.take(4) orelse return false;
    if (magic == 0x4d55531a) return decodeMus(data, n);
    if (magic != 0x4d546864) return false;
    const header: usize = @intCast(r.take(4) orelse return false);
    if (header < 6 or header > n - 8) return false;
    const format = r.take(2) orelse return false;
    const tracks: usize = @intCast(r.take(2) orelse return false);
    const division = r.take(2) orelse return false;
    var parts: [64]Track = undefined;
    if (format > 1 or tracks < 1 or tracks > parts.len or division < 1 or division > 32767) return false;
    r.pos = header + 8;
    count = 0;
    for (0..tracks) |i| {
        if ((r.take(4) orelse return false) != 0x4d54726b) return false;
        const span: usize = @intCast(r.take(4) orelse return false);
        if (span > n - r.pos) return false;
        r.end = r.pos + span;
        parts[i].first = count;
        if (!r.track()) return false;
        parts[i].end = count;
        r.end = n;
    }

    // Resolve simultaneous events in track order. Round timestamps only
    // after accumulating all the ticks at each tempo.
    var elapsed: i64 = 0;
    var tempo: i64 = 500000;
    var last: i32 = 0;
    for (0..count) |i| {
        var first: usize = tracks;
        var tick: i32 = 16000001;
        for (0..tracks) |j| {
            const k = parts[j].first;
            if (k < parts[j].end and events[k].time < tick) {
                first = j;
                tick = events[k].time;
            }
        }
        if (first == tracks) return false;
        const k = parts[first].first;
        parts[first].first += 1;
        order[i] = k;
        elapsed += @as(i64, tick - last) * tempo;
        last = tick;
        const stamp = @divTrunc(elapsed * 22050, @as(i64, division) * 1000000);
        if (stamp > 2000000000) return false;
        duration = @intCast(stamp);
        events[k].time = duration;
        if (events[k].status == 0 and events[k].a != 0) tempo = events[k].a;
    }
    return count != 0 and duration != 0;
}

const Channel = struct {
    program: i32 = 0,
    level: i32 = 100,
    pan: i32 = 64,
    expression: i32 = 127,
    bend: i32 = 0,
    range: i32 = 2,
    rpn: i32 = 16383,
    pedal: bool = false,
    vibrato: i32 = 0,
};
var channels: [16]Channel = undefined;
var voices: [48]Voice = undefined;
var sine: [1024]i32 = undefined;
const multiples = [16]i32{ 1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30 };
const gains = [8]i32{ 4096, 3756, 3444, 3158, 2896, 2656, 2435, 2233 };
const octave = [12]i32{ 199063, 210900, 223441, 236728, 250804, 265718, 281518, 298258, 315993, 334783, 354691, 375782 };

fn frequency(k: usize) i32 {
    return (octave[k % 12] * 2) >> @intCast(10 - k / 12);
}

const Operator = struct {
    phase: i32,
    step: i32,
    multiple: i32,
    flags: u8,
    wave: u8,
    gain: i32,
    env: i32,
    attack: i32,
    decay: i32,
    sustain: i32,
    tail: i32,

    fn configure(self: *Operator, p: usize) void {
        const ad = bank[p + 1];
        const sr = bank[p + 2];
        const level = bank[p + 5] & 63;
        self.flags = bank[p];
        self.multiple = multiples[self.flags & 15];
        self.wave = bank[p + 3] & 3;
        self.gain = gains[level % 8] >> @intCast(level / 8);
        self.env = 0;
        self.phase = 0;
        self.attack = @as(i32, 1) << @intCast(ad / 16);
        self.decay = if (ad % 16 == 0) 0 else @as(i32, 1) << @intCast(ad % 16);
        self.sustain = if (sr / 16 == 15) 0 else (gains[(sr / 16 % 2) * 4] * 8) >> @intCast(sr / 32);
        self.tail = if (sr % 16 < 4) 16 else @as(i32, 1) << @intCast(sr % 16);
    }

    fn sample(self: *Operator, shift: i32, off: bool, lfo: i32, depth: i32) i32 {
        if (!off and self.attack != 0) {
            self.env += self.attack;
            if (self.env >= 32768) {
                self.env = 32768;
                self.attack = 0;
            }
        } else {
            var speed = self.decay;
            if (off or (self.env <= self.sustain and self.flags & 32 == 0)) {
                speed = self.tail;
            } else if (self.env <= self.sustain) speed = 0;
            self.env -= @divTrunc(self.env * speed + 262143, 262144);
        }
        var step = self.step;
        if (self.flags & 64 != 0 or depth != 0) step += @divTrunc(step, 2048) * lfo;
        self.phase = (self.phase + step) & 1048575;
        const x: usize = @intCast((@divTrunc(self.phase, 1024) + shift) & 1023);
        var y = sine[x];
        if (self.wave == 1 and y < 0) y = 0;
        if (self.wave >= 2 and y < 0) y = -y;
        if (self.wave == 3 and x & 256 != 0) y = 0;
        if (self.flags & 128 != 0) y = @divTrunc(y * (240 + lfo), 256);
        return @divTrunc(y * @divTrunc(self.env * self.gain, 32768), 4096);
    }
};

const Voice = struct {
    state: u8,
    channel: usize,
    key: i32,
    velocity: i32,
    pitch: i32,
    age: i32,
    modulator: Operator,
    carrier: Operator,
    feedback: i32,
    prior: i32,
    additive: bool,

    fn tune(self: *Voice) void {
        const c = &channels[self.channel];
        const p = @max(0, @min(16256, self.pitch + @divTrunc(c.bend * c.range, 64)));
        const k: usize = @intCast(@divTrunc(p, 128));
        const a = frequency(k);
        const step = a + @divTrunc((frequency(k + 1) - a) * (@as(i32, p) & 127), 128);
        self.modulator.step = @divTrunc(step * self.modulator.multiple, 2);
        self.carrier.step = @divTrunc(step * self.carrier.multiple, 2);
    }
};

fn allocate() *Voice {
    var v = &voices[0];
    for (&voices) |*slot| {
        if (slot.state == 0) return slot;
        if (slot.state > v.state or (slot.state == v.state and slot.age < v.age)) v = slot;
    }
    return v;
}

fn note(ch: usize, key: i32, velocity: i32) void {
    var patch = channels[ch].program;
    if (ch == 9) {
        if (key < 35 or key > 81) return;
        patch = 128 + key - 35;
    }
    const base: usize = @intCast(8 + 36 * patch);
    const flags = bank[base];
    const layers: usize = if (flags & 4 != 0) 2 else 1;
    for (0..layers) |layer| {
        const v = allocate();
        const p = base + 4 + layer * 16;
        var shift = @as(i32, bank[p + 14]) + 256 * @as(i32, bank[p + 15]);
        if (shift >= 32768) shift -= 65536;
        const pitch: i32 = if (flags & 1 != 0) bank[base + 3] else key + shift;
        v.state = 1;
        v.channel = ch;
        v.age = frame;
        v.key = key;
        v.velocity = velocity;
        v.pitch = (pitch + 12) * 128;
        if (layer != 0) v.pitch += @divTrunc(@as(i32, bank[base + 2]) - 128, 2);
        v.prior = 0;
        v.additive = bank[p + 6] & 1 != 0;
        v.feedback = @as(i32, 1) << @intCast((bank[p + 6] / 2) & 7);
        v.modulator.configure(p);
        v.carrier.configure(p + 7);
        v.tune();
    }
}

fn dispatch(e: *const Event) void {
    const cmd = @divTrunc(e.status, 16);
    const ch: usize = @intCast(e.status & 15);
    const a = e.a;
    const b = e.b;
    const c = &channels[ch];
    if (cmd == 9 and b != 0) return note(ch, a, b);
    if (cmd == 12) c.program = a;
    if (cmd == 14) c.bend = a + b * 128 - 8192;
    if (cmd == 11) {
        switch (a) {
            1 => c.vibrato = b,
            7 => c.level = b,
            10 => c.pan = b,
            11 => c.expression = b,
            64 => c.pedal = b >= 64,
            100 => c.rpn = @divTrunc(c.rpn, 128) * 128 + b,
            101 => c.rpn = b * 128 + (c.rpn & 127),
            6 => {
                if (c.rpn == 0) c.range = b;
            },
            121 => c.* = .{ .program = c.program },
            else => {},
        }
    }
    for (&voices) |*v| {
        if (v.state == 0 or v.channel != ch) continue;
        if (((cmd == 8 or cmd == 9) and a == v.key) or (cmd == 11 and a == 123))
            v.state = if (c.pedal) 2 else 3;
        if (v.state == 2 and !c.pedal) v.state = 3;
        if (cmd == 11 and a == 120) v.state = 0;
        if (cmd == 14 or (cmd == 11 and (a == 6 or a == 121))) v.tune();
    }
}

fn rewind() void {
    cursor = 0;
    frame = 0;
    bias_left = 0;
    bias_right = 0;
    for (&channels) |*c| c.* = .{};
    for (&voices) |*v| v.state = 0;
}

export fn DoomMusicFrame(left: *i32, right: *i32) void {
    left.* = 0;
    right.* = 0;
    if (!active or paused) return;
    while (cursor < count and events[order[cursor]].time <= frame) : (cursor += 1) {
        dispatch(&events[order[cursor]]);
    }
    var lfo = @divTrunc(frame, 128) & 63;
    if (lfo > 32) lfo = 64 - lfo;
    lfo -= 16;
    for (&voices) |*v| {
        if (v.state == 0) continue;
        const c = &channels[v.channel];
        const m = v.modulator.sample(@divTrunc(v.prior * v.feedback, 1024), v.state == 3, lfo, c.vibrato);
        v.prior = m;
        var y = v.carrier.sample(if (v.additive) 0 else @divTrunc(m, 4), v.state == 3, lfo, c.vibrato);
        if (v.additive) y += m;
        if (v.carrier.env == 0 and (!v.additive or v.modulator.env == 0)) v.state = 0;
        y = @divTrunc(@divTrunc(y * v.velocity * c.level, 16384) * c.expression, 128);
        left.* += @divTrunc(y * (127 - c.pan), 64);
        right.* += @divTrunc(y * c.pan, 64);
    }
    // Block DC from rectified instrument waves before adjusting volume.
    left.* -= @divTrunc(bias_left, 256);
    right.* -= @divTrunc(bias_right, 256);
    bias_left += left.*;
    bias_right += right.*;
    left.* = @divTrunc(left.* * volume, 128);
    right.* = @divTrunc(right.* * volume, 128);
    frame += 1;
    if (frame >= duration) {
        if (looping) rewind() else active = false;
    }
}

export fn I_InitMusic() void {
    if (bank_id >= 0) return;
    if (M_CheckParm("-nosound") != 0 or M_CheckParm("-nomusic") != 0) return;
    const id = W_CheckNumForName("GENMIDI");
    if (id < 0 or W_LumpLength(id) < 6308) return;
    bank = W_CacheLumpNum(id, 1);
    for (0..8) |i| {
        if (bank[i] != "#OPL_II#"[i]) {
            W_ReleaseLumpNum(id);
            return;
        }
    }
    bank_id = id;
    for (0..1024) |i| {
        const x: i32 = @intCast(i % 512);
        const y = @divTrunc(x * (512 - x), 4);
        const amp = @divTrunc(y - @divTrunc(y * (16384 - y), 72818), 4);
        sine[i] = if (i < 512) amp else -amp;
    }
}

export fn I_ShutdownMusic() void {
    active = false;
    if (bank_id >= 0) W_ReleaseLumpNum(bank_id);
    bank_id = -1;
}

export fn I_SetMusicVolume(n: i32) void {
    if (n >= 0 and n <= 127) volume = n;
}

export fn I_PauseSong() void {
    paused = true;
}

export fn I_ResumeSong() void {
    paused = false;
}

export fn I_RegisterSong(data: ?*anyopaque, n: i32) ?*anyopaque {
    active = false;
    const bytes = data orelse return null;
    if (bank_id < 0 or n < 14 or n > 16777216) return null;
    if (!decode(@ptrCast(bytes), @intCast(n))) return null;
    return @ptrCast(&events);
}

export fn I_UnRegisterSong(_: ?*anyopaque) void {
    active = false;
    count = 0;
}

export fn I_PlaySong(handle: ?*anyopaque, loop: c_int) void {
    if (handle == null or count == 0 or bank_id < 0) return;
    rewind();
    paused = false;
    looping = loop != 0;
    active = true;
}

export fn I_StopSong() void {
    active = false;
}

export fn I_MusicIsPlaying() c_int {
    return @intFromBool(active);
}
