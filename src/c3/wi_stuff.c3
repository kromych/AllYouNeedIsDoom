// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::intermission;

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
extern int deathmatch;
extern fn void release(char* name) @cname("W_ReleaseLumpName");
extern fn void format(char* p, usz n, char* fmt, int i) @cname("DoomFormatInt");
extern fn int random() @cname("M_Random");
extern fn void music(int track, int loop) @cname("S_ChangeMusic");

struct Score
{
    int active, kills, items, secrets, time;
    int[4] frags;
    int score;
}

struct Level
{
    int episode, secret, last, next;
    int kills, items, secrets, frags;
    int par, local;
    Score[4] players;
}

extern int[4] playeringame;
extern fn int find(char* name) @cname("W_CheckNumForName");
extern fn void world_done() @cname("G_WorldDone");
extern fn void sound(void* source, int id) @cname("S_StartSound");

struct Point { int x, y; }
struct Animation
{
    int period, frames, frame, next;
    Patch*[3] images;
}

Point[27] nodes = {
    {185,164},{148,143},{69,122},{209,102},{116,89},{166,55},{71,56},{135,29},{71,24},
    {254,25},{97,50},{188,64},{128,78},{214,92},{133,130},{208,136},{148,140},{235,158},
    {156,168},{48,154},{174,95},{265,75},{130,48},{279,23},{198,48},{140,25},{281,136}
};
Point[25] origins = {
    {224,104},{184,160},{112,136},{72,112},{88,96},{64,48},{192,40},{136,16},{80,16},{64,24},
    {128,136},{128,136},{128,136},{128,136},{128,136},{128,136},{128,136},{192,144},{128,136},
    {104,168},{40,136},{160,96},{104,80},{120,32},{40,0}
};
Animation[10] animations;
int count;
int offset;
Level* wb;
int clock;
int phase;
int stage;
int delay;
int elapsed;
int par;
bool pointer;
int show_frags;
int[4][4] values;
int[4][4] matrix;
int[4] totals;

Patch*[32] titles;
Patch*[2] arrows;
Patch*[10] digits;
Patch*[4] badges;
Patch*[4] labels;
Patch* background;
Patch* splat;
Patch* star;
Patch* dead;
Patch* minus;
Patch* percent;
Patch* colon;
Patch* finished;
Patch* entering;
Patch* secret;
Patch* time_label;
Patch* par_label;
Patch* overtime;
Patch* killers;
Patch* victims;
Patch* total;

fn Patch* graphic(char* name, bool keep)
{
    if (keep) return lump(name,1);
    release(name);
    return null;
}

fn Patch* numbered(char* pattern, int i, bool keep)
{
    char[9] name;
    format(&name[0],9,pattern,i);
    return graphic(&name[0],keep);
}

