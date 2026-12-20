// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const magic = 0x1d4a11;
const permanent = 1;
const free = 4;
const purge = 7;
const min_fragment = 64;
const Owner = ?*?*anyopaque;
const File = *anyopaque;

const Block = extern struct {
    bytes: i32,
    user: Owner,
    tag: i32,
    id: i32,
    next: *Block,
    prev: *Block,

    fn header(p: *anyopaque) *Block {
        return @ptrFromInt(@intFromPtr(p) - @sizeOf(Block));
    }

    fn data(self: *Block) *anyopaque {
        return @ptrFromInt(@intFromPtr(self) + @sizeOf(Block));
    }

    fn after(self: *Block, bytes: i32) *Block {
        const offset: usize = @intCast(bytes);
        return @ptrFromInt(@intFromPtr(self) + offset);
    }

    fn mergeNext(self: *Block) void {
        const other = self.next;
        self.bytes += other.bytes;
        self.next = other.next;
        self.next.prev = self;
        if (mainzone.rover == other) mainzone.rover = self;
    }

    fn split(self: *Block, bytes: i32) void {
        const extra = self.bytes - bytes;
        if (extra <= min_fragment) return;
        const tail = self.after(bytes);
        tail.bytes = extra;
        tail.tag = free;
        tail.user = null;
        tail.prev = self;
        tail.next = self.next;
        tail.next.prev = tail;
        self.next = tail;
        self.bytes = bytes;
    }
};

const Zone = extern struct {
    bytes: i32,
    head: Block,
    rover: *Block,

    fn find(self: *Zone, bytes: i32) *Block {
        var base = self.rover;
        if (base.prev.tag == free) base = base.prev;
        const start = base.prev;
        var cursor = base;
        while (true) {
            if (cursor == start) DoomErrorInt("Z_Malloc: failed on allocation of %i bytes", bytes);
            if (cursor.tag == free) {
                cursor = cursor.next;
            } else if (cursor.tag < purge) {
                cursor = cursor.next;
                base = cursor;
            } else {
                // The purge may merge both neighbors. Keep the predecessor.
                const before = base.prev;
                Z_Free(cursor.data());
                base = before.next;
                cursor = base.next;
            }
            if (base.tag == free and base.bytes >= bytes) return base;
        }
    }
};
export var mainzone: *Zone = undefined;
extern fn I_ZoneBase(bytes: *i32) *Zone;
extern fn DoomErrorAt(format: [*:0]const u8, value: [*:0]const u8, line: i32) noreturn;
extern fn DoomErrorText(format: [*:0]const u8, value: [*]const u8) noreturn;
extern fn DoomErrorInt(format: [*:0]const u8, value: i32) noreturn;
extern fn I_Error(fmt: [*:0]const u8, ...) noreturn;
extern fn printf(fmt: [*:0]const u8, ...) c_int;
extern fn fprintf(f: File, fmt: [*:0]const u8, ...) c_int;

export fn Z_ClearZone(z: *Zone) void {
    const first: *Block = @ptrFromInt(@intFromPtr(z) + @sizeOf(Zone));
    z.head.prev = first;
    z.head.next = first;
    z.head.user = @ptrCast(z);
    z.head.tag = permanent;
    z.rover = first;
    first.prev = &z.head;
    first.next = &z.head;
    first.tag = free;
    first.bytes = z.bytes - @sizeOf(Zone);
}

export fn Z_Init() void {
    var bytes: i32 = undefined;
    mainzone = I_ZoneBase(&bytes);
    mainzone.bytes = bytes;
    Z_ClearZone(mainzone);
}

export fn Z_Free(p: *anyopaque) void {
    var b = Block.header(p);
    if (b.id != magic) I_Error("Z_Free: freed a pointer without ZONEID");
    if (b.tag != free) {
        if (b.user) |owner| owner.* = null;
    }
    b.tag = free;
    b.user = null;
    b.id = 0;
    if (b.prev.tag == free) {
        b = b.prev;
        b.mergeNext();
    }
    if (b.next.tag == free) b.mergeNext();
}

