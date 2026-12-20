// SPDX-License-Identifier: GPL-2.0-or-later
// MIDI tracks are merged at registration. The mixer only visits events due
// at the current sample, with no allocation or WAD access during playback.
type text = *[*]u8;
@symbol("M_CheckParm") fn option(s: text) int;
@symbol("W_CheckNumForName") fn lookup(s: text) int;
@symbol("W_LumpLength") fn length(id: int) int;
@symbol("W_CacheLumpNum") fn cache(id: int, tag: int) text;
@symbol("W_ReleaseLumpNum") fn release(id: int) void;
fn cstr(s: str) text = *(&s: *text);

type event = struct { time: int, status: int, a: int, b: int };
type track = struct { pos: int, end: int };
type reader = struct { data: text, pos: int, end: int };
let events: [32768]event = [event { ... }...];
let order: [32768]int = [0...];
let count: int = 0;
let duration: int = 0;
let cursor: int = 0;
let frame: int = 0;
let bias_l: int = 0;
let bias_r: int = 0;
let active = false;
let paused = false;
let repeat = false;
let volume: int = 64;
let bank_id: int = -1;
let bank: text = 0: uintptr: text;

fn take(r: *reader, n: int) int = {
	if (n > r.end-r.pos) return -1;
	let x = 0;
	for (let i = 0; i < n; i += 1) {
		if (x >= 8388608) return -1;
		x = x*256 + r.data[r.pos]: int;
		r.pos += 1;
	};
	return x;
};

fn variable(r: *reader) int = {
	let x = 0;
	for (let i = 0; i < 4; i += 1) {
		const b = take(r, 1);
		if (b < 0) return -1;
		x = x*128 + (b & 127);
		if (b < 128) return x;
	};
	return -1;
};

fn parse_track(r: *reader) bool = {
	let tick = 0, running = 0;
	for (r.pos < r.end) {
		const delta = variable(r);
		if (delta < 0 || delta > 16000000-tick || count == 32768) return false;
		tick += delta;
		let st = take(r, 1);
		if (st < 0) return false;
		let a = 0, b = 0;
		if (st >= 240) {
			if (st != 255 && st != 240 && st != 247) return false;
			const tag = if (st == 255) take(r, 1) else 0;
			const n = variable(r);
			if (tag < 0 || n < 0 || n > r.end-r.pos) return false;
			if (tag == 81) {
				if (n != 3) return false;
				a = take(r, 3);
				if (a <= 0) return false;
			} else r.pos += n;
			st = 0;
			running = 0;
			if (tag == 47) {
				if (n != 0) return false;
				r.pos = r.end;
			};
		} else {
			if (st < 128) {
				if (running == 0) return false;
				a = st;
				st = running;
			} else {
				running = st;
				a = take(r, 1);
			};
			if (st < 192 || st >= 224) b = take(r, 1);
			if (a < 0 || a > 127 || b < 0 || b > 127) return false;
		};
		events[count] = event { time = tick, status = st, a = a, b = b };
		count += 1;
	};
	return true;
};

// MUS groups simultaneous events, then gives a delay in 1/140 s. Keep
// absolute ticks so alternating half samples do not accumulate drift.
fn mus_word(data: text, pos: int) int =
	data[pos]: int + 256*data[pos+1]: int;

fn decode_mus(data: text, n: int) bool = {
	if (n < 16) return false;
	const span = mus_word(data, 4), start = mus_word(data, 6);
	if (start < 16+2*mus_word(data, 12) || start > n || span > n-start) return false;
	if (mus_word(data, 8) > 15 || mus_word(data, 10) > 15) return false;
	let r = reader { data = data, pos = start, end = start+span };
	const controls: [15]int = [0,32,1,7,10,11,91,93,64,67,120,123,126,127,121];
	let velocities: [16]int = [127...];
	let ticks: i64 = 0;
	count = 0;
	duration = 0;
	for (r.pos < r.end) {
		const desc = take(&r, 1);
		const kind = (desc/16) & 7;
		if (kind == 6) return count > 0 && duration > 0;
		if (count == 32768) return false;
		// Channel 15 carries drums. Leave MIDI channel 9 free for them.
		const src = desc & 15;
		const ch = if (src == 15) 9 else if (src >= 9) src+1 else src;
		let a = take(&r, 1), b = 0, status = 0;
		if (a < 0) return false;
		switch (kind) {
		case 0 =>
			if (a > 127) return false;
			status = 128;
		case 1 =>
			if (a >= 128) {
				const v = take(&r, 1);
				if (v < 0 || v > 127) return false;
				velocities[ch] = v;
				a -= 128;
			};
			b = velocities[ch];
			status = 144;
		case 2 =>
			b = a/2;
			a = (a & 1)*64;
			status = 224;
		case 3 =>
			if (a < 10 || a > 14) return false;
			a = controls[a];
			status = 176;
		case 4 =>
			const value = take(&r, 1);
			if (a > 9 || value < 0) return false;
			if (a == 0) {
				if (value > 127) return false;
				status = 192;
				a = value;
			} else {
				status = 176;
				a = controls[a];
				b = if (value > 127) 127 else value;
			};
		case => return false;
		};
		events[count] = event { time = duration, status = status+ch, a = a, b = b };
		order[count] = count;
		count += 1;
		if (desc >= 128) {
			const delta = variable(&r);
			if (delta < 0) return false;
			ticks += delta: i64;
			const stamp = ticks*22050/140;
			if (stamp > 2000000000) return false;
			duration = stamp: int;
		};
	};
	return false;
};

