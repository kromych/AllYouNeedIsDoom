// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::wipe;

extern char* video @cname("I_VideoBuffer");
extern fn void snapshot(char* dst) @cname("I_ReadScreen");
extern fn void block(int x, int y, int w, int h, char* src) @cname("V_DrawBlock");
extern fn void mark(int x, int y, int w, int h) @cname("V_MarkRect");
extern fn int random() @cname("M_Random");
extern fn void* alloc(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");
extern fn void* memcpy(void* dst, void* src, usz bytes);

char* before;
char* after;
int* heights;
bool active;

fn char* capture()
{
    char* buf = alloc(320 * 200, 1, null);
    snapshot(buf);
    return buf;
}

fn int start(int x, int y, int w, int h) @export("wipe_StartScreen")
{
    before = capture();
    return 0;
}

fn int finish(int x, int y, int w, int h) @export("wipe_EndScreen")
{
    after = capture();
    block(x, y, w, h, before);
    return 0;
}

fn void transpose(ushort* buf, int cols, int h)
{
    int bytes = cols * h * 2;
    ushort* tmp = alloc(bytes, 1, null);
    defer release(tmp);
    for (int y = 0; y < h; y++)
    {
        for (int x = 0; x < cols; x++) tmp[x*h + y] = buf[y*cols + x];
    }
    memcpy(buf, tmp, (usz)bytes);
}

fn void init_melt(int w, int h)
{
    transpose((ushort*)before, w / 2, h);
    transpose((ushort*)after, w / 2, h);
    // The random stream advances for every pixel, even in paired columns.
    heights = alloc(w * 4, 1, null);
    heights[0] = -(random() % 16);
    for (int i = 1; i < w; i++)
    {
        int p = heights[i - 1] + random() % 3 - 1;
        heights[i] = p > 0 ? 0 : (p < -15 ? -15 : p);
    }
}

fn bool melt(int cols, int h, int ticks)
{
    ushort* src = (ushort*)before;
    ushort* target = (ushort*)after;
    ushort* dst = (ushort*)video;
    bool done = true;
    for (int t = 0; t < ticks; t++)
    {
        for (int x = 0; x < cols; x++)
        {
            int p = heights[x];
            if (p >= h) continue;
            done = false;
            if (p < 0)
            {
                heights[x]++;
                continue;
            }
            int split = p < 16 ? 2*p + 1 : p + 8;
            if (split > h) split = h;
            for (int y = p; y < split; y++) dst[y*cols + x] = target[x*h + y];
            for (int y = split; y < h; y++) dst[y*cols + x] = src[x*h + y - split];
            heights[x] = split;
        }
    }
    return done;
}

fn bool fade(int n, int ticks)
{
    bool done = true;
    for (int i = 0; i < n; i++)
    {
        int a = video[i];
        int b = after[i];
        if (a == b) continue;
        done = false;
        if (a < b - ticks) { video[i] = (char)(a + ticks); }
        else if (a > b + ticks) { video[i] = (char)(a - ticks); }
        else { video[i] = after[i]; }
    }
    return done;
}

fn int wipe(int kind, int x, int y, int w, int h, int ticks) @export("wipe_ScreenWipe")
{
    if (!active)
    {
        active = true;
        memcpy(video, before, (usz)(w * h));
        if (kind == 1) init_melt(w, h);
    }
    mark(0, 0, w, h);
    bool done = kind == 1 ? melt(w / 2, h, ticks) : fade(w * h, ticks);
    if (!done) return 0;

    active = false;
    if (kind == 1)
    {
        release(heights);
        release(before);
        release(after);
    }
    return 1;
}
