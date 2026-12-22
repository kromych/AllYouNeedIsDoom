// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::hud;

const char ENTER = 13;
const char ESCAPE = 27;
const char BROADCAST = 5;
const int TIMEOUT = 4 * 35;

struct Glyph { short width, height; }
struct Line
{
    int x, y;
    Glyph** font;
    int first;
    char[81] text;
    int count, dirty;
}
struct History { Line[4] rows; int height, current; int* on; int visible; }
struct Prompt { Line row; int margin; int* on; int visible; }
struct Layer { void* state; int[3] values; }
struct Player
{
    void* body;
    int life;
    char[4] motion;
    char chat;
    char[11] command;
    int[50] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Event { int kind, code, key, x, y; }

extern char*[10] chat_macros;
extern char*[4] player_names;
extern char*[45] mapnames;
extern char*[96] mapnames_commercial;
extern Player[4] players;
extern int[4] playeringame;
extern int consoleplayer;
extern int gamemode;
extern int gamemission;
extern int gameversion;
extern int gameepisode;
extern int gamemap;
extern int automapactive;
extern int netgame;
extern int show_messages @cname("showMessages");
extern int key_message_refresh;
extern int key_multi_msg;
extern int[8] key_multi_msgplayer;

extern fn Glyph* lump(char* name, int tag) @cname("W_CacheLumpName");
extern fn void sound(void* from, int id) @cname("S_StartSound");
extern fn int copy(char* dest, char* src, usz size) @cname("M_StringCopy");
extern fn void init_line(Line* l, int x, int y, Glyph** font, int first) @cname("HUlib_initTextLine");
extern fn int push(Line* l, char ch) @cname("HUlib_addCharToTextLine");
extern fn void init_history(History* s, int x, int y, int h, Glyph** font, int first, int* on) @cname("HUlib_initSText");
extern fn void post(History* s, char* who, char* body) @cname("HUlib_addMessageToSText");
extern fn void init_prompt(Prompt* p, int x, int y, Glyph** font, int first, int* on) @cname("HUlib_initIText");
extern fn int key(Prompt* p, char ch) @cname("HUlib_keyInIText");
extern fn void reset(Prompt* p) @cname("HUlib_resetIText");
extern fn void draw_line(Line* l, int cursor) @cname("HUlib_drawTextLine");
extern fn void draw_history(History* s) @cname("HUlib_drawSText");
extern fn void draw_input(Prompt* p) @cname("HUlib_drawIText");
extern fn void erase_line(Line* l) @cname("HUlib_eraseTextLine");
extern fn void erase_history(History* s) @cname("HUlib_eraseSText");
extern fn void erase_input(Prompt* p) @cname("HUlib_eraseIText");

Glyph*[63] hu_font @export("hu_font");
char chat_char @export("chat_char");
int chat_on @export("chat_on");
int urgent @export("message_dontfuckwithme");
Player* local;
History messages;
Line title;
Prompt chat;
Prompt[4] incoming;
char[4] recipient;
bool active, locked, alt;
int visible, hidden, remaining;
char[128] queue;
int head, tail, attempts;
char[81] last;

fn void init() @export("HU_Init")
{
    char[9] name = { 'S','T','C','F','N','0','0','0',0 };
    for (int i = 0; i < hu_font.len; ++i)
    {
        name[6] = (char)('0' + (33+i)/10);
        name[7] = (char)('0' + (33+i)%10);
        hu_font[i] = lump(&name[0], 1);
    }
}

fn char* level_name()
{
    int m = gamemap - 1;
    if (gameversion == 9 && m >= 0 && m < 45) return mapnames[m];
    if (m >= 0 && m < 32)
    {
        switch (gamemission)
        {
            case 0:
            case 4:
                int index = (gameepisode-1)*9+m;
                if (index >= 0 && index < 45) return mapnames[index];
            case 1:
            case 5: return mapnames_commercial[m];
            case 2: return mapnames_commercial[m+64];
            case 3: return mapnames_commercial[m+32];
        }
    }
    return "Unknown level";
}

fn void stop() @export("HU_Stop") { active = false; }

fn void start() @export("HU_Start")
{
    if (active) stop();
    local = &players[consoleplayer];
    visible = urgent = chat_on = 0;
    locked = false;
    int h = hu_font[0].height;
    init_history(&messages, 0, 0, 1, &hu_font[0], 33, &visible);
    init_line(&title, 0, 167-h, &hu_font[0], 33);
    for (char* s = level_name(); *s; ++s) push(&title, *s);
    init_prompt(&chat, 0, h+1, &hu_font[0], 33, &chat_on);
    foreach (&p : incoming) init_prompt(p, 0, 0, null, 0, &hidden);
    active = true;
}

fn void draw() @export("HU_Drawer")
{
    draw_history(&messages);
    draw_input(&chat);
    if (automapactive) draw_line(&title, 0);
}

fn void erase() @export("HU_Erase")
{
    erase_history(&messages);
    erase_input(&chat);
    erase_line(&title);
}

fn void refresh()
{
    visible = 1;
    remaining = TIMEOUT;
}

fn void receive(int player, char ch)
{
    if (ch <= BROADCAST)
    {
        recipient[player] = ch;
        return;
    }
    Prompt* input = &incoming[player];
    if (!key(input, ch) || ch != ENTER) return;
    char dest = recipient[player];
    if (input.row.count && (dest == BROADCAST || dest == consoleplayer + 1))
    {
        post(&messages, player_names[player], &input.row.text[0]);
        refresh();
        locked = true;
        sound(null, gamemode == 2 ? 108 : 87);
    }
    reset(input);
}

fn void tick() @export("HU_Ticker")
{
    if (remaining > 0 && --remaining == 0)
    {
        visible = 0;
        locked = false;
    }
    if (local.message && (urgent || (show_messages && !locked)))
    {
        post(&messages, null, local.message);
        local.message = null;
        refresh();
        locked = urgent != 0;
        urgent = 0;
    }
    if (!netgame) return;
    for (int i = 0; i < 4; ++i)
    {
        if (!playeringame[i] || i == consoleplayer || !players[i].chat) continue;
        receive(i, players[i].chat);
        players[i].chat = 0;
    }
}

fn void enqueue(char ch) @export("HU_queueChatChar")
{
    int next = (head + 1) % (int)queue.len;
    if (next == tail)
    {
        local.message = "[Message unsent]";
        return;
    }
    queue[head] = ch;
    head = next;
}

fn char dequeue() @export("HU_dequeueChatChar")
{
    if (head == tail) return 0;
    char ch = queue[tail];
    tail = (tail + 1) % (int)queue.len;
    return ch;
}

fn char* talk_to_self()
{
    ++attempts;
    if (attempts < 3) return "You mumble to yourself";
    if (attempts < 6) return "Who's there?";
    if (attempts < 9) return "You scare yourself";
    if (attempts < 32) return "You start to rave";
    return "You've lost it...";
}

fn int begin_chat(char dest)
{
    chat_on = 1;
    reset(&chat);
    enqueue(dest);
    return 1;
}

fn void finish(char* message)
{
    chat_on = 0;
    copy(&last[0], message, last.len);
    local.message = &last[0];
}

fn int respond(Event* ev) @export("HU_Responder")
{
    if (ev.code == 0xb6) return 0;
    if (ev.code == 0xb8)
    {
        alt = ev.kind == 0;
        return 0;
    }
    if (ev.kind) return 0;
    if (!chat_on)
    {
        if (ev.code == key_message_refresh)
        {
            refresh();
            return 1;
        }
        if (!netgame) return 0;
        if (ev.key == key_multi_msg) return begin_chat(BROADCAST);
        int count = 0;
        foreach (present : playeringame) count += present;
        if (count <= 2) return 0;
        for (int i = 0; i < 4; ++i)
        {
            if (ev.key != key_multi_msgplayer[i]) continue;
            if (i == consoleplayer) { local.message = talk_to_self(); }
            else if (playeringame[i]) { return begin_chat((char)(i+1)); }
        }
        return 0;
    }
    if (alt)
    {
        char digit = (char)(ev.code - '0');
        if (digit > 9) return 0;
        char* message = chat_macros[digit];
        enqueue(ENTER);
        for (char* s = message; *s; ++s) enqueue(*s);
        enqueue(ENTER);
        finish(message);
        return 1;
    }
    char ch = (char)ev.key;
    int used = key(&chat, ch);
    if (used) enqueue(ch);
    if (ch == ENTER && chat.row.count) { finish(&chat.row.text[0]); }
    else if (ch == ESCAPE || ch == ENTER) { chat_on = 0; }
    return used;
}
