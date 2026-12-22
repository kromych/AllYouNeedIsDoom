// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def CLOSE: int = 200 * 65536;
def LIMIT: int = 1200 * 65536;
def CENTER: int = 128;
type text = *[*]u8;
export type actor = struct {
	thinker: [3]uintptr, x: int, y: int, z: int, links: [2]uintptr, angle: uint,
};
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: nullable *actor, stats: [55]int, message: uintptr,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
type song = struct {
	name: text, lump: int, data: nullable *opaque, handle: nullable *opaque,
};
type effect = struct {
	tag: nullable *opaque, name: [9]u8, priority: int, link: nullable *effect,
	pitch: int, volume: int, usefulness: int, lump: int, channels: int, driver: nullable *opaque,
};
type channel = struct { sound: nullable *effect, origin: nullable *actor, handle: int };
let channels: *[*]channel = 0: uintptr: *[*]channel;
let master: int = 0;
let paused: bool = false;
let track: nullable *song = null;
export let sfxVolume: int = 8;
export let musicVolume: int = 8;
export let snd_channels: int = 8;

let S_sfx: [109]effect;
let S_music: [68]song;
let players: [4]player;
let consoleplayer: int;
let gamemode: int;
let gameepisode: int;
let gamemap: int;
let snd_musicdevice: int;
let finesine: [10240]int;
@symbol("Z_Malloc") fn zone(n: int, tag: int, owner: nullable *opaque) *[*]channel;
@symbol("I_AtExit") fn on_exit(run: *fn() void, on_error: int) void;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("I_PrecacheSounds") fn preload(sounds: *effect, count: int) void;
@symbol("I_StartSound") fn play(s: *effect, index: int, volume: int, pan: int) int;
@symbol("I_StopSound") fn stop(handle: int) void;
@symbol("I_SoundIsPlaying") fn active(handle: int) int;
@symbol("I_UpdateSound") fn pump() void;
@symbol("I_UpdateSoundParams") fn adjust(handle: int, volume: int, pan: int) void;
@symbol("I_GetSfxLumpNum") fn effect_lump(s: *effect) int;
@symbol("I_ShutdownSound") fn close_effects() void;
@symbol("I_ShutdownMusic") fn close_music() void;
@symbol("I_SetMusicVolume") fn music_level(n: int) void;
@symbol("I_PauseSong") fn pause_song() void;
@symbol("I_ResumeSong") fn resume_song() void;
@symbol("I_StopSong") fn stop_song() void;
@symbol("I_RegisterSong") fn register(data: *opaque, n: int) nullable *opaque;
@symbol("I_UnRegisterSong") fn discard(handle: nullable *opaque) void;
@symbol("I_PlaySong") fn play_song(handle: nullable *opaque, looping: int) void;
@symbol("I_MusicIsPlaying") fn music_active() int;
@symbol("W_GetNumForName") fn find(name: text) int;
@symbol("W_CacheLumpNum") fn cache(lump: int, tag: int) *opaque;
@symbol("W_LumpLength") fn length(lump: int) int;
@symbol("W_ReleaseLumpNum") fn release(lump: int) void;
@symbol("R_PointToAngle2") fn bearing(x: int, y: int, x2: int, y2: int) uint;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("abs") fn magnitude(n: int) int;
fn cstr(s: str) text = *(&s: *text);

export @symbol("S_SetSfxVolume") fn effects_volume(n: int) void = {
	if (n < 0 || n > 127) fail(cstr("Attempt to set sfx volume at %d\0"), n);
	master = n;
};
export @symbol("S_SetMusicVolume") fn music_volume(n: int) void = {
	if (n < 0 || n > 127) fail(cstr("Attempt to set music volume at %d\0"), n);
	music_level(n);
};

export @symbol("S_Shutdown") fn shutdown() void = {
	close_effects();
	close_music();
};

export @symbol("S_Init") fn init(fx: int, music: int) void = {
	preload(&S_sfx[0], len(S_sfx): int);
	effects_volume(fx);
	music_volume(music);
	channels = zone(snd_channels * size(channel): int, 1, null);
	for (let i = 0; i < snd_channels; i += 1) channels[i].sound = null;
	paused = false;
	for (let i = 1z; i < len(S_sfx); i += 1) {
		S_sfx[i].lump = -1;
		S_sfx[i].usefulness = -1;
	};
	on_exit(&shutdown, 1);
};

fn clear(c: *channel) void = {
	if (c.sound == null) return;
	if (active(c.handle) != 0) stop(c.handle);
	const s = c.sound as *effect;
	s.usefulness -= 1;
	c.sound = null;
};

export @symbol("S_StopSound") fn stop_sound(origin: nullable *actor) void = {
	for (let i = 0; i < snd_channels; i += 1) {
		const c = &channels[i];
		if (c.sound != null && c.origin == origin) {
			clear(c);
			return;
		};
	};
};