fn void graphics(bool keep)
{
    int ep = wb.episode;
    count = 0;
    if (gamemode == 2)
    {
        for (int i = 0; i < 32; i++) titles[i] = numbered("CWILV%02d",i,keep);
    }
    else
    {
        for (int i = 0; i < 9; i++)
        {
            char[9] name;
            format(&name[0],9,"WILV%02d",10*ep+i);
            titles[i] = find(&name[0]) >= 0 ? graphic(&name[0],keep) : null;
        }
        arrows[0] = graphic("WIURH0",keep);
        arrows[1] = graphic("WIURH1",keep);
        splat = graphic("WISPLAT",keep);
        count = ep == 0 ? 10 : (ep == 1 ? 9 : (ep == 2 ? 6 : 0));
        offset = ep == 0 ? 0 : (ep == 1 ? 10 : 19);
        for (int i = 0; i < count; i++)
        {
            Animation* a = &animations[i];
            a.period = ep == 2 && i == 5 ? 8 : 11;
            a.frames = ep == 1 && i != 7 ? 1 : 3;
            for (int j = 0; j < a.frames; j++)
            {
                if (ep == 1 && i == 8) { a.images[j] = animations[4].images[j]; }
                else { a.images[j] = numbered("WIA%05d",ep*10000+i*100+j,keep); }
            }
        }
    }
    minus = graphic("WIMINUS",keep);
    for (int i = 0; i < 10; i++) digits[i] = numbered("WINUM%d",i,keep);
    percent = graphic("WIPCNT",keep);
    finished = graphic("WIF",keep);
    entering = graphic("WIENTER",keep);
    labels[0] = graphic("WIOSTK",keep);
    labels[2] = graphic("WIOSTS",keep);
    secret = graphic("WISCRT2",keep);
    bool alt = find("WIOBJ") >= 0 && netgame && !deathmatch;
    labels[1] = graphic(alt ? "WIOBJ" : "WIOSTI",keep);
    labels[3] = graphic("WIFRGS",keep);
    colon = graphic("WICOLON",keep);
    time_label = graphic("WITIME",keep);
    overtime = graphic("WISUCKS",keep);
    par_label = graphic("WIPAR",keep);
    killers = graphic("WIKILRS",keep);
    victims = graphic("WIVCTMS",keep);
    total = graphic("WIMSTT",keep);
    for (int i = 0; i < 4; i++)
    {
        badges[i] = numbered("STPB%d",i,keep);
        numbered("WIBP%d",i+1,keep);
    }
    background = gamemode == 2 || ep >= 3 ? graphic("INTERPIC",keep) : numbered("WIMAP%d",ep,keep);
}

fn void restart()
{
    for (int i = 0; i < count; i++)
    {
        Animation* a = &animations[i];
        a.frame = -1;
        a.next = clock+1;
        if (wb.episode != 1) a.next += random()%a.period;
    }
}

fn void animate()
{
    for (int i = 0; i < count; i++)
    {
        Animation* a = &animations[i];
        if (a.next != clock) continue;
        if (wb.episode == 1)
        {
            if (phase == 0 && i == 7) continue;
            if (wb.next != (i == 8 ? 8 : i+1)) continue;
            if (a.frame+1 < a.frames) a.frame++;
        }
        else { a.frame = (a.frame+1)%a.frames; }
        a.next += a.period;
    }
}

fn int frags(int i)
{
    Score* s = &wb.players[i];
    int n = -s.frags[i];
    for (int j = 0; j < 4; j++)
    {
        if (j != i && playeringame[j]) n += s.frags[j];
    }
    return n;
}

fn void start(Level* results) @export("WI_Start")
{
    wb = results;
    if (!wb.kills) wb.kills = 1;
    if (!wb.items) wb.items = 1;
    if (!wb.secrets) wb.secrets = 1;
    if (gamemode != 3 && wb.episode > 2) wb.episode -= 3;
    graphics(true);
    star = lump("STFST01",1);
    dead = lump("STFDEAD0",1);
    clock = 0;
    phase = 0;
    stage = 1;
    delay = 35;
    elapsed = -1;
    par = -1;
    for (int i = 0; i < 4; i++)
    {
        totals[i] = 0;
        for (int j = 0; j < 4; j++)
        {
            matrix[i][j] = 0;
            values[i][j] = netgame ? 0 : -1;
        }
        if (netgame && !deathmatch && playeringame[i]) show_frags += frags(i);
    }
    show_frags = show_frags ? 1 : 0;
    restart();
}

fn void finish() @export("WI_End") { graphics(false); }

fn bool pressed()
{
    bool skip = false;
    for (int i = 0; i < 4; i++)
    {
        if (!playeringame[i]) continue;
        Player* p = &players[i];
        int attack = p.command[5] & 1;
        int use_key = (p.command[5] >> 1) & 1;
        if ((attack && !p.attack) || (use_key && !p.used)) skip = true;
        p.attack = attack;
        p.used = use_key;
    }
    return skip;
}

fn int limit(int n) { return n < -99 ? -99 : (n > 99 ? 99 : n); }

