/* SPDX-License-Identifier: GPL-2.0-or-later
 * Backend for badc's playground. Every port links the same file.
 * The page supplies <playground.h> and has no audio interface. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <playground.h>

#define WIDTH 640
#define HEIGHT 400

typedef struct { int type, buttons, dx, dy, unused; } MouseEvent;

extern uint32_t *DG_ScreenBuffer;
extern int mousebprevweapon, mousebnextweapon, mousex;
extern void DoomInitTables(void);
extern void doomgeneric_Create(int argc, char **argv);
extern void doomgeneric_Tick(void);
extern int D_GrabMouseCallback(void);
extern void D_PostEvent(const MouseEvent *event);
extern void I_AtExit(void (*run)(void), int on_error);
extern void I_Quit(void);

/* The page places the game data here before it starts the program. */
const char *DoomGameData(void) { return "/data/freedoom1.wad"; }

int DoomDesktop(void) { return 1; }
int DoomCheckFile(FILE *f) { (void)f; return 1; }
int DoomSealFile(FILE *f) { return !ferror(f); }
void DoomIncludeFile(const char *path) { (void)path; }
const char *DoomPreferencesPath(void) { return NULL; }
int DesktopPreference(int key, int fallback) { (void)key; return fallback; }
void DoomMkdir(char *path, int mode) { (void)path; (void)mode; }
char *DoomSaveDirectory(const char *name) { (void)name; return "/tmp/"; }
int DoomReplaceFile(const char *temp, const char *path) { return rename(temp, path); }

char *DoomTempPath(const char *path)
{
    size_t n = strlen(path);
    char *temp = malloc(n + 5);
    if (!temp) exit(1);
    memcpy(temp, path, n);
    memcpy(temp + n, ".tmp", 5);
    return temp;
}

/* pg_time() stands still between frames, and the game waits for a tic. */
uint32_t DG_GetTicksMs(void)
{
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return 1000 + (uint32_t)(now.tv_sec * 1000ull + now.tv_nsec / 1000000);
}

void DG_SleepMs(uint32_t ms)
{
    struct timespec wait = {ms / 1000, ms % 1000 * 1000000};
    nanosleep(&wait, NULL);
}

void DG_Init(void)
{
    mousebprevweapon = 3;
    mousebnextweapon = 4;
    memset(DG_ScreenBuffer, 0, WIDTH * HEIGHT * sizeof(uint32_t));
    if (!pg_init(WIDTH, WIDTH * 3 / 4, "All You Need Is Doom")) exit(1);
}

void DG_SetWindowTitle(const char *title) { (void)title; }

static int held[PG_KEY_F12 + 1];
static int letter = -1;
/* The page keeps Escape and Tab for its own focus. The buttons replace them. */
static const struct { const char *id, *label; int key; } buttons[] = {
    {"menu", "Menu", 27}, {"map", "Map", 9}
};
#define BUTTONS (sizeof buttons / sizeof *buttons)
static int pushed[BUTTONS];

int DesktopInputText(void) { return letter; }

static int action(int key)
{
    static const char keys[] = "WSADE ";
    static const unsigned char codes[] = {173, 175, 160, 161, 162, 162};
    const char *p = key ? strchr(keys, key) : NULL;
    return p && D_GrabMouseCallback() ? codes[p - keys] : 0;
}

static int key_code(int key)
{
    int code = action(key);
    if (code) return code;
    if (key >= 'A' && key <= 'Z') return key + 32;
    if (key >= PG_KEY_F1 && key <= PG_KEY_F10) return 187 + key - PG_KEY_F1;
    switch (key) {
    case PG_KEY_ESCAPE: return 27;
    case PG_KEY_ENTER: return 13;
    case PG_KEY_TAB: return 9;
    case PG_KEY_BACKSPACE: return 127;
    case PG_KEY_LEFT: return 172;
    case PG_KEY_RIGHT: return 174;
    case PG_KEY_UP: return 173;
    case PG_KEY_DOWN: return 175;
    case PG_KEY_SHIFT: return 182;
    case PG_KEY_CTRL: return 163;
    case PG_KEY_ALT: return 184;
    case PG_KEY_F11: return 215;
    case PG_KEY_F12: return 216;
    default: return key < 128 ? key : 0;
    }
}

