// SPDX-License-Identifier: GPL-2.0-or-later
module doom::window;

struct Texture { uint id; int width, height, levels, format; }
struct Image { void* data; int width, height, levels, format; }
struct Rect { float x, y, w, h; }
struct Delta { float x, y; }
struct Event { int kind, buttons, dx, dy, unused; }
alias Hook = fn void();

extern uint* screen @cname("DG_ScreenBuffer");
extern fn void create(int argc, char** argv) @cname("doomgeneric_Create");
extern fn void tick() @cname("doomgeneric_Tick");
extern fn void quit() @cname("I_Quit");
extern fn void on_exit(Hook run, int error) @cname("I_AtExit");
extern fn int grab() @cname("D_GrabMouseCallback");
extern fn void post(Event* e) @cname("D_PostEvent");
extern fn int option(char* name) @cname("M_CheckParm");
extern fn void* memset(void* p, int value, usz n);
extern fn char* duplicate(char* s) @cname("M_StringDuplicate");
extern fn void free(void* p);
extern fn void exit(int status);

extern fn char* directory() @cname("GetWorkingDirectory");
extern fn char* app_directory() @cname("GetApplicationDirectory");
extern fn void set_directory(char* path) @cname("D_SetGameDirectory");
extern fn int change(char* path) @cname("ChangeDirectory");
extern fn void flags(uint options) @cname("SetConfigFlags");
extern fn void open_window(int w, int h, char* title) @cname("InitWindow");
extern fn bool ready() @cname("IsWindowReady");
extern fn void exit_key(int key) @cname("SetExitKey");
extern fn void close_window() @cname("CloseWindow");
extern fn bool closing() @cname("WindowShouldClose");
extern fn bool focused() @cname("IsWindowFocused");
extern fn int width() @cname("GetScreenWidth");
extern fn int height() @cname("GetScreenHeight");
extern fn int render_width() @cname("GetRenderWidth");
extern fn int render_height() @cname("GetRenderHeight");
extern fn double seconds() @cname("GetTime");
extern fn void wait(double delay) @cname("WaitTime");
extern fn void begin() @cname("BeginDrawing");
extern fn void end() @cname("EndDrawing");
extern fn void clear() @cname("rlClearToBlack");
extern fn void load(Texture* tex, Image* src) @cname("rlLoadImageTexture");
extern fn void upload(Texture* tex, void* pixels) @cname("rlRefreshTexture");
extern fn void draw(Texture* tex, Rect* src, Rect* dest) @cname("rlDrawImageTexture");
extern fn void release(Texture* tex) @cname("rlReleaseTexture");
extern fn void flush() @cname("rlDrawRenderBatchActive");
extern fn void* read_pixels(int w, int h) @cname("rlReadScreenPixels");
extern fn void* colors(Image* src) @cname("rlImageColors");
extern fn void unload(void* p) @cname("UnloadImageColors");
extern fn bool save(char* name, void* p, int size) @cname("SaveFileData");
extern fn bool down(int key) @cname("IsKeyDown");
extern fn bool button(int index) @cname("IsMouseButtonDown");
extern fn void motion(Delta* d) @cname("rlGetMouseDelta");
extern fn void capture() @cname("DisableCursor");
extern fn void ungrab() @cname("EnableCursor");

Texture texture;
extern fn int configure() @cname("R_ConfigureView");
extern fn void cycle(int key) @cname("R_CycleScale");
extern fn void present_view(uint* out) @cname("R_PresentView");
int frame_width = 640;
int frame_height = 400;
uint[1024000] rgba;
bool cycle_test;
bool[347] held;
char[347] sent;
bool captured, testing, timed, finished;
ulong clock_units = 35000;
int frames, changes;

