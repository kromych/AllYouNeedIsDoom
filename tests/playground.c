/* Stand in for the page, and play the example with a script of input events.
 * SAVES=play plays saving and loading instead, one tic per frame. SAVES=load
 * only loads what another port saved. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <playground.h>
#include "doomstat.h"

extern int leveltime, rndindex, prndindex;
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

/* Each key is pressed at its tic and released after the given number of tics. */
typedef struct { int tic, key, tics; } Press;
#define SAVED_FRAME "/tmp/saved.txt"
#define TIMES 1024
static const Press play[] = {
    {5, PG_KEY_ESCAPE, 1}, {10, PG_KEY_ENTER, 2}, {15, PG_KEY_ENTER, 2}, {20, PG_KEY_ENTER, 2},
    /* Load from an empty slot. */
    {50, PG_KEY_F3, 2}, {55, PG_KEY_ENTER, 2}, {65, PG_KEY_ESCAPE, 1},
    {80, 'W', 15},
    {110, PG_KEY_F2, 2}, {115, PG_KEY_ENTER, 2}, {120, 'X', 2}, {125, PG_KEY_ENTER, 2},
    {140, PG_KEY_CTRL, 10}, {160, PG_KEY_LEFT, 8}, {170, 'W', 10},
    {190, PG_KEY_F3, 2}, {195, PG_KEY_ENTER, 2},
    /* Save over the same slot at another place. */
    {230, PG_KEY_RIGHT, 12}, {245, 'W', 15}, {265, PG_KEY_CTRL, 10},
    {290, PG_KEY_F2, 2}, {295, PG_KEY_ENTER, 2}, {300, PG_KEY_ENTER, 2},
    {320, 'S', 15}, {340, PG_KEY_CTRL, 10},
    {370, PG_KEY_F3, 2}, {375, PG_KEY_ENTER, 2}, {420, 0, 0},
};
static const Press load[] = {{5, PG_KEY_F3, 2}, {10, PG_KEY_ENTER, 2}, {40, 0, 0}};

static int frame, next, queued, down[PG_KEY_F12 + 1];
static PgEvent event;
static float moved;
static int click = -1, fire, melted;
static fixed_t start_x, start_y;
static angle_t start_angle, spawn_angle;
static int start_ammo;
typedef struct { uint32_t view; fixed_t x, y; angle_t angle; int health, clip; } View;
static View views[TIMES], before;
static const Press *press;
static const char *saves;
static int tic = -1, release, held, last_time, loads, loaded, saving;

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
    if (saves && gamestate == GS_LEVEL && !demoplayback && players[0].mo) {
        /* Leave out the message line and the status bar, whose face is not saved. */
        const player_t *m = &players[0];
        uint32_t hash = 2166136261u;
        for (int i = w * 20; i < w * 336; ++i) hash = (hash ^ p[i]) * 16777619u;
        expect(leveltime < TIMES, "level time");
        /* The last picture of a melt is the first one of the level. */
        views[leveltime] = (View){hash, m->mo->x, m->mo->y, m->mo->angle, m->health, m->ammo[am_clip]};
    }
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

static int same(const View *a, const View *b)
{
    return a->view == b->view && a->x == b->x && a->y == b->y && a->angle == b->angle
        && a->health == b->health && a->clip == b->clip;
}

static void key(int code, int pressed)
{
    down[code] = pressed && code != PG_KEY_ESCAPE;
    event = (PgEvent){.type = pressed ? PG_EVT_KEY_DOWN : PG_EVT_KEY_UP, .code = code};
    queued = 1;
}

static int play_saves(void)
{
    static View earlier[TIMES];
    const int level = gamestate == GS_LEVEL && !demoplayback && players[0].mo;
    singletics = 1;
    /* A load starts the random numbers again, so hold them for every tic. */
    rndindex = prndindex = 0;
    if (gametic == tic) return 1;  /* a melt */
    tic = gametic;
    ++frame;
    /* A picture is complete once the next tic has run. */
    if (loaded) {
        View want = earlier[loaded];
        if (saves[0] == 'l') {
            FILE *f = fopen(SAVED_FRAME, "r");
            int time = 0;
            expect(f && fscanf(f, "%d %x %d %d %x %d %d", &time, &want.view, &want.x, &want.y,
                               &want.angle, &want.health, &want.clip) == 7, "no saved frame");
            fclose(f);
            expect(time == loaded, "wrong level time after loading");
        } else {
            expect(loaded >= saving && loaded < saving + 5, "not the last saved game");
            expect(!same(&before, &want), "nothing changed between saving and loading");
            FILE *f = fopen(SAVED_FRAME, "w");
            expect(f != NULL, "cannot write the saved frame");
            fprintf(f, "%d %x %d %d %x %d %d\n", loaded, want.view, want.x, want.y,
                    want.angle, want.health, want.clip);
            fclose(f);
        }
        expect(want.view != 0, "the level time after loading was not seen before");
        expect(same(&views[loaded], &want), "the loaded game differs from the saved one");
        ++loads;
        loaded = 0;
    }
    if (press == play + 6 && tic == 64) expect(menuactive && level, "an empty slot was loaded");
    if (press == play + 7 && tic == 79) expect(!menuactive && level, "the menu stayed open");
    if (level) {
        if (press != play && leveltime < last_time) loaded = leveltime;
        else if (saves[0] == 'l' && !last_time) loaded = leveltime;
        else before = views[leveltime];
        if (!loaded) memcpy(earlier, views, sizeof views);
        last_time = leveltime;
    }
    if (held && tic >= release) {
        key(held, 0);
        held = 0;
    } else if (tic >= press->tic) {
        if (!press->key) {
            expect(loads == (saves[0] == 'l' ? 1 : 2), "wrong number of loads");
            printf("Playground %s passed\n", saves[0] == 'l' ? "load" : "saves");
            return 0;
        }
        key(held = press->key, 1);
        if (held == PG_KEY_F2) saving = leveltime;
        release = tic + press++->tics;
    }
    return 1;
}

int32_t pg_frame(void)
{
    if (!frame) {
        saves = getenv("SAVES");
        press = saves && saves[0] == 'l' ? load : play;
    }
    if (saves) return play_saves();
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
