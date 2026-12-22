// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::lights;

struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short floor_pic, ceiling_pic, light, special, tag;
    int traversed;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    void* things;
    void* action;
    int count;
    void** lines;
}

alias Tick = fn void(void*);
struct Lamp { void* prev; void* next; Tick tick; Sector* area; }
struct Fire { Lamp base; int count, max, min; }
struct Flash { Lamp base; int count, max, min, bright, dark; }
struct Strobe { Lamp base; int count, min, max, dark, bright; }
struct Glow { Lamp base; int min, max, direction; }

extern Sector* sectors;
extern fn void* alloc(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void add(Lamp* node) @cname("P_AddThinker");
extern fn int random() @cname("P_Random");
extern fn int tagged(void* line, int after) @cname("P_FindSectorFromLineTag");
extern fn int darkest(Sector* area, int limit) @cname("P_FindMinSurroundingLight");
extern fn Sector* neighbor(void* line, Sector* area) @cname("getNextSector");

const int LEVEL_SPECIAL = 6;
const int SLOW_DARK = 35;
const int BRIGHT = 5;
const int GLOW_STEP = 8;

fn void* Sector.attach(&self, int bytes, Tick tick)
{
    Lamp* lamp = alloc(bytes, LEVEL_SPECIAL, null);
    add(lamp);
    lamp.area = self;
    lamp.tick = tick;
    self.special = 0;
    return lamp;
}

fn void flicker(Fire* f) @export("T_FireFlicker")
{
    if (--f.count) return;
    Sector* s = f.base.area;
    int amount = (random() & 3) * 16;
    s.light = (short)(s.light - amount < f.min ? f.min : f.max - amount);
    f.count = 4;
}

fn void start_fire(Sector* s) @export("P_SpawnFireFlicker")
{
    Fire* f = s.attach(Fire.sizeof, (Tick)&flicker);
    f.max = s.light;
    f.min = darkest(s, f.max) + 16;
    f.count = 4;
}

fn void blink(Flash* f) @export("T_LightFlash")
{
    if (--f.count) return;
    Sector* s = f.base.area;
    bool bright = s.light == f.max;
    s.light = (short)(bright ? f.min : f.max);
    f.count = (random() & (bright ? f.dark : f.bright)) + 1;
}

fn void start_flash(Sector* s) @export("P_SpawnLightFlash")
{
    Flash* f = s.attach(Flash.sizeof, (Tick)&blink);
    f.max = s.light;
    f.min = darkest(s, f.max);
    f.bright = 64;
    f.dark = 7;
    f.count = (random() & f.bright) + 1;
}

fn void pulse(Strobe* f) @export("T_StrobeFlash")
{
    if (--f.count) return;
    Sector* s = f.base.area;
    bool dark = s.light == f.min;
    s.light = (short)(dark ? f.max : f.min);
    f.count = dark ? f.bright : f.dark;
}

fn void start_strobe(Sector* s, int dark, int sync) @export("P_SpawnStrobeFlash")
{
    Strobe* f = s.attach(Strobe.sizeof, (Tick)&pulse);
    f.dark = dark;
    f.bright = BRIGHT;
    f.max = s.light;
    f.min = darkest(s, f.max);
    if (f.min == f.max) f.min = 0;
    f.count = sync ? 1 : (random() & 7) + 1;
}

fn void breathe(Glow* g) @export("T_Glow")
{
    Sector* s = g.base.area;
    int next = s.light + GLOW_STEP * g.direction;
    if ((g.direction < 0 && next <= g.min) || (g.direction > 0 && next >= g.max))
    {
        g.direction = -g.direction;
    }
    else
    {
        s.light = (short)next;
    }
}

fn void start_glow(Sector* s) @export("P_SpawnGlowingLight")
{
    Glow* g = s.attach(Glow.sizeof, (Tick)&breathe);
    g.max = s.light;
    g.min = darkest(s, g.max);
    g.direction = -1;
}

fn void strobe_tag(void* line) @export("EV_StartLightStrobing")
{
    for (int i = tagged(line, -1); i >= 0; i = tagged(line, i))
    {
        Sector* s = &sectors[i];
        if (!s.action) start_strobe(s, SLOW_DARK, 0);
    }
}

fn void off(void* line) @export("EV_TurnTagLightsOff")
{
    for (int i = tagged(line, -1); i >= 0; i = tagged(line, i))
    {
        Sector* s = &sectors[i];
        s.light = (short)darkest(s, s.light);
    }
}

fn void on(void* line, int level) @export("EV_LightTurnOn")
{
    for (int i = tagged(line, -1); i >= 0; i = tagged(line, i))
    {
        Sector* s = &sectors[i];
        // Preserve the first nonzero maximum for all later matches.
        if (!level)
        {
            for (int j = 0; j < s.count; j++)
            {
                Sector* other = neighbor(s.lines[j], s);
                if (other && other.light > level) level = other.light;
            }
        }
        s.light = (short)level;
    }
}