fn bool count_matrix(bool skip)
{
    bool ready = true;
    for (int i = 0; i < 4; i++)
    {
        if (!playeringame[i]) continue;
        for (int j = 0; j < 4; j++)
        {
            if (!playeringame[j]) continue;
            int target = wb.players[i].frags[j];
            if (skip) { matrix[i][j] = target; }
            else if (matrix[i][j] != target)
            {
                matrix[i][j] = limit(matrix[i][j]+(target < 0 ? -1 : 1));
                ready = false;
            }
        }
        totals[i] = skip ? frags(i) : limit(frags(i));
    }
    return ready;
}

fn bool advance(int* value, int goal, int step, bool skip)
{
    *value += step;
    if (!skip && *value < goal) return false;
    *value = goal;
    return true;
}

fn bool count_column(int j, bool skip)
{
    bool ready = true;
    for (int i = 0; i < 4; i++)
    {
        if ((netgame && !playeringame[i]) || (!netgame && i != wb.local)) continue;
        Score* s = &wb.players[i];
        if (j == 3 && !netgame)
        {
            if (!advance(&elapsed,s.time/35,3,skip)) ready = false;
            if (!advance(&par,wb.par/35,3,skip)) ready = false;
            continue;
        }
        int goal;
        switch (j)
        {
            case 0: goal = s.kills*100/wb.kills;
            case 1: goal = s.items*100/wb.items;
            case 2: goal = s.secrets*100/wb.secrets;
            default: goal = frags(i);
        }
        if (!advance(&values[i][j],goal,j == 3 ? 1 : 2,skip)) ready = false;
    }
    return ready;
}

fn void leave()
{
    phase = -1;
    delay = 10;
}

fn void statistics(bool skip)
{
    int last = deathmatch ? 4 : 10;
    if (stage == last)
    {
        if (!skip) return;
        sound(null,deathmatch ? 31 : 3);
        if (gamemode == 2) { leave(); }
        else
        {
            phase = 1;
            delay = 140;
            restart();
        }
    }
    else if (skip)
    {
        if (deathmatch) { count_matrix(true); }
        else { for (int j = 0; j < 4; j++) count_column(j,true); }
        stage = last;
        sound(null,82);
    }
    else if (stage & 1)
    {
        delay--;
        if (!delay)
        {
            stage++;
            delay = 35;
        }
    }
    else
    {
        if (!(clock & 3)) sound(null,1);
        bool ready = deathmatch ? count_matrix(false) : count_column(stage/2-1,false);
        if (!ready) return;
        sound(null,stage == 8 && netgame ? 57 : 82);
        if (stage == 6 && netgame && !show_frags) stage += 2;
        stage++;
    }
}

fn void tick() @export("WI_Ticker")
{
    clock++;
    if (clock == 1) music(gamemode == 2 ? 67 : 28,1);
    bool skip = pressed();
    animate();
    if (!phase)
    {
        statistics(skip);
        return;
    }
    delay--;
    if (phase == -1)
    {
        if (!delay) world_done();
    }
    else if (skip || !delay) { leave(); }
    else { pointer = (delay & 31) < 20; }
}

fn int number(int x, int y, int n, int width)
{
    bool neg = n < 0;
    if (neg) n = -n;
    if (n == 1994) return 0;
    while (true)
    {
        x -= digits[0].width;
        draw(x,y,digits[n%10]);
        n /= 10;
        width--;
        if (!width || (width < 0 && !n)) break;
    }
    if (neg)
    {
        x -= 8;
        draw(x,y,minus);
    }
    return x;
}

fn void percentage(int x, int y, int n)
{
    if (n < 0) return;
    draw(x,y,percent);
    number(x,y,n,-1);
}

fn void duration(int x, int t)
{
    if (t < 0) return;
    if (t > 3599)
    {
        draw(x-overtime.width,168,overtime);
        return;
    }
    x = number(x,168,t%60,2)-colon.width;
    draw(x,168,colon);
    if (t >= 60) number(x,168,t/60,2);
}

