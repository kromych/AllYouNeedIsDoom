// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::menus;

struct Patch
{
    short width, height, left, top;
}
extern fn void draw(int x, int y, Patch* image) @cname("V_DrawPatch");
extern fn Patch* lump(char* name, int tag) @cname("W_CacheLumpName");
struct Layer { void* state; int[3] values; }
struct Player
{
    void* body;
    int life;
    char[16] command;
    int view, height, delta, bob, health, armor, protection;
    int[6] powers, keys;
    int backpack;
    int[4] frags;
    int ready, pending;
    int[9] owned;
    int[4] ammo, limits;
    int attack, used, cheats, refire, kills, items, secrets;
    char* message;
    int damage, bonus;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
extern Player[4] players;
extern int gamemode;
extern int netgame;
extern fn void sound(void* source, int id) @cname("S_StartSound");
extern int gameversion;
extern int consoleplayer;
extern int automapactive;
struct Event { int kind, code, key, x, y; }
extern int gamemission;
extern fn void warp(int skill, int ep, int map) @cname("G_DeferedInitNew");
extern int joybmenu;
extern int key_menu_activate;
extern int key_menu_up;
extern int key_menu_down;
extern int key_menu_left;
extern int key_menu_right;
extern int key_menu_back;
extern int key_menu_forward;
extern int key_menu_confirm;
extern int key_menu_abort;
extern int key_menu_help;
extern int key_menu_save;
extern int key_menu_load;
extern int key_menu_volume;
extern int key_menu_detail;
extern int key_menu_qsave;
extern int key_menu_endgame;
extern int key_menu_messages;
extern int key_menu_qload;
extern int key_menu_quit;
extern int key_menu_gamma;
extern int key_menu_incscreen;
extern int key_menu_decscreen;
extern int key_menu_screenshot;
extern fn void* fopen(char* path, char* mode);
extern fn int fclose(void* f);
extern fn usz fread(void* buf, usz width, usz n, void* f);
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn usz strlen(char* text);
extern fn int toupper(int c);

extern int chat_on;
extern int message_dontfuckwithme;
extern Patch*[63] hu_font;
extern int vanilla_keyboard_mapping;
extern int usegamma;
extern int sfxVolume;
extern int musicVolume;
extern int demoplayback;
extern int testcontrols;
extern int gametic;
extern int devparm;
extern int usergame;
extern fn int can_save() @cname("G_CanSave");
extern fn int valid_file(void* f) @cname("DoomCheckFile");
extern fn int desktop() @cname("DoomDesktop");
extern char*[8] doom1_endmsg;
extern char*[8] doom2_endmsg;
extern char*[22] text @cname("DoomMenuText");
extern fn int strcmp(char* a, char* b);
extern fn int copy(char* dst, char* src, usz n) @cname("M_StringCopy");
extern fn void format(char* dst, usz n, char* fmt, char* s) @cname("DoomFormatText");
extern fn char* filename(int i) @cname("P_SaveGameFile");
extern fn void restore(char* path) @cname("G_LoadGame");
extern fn void save(int i, char* name) @cname("G_SaveGame");
extern fn void screenshot() @cname("G_ScreenShot");
extern fn void title() @cname("D_StartTitle");
extern fn void resize(int blocks, int detail) @cname("R_SetViewSize");
extern fn void palette(void* p) @cname("I_SetPalette");
extern fn void effects(int volume) @cname("S_SetSfxVolume");
extern fn void music(int volume) @cname("S_SetMusicVolume");
extern fn void wait(int tics) @cname("I_WaitVBL");
extern fn int time() @cname("I_GetTime");
extern fn void quit() @cname("I_Quit");

int mouseSensitivity @export("mouseSensitivity") = 5;
int showMessages @export("showMessages") = 1;
int detailLevel @export("detailLevel");
int screenblocks @export("screenblocks") = 10;
int quickSaveSlot @export("quickSaveSlot");
int inhelpscreens @export("inhelpscreens");
int menuactive @export("menuactive");
short whichSkull @export("whichSkull");
short skullAnimCounter @export("skullAnimCounter");

const int MAIN = 0;
const int EPISODE = 1;
const int SKILL = 2;
const int OPTIONS = 3;
const int SOUND = 4;
const int LOAD = 5;
const int SAVE = 6;
const int HELP = 7;
const int MORE = 8;

struct Menu
{
    int x, y, parent, rows, last;
    char[9] keys;
}
Menu[9] menus = {
    {97,64,-1,6,0,"nolsrq"}, {48,63,MAIN,4,0,"ktit"}, {48,63,EPISODE,5,2,"ihhun"},
    {60,37,MAIN,8,0,"emgs\0m\0s"}, {80,64,OPTIONS,4,0,"s\0m"},
    {80,54,MAIN,6,0,"123456"}, {80,54,MAIN,6,0,"123456"},
    {280,185,MAIN,1,0,""}, {330,175,HELP,1,0,""}
};

int page;
int item;
int episode;
int slot;
int cursor;
bool editing;
bool choosing_quickload;
char[24][6] names;
char[24] old;
bool[6] present;
int question;
char* message;
char[160] prompt;
int mouse_wait;
int joy_wait;
int dx;
int dy;

fn void select_page(int p)
{
    choosing_quickload = false;
    page = p;
    item = menus[p].last;
}

fn void init() @export("M_Init")
{
    bool commercial = gamemode == 2;
    menus[MAIN].rows = commercial ? 5 : 6;
    menus[MAIN].y = commercial ? 72 : 64;
    menus[MAIN].keys[4] = commercial ? 'q' : 'r';
    menus[SKILL].parent = commercial ? MAIN : EPISODE;
    menus[EPISODE].rows = gameversion < 6 ? 3 : 4;
    select_page(MAIN);
    menuactive = 0;
    whichSkull = 0;
    skullAnimCounter = 10;
    question = -1;
    quickSaveSlot = -1;
}

fn void tick() @export("M_Ticker")
{
    skullAnimCounter--;
    if (skullAnimCounter <= 0)
    {
        whichSkull ^= 1;
        skullAnimCounter = 8;
    }
}

fn void panel() @export("M_StartControlPanel")
{
    if (menuactive) return;
    menuactive = 1;
    select_page(MAIN);
}

fn void clear() @export("M_ClearMenus") { menuactive = 0; }

fn int status()
{
    if (page == LOAD && !present[item]) return 0;
    if (page == OPTIONS)
    {
        if (item == 4 || item == 6) return -1;
        if (item == 3 || item == 5) return 2;
    }
    if (page == SOUND) return item & 1 ? -1 : 2;
    return 1;
}

fn void ask(int n)
{
    question = n;
    menuactive = 1;
    message = text[n];
    if (n == 3 || n == 6)
    {
        format(&prompt[0],80,message,&names[quickSaveSlot][0]);
        message = &prompt[0];
    }
    else if (n == 14)
    {
        int i = gametic%8;
        char* line = gamemission == 0 || gamemission == 4 ? doom1_endmsg[i] : doom2_endmsg[i];
        format(&prompt[0],160,message,line);
        message = &prompt[0];
    }
}

fn void slots()
{
    for (int i = 0; i < 6; i++)
    {
        void* f = fopen(filename(i),"rb");
        present[i] = f && valid_file(f) && fread(&names[i][0],1,24,f) == 24;
        if (f) fclose(f);
        names[i][23] = 0;
        if (!present[i]) copy(&names[i][0],text[0],24);
    }
}

fn void save_slot(int i)
{
    save(i,&names[i][0]);
    clear();
    if (quickSaveSlot == -2) quickSaveSlot = i;
}

fn void load_slot(int i)
{
    restore(filename(i));
    clear();
}

fn void quick_save()
{
    if (!usergame || !can_save()) { sound(null,34); return; }
    if (quickSaveSlot >= 0) { ask(3); return; }
    panel();
    slots();
    select_page(SAVE);
    quickSaveSlot = -2;
}

fn void quick_load()
{
    if (netgame) { ask(4); }
    else if (quickSaveSlot >= 0) { ask(6); }
    else if (!desktop()) { ask(5); }
    else
    {
        panel();
        load_menu();
        choosing_quickload = true;
    }
}

fn void load_result(int success) @export("M_LoadResult")
{
    if (choosing_quickload && success) quickSaveSlot = menus[LOAD].last;
    choosing_quickload = false;
}

fn int answer(int key)
{
    int n = question;
    bool confirm = n == 3 || n == 6 || n == 8 || n == 13 || n == 14;
    if (confirm && key != 32 && key != 27 && key != key_menu_confirm && key != key_menu_abort) return 0;
    question = -1;
    if (key == key_menu_confirm)
    {
        switch (n)
        {
            case 3: save_slot(quickSaveSlot); sound(null,24);
            case 6: load_slot(quickSaveSlot); sound(null,24);
            case 8: warp(4,episode+1,1);
            case 13: menus[page].last = item; clear(); title();
            case 14:
                if (!netgame)
                {
                    int[8] first = {57,26,27,31,35,36,38,52};
                    int[8] second = {80,93,95,31,56,72,78,52};
                    int i = (gametic >> 2) & 7;
                    sound(null,gamemode == 2 ? second[i] : first[i]);
                    wait(105);
                }
                quit();
            default: break;
        }
    }
    clear();
    sound(null,24);
    return 1;
}

fn int width(char* s)
{
    int w = 0;
    for (int i = 0; s[i]; i++)
    {
        int c = toupper(s[i])-33;
        w += c < 0 || c >= 63 ? 4 : hu_font[c].width;
    }
    return w;
}

fn void edit(int key, int ch)
{
    char* s = &names[slot][0];
    switch (key)
    {
        case 127:
            if (cursor > 0)
            {
                cursor--;
                s[cursor] = 0;
            }
        case 27:
            editing = false;
            names[slot] = old;
        case 13:
            editing = false;
            if (s[0]) save_slot(slot);
        default:
            int c = toupper(vanilla_keyboard_mapping ? key : ch);
            if (c >= 32 && c <= 95 && cursor < 23 && width(s) < 176)
            {
                s[cursor] = (char)c;
                cursor++;
                s[cursor] = 0;
            }
    }
}

fn void load_menu()
{
    if (netgame) { ask(1); return; }
    select_page(LOAD);
    slots();
}

fn void save_menu()
{
    if (!usergame || !can_save()) { ask(2); return; }
    select_page(SAVE);
    slots();
}

fn void end_game()
{
    if (!usergame) { sound(null,34); }
    else { ask(netgame ? 12 : 13); }
}

fn void messages()
{
    showMessages = 1-showMessages;
    players[consoleplayer].message = text[10+showMessages];
    message_dontfuckwithme = 1;
}

fn void detail()
{
    detailLevel = 1-detailLevel;
    resize(screenblocks,detailLevel);
    players[consoleplayer].message = text[15+detailLevel];
}

fn void slide(int* value, int delta, int min, int max)
{
    if ((delta < 0 && *value > min) || (delta > 0 && *value < max)) *value += delta;
}

fn void size_view(int delta)
{
    slide(&screenblocks,delta,3,11);
    resize(screenblocks,detailLevel);
}

fn void adjust(int delta)
{
    if (page == SOUND)
    {
        if (item == 0)
        {
            slide(&sfxVolume,delta,0,15);
            effects(8*sfxVolume);
        }
        else
        {
            slide(&musicVolume,delta,0,15);
            music(8*musicVolume);
        }
    }
    else if (item == 3) { size_view(delta); }
    else { slide(&mouseSensitivity,delta,0,9); }
}

fn void choose()
{
    switch (page)
    {
        case MAIN:
            switch (item)
            {
                case 0:
                    if (netgame && !demoplayback) { ask(7); }
                    else { select_page(gamemode == 2 || gameversion == 9 ? SKILL : EPISODE); }
                case 1: select_page(OPTIONS);
                case 2: load_menu();
                case 3: save_menu();
                case 4:
                    if (gamemode == 2) { ask(14); }
                    else { select_page(HELP); }
                default: ask(14);
            }
        case EPISODE:
            if (gamemode == 0 && item)
            {
                ask(9);
                select_page(HELP);
                return;
            }
            episode = gamemode == 1 && item > 2 ? 0 : item;
            select_page(SKILL);
        case SKILL:
            if (item == 4) { ask(8); return; }
            warp(item,episode+1,1);
            clear();
        case OPTIONS:
            switch (item)
            {
                case 0: end_game();
                case 1: messages();
                case 2: detail();
                case 7: select_page(SOUND);
                default: break;
            }
        case LOAD: load_slot(item);
        case SAVE:
            slot = item;
            editing = true;
            old = names[slot];
            if (!strcmp(&names[slot][0],text[0])) names[slot][0] = 0;
            cursor = (int)strlen(&names[slot][0]);
        case HELP: select_page(gameversion <= 4 && gamemode != 2 ? MORE : MAIN);
        case MORE: select_page(MAIN);
        default: break;
    }
}

fn int shortcut(int key)
{
    if (key == key_menu_decscreen || key == key_menu_incscreen)
    {
        if (automapactive || chat_on) return 0;
        size_view(key == key_menu_decscreen ? -1 : 1);
        sound(null,22);
        return 1;
    }
    if (key == key_menu_help)
    {
        panel();
        select_page(gamemode == 3 ? MORE : HELP);
        item = 0;
    }
    else if (key == key_menu_save || key == key_menu_load)
    {
        panel();
        sound(null,23);
        if (key == key_menu_save) { save_menu(); }
        else { load_menu(); }
        return 1;
    }
    else if (key == key_menu_volume) { panel(); select_page(SOUND); item = 0; }
    else if (key == key_menu_detail) { detail(); }
    else if (key == key_menu_qsave) { sound(null,23); quick_save(); return 1; }
    else if (key == key_menu_endgame) { sound(null,23); end_game(); return 1; }
    else if (key == key_menu_messages) { messages(); }
    else if (key == key_menu_qload) { sound(null,23); quick_load(); return 1; }
    else if (key == key_menu_quit) { sound(null,23); ask(14); return 1; }
    else if (key == key_menu_gamma)
    {
        usegamma = (usegamma+1)%5;
        players[consoleplayer].message = text[17+usegamma];
        palette(lump("PLAYPAL",8));
        return 1;
    }
    else if (key == key_menu_activate) { panel(); }
    else { return 0; }
    sound(null,23);
    return 1;
}

fn int translate(Event* e)
{
    if (e.kind == 0) return e.code;
    int key = -1;
    int now = time();
    if (e.kind == 3 && joy_wait < now)
    {
        if (e.x)
        {
            key = e.x < 0 ? key_menu_up : key_menu_down;
            joy_wait = now+5;
        }
        if (e.key)
        {
            key = e.key < 0 ? key_menu_left : key_menu_right;
            joy_wait = now+2;
        }
        if (e.code & 3)
        {
            key = e.code & 2 ? key_menu_back : key_menu_forward;
            joy_wait = now+5;
        }
        if (joybmenu >= 0 && joybmenu < 32 && (e.code & (1 << joybmenu)))
        {
            key = key_menu_activate;
            joy_wait = now+5;
        }
    }
    else if (e.kind == 2 && mouse_wait < now)
    {
        dx += e.key;
        dy += e.x;
        if (dy < -30 || dy > 30)
        {
            key = dy < 0 ? key_menu_down : key_menu_up;
            dy = 0;
            mouse_wait = now+5;
        }
        if (dx < -30 || dx > 30)
        {
            key = dx < 0 ? key_menu_left : key_menu_right;
            dx = 0;
            mouse_wait = now+5;
        }
        if (e.code & 3)
        {
            key = e.code & 2 ? key_menu_back : key_menu_forward;
            mouse_wait = now+15;
        }
    }
    return key;
}

fn int respond(Event* e) @export("M_Responder")
{
    if (testcontrols)
    {
        if (e.kind == 4 || (!e.kind && (e.code == key_menu_activate || e.code == key_menu_quit)))
        {
            quit();
            return 1;
        }
        return 0;
    }
    if (e.kind == 4)
    {
        if (menuactive && question == 14) return answer(key_menu_confirm);
        sound(null,23);
        ask(14);
        return 1;
    }
    int ch = e.kind == 0 ? e.key : 0;
    int key = translate(e);
    if (key == -1) return 0;
    if (editing) { edit(key,ch); return 1; }
    if (question >= 0) return answer(key);
    if ((devparm && key == key_menu_help) || (key && key == key_menu_screenshot))
    {
        screenshot();
        return 1;
    }
    if (!menuactive) return shortcut(key);
    Menu* menu = &menus[page];
    int n = menu.rows;
    if (key == key_menu_down || key == key_menu_up)
    {
        int step = key == key_menu_down ? 1 : n-1;
        while (true)
        {
            item = (item+step)%n;
            sound(null,19);
            if (status() != -1) break;
        }
    }
    else if (key == key_menu_left || key == key_menu_right)
    {
        if (status() == 2)
        {
            sound(null,22);
            adjust(key == key_menu_left ? -1 : 1);
        }
    }
    else if (key == key_menu_forward)
    {
        int kind = status();
        if (kind > 0)
        {
            menu.last = item;
            if (kind == 2) { adjust(1); }
            else { choose(); }
            sound(null,kind == 2 ? 22 : 1);
        }
    }
    else if (key == key_menu_activate)
    {
        menu.last = item;
        clear();
        sound(null,24);
    }
    else if (key == key_menu_back)
    {
        menu.last = item;
        if (menu.parent >= 0)
        {
            select_page(menu.parent);
            sound(null,23);
        }
    }
    else
    {
        if (!ch && key != 255 && key != 186 && key != 197 && key != 198) return 0;
        for (int i = 1; i <= n; i++)
        {
            int j = (item+i)%n;
            if (menu.keys[j] == ch)
            {
                item = j;
                sound(null,19);
                return 1;
            }
        }
        return 0;
    }
    return 1;
}

fn void write(int left, int y, char* s)
{
    int x = left;
    for (int i = 0; s[i]; i++)
    {
        if (s[i] == '\n')
        {
            x = left;
            y += 12;
            continue;
        }
        int c = toupper(s[i])-33;
        if (c < 0 || c >= 63) { x += 4; continue; }
        int w = hu_font[c].width;
        if (x+w > 320) break;
        draw(x,y,hu_font[c]);
        x += w;
    }
}

fn void dialog()
{
    int lines = 1;
    for (int i = 0; message[i]; i++)
    {
        if (message[i] == '\n') lines++;
    }
    int h = hu_font[0].height;
    int y = 100-lines*h/2;
    char[80] line;
    int at = 0;
    while (message[at])
    {
        int n = 0;
        while (message[at] && message[at] != '\n' && n < 79)
        {
            line[n] = message[at];
            n++;
            at++;
        }
        if (message[at] == '\n') at++;
        line[n] = 0;
        write(160-width(&line[0])/2,y,&line[0]);
        y += h;
    }
}

fn void pic(int x, int y, char* name) { draw(x,y,lump(name,8)); }

fn void slider(int x, int y, int n, int value)
{
    pic(x,y,"M_THERML");
    for (int i = 1; i <= n; i++) pic(x+8*i,y,"M_THERMM");
    pic(x+8*(n+1),y,"M_THERMR");
    pic(x+8*(value+1),y,"M_THERMO");
}

fn void draw_slots()
{
    pic(72,28,page == LOAD ? "M_LOADG" : "M_SAVEG");
    for (int i = 0; i < 6; i++)
    {
        int y = 54+16*i;
        pic(72,y+7,"M_LSLEFT");
        for (int j = 0; j < 24; j++) pic(80+8*j,y+7,"M_LSCNTR");
        pic(272,y+7,"M_LSRGHT");
        write(80,y,&names[i][0]);
    }
    if (page == SAVE && editing) write(80+width(&names[slot][0]),54+16*slot,"_");
}

fn void help()
{
    inhelpscreens = 1;
    if (page == MORE) { pic(0,0,"HELP1"); return; }
    menus[HELP].x = 330;
    menus[HELP].y = 175;
    switch (gameversion)
    {
        case 1: case 2: case 3: case 4: case 5:
            if (gamemode == 2)
            {
                menus[HELP].y = 165;
                pic(0,0,"HELP");
            }
            else
            {
                menus[HELP].x = 280;
                menus[HELP].y = 185;
                pic(0,0,"HELP2");
            }
        case 6: case 9: pic(0,0,"HELP1");
        case 7: case 8: pic(0,0,"HELP");
        default: fail("Unhandled game version");
    }
}

fn void render() @export("M_Drawer")
{
    inhelpscreens = 0;
    if (question >= 0) { dialog(); return; }
    if (!menuactive) return;
    Menu* m = &menus[page];
    switch (page)
    {
        case MAIN:
            pic(94,2,"M_DOOM");
            pic(97,m.y,"M_NGAME");
            pic(97,m.y+16,"M_OPTION");
            pic(97,m.y+32,"M_LOADG");
            pic(97,m.y+48,"M_SAVEG");
            if (m.rows == 6) pic(97,m.y+64,"M_RDTHIS");
            pic(97,m.y+16*(m.rows-1),"M_QUITG");
        case EPISODE:
            pic(54,38,"M_EPISOD");
            pic(48,63,"M_EPI1");
            pic(48,79,"M_EPI2");
            pic(48,95,"M_EPI3");
            if (m.rows == 4) pic(48,111,"M_EPI4");
        case SKILL:
            pic(96,14,"M_NEWG");
            pic(54,38,"M_SKILL");
            pic(48,63,"M_JKILL");
            pic(48,79,"M_ROUGH");
            pic(48,95,"M_HURT");
            pic(48,111,"M_ULTRA");
            pic(48,127,"M_NMARE");
        case OPTIONS:
            pic(108,15,"M_OPTTTL");
            pic(235,69,detailLevel ? "M_GDLOW" : "M_GDHIGH");
            pic(180,53,showMessages ? "M_MSGON" : "M_MSGOFF");
            slider(60,133,10,mouseSensitivity);
            slider(60,101,9,screenblocks-3);
            pic(60,37,"M_ENDGAM");
            pic(60,53,"M_MESSG");
            pic(60,69,"M_DETAIL");
            pic(60,85,"M_SCRNSZ");
            pic(60,117,"M_MSENS");
            pic(60,149,"M_SVOL");
        case SOUND:
            pic(60,38,"M_SVOL");
            slider(80,80,16,sfxVolume);
            slider(80,112,16,musicVolume);
            pic(80,64,"M_SFXVOL");
            pic(80,96,"M_MUSVOL");
        case SAVE: case LOAD: draw_slots();
        case HELP: case MORE: help();
        default: return;
    }
    pic(m.x-32,m.y-5+16*item,whichSkull ? "M_SKULL2" : "M_SKULL1");
}
