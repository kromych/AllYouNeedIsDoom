// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::hud_text;

const int WIDTH = 320;
const int CURSOR = 95;
const int LIMIT = 80;

struct Glyph
{
    short width, height;
}
struct Line
{
    int x, y;
    Glyph** font;
    int first;
    char[81] text;
    int count, dirty;
}
struct History
{
    Line[4] rows;
    int height, current;
    int* on;
    int visible;
}
struct Prompt
{
    Line row;
    int margin;
    int* on;
    int visible;
}

extern int automap @cname("automapactive");
extern int left @cname("viewwindowx");
extern int top @cname("viewwindowy");
extern int width @cname("viewwidth");
extern int height @cname("viewheight");
extern fn int toupper(int ch);
extern fn void paint(int x, int y, Glyph* patch) @cname("V_DrawPatchDirect");
extern fn void restore(int start, int bytes) @cname("R_VideoErase");

fn void init() @export("HUlib_init") {}

fn void clear(Line* l) @export("HUlib_clearTextLine")
{
    l.count = 0;
    l.text[0] = 0;
    l.dirty = 1;
}

fn void init_line(Line* l, int x, int y, Glyph** font, int first) @export("HUlib_initTextLine")
{
    l.x = x;
    l.y = y;
    l.font = font;
    l.first = first;
    clear(l);
}

fn int push(Line* l, char ch) @export("HUlib_addCharToTextLine")
{
    if (l.count == LIMIT) return 0;
    l.text[l.count++] = ch;
    l.text[l.count] = 0;
    l.dirty = 4;
    return 1;
}

fn int pop(Line* l) @export("HUlib_delCharFromTextLine")
{
    if (!l.count) return 0;
    l.text[--l.count] = 0;
    l.dirty = 4;
    return 1;
}

fn void append(Line* l, char* text)
{
    for (int i = 0; text[i]; i++)
    {
        if (!push(l, text[i])) break;
    }
}

fn void draw(Line* l, int cursor) @export("HUlib_drawTextLine")
{
    int x = l.x;
    for (int i = 0; i < l.count; i++)
    {
        int ch = toupper(l.text[i]);
        if (ch == 32 || ch < l.first || ch > CURSOR)
        {
            x += 4;
            if (x >= WIDTH) break;
            continue;
        }
        Glyph* g = l.font[ch - l.first];
        if (x + g.width > WIDTH) break;
        paint(x, l.y, g);
        x += g.width;
    }
    if (cursor)
    {
        Glyph* g = l.font[CURSOR - l.first];
        if (x + g.width <= WIDTH) paint(x, l.y, g);
    }
}

fn void erase(Line* l) @export("HUlib_eraseTextLine")
{
    if (!l.dirty) return;
    l.dirty--;
    if (automap || !left) return;

    // Above and below the view, the whole line belongs to the border.
    int last = l.y + l.font[0].height;
    for (int y = l.y; y <= last; y++)
    {
        int start = WIDTH * y;
        if (y < top || y >= top + height)
        {
            restore(start, WIDTH);
            continue;
        }
        restore(start, left);
        restore(start + left + width, left);
    }
}

fn void init_history(History* s, int x, int y, int h, Glyph** font,
                     int first, int* on) @export("HUlib_initSText")
{
    s.height = h;
    s.current = 0;
    s.on = on;
    s.visible = 1;
    int spacing = font[0].height + 1;
    for (int i = 0; i < h; i++)
    {
        init_line(&s.rows[i], x, y - i * spacing, font, first);
    }
}

fn void advance(History* s) @export("HUlib_addLineToSText")
{
    s.current = (s.current + 1) % s.height;
    clear(&s.rows[s.current]);
    for (int i = 0; i < s.height; i++) s.rows[i].dirty = 4;
}

fn void message(History* s, char* prefix, char* body) @export("HUlib_addMessageToSText")
{
    advance(s);
    Line* row = &s.rows[s.current];
    if (prefix) append(row, prefix);
    append(row, body);
}

fn void draw_history(History* s) @export("HUlib_drawSText")
{
    if (!*s.on) return;
    for (int i = 0; i < s.height; i++)
    {
        draw(&s.rows[(s.current + s.height - i) % s.height], 0);
    }
}

fn void erase_history(History* s) @export("HUlib_eraseSText")
{
    for (int i = 0; i < s.height; i++)
    {
        if (s.visible && !*s.on) s.rows[i].dirty = 4;
        erase(&s.rows[i]);
    }
    s.visible = *s.on;
}

fn void init_prompt(Prompt* p, int x, int y, Glyph** font,
                    int first, int* on) @export("HUlib_initIText")
{
    p.margin = 0;
    p.on = on;
    p.visible = 1;
    init_line(&p.row, x, y, font, first);
}

fn void backspace(Prompt* p) @export("HUlib_delCharFromIText")
{
    if (p.row.count > p.margin) pop(&p.row);
}

fn void clear_input(Prompt* p) @export("HUlib_eraseLineFromIText")
{
    while (p.row.count > p.margin) pop(&p.row);
}

fn void reset(Prompt* p) @export("HUlib_resetIText")
{
    p.margin = 0;
    clear(&p.row);
}

fn void set_prefix(Prompt* p, char* text) @export("HUlib_addPrefixToIText")
{
    append(&p.row, text);
    p.margin = p.row.count;
}

fn int key(Prompt* p, char input) @export("HUlib_keyInIText")
{
    int ch = toupper(input);
    switch (ch)
    {
        case 32..95: push(&p.row, (char)ch);
        case 127: backspace(p);
        case 13: break;
        default: return 0;
    }
    return 1;
}

fn void draw_prompt(Prompt* p) @export("HUlib_drawIText")
{
    if (*p.on) draw(&p.row, 1);
}

fn void erase_prompt(Prompt* p) @export("HUlib_eraseIText")
{
    if (p.visible && !*p.on) p.row.dirty = 4;
    erase(&p.row);
    p.visible = *p.on;
}