fn int smoke() @export("DesktopSmoke") => (int)testing;
extern fn char* settings_path() @cname("DoomPreferencesPath");
extern fn char* temporary(char* path) @cname("DoomTempPath");
extern fn int replace(char* tmp, char* path) @cname("DoomReplaceFile");
extern fn void* fopen(char* path, char* mode);
extern fn usz fread(void* p, usz size, usz n, void* file);
extern fn usz fwrite(void* p, usz size, usz n, void* file);
extern fn int fclose(void* file);
extern fn int remove(char* path);
extern fn usz strlen(char* s);
extern fn void format(char* p, usz n, char* fmt, int i) @cname("DoomFormatInt");
extern fn int render_scale() @cname("R_GetRenderPreference");
extern fn int art_scale() @cname("R_GetArtPreference");
extern fn int filter() @cname("R_GetFilterPreference");
extern fn void pump() @cname("I_UpdateSound");
extern fn int god_mode() @cname("ST_GodMode");
extern int musicVolume;
extern int sfxVolume;
extern int mouseSensitivity;
extern int mousex;
extern int screenblocks;
extern int detailLevel;
extern int showMessages;
extern int usegamma;

// Shared desktop settings, with raylib keyboard codes for editable bindings.
fn char* label(int i)
{
    switch (i)
    {
        case 0: return "render_scale=";
        case 1: return "art_scale=";
        case 2: return "mmpx=";
        case 3: return "music_volume=";
        case 4: return "sfx_volume=";
        case 5: return "mouse_sensitivity=";
        case 6: return "screenblocks=";
        case 7: return "detaillevel=";
        case 8: return "show_messages=";
        case 9: return "usegamma=";
        case 10: return "key_forward=";
        case 11: return "key_backward=";
        case 12: return "key_left=";
        case 13: return "key_right=";
        case 14: return "key_use=";
        case 15: return "key_fire=";
        case 16: return "key_run=";
        default: return "always_run=";
    }
}

int[18] prefs = {4,8,0,8,8,5,10,0,1,0,87,83,65,68,69,341,340,0};
char* config;

fn int preference(int i, int fallback) @export("DesktopPreference")
{
    return i >= 0 && i < 18 ? prefs[i] : fallback;
}

fn bool valid(int i, int n)
{
    switch (i)
    {
        case 0: case 1: return n == 1 || n == 2 || n == 4 || (i == 1 && n == 8);
        case 2: case 7: case 8: case 17: return n <= 1;
        case 3: case 4: return n <= 15;
        case 5: return n <= 9;
        case 6: return n >= 3 && n <= 11;
        case 9: return n <= 4;
        default: return (n >= 32 && n <= 96) || (n >= 340 && n <= 346);
    }
}

fn void parse(char* line, int n)
{
    if (n > 0 && line[n-1] == 13) --n;
    for (int i = 0; i < 18; ++i)
    {
        char* key = label(i);
        int len = (int)strlen(key);
        if (n <= len || n > len+3) continue;
        int j = 0;
        while (j < len && key[j] == line[j]) ++j;
        if (j != len) continue;
        int value = 0;
        for (; j < n; ++j)
        {
            if (line[j] < '0' || line[j] > '9') return;
            value = value*10 + (int)line[j] - '0';
        }
        if (valid(i, value)) prefs[i] = value;
        return;
    }
}

fn void restore()
{
    if ((testing || timed) && !option("-test-prefs")) return;
    config = settings_path();
    if (!config) return;
    void* file = fopen(config, "rb");
    if (!file) return;
    char[4096] data;
    int n = (int)fread(&data, 1, 4096, file);
    fclose(file);
    if (n == 4096)
    {
        config = null;
        return;
    }
    int start = 0;
    for (int i = 0; i <= n; ++i)
    {
        if (i != n && data[i] != 10) continue;
        parse(&data[start], i-start);
        start = i+1;
    }
    musicVolume = prefs[3];
    sfxVolume = prefs[4];
    mouseSensitivity = prefs[5];
    screenblocks = prefs[6];
    detailLevel = prefs[7];
    showMessages = prefs[8];
    usegamma = prefs[9];
}

