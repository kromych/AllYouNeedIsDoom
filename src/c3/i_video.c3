// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::display;

const int WIDTH = 320;
const int HEIGHT = 200;
const int PITCH = 640;
char* video @export("I_VideoBuffer");
int usegamma @export("usegamma");
int fb_scaling @export("fb_scaling") = 1;
int screenvisible @export("screenvisible");
int screensaver_mode @export("screensaver_mode");
int usemouse @export("usemouse");
float mouse_acceleration @export("mouse_acceleration") = 2.0;
int mouse_threshold @export("mouse_threshold") = 10;

extern char[1280] gamma @cname("gammatable");
extern char** myargv;
extern char* screen @cname("DG_ScreenBuffer");
extern fn void present() @cname("DG_DrawFrame");
extern fn void title(char* s) @cname("DG_SetWindowTitle");
extern fn void poll() @cname("I_GetEvent");
extern fn void init_input() @cname("I_InitInput");
extern fn int option(char* key, int n) @cname("M_CheckParmWithArgs");
extern fn void describe(int bpp, int scale, int manual) @cname("DoomVideoLog");
extern fn char* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");
extern fn void fail(char* message, ...) @cname("I_Error");
extern fn int atoi(char* s);
extern fn int strcmp(char* a, char* b);
extern fn int puts(char* s);
extern fn void* memcpy(void* dst, void* src, usz bytes);

int bits = 32;
uint[256] wide;
ushort[256] narrow;