fn decode(data: text, n: int) bool = {
	let r = reader { data = data, pos = 0, end = n };
	const magic = take(&r, 4);
	if (magic == 0x4d55531a) return decode_mus(data, n);
	if (magic != 0x4d546864) return false;
	const header = take(&r, 4);
	if (header < 6 || header > n-8) return false;
	const format = take(&r, 2);
	const tracks = take(&r, 2);
	const division = take(&r, 2);
	if (format > 1 || tracks < 1 || tracks > 64 || division < 1 || division > 32767) return false;
	r.pos = 8 + header;
	let parts: [64]track = [track { ... }...];
	count = 0;
	for (let i = 0; i < tracks; i += 1) {
		if (take(&r, 4) != 0x4d54726b) return false;
		const span = take(&r, 4);
		if (span < 0 || span > n-r.pos) return false;
		r.end = r.pos + span;
		parts[i].pos = count;
		if (!parse_track(&r)) return false;
		parts[i].end = count;
		r.end = n;
	};
	// Keep elapsed time in tick-microseconds across tempo changes.
	let elapsed: i64 = 0, tempo: i64 = 500000;
	let last = 0;
	for (let i = 0; i < count; i += 1) {
		let first = -1, tick = 16000001;
		for (let j = 0; j < tracks; j += 1) {
			const k = parts[j].pos;
			if (k < parts[j].end && events[k].time < tick) {
				tick = events[k].time;
				first = j;
			};
		};
		if (first < 0) return false;
		const k = parts[first].pos;
		parts[first].pos += 1;
		order[i] = k;
		elapsed += ((tick-last): i64)*tempo;
		last = tick;
		const stamp = elapsed*22050 / ((division: i64)*1000000);
		if (stamp > 2000000000) return false;
		duration = stamp: int;
		events[k].time = duration;
		if (events[k].status == 0 && events[k].a != 0) tempo = events[k].a: i64;
	};
	return count > 0 && duration > 0;
};

// Two operators per GENMIDI voice. Phase wraps at 2^20, gain at unity is 4096.
type operator = struct {
	phase: int, step: int, multiple: int, flags: int, wave: int, gain: int,
	env: int, attack: int, decay: int, sustain: int, tail: int,
};
type voice = struct {
	state: int, channel: int, key: int, velocity: int, pitch: int, age: int,
	modulator: operator, carrier: operator, feedback: int, prior: int, additive: bool,
};
type channel = struct {
	program: int, level: int, pan: int, expression: int, bend: int, range: int,
	rpn: int, pedal: bool, vibrato: int,
};
let channels: [16]channel = [channel { ... }...];
let voices: [48]voice = [voice { ... }...];
let sine: [1024]int = [0...];
const mult: [16]int = [1,2,4,6,8,10,12,14,16,18,20,20,24,24,30,30];
const gains: [8]int = [4096,3756,3444,3158,2896,2656,2435,2233];
const octave: [12]int = [199063,210900,223441,236728,250804,265718,281518,298258,315993,334783,354691,375782];

fn frequency(k: int) int = (octave[k%12] * 2) >> (10-k/12);
fn tune(v: *voice) void = {
	const c = &channels[v.channel];
	let p = v.pitch + c.bend*c.range/64;
	if (p < 0) p = 0;
	if (p > 16256) p = 16256;
	const a = frequency(p/128);
	const step = a + (frequency(p/128+1)-a)*(p%128)/128;
	v.modulator.step = step*v.modulator.multiple/2;
	v.carrier.step = step*v.carrier.multiple/2;
};

