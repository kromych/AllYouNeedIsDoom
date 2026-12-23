/* SPDX-License-Identifier: GPL-2.0-or-later
 * Stand in for raylib, and play a desktop port with scripted input.
 * The clock is simulated, so every run is the same and needs no window. */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "doomstat.h"
#include "raylib.h"

enum { ESCAPE = 256, ENTER = 257 };

extern int leveltime;
extern boolean menuactive;

static double now;
static int hz = 60, every = 1, step = 1;
static int frame, begun, sent, key, button, unfocused, rounds;
static float moved;
static angle_t start;
static const char *test;

static void done(int ok, const char *what)
{
    printf("%s: %s, sent %d, frame %d\n", test, what, sent, frame);
    fflush(stdout);
    _Exit(ok ? 0 : 1);
}

/* Game units of mouse movement, modulo a full turn. */
static int turned(void) { return (int16_t)((start - players[0].mo->angle) >> FRACBITS) / 8; }

static void move(int units)
{
    moved = (float)units;
    sent += units;
}

static void check_turn(void)
{
    const int n = frame - begun;
    if (n <= 400 && n % every == 0) move(step);
    if (n == 500) done(turned() == (int16_t)(sent * 8) / 8, "turn");
}

static void check_focus(void)
{
    static int stopped;
    const int n = frame - begun;
    if (n < 60) move(3);
    unfocused = n >= 40 && n < 100;
    if (n == 45) stopped = turned();
    if (n == 160) done(stopped > 0 && turned() == stopped, "movement without focus");
}

/* A key has to stay down until the next poll. */
static int held(int n) { return n >= 0 && n < 3; }

/* Two choices from the main menu lead to the skills, and a third starts a game.
 * A button that selects an entry by itself starts it one choice early. */
static void check_menu(void)
{
    static int n;
    const int moment = rounds % 36, open = 80 + moment, last = rounds == 72;
    const int hold = open + hz, choose = hold + 10;
    ++n;
    button = !last && n >= (rounds < 36 ? 40 : open) && n < hold;
    key = held(n - open) || (!last && held(n - choose - 30)) ? ESCAPE : 0;
    for (int i = 0; i < 2 + last; ++i)
        if (held(n - choose - i * 10)) key = ENTER;
    if (n == open + 5 && !menuactive) done(0, "the menu did not open");
    if (n == choose + 25 && !last && !menuactive) done(0, "a button chose from the menu");
    if (last && n == choose + 40) done(!menuactive && leveltime < 100, "menu");
    if (n == choose + 40) {
        n = 0;
        ++rounds;
    }
}

static void check_melt(void)
{
    static int after;
    if (leveltime <= 1) move(2);
    else if (++after == 10) {
        if (sent < 20 || turned()) done(0, "movement in the melt was kept");
        move(40);
    } else if (after == 30) done(turned() == 40, "melt");
}

static void play(void)
{
    if (gamestate != GS_LEVEL || !players[0].mo) return;
    if (!begun && (leveltime > 35 || !strcmp(test, "melt"))) {
        begun = frame;
        start = players[0].mo->angle;
    }
    if (!begun) return;
    if (!strcmp(test, "turn")) check_turn();
    else if (!strcmp(test, "focus")) check_focus();
    else if (!strcmp(test, "melt")) check_melt();
    else check_menu();
}

static int number(const char *name, int fallback)
{
    const char *text = getenv(name);
    return text ? atoi(text) : fallback;
}

void InitWindow(int w, int h, const char *title)
{
    (void)w; (void)h; (void)title;
    test = getenv("INPUT_TEST");
    if (!test) test = "turn";
    hz = number("INPUT_HZ", hz);
    every = number("INPUT_EVERY", every);
    step = number("INPUT_STEP", step);
}

void EndDrawing(void)
{
    now = (floor(now * hz + 1e-3) + 1) / hz;
    ++frame;
    moved = 0;
    play();
    if (frame == 100000) done(0, "timeout");
}

/* Reading the clock takes a little time, so a waiting loop comes to an end. */
double GetTime(void) { return now += 1e-7; }
void WaitTime(double seconds) { now += seconds; }
void rlGetMouseDelta(Vector2 *d) { *d = (Vector2){moved, 0}; }
void rlGetMouseWheelMove(Vector2 *d) { *d = (Vector2){0, 0}; }
_Bool IsMouseButtonDown(int index) { return index == 0 && button; }
_Bool IsKeyDown(int code) { return code == key; }
_Bool IsWindowFocused(void) { return !unfocused; }
_Bool IsWindowReady(void) { return 1; }
_Bool WindowShouldClose(void) { return 0; }
const char *GetWorkingDirectory(void) { return "."; }
const char *GetApplicationDirectory(void) { return "./"; }
int ChangeDirectory(const char *path) { (void)path; return 0; }
int GetScreenWidth(void) { return 960; }
int GetScreenHeight(void) { return 720; }
int GetRenderWidth(void) { return 960; }
int GetRenderHeight(void) { return 720; }
void SetConfigFlags(unsigned flags) { (void)flags; }
void SetExitKey(int code) { (void)code; }
void CloseWindow(void) {}
void BeginDrawing(void) {}
void DisableCursor(void) {}
void EnableCursor(void) {}
void UnloadImageColors(Color *pixels) { (void)pixels; }
_Bool SaveFileData(const char *name, const void *data, int n) { (void)name; (void)data; (void)n; return 0; }
void rlClearToBlack(void) {}

/* Every field of the records that a port shares with raylib. */
static Texture2D loaded;
static void check_texture(const Texture2D *t)
{
    if (t->id != loaded.id || t->width != loaded.width || t->height != loaded.height
        || t->mipmaps != loaded.mipmaps || t->format != loaded.format) done(0, "texture record");
}
void rlLoadImageTexture(Texture2D *t, const Image *image)
{
    if (!image->data || image->width != 640 || image->height != 400 || image->mipmaps != 1
        || image->format != PIXELFORMAT_UNCOMPRESSED_R8G8B8A8) done(0, "image record");
    *t = loaded = (Texture2D){5, image->width, image->height, image->mipmaps, image->format};
}
void rlRefreshTexture(const Texture2D *t, const void *pixels)
{
    check_texture(t);
    if (!pixels) done(0, "no pixels");
}
void rlDrawImageTexture(const Texture2D *t, const Rectangle *src, const Rectangle *dst)
{
    check_texture(t);
    if (src->x != 0 || src->y != 0 || src->width != 640 || src->height != 400
        || dst->x != 0 || dst->y != 0 || dst->width != 960 || dst->height != 720) done(0, "rectangle record");
}

void rlReleaseTexture(const Texture2D *t) { check_texture(t); }
void rlDrawRenderBatchActive(void) {}
void *rlReadScreenPixels(int w, int h) { (void)w; (void)h; return NULL; }
void *rlImageColors(const void *image) { (void)image; return NULL; }
void InitAudioDevice(void) {}
_Bool IsAudioDeviceReady(void) { return 0; }
void CloseAudioDevice(void) {}
void SetAudioStreamBufferSizeDefault(int n) { (void)n; }
void rlLoadStream(void *s, unsigned rate, unsigned bits, unsigned channels) { (void)s; (void)rate; (void)bits; (void)channels; }
int rlStreamReady(const void *s) { (void)s; return 0; }
int rlStreamProcessed(const void *s) { (void)s; return 0; }
void rlStartStream(const void *s) { (void)s; }
void rlSubmitStream(const void *s, const void *data, int n) { (void)s; (void)data; (void)n; }
void rlReleaseStream(const void *s) { (void)s; }
