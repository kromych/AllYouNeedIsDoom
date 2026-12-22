// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::weapons;

const int UNIT = 65536;
const int BOTTOM = 128 * UNIT;
const int TOP = 32 * UNIT;
const int STEP = 6 * UNIT;
const int MELEE = 64 * UNIT;
const int RANGE = 2048 * UNIT;
const uint QUARTER = 0x40000000;
const int NO_CHANGE = 10;
const int NO_AMMO = 5;
const int CELLS = 40;
const int ATTACK = 154;
const int CHAIN = 52;

alias Action = fn void(Player*, Layer*);
struct State
{
    int sprite, frame, tics;
    Action action;
    int next, x, y;
}
struct Layer { State* state; int tics, x, y; }
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    Actor* next, prev;
    uint angle;
    int sprite, frame;
    void*[2] block;
    void* area;
    int floor, ceiling, radius;
    int height;
    int[5] motion;
    void* info;
    int tics;
    State* state;
    int flags, health, direction, moves;
    Actor* target;
}
struct Player
{
    Actor* body;
    int life;
    char[5] motion;
    char buttons;
    char[10] command;
    int view, height, delta, bob, health, armor, protection;
    int[6] powers, keys;
    int backpack;
    int[4] frags;
    int ready, pending;
    int[9] owned;
    int[4] ammo, limits;
    int attack, used, cheats, refire;
    int kills, items, secrets;
    char* message;
    int damage, bonus;
    void* attacker;
    int light, color, skin;
    Layer[2] layers;
    int secret;
}
struct Weapon { int ammo, up, down, ready, attack, flash; }

extern State[967] states;
extern Weapon[9] weaponinfo;
extern int leveltime;
extern int gamemode;
extern int[10240] finesine;
extern Actor* linetarget;
int swingx @export("swingx");
int swingy @export("swingy");
int bulletslope @export("bulletslope");

extern fn int animate(Actor* m, int state) @cname("P_SetMobjState");
extern fn void alert(Actor* target, Actor* from) @cname("P_NoiseAlert");
extern fn void sound(Actor* m, int id) @cname("S_StartSound");
extern fn int random() @cname("P_Random");
extern fn int mul(int x, int y) @cname("FixedMul");
extern fn uint bearing(int x, int y, int x2, int y2) @cname("R_PointToAngle2");
extern fn int aim(Actor* m, uint angle, int reach) @cname("P_AimLineAttack");
extern fn void hit(Actor* m, uint angle, int reach, int slope, int power) @cname("P_LineAttack");
extern fn void launch(Actor* m, int kind) @cname("P_SpawnPlayerMissile");
extern fn Actor* spawn(int x, int y, int z, int kind) @cname("P_SpawnMobj");
extern fn void damage(Actor* m, Actor* inflictor, Actor* source, int amount) @cname("P_DamageMobj");

fn void set_layer(Player* p, int index, int id) @export("P_SetPsprite")
{
    Layer* gun = &p.layers[index];
    while (id)
    {
        State* s = &states[id];
        gun.state = s;
        gun.tics = s.tics;
        if (s.x)
        {
            gun.x = s.x << 16;
            gun.y = s.y << 16;
        }
        if (s.action) s.action(p, gun);
        // Follow the state left by the callback, including a removed sprite.
        if (!gun.state || gun.tics) return;
        id = gun.state.next;
    }
    gun.state = null;
}

fn void swing(Player* p) @export("P_CalcSwing")
{
    int i = (117 * leveltime) & 8191;
    swingx = mul(p.bob, finesine[i]);
    swingy = -mul(swingx, finesine[(i+4096) & 8191]);
}

fn void bring_up(Player* p) @export("P_BringUpWeapon")
{
    if (p.pending == NO_CHANGE) p.pending = p.ready;
    if (p.pending == 7) sound(p.body, 10);
    int up = weaponinfo[p.pending].up;
    p.pending = NO_CHANGE;
    p.layers[0].y = BOTTOM;
    set_layer(p, 0, up);
}

