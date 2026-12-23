// SPDX-License-Identifier: GPL-2.0-or-later
// Simulate a display, input and a consuming two-buffer stream. The test
// uses the normal desktop loop and replaces only the device library.
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include "doomdef.h"
#include "doomstat.h"
#include "d_event.h"
#include "raylib.h"

extern int gametic;
static double now;
static int draws, first_tic, wipe_draws, missed;
static int rate, block_size, submitted, wipe_blocks, audible;
static bool pending;
static int last_tic, switches, walking, running;

static int play_time(void) { return gametic - first_tic; }

double GetTime(void) { return now; }
void WaitTime(double delay) { now += delay; }

void EndDrawing(void)
{
    // During the opening melt the game tick is frozen while the display
    // and device clocks keep running. Require a poll between each draw.
    if (++draws == 1) first_tic = gametic;
    if (gametic == first_tic) {
        if (pending) ++missed;
        ++wipe_draws;
        pending = true;
    }
    if (gametic != last_tic) {
        last_tic = gametic;
        ticcmd_t cmd = players[0].cmd;
        if (cmd.buttons & BT_CHANGE) {
            if (!(cmd.buttons & BT_ATTACK)) exit(4);
            ++switches;
        }
        if (play_time() >= 12 && play_time() < 18 && cmd.forwardmove == 50) ++running;
        if (play_time() >= 23 && play_time() < 29 && cmd.forwardmove == 25) ++walking;
    }
    now += 1.0 / 240.0;
}

void SetAudioStreamBufferSizeDefault(int n) { block_size = n; }

// The port must keep every field of the record it was given.
static AudioStream opened;
static void check_stream(const AudioStream *s)
{
    if (s->buffer != opened.buffer || s->processor != opened.processor || s->sampleRate != opened.sampleRate
        || s->sampleSize != opened.sampleSize || s->channels != opened.channels) exit(6);
}

void rlLoadStream(AudioStream *out, unsigned hz, unsigned bits, unsigned channels)
{
    if (!hz || bits != 16 || channels != 2 || block_size <= 0) exit(2);
    rate = (int)hz;
    *out = opened = (AudioStream){(rAudioBuffer *)&rate, (rAudioProcessor *)&block_size, hz, bits, channels};
}

int rlStreamProcessed(const AudioStream *stream)
{
    check_stream(stream);
    pending = false;
    return submitted < 2 + (int)(rate * now / block_size);
}

void rlSubmitStream(const AudioStream *stream, const void *data, int frames)
{
    check_stream(stream);
    if (frames != block_size) exit(3);
    ++submitted;
    if (draws && gametic == first_tic) {
        ++wipe_blocks;
        const short *pcm = data;
        for (int i = 0; i < frames * 2; ++i) {
            if (pcm[i]) {
                ++audible;
                break;
            }
        }
    }
}

void rlReleaseStream(const AudioStream *stream)
{
    check_stream(stream);
    printf("audio probe %d %d %d %d\n", wipe_draws, missed, wipe_blocks, audible);
}

void InitAudioDevice(void) {}
bool IsAudioDeviceReady(void) { return true; }
void CloseAudioDevice(void) {}
int rlStreamReady(const AudioStream *stream) { check_stream(stream); return 1; }
void rlStartStream(const AudioStream *stream) { check_stream(stream); }

void InitWindow(int w, int h, const char *title) { (void)w; (void)h; (void)title; }
const char *GetWorkingDirectory(void) { return "."; }
const char *GetApplicationDirectory(void) { return "./"; }
int ChangeDirectory(const char *path) { (void)path; return 0; }
void SetConfigFlags(unsigned flags) { (void)flags; }
bool IsWindowReady(void) { return true; }
void SetExitKey(int key) { (void)key; }
void CloseWindow(void) {}
bool WindowShouldClose(void)
{
    if (draws < 120) return false;
    printf("input probe %d %d %d\n", switches, running, walking);
    if (switches != 2 || !running || !walking) exit(5);
    return true;
}
bool IsWindowFocused(void) { return true; }
int GetScreenWidth(void) { return 960; }
int GetScreenHeight(void) { return 720; }
int GetRenderWidth(void) { return 960; }
int GetRenderHeight(void) { return 720; }
void BeginDrawing(void) {}
void rlClearToBlack(void) {}
void rlLoadImageTexture(unsigned *id, const void *src) { (void)src; *id = 1; }
void rlRefreshTexture(const void *tex, const void *data) { (void)tex; (void)data; }
void rlDrawImageTexture(const void *tex, const void *src, const void *dst)
{
    (void)tex; (void)src; (void)dst;
}
void rlReleaseTexture(const void *tex) { (void)tex; }
void rlDrawRenderBatchActive(void) {}
static unsigned dummy;
void *rlReadScreenPixels(int w, int h) { (void)w; (void)h; return &dummy; }
void *rlImageColors(const void *image) { (void)image; return &dummy; }
void UnloadImageColors(Color *pixels) { (void)pixels; }
bool SaveFileData(const char *name, const void *data, int n)
{
    (void)name; (void)data; (void)n;
    return true;
}
bool IsKeyDown(int key)
{
    int t = play_time();
    return (key == 268 && t >= 5 && t < 9) || (key == 87 && t >= 10 && t < 30) ||
           (key == 340 && t >= 20 && t < 30);
}
bool IsMouseButtonDown(int button) { return button == 0 && play_time() > 3; }
void rlGetMouseWheelMove(float *xy)
{
    int t = play_time();
    // A game tic may span more than one display frame.
    static int previous;
    if (previous == t) { xy[0] = xy[1] = 0; return; }
    previous = t;
    xy[0] = t == 6 ? 2 : 0;  // Horizontal scrolling must not change weapons.
    xy[1] = t == 8 || t == 9 ? 1 : 0;
}
void rlGetMouseDelta(float *xy) { xy[0] = xy[1] = 0; }
void DisableCursor(void) {}
void EnableCursor(void) {}
