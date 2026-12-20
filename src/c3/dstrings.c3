// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::messages;

char*[8] first @export("doom1_endmsg");
char*[8] second @export("doom2_endmsg");

fn void init_messages() @init
{
    first[0] = "are you sure you want to\nquit this great game?";
    first[1] = "please don't leave, there's more\ndemons to toast!";
    first[2] = "let's beat it -- this is turning\ninto a bloodbath!";
    first[3] = "i wouldn't leave if i were you.\ndos is much worse.";
    first[4] = "you're trying to say you like dos\nbetter than me, right?";
    first[5] = "don't leave yet -- there's a\ndemon around that corner!";
    first[6] = "ya know, next time you come in here\ni'm gonna toast ya.";
    first[7] = "go ahead and leave. see if i care.";

    second[0] = first[0];
    second[1] = "you want to quit?\nthen, thou hast lost an eighth!";
    second[2] = "don't go now, there's a \ndimensional shambler waiting\nat the dos prompt!";
    second[3] = "get outta here and go back\nto your boring programs.";
    second[4] = "if i were your boss, i'd \n deathmatch ya in a minute!";
    second[5] = "look, bud. you leave now\nand you forfeit your body count!";
    second[6] = "just leave. when you come\nback, i'll be waiting with a bat.";
    second[7] = "you're lucky i don't smack\nyou for thinking about leaving.";
}
