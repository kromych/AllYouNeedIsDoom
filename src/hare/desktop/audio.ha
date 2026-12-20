// SPDX-License-Identifier: GPL-2.0-or-later
// Mix unsigned DMX samples on the game thread. Only raylib's queue runs
// asynchronously, so it never holds a pointer into the WAD or a game zone.
export type effect = struct {
	tag: nullable *opaque, name: [9]u8, priority: int, link: nullable *effect,
	pitch: int, volume: int, usefulness: int, lump: int, channels: int, driver: nullable *opaque,
};
type voice = struct {
	data: nullable *[*]u8, pos: int, end: int, rate: int, phase: int, left: int, right: int,
};
type stream = struct { buffer: nullable *opaque, processor: nullable *opaque,
	rate: u32, bits: u32, channels: u32 };
type text = *[*]u8;
@symbol("W_CheckNumForName") fn lookup(key: text) int;
@symbol("W_LumpLength") fn length(id: int) int;
@symbol("W_ReadLump") fn read_lump(id: int, data: *opaque) void;
@symbol("malloc") fn allocate(bytes: size) nullable *opaque;
@symbol("free") fn dispose(p: nullable *opaque) void;
@symbol("M_CheckParm") fn option(key: text) int;
@symbol("DesktopSmoke") fn smoke() int;
@symbol("InitAudioDevice") fn open_audio() void;
@symbol("IsAudioDeviceReady") fn ready() bool;
@symbol("CloseAudioDevice") fn close_audio() void;
@symbol("SetAudioStreamBufferSizeDefault") fn buffer_size(n: int) void;
@symbol("rlLoadStream") fn load(s: *stream, rate: uint, bits: uint, channels: uint) void;
@symbol("rlStreamReady") fn valid(s: *stream) int;
@symbol("rlStreamProcessed") fn processed(s: *stream) int;
@symbol("rlStartStream") fn play(s: *stream) void;
@symbol("rlSubmitStream") fn submit(s: *stream, data: *opaque, n: int) void;
@symbol("rlReleaseStream") fn unload(s: *stream) void;
@symbol("SaveFileData") fn save(name: text, data: *opaque, n: int) bool;
fn cstr(s: str) text = *(&s: *text);

def RATE: int = 22050;
let output: stream = stream { ... };
let voices: [32]voice = [voice { ... }...];
let samples: [2048]i16 = [0...];
@symbol("DoomMusicFrame") fn music(left: *int, right: *int) void;
let effects = true;
let enabled = false;
let saved = false;

export @symbol("I_InitSound") fn init(prefix: int) void = {
	_ = prefix;
	if (option(cstr("-nosound\0")) != 0) return;
	effects = option(cstr("-nosfx\0")) == 0;
	if (smoke() != 0) {
		enabled = true;
		return;
	};
	open_audio();
	if (!ready()) return;
	buffer_size(1024);
	load(&output, RATE: uint, 16, 2);
	if (valid(&output) == 0) {
		close_audio();
		return;
	};
	play(&output);
	enabled = true;
};

export @symbol("I_GetSfxLumpNum") fn lump(s: *effect) int = {
	let src = s;
	if (s.link != null) src = s.link as *effect;
	let name: [9]u8 = [68, 83, 0...];
	for (let i = 0; i < 6; i += 1) name[2+i] = src.name[i];
	return lookup(&name);
};

export @symbol("I_StopSound") fn stop(channel: int) void = {
	if (channel < 0 || channel >= 32) return;
	const v = &voices[channel];
	dispose(v.data);
	v.data = null;
};

export @symbol("I_SoundIsPlaying") fn playing(channel: int) int =
	if (channel >= 0 && channel < 32 && voices[channel].data != null) 1 else 0;

export @symbol("I_UpdateSoundParams") fn params(channel: int, volume: int, pan: int) void = {
	if (channel < 0 || channel >= 32) return;
	voices[channel].left = (volume * (255-pan)) / 128;
	voices[channel].right = (volume * pan) / 128;
};

export @symbol("I_StartSound") fn start(s: *effect, channel: int, volume: int, pan: int) int = {
	if (!enabled || !effects || channel < 0 || channel >= 32 || s.lump < 0) return -1;
	stop(channel);
	const n = length(s.lump);
	if (n <= 40) return -1;
	const mem = allocate(n: size);
	if (mem == null) return -1;
	const raw = (mem as *opaque): *[*]u8;
	read_lump(s.lump, raw);
	const words = raw: *[*]u16;
	const count = (raw: *[*]u32)[1];
	if (words[0] != 3 || words[1] == 0 || count <= 32 || count > (n-8): u32) {
		dispose(raw);
		return -1;
	};
	// Skip the 8-byte header and 16 guard samples at both ends.
	voices[channel] = voice { data = raw, pos = 24, end = count: int - 8, rate = words[1]: int, ... };
	params(channel, volume, pan);
	return channel;
};

fn clip(n: int) i16 = {
	if (n > 32767) return 32767;
	if (n < -32768) return -32768;
	return n: i16;
};

fn mix() bool = {
	let audible = false;
	for (let i = 0; i < 1024; i += 1) {
		let left = 0, right = 0;
		for (let j = 0; j < 32; j += 1) {
			const v = &voices[j];
			if (v.data == null) continue;
			const value = (v.data as *[*]u8)[v.pos]: int - 128;
			left += value*v.left;
			right += value*v.right;
			v.phase += v.rate;
			v.pos += v.phase / RATE;
			v.phase %= RATE;
			if (v.pos >= v.end) stop(j);
		};
		let ml = 0, mr = 0;
		music(&ml, &mr);
		if (left != 0 || right != 0 || (!effects && (ml != 0 || mr != 0))) audible = true;
		left += ml;
		right += mr;
		samples[2*i] = clip(left);
		samples[2*i+1] = clip(right);
	};
	return audible;
};

export @symbol("I_UpdateSound") fn update() void = {
	if (!enabled) return;
	if (smoke() != 0) {
		if (mix() && !saved) saved = save(cstr("sound.pcm\0"), &samples, 4096);
		return;
	};
	for (let i = 0; i < 2 && processed(&output) != 0; i += 1) {
		mix();
		submit(&output, &samples, 1024);
	};
};

export @symbol("I_ShutdownSound") fn shutdown() void = {
	if (!enabled) return;
	enabled = false;
	for (let i = 0; i < 32; i += 1) stop(i);
	if (smoke() == 0) {
		unload(&output);
		close_audio();
	};
};

export @symbol("I_PrecacheSounds") fn preload(sounds: nullable *opaque, count: int) void = {
	_ = sounds; _ = count;
};
