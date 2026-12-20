// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type cstring = *[*]u8;
export let myargc: int = 0;
export let myargv: *[*]cstring = 0: uintptr: *[*]cstring;
@symbol("strcasecmp") fn compare(a: cstring, b: cstring) int;

export @symbol("M_CheckParmWithArgs") fn find(name: cstring, required: int) int = {
	for (let i = 1; i < myargc - required; i += 1) {
		if (compare(name, myargv[i]) == 0) return i;
	};
	return 0;
};

export @symbol("M_CheckParm") fn index(name: cstring) int = find(name, 0);
export @symbol("M_ParmExists") fn has(name: cstring) int =
	if (index(name) != 0) 1 else 0;

// config.h disables the ORIGCODE response-file loader.
export @symbol("M_FindResponseFile") fn expand() void = void;

@symbol("DoomPathSeparator") fn separator() int;
export @symbol("M_GetExecutableName") fn executable() cstring = {
	const path = myargv[0];
	let start = 0z;
	const sep = separator(): u8;
	for (let i = 0z; path[i] != 0; i += 1) {
		if (path[i] == sep) start = i + 1;
	};
	return &path[start]: cstring;
};

@symbol("D_TryFindWADByName") fn locate(path: cstring) cstring;
@symbol("W_AddFile") fn add_file(path: cstring) nullable *opaque;
@symbol("printf") fn print(fmt: cstring, ...) int;
fn cstr(s: str) cstring = *(&s: *cstring);

@symbol("I_Error") fn fail(msg: cstring, ...) never;

export @symbol("W_ParseCommandLine") fn load_files() int = {
	let modified = 0;
	let loading = false;
	for (let i = 1; i < myargc; i += 1) {
		const arg = myargv[i];
		if (arg[0] == '-' || !loading) {
			loading = compare(arg, cstr("-file\0")) == 0;
			if (loading && (i+1 == myargc || myargv[i+1][0] == '-'))
				fail(cstr("-file requires a filename\0"));
			continue;
		};
		if (arg[0] == 0) fail(cstr("-file requires a filename\0"));
		const path = locate(arg);
		print(cstr(" adding %s\n\0"), path);
		if (add_file(path) == null) fail(cstr("Cannot load -file '%s'\0"), path);
		modified = 1;
	};
	return modified;
};
