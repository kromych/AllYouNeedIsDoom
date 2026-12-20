// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::wad;

alias Open = fn File*(char*);
alias Close = fn void(File*);
alias Read = fn usz(File*, uint, void*, usz);
struct Backend
{
    Open open;
    Close close;
    Read read;
}
struct File
{
    Backend* methods;
    char* mapped;
    uint length;
}
struct Stream
{
    File wad;
    void* handle;
}

extern fn void* fopen(char* path, char* mode);
extern fn int fclose(void* file);
extern fn int fseek(void* file, long start, int origin);
extern fn usz fread(void* buf, usz width, usz count, void* file);
extern fn long length(void* file) @cname("M_FileLength");
extern fn void report(char* fmt, char* path) @cname("DoomErrorText");
extern fn void* alloc(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");

Backend stdio @export("stdc_wad_file") = { &open_stdio, &close_stdio, &read_stdio };

fn File* open_stdio(char* path)
{
    void* file = fopen(path, "rb");
    if (!file) return null;

    // Leave room for alignment and the zone header in signed byte counts.
    long n = length(file);
    if (n < 0 || n > 0x7fffff80) report("Invalid or unsupported file size for %s", path);
    Stream* s = alloc(Stream.sizeof, 1, null);
    s.wad = { &stdio, null, (uint)n };
    s.handle = file;
    return &s.wad;
}

fn void close_stdio(File* wad)
{
    Stream* s = (Stream*)wad;
    fclose(s.handle);
    release(s);
}

fn usz read_stdio(File* wad, uint start, void* buf, usz n)
{
    Stream* s = (Stream*)wad;
    if (fseek(s.handle, start, 0)) return 0;
    return fread(buf, 1, n, s.handle);
}

// The pinned config.h has only the stdio backend.
fn File* open(char* path) @export("W_OpenFile") => stdio.open(path);
fn void close(File* wad) @export("W_CloseFile") => wad.methods.close(wad);
fn usz read(File* wad, uint start, void* buf, usz n) @export("W_Read") =>
    wad.methods.read(wad, start, buf, n);