static int post(int *pressed, unsigned char *code, int key, int down)
{
    /* Release the code sent on the press, even if the menu opened since. */
    int value = down ? key_code(key) : held[key];
    held[key] = down ? value : 0;
    letter = key >= 'A' && key <= 'Z' ? key + 32 : -1;
    *pressed = down;
    *code = (unsigned char)value;
    return value != 0;
}

static float turn;
static int scroll, sent;

/* The game keeps the last movement it was sent and clears mousex on use.
 * Send the unused movement again, or an event without any would erase it. */
static void mouse(void)
{
    static int captured;
    uint32_t down;
    MouseEvent e = {2, 0, 0, 0, 0};
    const int active = D_GrabMouseCallback();
    if (active) {
        pg_mouse(NULL, NULL, &down);
        e.buttons = (int)(down & (PG_MOUSE_LEFT | PG_MOUSE_RIGHT));
        if (scroll) {
            MouseEvent pulse = {2, e.buttons | scroll, 0, 0, 0};
            D_PostEvent(&pulse);
        }
        if (mousex == 0) turn -= (float)sent;
        e.dx = (int)turn;
    } else turn = 0;
    sent = e.dx;
    scroll = 0;
    if (active || captured) D_PostEvent(&e);
    captured = active;
}

/* The melt draws frames without asking for input. */
void DG_DropMouse(void)
{
    turn = 0;
    sent = scroll = 0;
}

static int get_key(int *pressed, unsigned char *key)
{
    PgEvent e;
    while (pg_poll_event(&e)) {
        if ((e.type != PG_EVT_KEY_DOWN && e.type != PG_EVT_KEY_UP) || e.code <= 0 || e.code > PG_KEY_F12)
            continue;
        const int down = e.type == PG_EVT_KEY_DOWN;
        if (down != !!held[e.code] && post(pressed, key, e.code, down)) return 1;
    }
    /* No release event arrives for Escape or after a loss of focus. */
    for (int i = 1; i <= PG_KEY_F12; ++i)
        if (held[i] && !pg_key_down(i) && post(pressed, key, i, 0)) return 1;
    for (size_t i = 0; i < BUTTONS; ++i) {
        if (!pushed[i]) continue;
        letter = -1;
        *pressed = pushed[i] == 2;
        *key = (unsigned char)buttons[i].key;
        --pushed[i];
        return 1;
    }
    return 0;
}

int DG_GetKey(int *pressed, unsigned char *key)
{
    static int polling;
    /* The mouse goes first, as a key can open the menu. A release ends the poll. */
    if (!polling) mouse();
    const int found = get_key(pressed, key);
    polling = found && *pressed;
    return found;
}

void DG_DrawFrame(void)
{
    pg_blit_ex(DG_ScreenBuffer, WIDTH, HEIGHT, WIDTH * 4, PG_PIXFMT_XRGB8, 0, 0,
               (float)pg_width(), (float)pg_height(), PG_FILTER_LINEAR);
    for (size_t i = 0; i < BUTTONS; ++i)
        if (pg_button(buttons[i].id, buttons[i].label)) pushed[i] = 2;
    if (!pg_frame()) exit(0);
    float dx, wheel;
    pg_mouse_delta(&dx, NULL, &wheel);
    turn += dx;
    if (wheel != 0) scroll = wheel > 0 ? 8 : 16;
}

static int finished;
static void finish(void) { finished = 1; }

int main(int argc, char **argv)
{
    const char *path = DoomGameData();
    char **args = malloc((size_t)(argc + 3) * sizeof *args);
    FILE *data = fopen(path, "rb");
    if (!data || !args) {
        fprintf(stderr, "Cannot open the game data %s\n", path);
        return 1;
    }
    fclose(data);
    args[0] = "doom";
    args[1] = "-iwad";
    args[2] = (char *)path;
    for (int i = 1; i < argc; ++i) args[i + 2] = argv[i];
    args[argc + 2] = NULL;
    DoomInitTables();
    doomgeneric_Create(argc + 2, args);
    I_AtExit(finish, 0);
    while (!finished) doomgeneric_Tick();
    return 0;
}
