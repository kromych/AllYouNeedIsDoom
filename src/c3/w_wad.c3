// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::archive;

// The two disk layouts have native byte order on the target.
struct Header { char[4] magic; uint count, start; }
struct Record { uint pos, length; char[8] name; }
struct File { void* methods; char* mapped; uint length; }
struct Entry
{
    char[8] name;
    File* file;
    uint pos, length;
    void* cache;
    Entry* next;
}

const int STATIC = 1;
const int CACHE = 8;
uint numlumps @export("numlumps");
Entry* lumpinfo @export("lumpinfo");
Entry** buckets;

extern fn File* open(char* path) @cname("W_OpenFile");
extern fn usz read(File* wad, uint offset, void* dst, usz n) @cname("W_Read");
extern fn void base(char* path, char* out) @cname("M_ExtractFileBase");
extern fn void* alloc(int n, int tag, void** owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");
extern fn void retag(void* p, int tag, char* file, int line) @cname("Z_ChangeTag2");
extern fn void reassign(void* p, void** owner) @cname("Z_ChangeUser");
extern fn void begin() @cname("I_BeginRead");
extern fn void end() @cname("I_EndRead");
extern fn void fail(char* format, ...) @cname("I_Error");
extern fn void error_text(char* fmt, char* value) @cname("DoomErrorText");
extern fn void error_pair(char* fmt, char* first, char* second) @cname("DoomErrorPair");
extern fn void* calloc(usz count, usz width);
extern fn void free(void* p);
extern fn usz strlen(char* path);
extern fn int strncmp(char* a, char* b, usz n);
extern fn int strcasecmp(char* a, char* b);
extern fn int strncasecmp(char* a, char* b, usz n);
extern fn char* strncpy(char* dst, char* src, usz n);
extern fn int toupper(int c);
extern fn int printf(char* fmt, ...);
extern fn int puts(char* text);

fn uint hash(char* name) @export("W_LumpNameHash")
{
    uint h = 5381;
    for (int i = 0; i < 8 && name[i]; i++)
    {
        h = ((h << 5) ^ h) ^ (uint)toupper(name[i]);
    }
    return h;
}

fn void extend(uint count)
{
    Entry* entries = calloc(count, Entry::size);
    if (!entries) fail("Couldn't realloc lumpinfo");
    for (uint i = 0; i < numlumps; i++)
    {
        Entry* e = &entries[i];
        *e = lumpinfo[i];
        if (e.cache) reassign(e.cache, &e.cache);
        if (e.next) e.next = entries + (e.next - lumpinfo);
    }
    free(lumpinfo);
    lumpinfo = entries;
    numlumps = count;
}

fn void discard_index()
{
    if (buckets) release(buckets);
    buckets = null;
}

extern fn void include_file(char* path) @cname("DoomIncludeFile");
fn File* add(char* path) @export("W_AddFile")
{
    File* wad = open(path);
    if (!wad)
    {
        printf(" couldn't open ");
        puts(path);
        return null;
    }
    usz n = strlen(path);
    uint count;
    Record* records;
    if (n >= 3 && !strcasecmp(path + n - 3, "wad"))
    {
        Header h;
        if (read(wad, 0, &h, Header::size) != Header::size)
        {
            error_text("Short WAD header in %s", path);
        }
        if (strncmp(&h.magic[0], "IWAD", 4) && strncmp(&h.magic[0], "PWAD", 4))
        {
            error_text("Wad file %s doesn't have IWAD or PWAD id", path);
        }
        if (h.start < Header::size || h.start > wad.length ||
            !h.count || h.count > (wad.length - h.start) / (uint)Record::size)
        {
            error_text("Invalid WAD directory in %s", path);
        }
        count = h.count;
        usz bytes = count * Record::size;
        records = alloc((int)bytes, STATIC, null);
        if (read(wad, h.start, records, bytes) != bytes)
        {
            error_text("Short WAD directory in %s", path);
        }
        include_file(path);
    }
    else
    {
        count = 1;
        records = alloc(Record::size, STATIC, null);
        records.pos = 0;
        records.length = wad.length;
        base(path, &records.name[0]);
    }
    uint first = numlumps;
    if (count > 33554432 - first) error_text("Too many lumps in %s", path);
    extend(first + count);
    for (uint i = 0; i < count; i++)
    {
        Record* r = &records[i];
        // Empty markers have no data and can carry arbitrary offsets.
        if (!r.length && r.pos > wad.length) r.pos = 0;
        if (r.pos > wad.length || r.length > wad.length - r.pos)
        {
            error_text("Invalid lump bounds in %s", path);
        }
        Entry* e = &lumpinfo[first + i];
        e.file = wad;
        e.pos = r.pos;
        e.length = r.length;
        strncpy(&e.name[0], &r.name[0], 8);
    }
    release(records);
    discard_index();
    return wad;
}

fn int count() @export("W_NumLumps") => (int)numlumps;

fn int lookup(char* name) @export("W_CheckNumForName")
{
    if (buckets)
    {
        for (Entry* e = buckets[hash(name) % numlumps]; e; e = e.next)
        {
            if (!strncasecmp(&e.name[0], name, 8)) return (int)(e - lumpinfo);
        }
    }
    else
    {
        for (int i = (int)numlumps - 1; i >= 0; i--)
        {
            if (!strncasecmp(&lumpinfo[i].name[0], name, 8)) return i;
        }
    }
    return -1;
}

fn int require_lump(char* name) @export("W_GetNumForName")
{
    int i = lookup(name);
    if (i < 0) fail("W_GetNumForName: lump not found!");
    return i;
}

fn bool matches(uint id, uint part, char* name)
{
    uint i = id + part;
    return i < numlumps && lumpinfo[i].file == lumpinfo[id].file &&
           !strncasecmp(&lumpinfo[i].name[0], name, 8);
}

fn void section(uint id, uint part, char* name, uint stride)
{
    char* map = &lumpinfo[id].name[0];
    if (!matches(id, part, name))
    {
        error_pair("Map %.8s is missing %s or has it out of order", map, name);
    }
    uint n = lumpinfo[id + part].length;
    // Only NODES and REJECT may be empty. LINEDEFS through SECTORS use 16-bit indices.
    if (n % stride || (!n && part != 7 && part != 9))
    {
        error_pair("Map %.8s has invalid %s data", map, name);
    }
    if (part >= 2 && part <= 8 && n > 32768 * stride)
    {
        error_pair("Map %.8s has too many %s for classic Doom", map, name);
    }
}

fn int get_map(char* name) @export("W_GetMap")
{
    int found = lookup(name);
    if (found < 0) error_text("Map %s not found", name);
    uint id = (uint)found;
    if (matches(id, 1, "TEXTMAP")) error_text("Map %s uses unsupported UDMF format (TEXTMAP)", name);
    if (matches(id, 11, "BEHAVIOR")) error_text("Map %s uses unsupported Hexen format (BEHAVIOR)", name);
    section(id, 1, "THINGS", 10);
    section(id, 2, "LINEDEFS", 14);
    section(id, 3, "SIDEDEFS", 30);
    section(id, 4, "VERTEXES", 4);
    section(id, 5, "SEGS", 12);
    section(id, 6, "SSECTORS", 4);
    section(id, 7, "NODES", 28);
    section(id, 8, "SECTORS", 26);
    section(id, 9, "REJECT", 1);
    section(id, 10, "BLOCKMAP", 2);
    return found;
}

fn int length(uint i) @export("W_LumpLength")
{
    if (i >= numlumps) fail("W_LumpLength: index >= numlumps");
    return (int)lumpinfo[i].length;
}

fn void read_lump(uint i, void* dst) @export("W_ReadLump")
{
    if (i >= numlumps) fail("W_ReadLump: index >= numlumps");
    Entry* e = &lumpinfo[i];
    begin();
    usz got = read(e.file, e.pos, dst, e.length);
    if (got < e.length) fail("W_ReadLump: short read");
    end();
}

fn void* cache(int i, int tag) @export("W_CacheLumpNum")
{
    if ((uint)i >= numlumps) fail("W_CacheLumpNum: index >= numlumps");
    Entry* e = &lumpinfo[i];
    if (e.file.mapped) return e.file.mapped + e.pos;
    if (e.cache)
    {
        retag(e.cache, tag, "w_wad.c", 410);
    }
    else
    {
        e.cache = alloc((int)e.length, tag, &e.cache);
        read_lump((uint)i, e.cache);
    }
    return e.cache;
}

fn void* cache_name(char* name, int tag) @export("W_CacheLumpName") =>
    cache(require_lump(name), tag);

fn void drop(int i) @export("W_ReleaseLumpNum")
{
    if ((uint)i >= numlumps) fail("W_ReleaseLumpNum: index >= numlumps");
    Entry* e = &lumpinfo[i];
    if (!e.file.mapped) retag(e.cache, CACHE, "w_wad.c", 461);
}

fn void drop_name(char* name) @export("W_ReleaseLumpName") => drop(require_lump(name));

fn void generate() @export("W_GenerateHashTable")
{
    discard_index();
    if (!numlumps) return;
    buckets = alloc((int)(numlumps * usz::size), STATIC, null);
    for (uint i = 0; i < numlumps; i++) buckets[i] = null;
    for (uint i = 0; i < numlumps; i++)
    {
        Entry* e = &lumpinfo[i];
        uint slot = hash(&e.name[0]) % numlumps;
        e.next = buckets[slot];
        buckets[slot] = e;
    }
}

fn void check_game(int mission) @export("W_CheckCorrectIWAD")
{
    if (mission != 0 && lookup("POSSA1") >= 0) fail("This IWAD requires a Doom engine.");
    if (mission != 6 && lookup("IMPXA1") >= 0) fail("This IWAD requires a Heretic engine.");
    if (mission != 7 && lookup("ETTNA1") >= 0) fail("This IWAD requires a Hexen engine.");
    if (mission != 8 && lookup("AGRDA1") >= 0) fail("This IWAD requires a Strife engine.");
}