fn configure(op: *operator, p: int) void = {
	const ad = bank[p+1]: int, sr = bank[p+2]: int;
	const level = bank[p+5]: int & 63;
	op.flags = bank[p]: int;
	op.multiple = mult[op.flags & 15];
	op.wave = bank[p+3]: int & 3;
	op.gain = gains[level%8] >> (level/8);
	op.env = 0;
	op.phase = 0;
	op.attack = 1 << (ad/16);
	op.decay = if (ad%16 == 0) 0 else 1 << (ad%16);
	op.sustain = if (sr/16 == 15) 0 else gains[(sr/16%2)*4]*8 >> (sr/32);
	op.tail = if (sr%16 < 4) 16 else 1 << (sr%16);
};

fn oscillator(op: *operator, shift: int, off: bool, lfo: int, depth: int) int = {
	if (!off && op.attack != 0) {
		op.env += op.attack;
		if (op.env >= 32768) {
			op.env = 32768;
			op.attack = 0;
		};
	} else {
		let speed = op.decay;
		if (off || (op.env <= op.sustain && (op.flags & 32) == 0)) speed = op.tail
		else if (op.env <= op.sustain) speed = 0;
		op.env -= (op.env*speed + 262143)/262144;
	};
	let step = op.step;
	if ((op.flags & 64) != 0 || depth != 0) step += (step/2048)*lfo;
	op.phase = (op.phase+step) & 1048575;
	const x = (op.phase/1024 + shift) & 1023;
	let y = sine[x];
	if (op.wave == 1 && y < 0) y = 0;
	if (op.wave >= 2 && y < 0) y = -y;
	if (op.wave == 3 && (x & 256) != 0) y = 0;
	if ((op.flags & 128) != 0) y = y*(240+lfo)/256;
	return y*(op.env*op.gain/32768)/4096;
};

fn note(ch: int, key: int, velocity: int) void = {
	const c = &channels[ch];
	let patch = c.program;
	if (ch == 9) {
		if (key < 35 || key > 81) return;
		patch = 128 + key-35;
	};
	const base = 8 + 36*patch;
	const flags = bank[base]: int;
	const layers = if ((flags & 4) != 0) 2 else 1;
	for (let layer = 0; layer < layers; layer += 1) {
		let v = &voices[0];
		for (let i = 0; i < 48; i += 1) {
			const slot = &voices[i];
			if (slot.state == 0) {
				v = slot;
				break;
			};
			if (slot.state > v.state || (slot.state == v.state && slot.age < v.age)) v = slot;
		};
		const p = base + 4 + layer*16;
		const shift = (bank[p+14]: int + 256*bank[p+15]: int): i16: int;
		const pitch = if ((flags & 1) != 0) bank[base+3]: int else key+shift;
		v.state = 1;
		v.age = frame;
		v.channel = ch;
		v.key = key;
		v.velocity = velocity;
		v.pitch = (pitch+12)*128;
		if (layer != 0) v.pitch += (bank[base+2]: int - 128)/2;
		v.prior = 0;
		v.additive = (bank[p+6] & 1) != 0;
		v.feedback = 1 << ((bank[p+6]: int / 2) & 7);
		configure(&v.modulator, p);
		configure(&v.carrier, p+7);
		tune(v);
	};
};

fn reset_channel(c: *channel) void = {
	*c = channel { level = 100, pan = 64, expression = 127, range = 2, rpn = 16383, ... };
};

fn dispatch(e: *event) void = {
	const cmd = e.status / 16, ch = e.status%16;
	const a = e.a, b = e.b;
	const c = &channels[ch];
	if (cmd == 9 && b != 0) {
		note(ch, a, b);
		return;
	};
	if (cmd == 12) c.program = a;
	if (cmd == 14) c.bend = a + b*128 - 8192;
	if (cmd == 11) {
		switch (a) {
		case 1 => c.vibrato = b;
		case 7 => c.level = b;
		case 10 => c.pan = b;
		case 11 => c.expression = b;
		case 64 => c.pedal = b >= 64;
		case 100 => c.rpn = c.rpn/128*128 + b;
		case 101 => c.rpn = b*128 + c.rpn%128;
		case 6 => if (c.rpn == 0) c.range = b;
		case 121 =>
			const patch = c.program;
			reset_channel(c);
			c.program = patch;
		case => void;
		};
	};
	for (let i = 0; i < 48; i += 1) {
		const v = &voices[i];
		if (v.state == 0 || v.channel != ch) continue;
		if (((cmd == 8 || cmd == 9) && a == v.key) || (cmd == 11 && a == 123))
			v.state = if (c.pedal) 2 else 3;
		if (v.state == 2 && !c.pedal) v.state = 3;
		if (cmd == 11 && a == 120) v.state = 0;
		if (cmd == 14 || (cmd == 11 && (a == 6 || a == 121))) tune(v);
	};
};