export fn Z_Malloc(n: i32, tag: i32, user: Owner) *anyopaque {
    const mask: i32 = @sizeOf(usize) - 1;
    const bytes = ((n + mask) & ~mask) + @sizeOf(Block);
    const b = mainzone.find(bytes);
    b.split(bytes);
    if (user == null and tag >= purge) I_Error("Z_Malloc: an owner is required for purgable blocks");
    b.user = user;
    b.tag = tag;
    const p = b.data();
    if (user) |owner| owner.* = p;
    mainzone.rover = b.next;
    b.id = magic;
    return p;
}

export fn Z_FreeTags(low: i32, high: i32) void {
    const head = &mainzone.head;
    var b = head.next;
    while (b != head) {
        const next = b.next;
        if (b.tag != free and b.tag >= low and b.tag <= high) Z_Free(b.data());
        b = next;
    }
}

export fn Z_ChangeTag2(p: *anyopaque, tag: i32, file: [*:0]const u8, line: i32) void {
    const b = Block.header(p);
    if (b.id != magic) DoomErrorAt("%s:%i: Z_ChangeTag: block without a ZONEID!", file, line);
    if (tag >= purge and b.user == null)
        DoomErrorAt("%s:%i: Z_ChangeTag: an owner is required for purgable blocks", file, line);
    b.tag = tag;
}

export fn Z_ChangeUser(p: *anyopaque, user: *?*anyopaque) void {
    const b = Block.header(p);
    if (b.id != magic) I_Error("Z_ChangeUser: Tried to change user for invalid block!");
    b.user = user;
    user.* = p;
}

export fn Z_FreeMemory() i32 {
    var total: i32 = 0;
    const head = &mainzone.head;
    var b = head.next;
    while (b != head) : (b = b.next) {
        if (b.tag == free or b.tag >= purge) total += b.bytes;
    }
    return total;
}

export fn Z_ZoneSize() u32 {
    return @intCast(mainzone.bytes);
}

fn report(file: ?File, strict: bool, msg: [*:0]const u8) void {
    if (strict) DoomErrorText("Z_CheckHeap: %s\n", msg);
    if (file) |f| {
        _ = fprintf(f, "ERROR: %s\n", msg);
    } else {
        _ = printf("ERROR: %s\n", msg);
    }
}

fn inspect(file: ?File, low: i32, high: i32, strict: bool) void {
    const title = "zone size: %i  location: %p\n";
    const row = "block:%p    size:%7i    user:%p    tag:%3i\n";
    if (file) |f| {
        _ = fprintf(f, title, mainzone.bytes, mainzone);
    } else if (!strict) {
        _ = printf(title, mainzone.bytes, mainzone);
        _ = printf("tag range: %i to %i\n", low, high);
    }
    const head = &mainzone.head;
    var b = head.next;
    while (b != head) : (b = b.next) {
        if (file) |f| {
            _ = fprintf(f, row, b, b.bytes, b.user, b.tag);
        } else if (!strict and b.tag >= low and b.tag <= high) {
            _ = printf(row, b, b.bytes, b.user, b.tag);
        }
        if (b.next == head) break;
        if (b.after(b.bytes) != b.next) report(file, strict, "block size does not touch the next block");
        if (b.next.prev != b) report(file, strict, "next block doesn't have proper back link");
        if (b.tag == free and b.next.tag == free) report(file, strict, "two consecutive free blocks");
    }
}

export fn Z_CheckHeap() void {
    inspect(null, 0, 0, true);
}
export fn Z_DumpHeap(low: i32, high: i32) void {
    inspect(null, low, high, false);
}
export fn Z_FileDumpHeap(file: File) void {
    inspect(file, 0, 0, false);
}
