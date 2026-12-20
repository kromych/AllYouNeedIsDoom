// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type event = struct {
	kind: int,
	data: [4]int,
};

let queue: [64]event = [event { ... }...];
let head: size = 0;
let tail: size = 0;

export @symbol("D_PostEvent") fn post(ev: *event) void = {
	queue[head] = *ev;
	head = (head + 1) % len(queue);
};

export @symbol("D_PopEvent") fn pop() nullable *event = {
	if (head == tail) return null;
	const ev = &queue[tail];
	tail = (tail + 1) % len(queue);
	return ev;
};

@symbol("DG_GetKey") fn read_key(pressed: *int, key: *u8) int;
@symbol("DesktopInputText") fn physical() int;
export let vanilla_keyboard_mapping: int = 1;
let shifts: int = 0;
def RSHIFT: u8 = 0xb6;

// Keep the DOS keyboard's unusual mappings for backslash, ^ and grave.
fn shifted(key: u8) int = {
	if (key >= 128) return 0;
	if (key >= 'a' && key <= 'z') return key: int - 32;
	if (key >= '0' && key <= '9') {
		const digits: [10]u8 = [')', '!', '@', '#', '$', '%', '^', '&', '*', '('];
		return digits[key - '0']: int;
	};
	switch (key) {
	case 39, '^' => return 34;
	case ',' => return '<';
	case '-' => return '_';
	case '.' => return '>';
	case '/' => return '?';
	case ';' => return ':';
	case '=' => return '+';
	case 92 => return '!';
	case 96 => return 39;
	case => return key: int;
	};
};

export @symbol("I_InitInput") fn init() void = void;

export @symbol("I_GetEvent") fn poll() void = {
	let pressed = 0;
	let key = 0u8;
	for (read_key(&pressed, &key) != 0) {
		const down = pressed != 0;
		if (key == RSHIFT) shifts += if (down) 1 else -1;
		if (key != 0) {
			let ev = event { kind = if (down) 0 else 1, ... };
			ev.data[0] = key: int;
			if (down) {
				// Keep letters available to cheat sequences when WASD is mapped to actions.
				const raw = physical();
				const ch = if (raw >= 0) raw: u8 else key;
				ev.data[1] = if (shifts > 0) shifted(ch) else ch: int;
			};
			post(&ev);
		};
		// Only one release may reach the menu per poll.
		if (!down) break;
	};
};