fn void solo()
{
    int h = digits[0].height*3/2;
    for (int i = 0; i < 3; i++)
    {
        draw(50,50+i*h,i == 2 ? secret : labels[i]);
        percentage(270,50+i*h,values[wb.local][i]);
    }
    draw(16,168,time_label);
    duration(144,elapsed);
    if (wb.episode < 3)
    {
        draw(176,168,par_label);
        duration(304,par);
    }
}

fn void cooperative()
{
    int origin = 32+star.width/2+32*(1-show_frags);
    for (int j = 0; j < 3+show_frags; j++)
    {
        draw(origin+64*(j+1)-labels[j].width,50,labels[j]);
    }
    int y = 50+labels[0].height;
    for (int i = 0; i < 4; i++)
    {
        if (!playeringame[i]) continue;
        draw(origin-badges[i].width,y,badges[i]);
        if (i == wb.local) draw(origin-badges[i].width,y,star);
        for (int j = 0; j < 3; j++)
        {
            percentage(origin+64*(j+1)-percent.width,y+10,values[i][j]);
        }
        if (show_frags) number(origin+256,y+10,values[i][3],-1);
        y += 33;
    }
}

fn void scores()
{
    draw(269-total.width/2,45,total);
    draw(10,100,killers);
    draw(5,50,victims);
    for (int i = 0; i < 4; i++)
    {
        if (!playeringame[i]) continue;
        int x = 42-badges[i].width/2;
        draw(x+40*(i+1),35,badges[i]);
        draw(x,68+33*i,badges[i]);
        if (i == wb.local)
        {
            draw(x+40*(i+1),35,dead);
            draw(x,68+33*i,star);
        }
    }
    int w = digits[0].width;
    for (int i = 0; i < 4; i++)
    {
        if (!playeringame[i]) continue;
        for (int j = 0; j < 4; j++)
        {
            if (playeringame[j]) number(82+40*j+w,78+33*i,matrix[i][j],2);
        }
        number(269+w,78+33*i,totals[i],2);
    }
}

fn void marker(int n, bool arrow)
{
    if (n < 0 || n > 8) return;
    Point* node = &nodes[wb.episode*9+n];
    for (int i = 0; i < 2; i++)
    {
        Patch* p = arrow ? arrows[i] : splat;
        int left = node.x-p.left;
        int top = node.y-p.top;
        if (left >= 0 && top >= 0 && left+p.width < 320 && top+p.height < 200)
        {
            draw(node.x,node.y,p);
            return;
        }
        if (!arrow) break;
    }
}

fn void center(int y, Patch* p) { draw((320-p.width)/2,y,p); }

fn void render() @export("WI_Drawer")
{
    draw(0,0,background);
    for (int i = 0; i < count; i++)
    {
        Animation* a = &animations[i];
        Point* pos = &origins[offset+i];
        if (a.frame >= 0) draw(pos.x,pos.y,a.images[a.frame]);
    }
    int maps = gamemode == 2 ? 32 : 9;
    if (!phase)
    {
        if (wb.last >= 0 && wb.last < maps && titles[wb.last])
        {
            Patch* title = titles[wb.last];
            center(2,title);
            center(2+5*title.height/4,finished);
        }
        if (deathmatch) { scores(); }
        else if (netgame) { cooperative(); }
        else { solo(); }
        return;
    }
    if (phase == -1) pointer = true;
    if (gamemode != 2 && wb.episode < 3)
    {
        int last = wb.last == 8 ? wb.next-1 : wb.last;
        for (int i = 0; i <= last && i < 9; i++) marker(i,false);
        if (wb.secret) marker(8,false);
        if (pointer) marker(wb.next,true);
    }
    if (gamemode == 2 && wb.next == 30) return;
    if (wb.next >= 0 && wb.next < maps && titles[wb.next])
    {
        Patch* title = titles[wb.next];
        center(2,entering);
        center(2+5*title.height/4,title);
    }
}
