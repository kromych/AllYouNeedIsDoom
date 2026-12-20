// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const width = 320;
const cursor = '_';
const Glyph = extern struct { width: i16, height: i16 };
const Font = [*]*const Glyph;
const Text = [*:0]const u8;

extern var automapactive: c_int;
extern var viewwindowx: i32;
extern var viewwindowy: i32;
extern var viewwidth: i32;
extern var viewheight: i32;
extern fn V_DrawPatchDirect(x: i32, y: i32, patch: *const Glyph) void;
extern fn R_VideoErase(start: u32, count: i32) void;
extern fn toupper(ch: c_int) c_int;

const Line = extern struct {
    x: i32,
    y: i32,
    font: Font,
    first: i32,
    text: [81]u8,
    len: i32,
    dirty: i32,

    fn append(self: *Line, text: Text) void {
        var i: usize = 0;
        while (text[i] != 0) : (i += 1) {
            if (HUlib_addCharToTextLine(self, text[i]) == 0) break;
        }
    }

    fn glyph(self: *const Line, ch: i32) *const Glyph {
        return self.font[@intCast(ch - self.first)];
    }

    fn hide(self: *Line, just_hidden: bool) void {
        if (just_hidden) self.dirty = 4;
        HUlib_eraseTextLine(self);
    }
};

const History = extern struct {
    rows: [4]Line,
    height: i32,
    current: i32,
    on: *const c_int,
    visible: c_int,

    fn recent(self: *History, age: i32) *Line {
        const index = @mod(self.current + self.height - age, self.height);
        return &self.rows[@intCast(index)];
    }
};

const Prompt = extern struct {
    row: Line,
    margin: i32,
    on: *const c_int,
    visible: c_int,
};

export fn HUlib_init() void {}

export fn HUlib_clearTextLine(l: *Line) void {
    l.len = 0;
    l.text[0] = 0;
    l.dirty = 1;
}

export fn HUlib_initTextLine(l: *Line, x: i32, y: i32, font: Font, first: i32) void {
    l.x = x;
    l.y = y;
    l.font = font;
    l.first = first;
    HUlib_clearTextLine(l);
}

export fn HUlib_addCharToTextLine(l: *Line, ch: u8) c_int {
    if (l.len == l.text.len - 1) return 0;
    l.text[@intCast(l.len)] = ch;
    l.len += 1;
    l.text[@intCast(l.len)] = 0;
    l.dirty = 4;
    return 1;
}

export fn HUlib_delCharFromTextLine(l: *Line) c_int {
    if (l.len == 0) return 0;
    l.len -= 1;
    l.text[@intCast(l.len)] = 0;
    l.dirty = 4;
    return 1;
}

export fn HUlib_drawTextLine(l: *const Line, draw_cursor: c_int) void {
    var x = l.x;
    for (l.text[0..@intCast(l.len)]) |raw| {
        const ch = toupper(raw);
        if (ch == ' ' or ch < l.first or ch > cursor) {
            x += 4;
            if (x >= width) break;
            continue;
        }
        const image = l.glyph(ch);
        if (x + image.width > width) break;
        V_DrawPatchDirect(x, l.y, image);
        x += image.width;
    }
    if (draw_cursor != 0) {
        const image = l.glyph(cursor);
        if (x + image.width <= width) V_DrawPatchDirect(x, l.y, image);
    }
}

export fn HUlib_eraseTextLine(l: *Line) void {
    if (l.dirty == 0) return;
    l.dirty -= 1;
    if (automapactive != 0 or viewwindowx == 0) return;

    const bottom = l.y + l.font[0].height;
    var y = l.y;
    while (y <= bottom) : (y += 1) {
        const start = y * width;
        if (y < viewwindowy or y >= viewwindowy + viewheight) {
            R_VideoErase(@intCast(start), width);
        } else {
            R_VideoErase(@intCast(start), viewwindowx);
            R_VideoErase(@intCast(start + viewwindowx + viewwidth), viewwindowx);
        }
    }
}

export fn HUlib_initSText(s: *History, x: i32, y: i32, h: i32, font: Font, first: i32, on: *const c_int) void {
    s.height = h;
    s.current = 0;
    s.on = on;
    s.visible = 1;
    const spacing: i32 = font[0].height + 1;
    var i: i32 = 0;
    while (i < h) : (i += 1) {
        HUlib_initTextLine(&s.rows[@intCast(i)], x, y - i * spacing, font, first);
    }
}

export fn HUlib_addLineToSText(s: *History) void {
    s.current = @mod(s.current + 1, s.height);
    HUlib_clearTextLine(s.recent(0));
    for (s.rows[0..@intCast(s.height)]) |*row| row.dirty = 4;
}

export fn HUlib_addMessageToSText(s: *History, prefix: ?Text, message: Text) void {
    HUlib_addLineToSText(s);
    const row = s.recent(0);
    if (prefix) |p| row.append(p);
    row.append(message);
}

export fn HUlib_drawSText(s: *History) void {
    if (s.on.* == 0) return;
    var i: i32 = 0;
    while (i < s.height) : (i += 1) HUlib_drawTextLine(s.recent(i), 0);
}

export fn HUlib_eraseSText(s: *History) void {
    for (s.rows[0..@intCast(s.height)]) |*row| row.hide(s.visible != 0 and s.on.* == 0);
    s.visible = s.on.*;
}

export fn HUlib_initIText(p: *Prompt, x: i32, y: i32, font: Font, first: i32, on: *const c_int) void {
    p.margin = 0;
    p.on = on;
    p.visible = 1;
    HUlib_initTextLine(&p.row, x, y, font, first);
}

export fn HUlib_delCharFromIText(p: *Prompt) void {
    if (p.row.len > p.margin) _ = HUlib_delCharFromTextLine(&p.row);
}

export fn HUlib_eraseLineFromIText(p: *Prompt) void {
    while (p.row.len > p.margin) HUlib_delCharFromIText(p);
}

export fn HUlib_resetIText(p: *Prompt) void {
    p.margin = 0;
    HUlib_clearTextLine(&p.row);
}

export fn HUlib_addPrefixToIText(p: *Prompt, prefix: Text) void {
    p.row.append(prefix);
    p.margin = p.row.len;
}

export fn HUlib_keyInIText(p: *Prompt, raw: u8) c_int {
    const ch = toupper(raw);
    switch (ch) {
        ' '...cursor => _ = HUlib_addCharToTextLine(&p.row, @intCast(ch)),
        127 => HUlib_delCharFromIText(p),
        13 => {},
        else => return 0,
    }
    return 1;
}

export fn HUlib_drawIText(p: *Prompt) void {
    if (p.on.* != 0) HUlib_drawTextLine(&p.row, 1);
}

export fn HUlib_eraseIText(p: *Prompt) void {
    p.row.hide(p.visible != 0 and p.on.* == 0);
    p.visible = p.on.*;
}