fn int Player.replacement(&self)
{
    if (self.owned[5] && self.ammo[2] && gamemode != 0) return 5;
    if (self.owned[8] && self.ammo[1] > 2 && gamemode == 2) return 8;
    if (self.owned[3] && self.ammo[0]) return 3;
    if (self.owned[2] && self.ammo[1]) return 2;
    if (self.ammo[0]) return 1;
    if (self.owned[7]) return 7;
    if (self.owned[4] && self.ammo[3]) return 4;
    if (self.owned[6] && self.ammo[2] > CELLS && gamemode != 0) return 6;
    return 0;
}

fn void drop(Player* p) @export("P_DropWeapon") => set_layer(p, 0, weaponinfo[p.ready].down);

fn int check(Player* p) @export("P_CheckAmmo")
{
    int ammo = weaponinfo[p.ready].ammo;
    int need = p.ready == 6 ? CELLS : (p.ready == 8 ? 2 : 1);
    if (ammo == NO_AMMO || p.ammo[ammo] >= need) return 1;
    p.pending = p.replacement();
    drop(p);
    return 0;
}

fn void fire(Player* p) @export("P_FireWeapon")
{
    if (!check(p)) return;
    animate(p.body, ATTACK);
    set_layer(p, 0, weaponinfo[p.ready].attack);
    alert(p.body, p.body);
}

fn void ready(Player* p, Layer* gun) @export("A_WeaponReady")
{
    if (p.body.state == &states[ATTACK] || p.body.state == &states[ATTACK+1]) animate(p.body, 149);
    if (p.ready == 7 && gun.state == &states[67]) sound(p.body, 11);
    if (p.pending != NO_CHANGE || !p.health)
    {
        drop(p);
        return;
    }
    if (!(p.buttons & 1))
    {
        p.attack = 0;
    }
    else if (!p.attack || (p.ready != 4 && p.ready != 6))
    {
        p.attack = 1;
        fire(p);
        return;
    }
    int angle = (128 * leveltime) & 8191;
    gun.x = UNIT + mul(p.bob, finesine[angle+2048]);
    gun.y = TOP + mul(p.bob, finesine[angle & 4095]);
}

fn void refire(Player* p, Layer* gun) @export("A_ReFire")
{
    if ((p.buttons & 1) && p.pending == NO_CHANGE && p.health)
    {
        ++p.refire;
        fire(p);
    }
    else
    {
        p.refire = 0;
        check(p);
    }
}

fn void reload(Player* p, Layer* gun) @export("A_CheckReload") { check(p); }

fn void lower(Player* p, Layer* gun) @export("A_Lower")
{
    gun.y += STEP;
    if (gun.y < BOTTOM) return;
    if (p.life == 1) { gun.y = BOTTOM; }
    else if (!p.health) { set_layer(p, 0, 0); }
    else
    {
        p.ready = p.pending;
        bring_up(p);
    }
}

fn void raise(Player* p, Layer* gun) @export("A_Raise")
{
    gun.y -= STEP;
    if (gun.y > TOP) return;
    gun.y = TOP;
    set_layer(p, 0, weaponinfo[p.ready].ready);
}

fn void flash(Player* p, Layer* gun) @export("A_GunFlash")
{
    animate(p.body, ATTACK+1);
    set_layer(p, 1, weaponinfo[p.ready].flash);
}

fn void setup(Player* p) @export("P_SetupPsprites")
{
    foreach (&layer : p.layers) layer.state = null;
    p.pending = p.ready;
    bring_up(p);
}

fn void move(Player* p) @export("P_MovePsprites")
{
    foreach (i, &layer : p.layers)
    {
        if (!layer.state || layer.tics == -1) continue;
        if (--layer.tics == 0) set_layer(p, (int)i, layer.state.next);
    }
    p.layers[1].x = p.layers[0].x;
    p.layers[1].y = p.layers[0].y;
}

fn int spread()
{
    int first = random();
    return first - random();
}

fn void strike(Player* p, bool saw)
{
    Actor* m = p.body;
    int power = 2*(random()%10+1);
    if (!saw && p.powers[1]) power *= 10;
    uint angle = m.angle + ((uint)spread() << 18);
    int reach = saw ? MELEE+1 : MELEE;
    int pitch = aim(m, angle, reach);
    hit(m, angle, reach, pitch, power);
    if (!linetarget)
    {
        if (saw) sound(m, 12);
        return;
    }
    sound(m, saw ? 13 : 83);
    angle = bearing(m.x, m.y, linetarget.x, linetarget.y);
    if (!saw)
    {
        m.angle = angle;
        return;
    }
    uint delta = angle - m.angle;
    if (delta > 0x80000000)
    {
        m.angle = (int)delta < -53687091 ? angle + QUARTER/21 : m.angle - QUARTER/20;
    }
    else
    {
        m.angle = delta > QUARTER/20 ? angle - QUARTER/21 : m.angle + QUARTER/20;
    }
    m.flags |= 128;
}