fn void remember() @export("DesktopRemember")
{
    if (!config) return;
    if (render_scale() != 0)
    {
        prefs[0] = render_scale();
        prefs[1] = art_scale();
        prefs[2] = filter();
    }
    prefs[3] = musicVolume;
    prefs[4] = sfxVolume;
    prefs[5] = mouseSensitivity;
    prefs[6] = screenblocks;
    prefs[7] = detailLevel;
    prefs[8] = showMessages;
    prefs[9] = usegamma;
    char* tmp = temporary(config);
    if (!tmp) return;
    void* file = fopen(tmp, "wb");
    if (file)
    {
        bool ok = true;
        for (int i = 0; i < 18; ++i)
        {
            char[16] number;
            format(&number[0],16,"%i\n",prefs[i]);
            char* key = label(i);
            usz n = strlen(&number[0]);
            usz len = strlen(key);
            if (fwrite(key,1,len,file) != len || fwrite(&number,1,n,file) != n)
            {
                ok = false;
                break;
            }
        }
        if (fclose(file) != 0 || !ok || replace(tmp,config) != 0) remove(tmp);
    }
    free(tmp);
}

int letter = -1;
int[256] sources;
bool help_test, cheat_test;
fn int physical() @export("DesktopInputText") => letter;

fn bool simulated(int i)
{
    if (help_test) return i == 290 && frames >= 55 && frames < 60;
    if (cheat_test)
    {
        int[5] sequence = {'I','D','D','Q','D'};
        int t = frames-55;
        return t >= 0 && t < 30 && t%6 < 2 && sequence[t/6] == i;
    }
    return (i == 'W' && frames >= 55 && frames < 73) ||
           (i == 341 && frames >= 65 && frames < 101) ||
           (cycle_test && ((i == 300 && frames >= 75 && frames < 80) ||
           (i == 301 && ((frames >= 85 && frames < 90) || (frames >= 95 && frames < 100)))));
}

fn void init() @export("DG_Init")
{
    set_directory(app_directory());
    testing = option("-smoke") != 0;
    timed = option("-window-test") != 0;
    help_test = testing && option("-test-help") != 0;
    cheat_test = testing && option("-test-cheats") != 0;
    restore();
    if (configure())
    {
        frame_width = 1280;
        frame_height = 800;
    }
    memset(screen, 0, 1024000);
    cycle_test = testing && option("-cycle-scales") != 0;
    if (testing) return;
    char* cwd = duplicate(directory());
    flags(timed ? 0x2084 : 0x2004); // hide the high-DPI window during tests
    open_window(960, 720, "All You Need Is Doom");
    change(cwd);
    free(cwd);
    if (!ready()) exit(1);
    exit_key(0);
    Image src = { &rgba, frame_width, frame_height, 1, 7 };
    load(&texture, &src);
    if (!texture.id) exit(1);
}

// Keep the application title when the engine announces the IWAD.
fn void title(char* name) @export("DG_SetWindowTitle") {}
fn uint ticks() @export("DG_GetTicksMs")
{
    if (testing) return (uint)((clock_units + 34) / 35);
    return 1000 + (uint)(seconds() * 1000.0);
}
fn void sleep(uint ms) @export("DG_SleepMs")
{
    if (testing) { clock_units += (ulong)ms * 35; }
    else { wait((double)ms / 1000.0); }
}

extern fn void wheel(Delta* d) @cname("rlGetMouseWheelMove");
float scroll, turn;
int posted;
fn void mouse()
{
    bool active = focused() && grab() != 0;
    if (captured != active)
    {
        if (active) { capture(); }
        else { ungrab(); }
        captured = active;
        scroll = turn = 0;
        posted = 0;
        Event e = { 2, 0, 0, 0, 0 };
        post(&e);
    }
    else if (active)
    {
        Delta d;
        motion(&d);
        turn += d.x;
        wheel(&d);
        scroll += d.y;
    }
}

// The game keeps the last movement it was sent and clears mousex on use.
// Send the unused movement again, or an event without any would erase it.
// An open menu would take the buttons for a choice.
fn void post_mouse()
{
    if (!captured || !grab()) return;
    Event e = { 2, 0, 0, 0, 0 };
    e.buttons = (int)button(0) + 2*(int)button(1);
    if (scroll >= 1 || scroll <= -1)
    {
        Event pulse = { 2, e.buttons | (scroll > 0 ? 8 : 16), 0, 0, 0 };
        post(&pulse);
        scroll = 0;
    }
    if (!mousex) turn -= posted;
    posted = e.dx = (int)turn;
    post(&e);
}

fn void snapshot(char* path, void* pixels, int size)
{
    if (!save(path, pixels, size)) exit(2);
    unload(pixels);
}

