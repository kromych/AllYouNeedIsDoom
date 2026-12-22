// SPDX-License-Identifier: GPL-2.0-or-later
module doom::engine;

extern int myargc;
extern char** myargv;
extern fn void find_response_file() @cname("M_FindResponseFile");
extern fn void* malloc(usz n);
extern fn void init_backend() @cname("DG_Init");
extern fn void doom_main() @cname("D_DoomMain");

uint* screen @export("DG_ScreenBuffer");

fn void create(int argc, char** argv) @export("doomgeneric_Create")
{
    myargc = argc;
    myargv = argv;
    find_response_file();
    screen = malloc(640 * 400 * uint.sizeof);
    init_backend();
    doom_main();
}