fn void punch(Player* p, Layer* gun) @export("A_Punch") => strike(p, false);
fn void saw(Player* p, Layer* gun) @export("A_Saw") => strike(p, true);

fn void Player.consume(&self, int count)
{
    int i = weaponinfo[self.ready].ammo;
    if (i < 4) { self.ammo[i] -= count; }
    else { self.limits[i-4] -= count; }
}

fn void rocket(Player* p, Layer* gun) @export("A_FireMissile")
{
    p.consume(1);
    launch(p.body, 33);
}
fn void bfg(Player* p, Layer* gun) @export("A_FireBFG")
{
    p.consume(CELLS);
    launch(p.body, 35);
}
fn void plasma(Player* p, Layer* gun) @export("A_FirePlasma")
{
    p.consume(1);
    set_layer(p, 1, weaponinfo[p.ready].flash + (random() & 1));
    launch(p.body, 34);
}

fn void slope(Actor* m) @export("P_BulletSlope")
{
    uint angle = m.angle;
    bulletslope = aim(m, angle, RANGE/2);
    if (!linetarget) bulletslope = aim(m, angle + (1u << 26), RANGE/2);
    if (!linetarget) bulletslope = aim(m, angle - (1u << 26), RANGE/2);
}

fn void shot(Actor* m, int accurate) @export("P_GunShot")
{
    int power = 5*(random()%3+1);
    uint angle = m.angle;
    if (!accurate) angle += (uint)spread() << 18;
    hit(m, angle, RANGE, bulletslope, power);
}

fn void rounds(Player* p, int count, int offset)
{
    animate(p.body, ATTACK+1);
    p.consume(count);
    set_layer(p, 1, weaponinfo[p.ready].flash + offset);
    slope(p.body);
}

fn void pistol(Player* p, Layer* gun) @export("A_FirePistol")
{
    sound(p.body, 1);
    rounds(p, 1, 0);
    shot(p.body, (int)!p.refire);
}
fn void shotgun(Player* p, Layer* gun) @export("A_FireShotgun")
{
    sound(p.body, 2);
    rounds(p, 1, 0);
    for (int i = 0; i < 7; ++i) shot(p.body, 0);
}
fn void double_barrel(Player* p, Layer* gun) @export("A_FireShotgun2")
{
    sound(p.body, 4);
    rounds(p, 2, 0);
    for (int i = 0; i < 20; ++i)
    {
        int power = 5*(random()%3+1);
        uint angle = p.body.angle + ((uint)spread() << 19);
        int pitch = bulletslope + (spread() << 5);
        hit(p.body, angle, RANGE, pitch, power);
    }
}
fn void chaingun(Player* p, Layer* gun) @export("A_FireCGun")
{
    sound(p.body, 1);
    if (!p.ammo[weaponinfo[p.ready].ammo]) return;
    rounds(p, 1, (int)(gun.state - &states[CHAIN]));
    shot(p.body, (int)!p.refire);
}

fn void dark(Player* p, Layer* gun) @export("A_Light0") { p.light = 0; }
fn void dim(Player* p, Layer* gun) @export("A_Light1") { p.light = 1; }
fn void bright(Player* p, Layer* gun) @export("A_Light2") { p.light = 2; }
fn void hum(Player* p, Layer* gun) @export("A_BFGsound") { sound(p.body, 9); }

fn void spray(Actor* m) @export("A_BFGSpray")
{
    for (uint i = 0; i < 40; ++i)
    {
        uint angle = m.angle - QUARTER/2 + QUARTER/40*i;
        aim(m.target, angle, RANGE/2);
        if (!linetarget) continue;
        Actor* t = linetarget;
        spawn(t.x, t.y, t.z + (t.height >> 2), 42);
        int power = 0;
        for (int j = 0; j < 15; ++j) power += (random() & 7) + 1;
        damage(t, m.target, m.target, power);
    }
}