fn void present() @export("DG_DrawFrame")
{
    ++frames;
    if (testing)
    {
        clock_units += 1000;
        if (frames != 120) return;
    }
    if (frame_width == 1280) { present_view(&rgba[0]); }
    else
    {
        for (int i = 0; i < 256000; ++i)
        {
            uint p = screen[i];
            rgba[i] = 0xff000000u | (p & 255) << 16 | (p & 0xff00) | (p >> 16 & 255);
        }
    }
    if (testing)
    {
        Image image = { &rgba, frame_width, frame_height, 1, 7 };
        snapshot("video.rgba", colors(&image), frame_width*frame_height*4);
        return;
    }
    upload(&texture, &rgba);
    float w = (float)width();
    float h = (float)height();
    float unit = w*3 < h*4 ? w/4 : h/3;
    Rect src = { 0.0, 0.0, (float)frame_width, (float)frame_height };
    Rect dst = { w/2 - 2*unit, h/2 - 1.5f*unit, 4*unit, 3*unit };
    begin();
    clear();
    draw(&texture, &src, &dst);
    if (timed && frames == 120)
    {
        flush();
        int rw = render_width();
        int rh = render_height();
        snapshot("window.rgba", read_pixels(rw, rh), rw*rh*4);
    }
    end();
    pump(); // Keep streaming audio during wipes between game ticks.
    if (!timed) mouse();
}

fn int key_code(int k)
{
    if (testing || grab())
    {
        int[7] actions = {173,175,160,161,162,163,182};
        for (int i = 0; i < 7; ++i)
        {
            if (prefs[10+i] == k) return actions[i];
        }
        if (k == ' ') return 162;
    }
    if (k >= 290 && k <= 299) return k - 103;
    switch (k)
    {
        case 256: return 27;
        case 257: return 13;
        case 258: return 9;
        case 259: return 127;
        case 262: return 174;
        case 263: return 172;
        case 264: return 175;
        case 265: return 173;
        case 284: return 255;
        case 300: case 301: return k - 85;
        case 340: case 344: return 182;
        case 341: case 345: return 163;
        case 342: case 346: return 184;
        default: break;
    }
    if (k >= 'A' && k <= 'Z') return k + 32;
    return k < 128 ? k : 0;
}

// The melt draws frames without asking for input.
fn void drop_mouse() @export("DG_DropMouse")
{
    scroll = turn = 0;
    posted = 0;
}

bool polling;
fn int read_key(int* pressed, char* key) @export("DG_GetKey")
{
    // The mouse goes first, as a key can open the menu. A release ends the poll.
    if (!polling) post_mouse();
    polling = false;
    for (int i = 32; i < 347; ++i)
    {
        bool active = testing ? simulated(i) : focused() && down(i);
        if (active == held[i]) continue;
        held[i] = active;
        if (i == 268)
        {
            if (active && grab()) prefs[17] = 1 - prefs[17];
            continue;
        }
        if (frame_width == 1280 && (i == 300 || i == 301))
        {
            if (active) cycle(i);
            continue;
        }
        if (active) sent[i] = (char)key_code(i);
        if (!sent[i]) continue;
        int code = (int)sent[i];
        sources[code] += active ? 1 : -1;
        if (sources[code] != (active ? 1 : 0)) continue;
        letter = i >= 'A' && i <= 'Z' ? i+32 : -1;
        *pressed = (int)active;
        *key = sent[i];
        ++changes;
        polling = active;
        return 1;
    }
    return 0;
}

fn void finish() { finished = true; }
fn int run(int argc, char** argv) @export("main")
{
    create(argc, argv);
    on_exit(&finish, 0);
    on_exit(&remember, 0);
    while (!finished)
    {
        if (testing && frames >= 120)
        {
            remember();
            int expected = help_test ? 2 : (cheat_test ? 10 : 4);
            if (cheat_test && !god_mode()) return 4;
            return changes == expected ? 0 : 3;
        }
        if (!testing && (closing() || (timed && frames >= 120)))
        {
            quit();
            break;
        }
        tick();
    }
    if (!testing)
    {
        release(&texture);
        close_window();
    }
    return 0;
}
