// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type message = nullable *[*]const u8;
export let doom1_endmsg: [8]message = [null...];
export let doom2_endmsg: [8]message = [null...];

export @symbol("D_InitQuitMessages") fn init_messages() void = {
	const first: [8]str = [
		"are you sure you want to\nquit this great game?\0",
		"please don't leave, there's more\ndemons to toast!\0",
		"let's beat it -- this is turning\ninto a bloodbath!\0",
		"i wouldn't leave if i were you.\ndos is much worse.\0",
		"you're trying to say you like dos\nbetter than me, right?\0",
		"don't leave yet -- there's a\ndemon around that corner!\0",
		"ya know, next time you come in here\ni'm gonna toast ya.\0",
		"go ahead and leave. see if i care.\0",
	];
	const second: [8]str = [
		first[0],
		"you want to quit?\nthen, thou hast lost an eighth!\0",
		"don't go now, there's a \ndimensional shambler waiting\nat the dos prompt!\0",
		"get outta here and go back\nto your boring programs.\0",
		"if i were your boss, i'd \n deathmatch ya in a minute!\0",
		"look, bud. you leave now\nand you forfeit your body count!\0",
		"just leave. when you come\nback, i'll be waiting with a bat.\0",
		"you're lucky i don't smack\nyou for thinking about leaving.\0",
	];
	for (let i = 0z; i < len(first); i += 1) {
		doom1_endmsg[i] = *(&first[i]: *message);
		doom2_endmsg[i] = *(&second[i]: *message);
	};
};