fn choose(origin: nullable *actor, priority: int) int = {
	for (let i = 0; i < snd_channels; i += 1) {
		const c = &channels[i];
		if (c.sound == null || (origin != null && c.origin == origin)) return i;
	};
	for (let i = 0; i < snd_channels; i += 1) {
		const s = channels[i].sound as *effect;
		if (s.priority >= priority) return i;
	};
	return -1;
};

// Map eight keeps a minimum volume for sounds outside the usual radius.
export @symbol("DoomSpatial") fn spatial(ear: *actor, src: *actor, vol: *int, pan: *int) int = {
	const dx = magnitude(ear.x - src.x), dy = magnitude(ear.y - src.y);
	const short = if (dx < dy) dx else dy;
	let distance = dx + dy - (short >> 1);
	if (gamemap != 8 && distance > LIMIT) return 0;
	let angle = bearing(ear.x, ear.y, src.x, src.y);
	if (angle > ear.angle) angle -= ear.angle
	else angle += 0xffffffffu - ear.angle;
	*pan = CENTER - (mul(96*65536, finesine[angle >> 19]) >> 16);
	if (distance < CLOSE) {
		*vol = master;
	} else {
		if (distance > LIMIT) distance = LIMIT;
		const minimum = if (gamemap == 8) 15 else 0;
		*vol = minimum + (master-minimum)*((LIMIT-distance) >> 16)/1000;
	};
	return if (*vol > 0) 1 else 0;
};

fn volume(s: *effect) int = {
	if (s.link == null) return master;
	const level = master + s.volume;
	if (level < 1) return -1;
	return if (level < master) level else master;
};

export @symbol("S_StartSound") fn start_sound(origin: nullable *actor, id: int) void = {
	if (id < 1 || id >= len(S_sfx): int) fail(cstr("Bad sfx #: %d\0"), id);
	const s = &S_sfx[id];
	let vol = volume(s), pan = CENTER;
	if (vol < 0) return;
	if (origin != null && origin != players[consoleplayer].body) {
		const src = origin as *actor;
		const ear = players[consoleplayer].body as *actor;
		if (spatial(ear, src, &vol, &pan) == 0) return;
		if (src.x == ear.x && src.y == ear.y) pan = CENTER;
	};
	stop_sound(origin);
	const index = choose(origin, s.priority);
	if (index < 0) return;
	const c = &channels[index];
	clear(c);
	c.sound = s;
	c.origin = origin;
	s.usefulness = if (s.usefulness < 0) 1 else s.usefulness + 1;
	if (s.lump < 0) s.lump = effect_lump(s);
	c.handle = play(s, index, vol, pan);
};

export @symbol("S_UpdateSounds") fn update(ear: nullable *actor) void = {
	pump();
	for (let i = 0; i < snd_channels; i += 1) {
		const c = &channels[i];
		if (c.sound == null) continue;
		let vol = volume(c.sound as *effect), pan = CENTER;
		if (active(c.handle) == 0 || vol < 0) {
			clear(c);
		} else if (c.origin != null && ear != c.origin) {
			if (spatial(ear as *actor, c.origin as *actor, &vol, &pan) != 0)
				adjust(c.handle, vol, pan)
			else clear(c);
		};
	};
};

export @symbol("S_PauseSound") fn pause() void = {
	if (track != null && !paused) {
		pause_song();
		paused = true;
	};
};
export @symbol("S_ResumeSound") fn resume() void = {
	if (track != null && paused) {
		resume_song();
		paused = false;
	};
};
export @symbol("S_MusicPlaying") fn playing() int = music_active();
export @symbol("S_StopMusic") fn stop_music() void = {
	if (track == null) return;
	const song = track as *song;
	if (paused) resume_song();
	stop_song();
	discard(song.handle);
	release(song.lump);
	song.data = null;
	track = null;
};

export @symbol("S_ChangeMusic") fn change(id: int, looping: int) void = {
	if (id == 29 && (snd_musicdevice == 2 || snd_musicdevice == 3)) id = 32;
	if (id <= 0 || id >= len(S_music): int) fail(cstr("Bad music number %d\0"), id);
	const next = &S_music[id];
	if (track == next) return;
	stop_music();
	if (next.lump == 0) {
		let key: [9]u8 = [100, 95, 0...];
		for (let i = 0; i < 6 && next.name[i] != 0; i += 1)
			key[i+2] = next.name[i];
		next.lump = find(&key);
	};
	const data = cache(next.lump, 1);
	next.data = data;
	next.handle = register(data, length(next.lump));
	play_song(next.handle, looping);
	track = next;
};
export @symbol("S_StartMusic") fn start_music(id: int) void = change(id, 0);

export @symbol("S_Start") fn start() void = {
	for (let i = 0; i < snd_channels; i += 1) clear(&channels[i]);
	paused = false;
	const fourth: [9]int = [22, 20, 21, 5, 16, 13, 15, 14, 9];
	const id = if (gamemode == 2) 32 + gamemap
		else if (gameepisode < 4) (gameepisode-1)*9 + gamemap
		else fourth[gamemap-1];
	change(id, 1);
};
