// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::memio;

struct Stream
{
    char* data;
    usz length, capacity;
    uint pos;
    int writing;
}

extern fn void* alloc(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* data) @cname("Z_Free");
extern fn void* memcpy(void* dst, void* src, usz n);
extern fn int printf(char* fmt, ...);

fn Stream* reader(char* data, usz n) @export("mem_fopen_read")
{
    Stream* s = alloc(Stream.sizeof, 1, null);
    *s = { data, n, 0, 0, 0 };
    return s;
}

fn usz read(void* buf, usz width, usz count, Stream* s) @export("mem_fread")
{
    if (s.writing)
    {
        printf("not a read stream\n");
        return usz.max;
    }
    usz left = s.length - s.pos;
    if (width && count > left / width) count = left / width;
    usz n = count * width;
    if (n) memcpy(buf, s.data + s.pos, n);
    s.pos += (uint)n;
    return count;
}

fn Stream* writer() @export("mem_fopen_write")
{
    Stream* s = alloc(Stream.sizeof, 1, null);
    *s = { alloc(1024, 1, null), 0, 1024, 0, 1 };
    return s;
}

fn usz write(void* buf, usz width, usz count, Stream* s) @export("mem_fwrite")
{
    if (!s.writing) return usz.max;
    usz n = count * width;
    while (n > s.capacity - s.pos)
    {
        char* next = alloc((int)(2 * s.capacity), 1, null);
        memcpy(next, s.data, s.capacity);
        release(s.data);
        s.data = next;
        s.capacity *= 2;
    }
    if (n) memcpy(s.data + s.pos, buf, n);
    s.pos += (uint)n;
    if (s.pos > s.length) s.length = s.pos;
    return count;
}

fn void buffer(Stream* s, char** data, usz* n) @export("mem_get_buf")
{
    *data = s.data;
    *n = s.length;
}

fn void close(Stream* s) @export("mem_fclose")
{
    if (s.writing) release(s.data);
    release(s);
}

fn long tell(Stream* s) @export("mem_ftell") => s.pos;

fn int seek(Stream* s, long delta, int origin) @export("mem_fseek")
{
    uint pos = (uint)delta;
    switch (origin)
    {
        case 0: break;
        case 1: pos += s.pos;
        case 2: pos += (uint)s.length;
        default: return -1;
    }
    if (pos >= s.length)
    {
        printf("Error seeking to %i\n", (int)pos);
        return -1;
    }
    s.pos = pos;
    return 0;
}
