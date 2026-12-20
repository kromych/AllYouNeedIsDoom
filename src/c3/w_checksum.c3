// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::directory;

struct Entry
{
    char[8] name;
    void* file;
    uint position, length;
    void* cache;
    Entry* next;
}
struct Catalog { void** files; uint count; }
struct Context { uint[23] words; }

extern uint numlumps;
extern Entry* lumpinfo;
extern fn void* realloc(void* ptr, usz bytes);
extern fn void free(void* ptr);
extern fn void init(Context* c) @cname("SHA1_Init");
extern fn void update_name(Context* c, char* name) @cname("SHA1_UpdateString");
extern fn void update(Context* c, uint n) @cname("SHA1_UpdateInt32");
extern fn void finish(char* out, Context* c) @cname("SHA1_Final");

fn uint Catalog.number(&self, void* handle)
{
    for (uint i = 0; i < self.count; i++)
    {
        if (self.files[i] == handle) return i;
    }
    uint index = self.count++;
    self.files = realloc(self.files, self.count * usz.sizeof);
    self.files[index] = handle;
    return index;
}

fn void checksum(char* out) @export("W_Checksum")
{
    Context c;
    Catalog d = { null, 0 };
    defer free(d.files);
    init(&c);
    for (uint i = 0; i < numlumps; i++)
    {
        Entry* entry = &lumpinfo[i];
        char[9] name;
        for (usz j = 0; j < entry.name.len; j++) name[j] = entry.name[j];
        name[8] = 0;
        update_name(&c, &name[0]);
        update(&c, d.number(entry.file));
        update(&c, entry.position);
        update(&c, entry.length);
    }
    finish(out, &c);
}
