/* Stand in for the page, and play the example with a script of input events. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <playground.h>
#include "doomstat.h"

extern int leveltime;
extern boolean menuactive, automapactive;

enum { NONE, KEY, MOUSE, BUTTON, FIRE };
typedef struct { int frame, kind, code, down; } Step;
static const Step script[] = {
    {5, KEY, PG_KEY_ESCAPE, 1},
    {10, KEY, PG_KEY_ENTER, 1}, {12, KEY, PG_KEY_ENTER, 0},
    {15, KEY, PG_KEY_ENTER, 1}, {17, KEY, PG_KEY_ENTER, 0},
    {20, KEY, PG_KEY_ENTER, 1}, {22, KEY, PG_KEY_ENTER, 0},
    {120, KEY, 'W', 1}, {150, KEY, 'W', 0},
    {160, MOUSE, 30, 0}, {161, MOUSE, 10, 0},
    {170, KEY, PG_KEY_CTRL, 1}, {180, KEY, PG_KEY_CTRL, 0},
    {190, BUTTON, 1, 1}, {200, BUTTON, 1, 1},
    {210, BUTTON, 0, 1}, {220, BUTTON, 0, 1},
    /* Open the saved games with the mouse button down. It must not choose a slot,
     * so one Escape leaves the menu and not only the name of a slot. */
    {240, FIRE, 1, 0}, {290, FIRE, 0, 0}, {300, KEY, PG_KEY_ESCAPE, 1},
};
#define STEPS (int)(sizeof script / sizeof *script)
#define FRAMES 320

static int frame, next, queued, down[PG_KEY_F12 + 1];
static PgEvent event;
static float moved;
static int click = -1, fire, melted;
static fixed_t start_x, start_y;
static angle_t start_angle, spawn_angle;
static int start_ammo;

static void expect(int ok, const char *what)
{
    if (ok) return;
    printf("Playground check failed at frame %d. %s\n", frame, what);
    exit(1);
}

int32_t pg_init(int32_t w, int32_t h, const char *title)
{
    expect(w == 640 && h == 480 && title && *title, "canvas");
    return 1;
}
int32_t pg_width(void) { return 640; }
int32_t pg_height(void) { return 480; }
int32_t pg_key_down(int32_t key) { return down[key]; }
int32_t pg_button(const char *id, const char *label)
{
    const int hit = click == !strcmp(id, "map");
    (void)label;
    if (hit) click = -1;
    return hit;
}
int32_t pg_poll_event(PgEvent *out)
{
    if (!queued) return 0;
    queued = 0;
    *out = event;
    return 1;
}
void pg_mouse(float *x, float *y, uint32_t *buttons)
{
    (void)x; (void)y;
    *buttons = fire ? PG_MOUSE_LEFT : 0;
}
void pg_mouse_delta(float *dx, float *dy, float *wheel)
{
    (void)dy;
    *dx = moved;
    *wheel = 0;
    moved = 0;
}
void pg_blit_ex(const void *pixels, int32_t w, int32_t h, int32_t stride, int32_t format,
                float dx, float dy, float dw, float dh, int32_t filter)
{
    const uint32_t *p = pixels;
    int lit = 0;
    (void)filter;
    expect(w == 640 && h == 400 && stride == 2560 && format == PG_PIXFMT_XRGB8, "pixels");
    expect(dx == 0 && dy == 0 && dw == 640 && dh == 480, "placement");
    for (int i = 0; i < w * h; ++i) lit += p[i] != 0;
    expect(lit > w * h / 4, "black frame");
}

static void observe(void)
{
    const player_t *p = &players[0];
    if (frame == 9) expect(menuactive, "Escape did not open the menu");
    if (frame == 119) {
        expect(gamestate == GS_LEVEL && !demoplayback && leveltime > 0, "no new game");
        expect(melted > 5 && p->mo->angle == spawn_angle, "movement in the melt was kept");
        start_x = p->mo->x;
        start_y = p->mo->y;
        start_angle = p->mo->angle;
        start_ammo = p->ammo[am_clip];
    }
    if (frame == 159) expect(p->mo->x != start_x || p->mo->y != start_y, "no movement");
    if (frame == 169) expect(p->mo->angle == start_angle - (40u * 8 << FRACBITS), "wrong mouse turn");
    if (frame == 189) expect(p->ammo[am_clip] < start_ammo, "no shot");
    if (frame == 199) expect(automapactive, "no map");
    if (frame == 209) expect(!automapactive, "map stayed open");
    if (frame == 219) expect(menuactive, "no menu");
    if (frame == 229) expect(!menuactive, "menu stayed open");
    if (frame == 249) expect(menuactive, "F2 did not open the menu while firing");
    if (frame == 315) expect(!menuactive, "a mouse button chose from the menu");
}

int32_t pg_frame(void)
{
    observe();
    if (++frame == FRAMES) {
        puts("Playground input passed");
        return 0;
    }
    if (gamestate == GS_LEVEL && !demoplayback && leveltime <= 1 && players[0].mo) {
        if (!melted++) spawn_angle = players[0].mo->angle;
        moved = 2;
    }
    if (next < STEPS && script[next].frame == frame) {
        const Step *s = &script[next++];
        if (s->kind == MOUSE) moved = (float)s->code;
        else if (s->kind == BUTTON) click = s->code;
        else if (s->kind == FIRE) {
            fire = s->code;
            down[PG_KEY_F2] = fire;
            event = (PgEvent){.type = fire ? PG_EVT_KEY_DOWN : PG_EVT_KEY_UP, .code = PG_KEY_F2};
            queued = 1;
        } else {
            /* The page reports Escape once and gives up the focus. */
            down[s->code] = s->down && s->code != PG_KEY_ESCAPE;
            event = (PgEvent){.type = s->down ? PG_EVT_KEY_DOWN : PG_EVT_KEY_UP, .code = s->code};
            queued = 1;
        }
    }
    return 1;
}
