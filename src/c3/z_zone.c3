// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::zone;

const int MAGIC = 0x1d4a11;
const int STATIC = 1;
const int FREE = 4;
const int PURGE = 7;
const int MIN_FRAGMENT = 64;

struct Block
{
    int bytes;
    void** user;
    int tag, id;
    Block* next;
    Block* prev;
}
struct Zone { int bytes; Block head; Block* rover; }
Zone* zone @export("mainzone");
extern fn Zone* arena(int* bytes) @cname("I_ZoneBase");
extern fn void report_at(char* format, char* file, int line) @cname("DoomErrorAt");
extern fn void report_text(char* format, char* value) @cname("DoomErrorText");
extern fn void report_int(char* format, int value) @cname("DoomErrorInt");
extern fn void fail(char* fmt, ...) @cname("I_Error");
extern fn int printf(char* fmt, ...);
extern fn int fprintf(void* file, char* fmt, ...);

fn Block* header(void* p) => (Block*)p - 1;
fn void* Block.data(&self) => self + 1;
fn Block* Block.after(&self, int bytes) => (Block*)((char*)self + bytes);

fn void clear(Zone* z) @export("Z_ClearZone")
{
    Block* first = (Block*)(z + 1);
    z.head.prev = z.head.next = first;
    z.head.user = (void**)z;
    z.head.tag = STATIC;
    z.rover = first;
    first.prev = first.next = &z.head;
    first.tag = FREE;
    first.bytes = z.bytes - (int)Zone::size;
}

fn void init() @export("Z_Init")
{
    int bytes;
    zone = arena(&bytes);
    zone.bytes = bytes;
    clear(zone);
}

fn void Block.merge_next(&self)
{
    Block* other = self.next;
    self.bytes += other.bytes;
    self.next = other.next;
    self.next.prev = self;
    if (zone.rover == other) zone.rover = self;
}

fn void release(void* p) @export("Z_Free")
{
    Block* b = header(p);
    if (b.id != MAGIC) fail("Z_Free: freed a pointer without ZONEID");
    if (b.tag != FREE && b.user) *b.user = null;
    b.tag = FREE;
    b.user = null;
    b.id = 0;
    if (b.prev.tag == FREE)
    {
        b = b.prev;
        b.merge_next();
    }
    if (b.next.tag == FREE) b.merge_next();
}

fn Block* find(int bytes)
{
    Block* base = zone.rover;
    if (base.prev.tag == FREE) base = base.prev;
    Block* start = base.prev;
    Block* cursor = base;
    while (true)
    {
        if (cursor == start) report_int("Z_Malloc: failed on allocation of %i bytes", bytes);
        if (cursor.tag == FREE)
        {
            cursor = cursor.next;
        }
        else if (cursor.tag < PURGE)
        {
            base = cursor = cursor.next;
        }
        else
        {
            // Purging may merge both neighbors. Remember the predecessor.
            Block* before = base.prev;
            release(cursor.data());
            base = before.next;
            cursor = base.next;
        }
        if (base.tag == FREE && base.bytes >= bytes) return base;
    }
}

fn void Block.split(&self, int bytes)
{
    int extra = self.bytes - bytes;
    if (extra <= MIN_FRAGMENT) return;
    Block* tail = self.after(bytes);
    tail.bytes = extra;
    tail.tag = FREE;
    tail.user = null;
    tail.prev = self;
    tail.next = self.next;
    tail.next.prev = tail;
    self.next = tail;
    self.bytes = bytes;
}

fn void* allocate(int n, int tag, void** user) @export("Z_Malloc")
{
    int mask = usz::size - 1;
    int bytes = ((n + mask) & ~mask) + (int)Block::size;
    Block* b = find(bytes);
    b.split(bytes);
    if (!user && tag >= PURGE) fail("Z_Malloc: an owner is required for purgable blocks");
    b.user = user;
    b.tag = tag;
    void* p = b.data();
    if (user) *user = p;
    zone.rover = b.next;
    b.id = MAGIC;
    return p;
}

fn void free_tags(int low, int high) @export("Z_FreeTags")
{
    Block* head = &zone.head;
    Block* b = head.next;
    while (b != head)
    {
        Block* next = b.next;
        if (b.tag != FREE && b.tag >= low && b.tag <= high) release(b.data());
        b = next;
    }
}

fn void change_tag(void* p, int tag, char* file, int line) @export("Z_ChangeTag2")
{
    Block* b = header(p);
    if (b.id != MAGIC) report_at("%s:%i: Z_ChangeTag: block without a ZONEID!", file, line);
    if (tag >= PURGE && !b.user)
    {
        report_at("%s:%i: Z_ChangeTag: an owner is required for purgable blocks", file, line);
    }
    b.tag = tag;
}

fn void change_user(void* p, void** user) @export("Z_ChangeUser")
{
    Block* b = header(p);
    if (b.id != MAGIC) fail("Z_ChangeUser: Tried to change user for invalid block!");
    b.user = user;
    *user = p;
}

fn int available() @export("Z_FreeMemory")
{
    int total = 0;
    Block* head = &zone.head;
    for (Block* b = head.next; b != head; b = b.next)
    {
        if (b.tag == FREE || b.tag >= PURGE) total += b.bytes;
    }
    return total;
}

fn uint capacity() @export("Z_ZoneSize") => (uint)zone.bytes;

fn void report(void* file, bool strict, char* msg)
{
    if (strict) report_text("Z_CheckHeap: %s\n", msg);
    if (file) { fprintf(file, "ERROR: %s\n", msg); }
    else { printf("ERROR: %s\n", msg); }
}

fn void inspect(void* file, int low, int high, bool strict)
{
    char* title = "zone size: %i  location: %p\n";
    char* row = "block:%p    size:%7i    user:%p    tag:%3i\n";
    if (file) { fprintf(file, title, zone.bytes, zone); }
    else if (!strict)
    {
        printf(title, zone.bytes, zone);
        printf("tag range: %i to %i\n", low, high);
    }
    Block* head = &zone.head;
    for (Block* b = head.next; b != head; b = b.next)
    {
        if (file) { fprintf(file, row, b, b.bytes, b.user, b.tag); }
        else if (!strict && b.tag >= low && b.tag <= high)
        {
            printf(row, b, b.bytes, b.user, b.tag);
        }
        if (b.next == head) break;
        if (b.after(b.bytes) != b.next) report(file, strict, "block size does not touch the next block");
        if (b.next.prev != b) report(file, strict, "next block doesn't have proper back link");
        if (b.tag == FREE && b.next.tag == FREE) report(file, strict, "two consecutive free blocks");
    }
}

fn void check() @export("Z_CheckHeap") => inspect(null, 0, 0, true);
fn void dump(int low, int high) @export("Z_DumpHeap") => inspect(null, low, high, false);
fn void file_dump(void* file) @export("Z_FileDumpHeap") => inspect(file, 0, 0, false);