fn void palette(char* src) @export("I_SetPalette")
{
    int base = 256 * usegamma;
    for (int i = 0; i < 256; i++)
    {
        uint r = gamma[base + src[3*i]];
        uint g = gamma[base + src[3*i + 1]];
        uint b = gamma[base + src[3*i + 2]];
        wide[i] = (r << 16) | (g << 8) | b;
        narrow[i] = (ushort)(((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3));
    }
}

fn void sample(ushort* dst, char* src, int count) @export("cmap_to_rgb565")
{
    // This low-level entry point writes only the first pixel of each run.
    for (int i = 0; i < count; i++) dst[i*fb_scaling] = narrow[src[i]];
}

fn void expand(char* dst, char* src, int count) @export("cmap_to_fb")
{
    if (bits == 16)
    {
        ushort* pixels = (ushort*)dst;
        for (int i = 0; i < count; i++)
        {
            ushort color = narrow[src[i]];
            for (int x = 0; x < fb_scaling; x++) pixels[i*fb_scaling+x] = color;
        }
        return;
    }
    uint* pixels = (uint*)dst;
    for (int i = 0; i < count; i++)
    {
        uint color = wide[src[i]];
        for (int x = 0; x < fb_scaling; x++) pixels[i*fb_scaling+x] = color;
    }
}

fn void init() @export("I_InitGraphics")
{
    int mode = option("-gfxmode", 1);
    bits = 32;
    if (mode)
    {
        char* value = myargv[mode+1];
        if (!strcmp(value, "rgb565")) { bits = 16; }
        else if (strcmp(value, "rgba8888")) { fail("Unknown gfxmode value"); }
    }
    int scaling = option("-scaling", 1);
    fb_scaling = scaling ? atoi(myargv[scaling+1]) : 2;
    if (fb_scaling < 1 || fb_scaling > 2) fail("Invalid framebuffer scale");
    describe(bits, fb_scaling, scaling);
    video = zone(WIDTH * HEIGHT, 1, null);
    screenvisible = 1;
    init_input();
}

fn void shutdown() @export("I_ShutdownGraphics") => release(video);

fn void finish() @export("I_FinishUpdate")
{
    // Only the horizontal margin is used by the original framebuffer.
    int bytes = bits / 8;
    int left = (PITCH - WIDTH * fb_scaling) / 2;
    for (int y = 0; y < HEIGHT; y++)
    {
        char* row = &screen[(y*fb_scaling*PITCH + left)*bytes];
        expand(row, &video[y*WIDTH], WIDTH);
        if (fb_scaling == 2) memcpy(&row[PITCH*bytes], row, (usz)(PITCH*bytes));
    }
    present();
}

fn void read(char* dst) @export("I_ReadScreen")
{
    memcpy(dst, video, WIDTH*HEIGHT);
}

fn int nearest(int r, int g, int b) @export("I_GetPaletteIndex")
{
    // The original lookup table remains zero even after a palette change.
    puts("I_GetPaletteIndex");
    return 0;
}

fn void set_title(char* s) @export("I_SetWindowTitle") => title(s);
fn void start_tic() @export("I_StartTic") => poll();
fn void start_frame() @export("I_StartFrame") {}
fn void no_blit() @export("I_UpdateNoBlit") {}
fn void begin_read() @export("I_BeginRead") {}
fn void end_read() @export("I_EndRead") {}
fn void check_args() @export("I_GraphicsCheckCommandLine") {}
fn void grab(void* callback) @export("I_SetGrabMouseCallback") {}
fn void disk() @export("I_EnableLoadingDisk") {}
fn void bind() @export("I_BindVideoVariables") {}
fn void dots(int on) @export("I_DisplayFPSDots") {}
fn void check_saver() @export("I_CheckIsScreensaver") {}

// Menus, wipes and the status bar keep their original coordinates. Only
// switch the indexed render target for the duration of the 3D pass.
int render_pitch @export("render_pitch") = 320;
int art_shift @export("art_shift");
int world_rows @export("world_rows");
// Input can arrive between drawing walls and sprites. Latch it once per view.
int requested;
int scale = 1;
int artwork = 3;
bool mmpx;
fn int filter_preference() @export("R_GetFilterPreference") => (int)mmpx;
int cached_shift;
extern fn void clear_art() @cname("R_ClearArt");
char[1024000] world;
// A menu pixel may match a sample of the world but cover other subpixels.
char[64000] ui_coverage @export("ui_coverage");
char* saved;

extern fn int preference(int index, int fallback) @cname("DesktopPreference");
fn int render_preference() @export("R_GetRenderPreference") => requested;
fn int art_preference() @export("R_GetArtPreference") => 1 << artwork;

fn int factor(char* name, int index, int maximum)
{
    if (!option(name, 0))
    {
        int n = preference(index, maximum);
        return n > 0 && n <= maximum && !(n & (n-1)) ? n : maximum;
    }
    int i = option(name, 1);
    if (i)
    {
        char* arg = myargv[i+1];
        if (!strcmp(arg,"1")) return 1;
        if (!strcmp(arg,"2")) return 2;
        if (!strcmp(arg,"4")) return 4;
        if (maximum == 8 && !strcmp(arg,"8")) return 8;
    }
    fail("Use 1, 2 or 4 for -render-scale and 1, 2, 4 or 8 for -art-scale.");
    return 1;
}

fn int configure() @export("R_ConfigureView")
{
    if (option("-classic", 0)) return 0;
    requested = factor("-render-scale", 0, 4);
    int detail = factor("-art-scale", 1, 8);
    artwork = detail == 8 ? 3 : detail / 2;
    mmpx = option("-mmpx", 0) != 0 ||
        (!option("-scale2x", 0) && preference(2, 0) == 1);
    return 1;
}

fn void cycle(int key) @export("R_CycleScale")
{
    if (key == 300) { requested = requested == 4 ? 1 : requested*2; }
    else { artwork = (artwork+1) % 4; }
}

fn int begin_view() @export("R_BeginView")
{
    if (!requested) return 0;
    if (cached_shift != artwork)
    {
        clear_art();
        cached_shift = artwork;
    }
    scale = requested;
    saved = video;
    video = &world[0];
    render_pitch = WIDTH*scale;
    art_shift = artwork;
    return 1;
}

fn void end_view(int height) @export("R_EndView")
{
    world_rows = height/scale;
    for (int y = 0; y < world_rows; ++y)
    {
        for (int x = 0; x < WIDTH; ++x)
        {
            int i = y*WIDTH+x;
            ui_coverage[i] = 0;
            saved[i] = world[(y*render_pitch+x)*scale];
        }
    }
    video = saved;
    render_pitch = WIDTH;
    art_shift = 0;
}

fn void present_view(uint* dst) @export("R_PresentView")
{
    uint[256] colors;
    int ratio = 4/scale;
    for (int i = 0; i < 256; ++i)
    {
        uint p = wide[i];
        colors[i] = 0xff000000u | (p & 255) << 16 | (p & 0xff00) | (p >> 16);
    }
    for (int y = 0; y < 800; ++y)
    {
        uint* row = dst+y*1280;
        if (y % ratio)
        {
            memcpy(row, row-1280, 5120);
            continue;
        }
        for (int x = 0; x < WIDTH; ++x)
        {
            int i = y/4*WIDTH+x;
            if (y/4 < world_rows && ui_coverage[i] == 0)
            {
                int src = (y/ratio*WIDTH+x)*scale;
                for (int j = 0; j < 4; ++j) row[4*x+j] = colors[world[src+j/ratio]];
            }
            else
            {
                for (int j = 0; j < 4; ++j) row[4*x+j] = colors[video[i]];
            }
        }
    }
}
