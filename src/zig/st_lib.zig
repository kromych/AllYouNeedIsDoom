// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const bar_y = 200 - 32;
const Patch = extern struct {
    width: i16,
    height: i16,
    left: i16,
    top: i16,

    fn restore(self: *const Patch, x: i32, y: i32) void {
        const left = x - self.left;
        const top = y - self.top;
        V_CopyRect(left, top - bar_y, st_backing_screen, self.width, self.height, left, top);
    }
};
const Images = [*]*Patch;
const Number = extern struct {
    x: i32,
    y: i32,
    width: i32,
    old: i32,
    value: *const i32,
    on: *const i32,
    digits: Images,
    data: c_int,

    fn draw(self: *Number) void {
        const w: i32 = self.digits[0].width;
        const h: i32 = self.digits[0].height;
        self.old = self.value.*;
        const clamped = switch (self.width) {
            2 => @max(-9, self.old),
            3 => @max(-99, self.old),
            else => self.old,
        };
        var value: u32 = @abs(clamped);
        const left = self.x - self.width * w;
        if (self.y < bar_y) I_Error("drawNum: n->y - ST_Y < 0");
        V_CopyRect(left, self.y - bar_y, st_backing_screen, self.width * w, h, left, self.y);
        if (value == 1994) return;

        var x = self.x;
        if (value == 0) V_DrawPatch(x - w, self.y, self.digits[0]);
        var places = self.width;
        while (value != 0 and places != 0) : (places -= 1) {
            x -= w;
            V_DrawPatch(x, self.y, self.digits[value % 10]);
            value /= 10;
        }
        if (self.old < 0) V_DrawPatch(x - 8, self.y, sttminus);
    }
};
const Percent = extern struct { num: Number, sign: *Patch };
const Icon = extern struct {
    x: i32,
    y: i32,
    old: i32,
    value: *const i32,
    on: *const i32,
    images: Images,
    data: c_int,
};
const Indicator = extern struct {
    x: i32,
    y: i32,
    old: i32,
    value: *const i32,
    on: *const i32,
    image: *Patch,
    data: c_int,
};

extern var st_backing_screen: [*]u8;
extern fn V_CopyRect(sx: i32, sy: i32, src: [*]u8, w: i32, h: i32, x: i32, y: i32) void;
extern fn V_DrawPatch(x: i32, y: i32, image: *Patch) void;
extern fn I_Error(message: [*:0]const u8, ...) noreturn;
extern fn W_CacheLumpName(name: [*:0]const u8, tag: c_int) *Patch;
export var sttminus: *Patch = undefined;

export fn STlib_init() void {
    sttminus = W_CacheLumpName("STTMINUS", 1);
}

export fn STlib_initNum(n: *Number, x: i32, y: i32, digits: Images, value: *const i32, on: *const i32, width: i32) void {
    n.x = x;
    n.y = y;
    n.width = width;
    n.old = 0;
    n.value = value;
    n.on = on;
    n.digits = digits;
}

export fn STlib_drawNum(n: *Number, _: i32) void {
    n.draw();
}

export fn STlib_updateNum(n: *Number, _: i32) void {
    if (n.on.* != 0) n.draw();
}

export fn STlib_initPercent(p: *Percent, x: i32, y: i32, digits: Images, value: *const i32, on: *const i32, sign: *Patch) void {
    STlib_initNum(&p.num, x, y, digits, value, on, 3);
    p.sign = sign;
}

export fn STlib_updatePercent(p: *Percent, refresh: i32) void {
    if (p.num.on.* == 0) return;
    if (refresh != 0) V_DrawPatch(p.num.x, p.num.y, p.sign);
    p.num.draw();
}

export fn STlib_initMultIcon(i: *Icon, x: i32, y: i32, images: Images, value: *const i32, on: *const i32) void {
    i.x = x;
    i.y = y;
    i.old = -1;
    i.value = value;
    i.on = on;
    i.images = images;
}

export fn STlib_updateMultIcon(i: *Icon, refresh: i32) void {
    if (i.on.* == 0 or i.value.* == -1) return;
    if (refresh == 0 and i.old == i.value.*) return;
    if (i.old != -1) {
        const prev = i.images[@intCast(i.old)];
        if (i.y - prev.top < bar_y) I_Error("updateMultIcon: y - ST_Y < 0");
        prev.restore(i.x, i.y);
    }
    V_DrawPatch(i.x, i.y, i.images[@intCast(i.value.*)]);
    i.old = i.value.*;
}

export fn STlib_initBinIcon(b: *Indicator, x: i32, y: i32, image: *Patch, value: *const i32, on: *const i32) void {
    b.x = x;
    b.y = y;
    b.old = 0;
    b.value = value;
    b.on = on;
    b.image = image;
}

export fn STlib_updateBinIcon(b: *Indicator, refresh: i32) void {
    if (b.on.* == 0 or (refresh == 0 and b.old == b.value.*)) return;
    if (b.y - b.image.top < bar_y) I_Error("updateBinIcon: y - ST_Y < 0");
    if (b.value.* != 0) {
        V_DrawPatch(b.x, b.y, b.image);
    } else {
        b.image.restore(b.x, b.y);
    }
    b.old = b.value.*;
}