fn rewind() void = {
	cursor = 0;
	frame = 0;
	bias_l = 0;
	bias_r = 0;
	for (let i = 0; i < 16; i += 1) reset_channel(&channels[i]);
	for (let i = 0; i < 48; i += 1) voices[i].state = 0;
};

export @symbol("DoomMusicFrame") fn render(left: *int, right: *int) void = {
	*left = 0;
	*right = 0;
	if (!active || paused) return;
	for (cursor < count && events[order[cursor]].time <= frame) {
		dispatch(&events[order[cursor]]);
		cursor += 1;
	};
	let lfo = (frame/128)%64;
	if (lfo > 32) lfo = 64-lfo;
	lfo -= 16;
	for (let i = 0; i < 48; i += 1) {
		const v = &voices[i];
		if (v.state == 0) continue;
		const c = &channels[v.channel];
		const mod = oscillator(&v.modulator, v.prior*v.feedback/1024, v.state == 3, lfo, c.vibrato);
		v.prior = mod;
		let y = oscillator(&v.carrier, if (v.additive) 0 else mod/4, v.state == 3, lfo, c.vibrato);
		if (v.additive) y += mod;
		if (v.carrier.env == 0 && (!v.additive || v.modulator.env == 0)) v.state = 0;
		y = (y*v.velocity*c.level/16384)*c.expression/128;
		*left += y*(127-c.pan)/64;
		*right += y*c.pan/64;
	};
	// Block DC from the rectified waveforms before scaling the stereo pair.
	*left -= bias_l/256;
	*right -= bias_r/256;
	bias_l += *left;
	bias_r += *right;
	*left = *left*volume/128;
	*right = *right*volume/128;
	frame += 1;
	if (frame >= duration) {
		if (repeat) rewind() else active = false;
	};
};

export @symbol("I_InitMusic") fn init_music() void = {
	if (bank_id >= 0) return;
	if (option(cstr("-nosound\0")) != 0 || option(cstr("-nomusic\0")) != 0) return;
	const id = lookup(cstr("GENMIDI\0"));
	if (id < 0 || length(id) < 6308) return;
	bank = cache(id, 1);
	const magic = cstr("#OPL_II#\0");
	for (let i = 0; i < 8; i += 1) {
		if (bank[i] != magic[i]) {
			release(id);
			return;
		};
	};
	bank_id = id;
	for (let i = 0; i < 1024; i += 1) {
		const x = i%512;
		const y = x*(512-x)/4;
		const amp = (y - y*(16384-y)/72818)/4;
		sine[i] = if (i < 512) amp else -amp;
	};
};
export @symbol("I_ShutdownMusic") fn shutdown_music() void = {
	active = false;
	if (bank_id >= 0) release(bank_id);
	bank_id = -1;
};
export @symbol("I_SetMusicVolume") fn music_volume(n: int) void = {
	if (n >= 0 && n <= 127) volume = n;
};
export @symbol("I_PauseSong") fn pause() void = { paused = true; };
export @symbol("I_ResumeSong") fn resume() void = { paused = false; };
export @symbol("I_RegisterSong") fn song(data: nullable *opaque, n: int) nullable *opaque = {
	active = false;
	if (bank_id < 0 || data == null || n < 14 || n > 16777216) return null;
	if (!decode((data as *opaque): text, n)) return null;
	return &events;
};
export @symbol("I_UnRegisterSong") fn discard(handle: nullable *opaque) void = {
	_ = handle;
	active = false;
	count = 0;
};
export @symbol("I_PlaySong") fn play(handle: nullable *opaque, looping: int) void = {
	if (handle == null || count == 0 || bank_id < 0) return;
	rewind();
	paused = false;
	repeat = looping != 0;
	active = true;
};
export @symbol("I_StopSong") fn stop_music() void = { active = false; };
export @symbol("I_MusicIsPlaying") fn music_playing() int = if (active) 1 else 0;
