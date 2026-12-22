// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::events;

struct Event
{
    int kind;
    int[4] data;
}

Event[64] queue;
usz head, tail;

fn void post(Event* event) @export("D_PostEvent")
{
    queue[head] = *event;
    head = (head + 1) % queue.len;
}

fn Event* pop() @export("D_PopEvent")
{
    if (head == tail) return null;
    defer tail = (tail + 1) % queue.len;
    return &queue[tail];
}

extern fn int get_key(int* pressed, char* key) @cname("DG_GetKey");
extern fn int physical() @cname("DesktopInputText");
const char RSHIFT = 0xb6;
int vanilla_keyboard_mapping @export("vanilla_keyboard_mapping") = 1;
int shifts;

fn int shifted(char key)
{
    if (key >= 128) return 0;
    switch (key)
    {
        case 'a'..'z': return key - 'a' + 'A';
        case '0'..'9': return ")!@#$%^&*("[key - '0'];
        case 39:
        case '^': return '"';
        case ',': return '<';
        case '-': return '_';
        case '.': return '>';
        case '/': return '?';
        case ';': return ':';
        case '=': return '+';
        case 92: return '!';
        case 96: return 39;
        default: return key;
    }
}

fn void init() @export("I_InitInput") {}

fn void poll() @export("I_GetEvent")
{
    int pressed;
    char key;
    while (get_key(&pressed, &key))
    {
        if (key == RSHIFT) shifts += pressed ? 1 : -1;
        if (key)
        {
            Event ev;
            ev.kind = pressed ? 0 : 1;
            ev.data[0] = key;
            if (pressed)
            {
                // The text channel keeps the letter even if the key also moves the player.
                int raw = physical();
                char ch = raw >= 0 ? (char)raw : key;
                ev.data[1] = shifts > 0 ? shifted(ch) : (int)ch;
            }
            post(&ev);
        }
        if (!pressed) break;
    }
}
