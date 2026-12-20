// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::host;

alias Callback = fn void();
struct Hook { Callback run; bool on_error; Hook* next; }
Hook* hooks;
bool quitting;

extern int myargc;
extern char** myargv;
extern fn void* malloc(usz n);
extern fn int atoi(char* s);
extern fn usz strlen(char* s);
extern fn int puts(char* s);
extern fn int putchar(int c);
extern fn int strcasecmp(char* a, char* b);
extern fn int option(char* name, int count) @cname("M_CheckParmWithArgs");
extern fn int number(char* s, int* out) @cname("M_StrToInt");
extern fn void report_int(char* format, int value) @cname("DoomErrorInt");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn void zone_log(void* base, int n) @cname("DoomZoneLog");

fn void at_exit(Callback run, int on_error) @export("I_AtExit")
{
    Hook* entry = malloc(Hook.sizeof);
    if (!entry) fail("Cannot register exit callback");
    *entry = { run, on_error != 0, hooks };
    hooks = entry;
}

fn void finish(bool failed)
{
    for (Hook* p = hooks; p; p = p.next)
    {
        if (!failed || p.on_error) p.run();
    }
}

fn void quit() @export("I_Quit") => finish(false);
fn void quit_error() @export("DoomQuitError") => finish(true);
fn int begin_error() @export("DoomBeginError")
{
    if (quitting) return 1;
    quitting = true;
    return 0;
}

fn void tactile(int on, int off, int total) @export("I_Tactile") {}
fn int console() @export("I_ConsoleStdout") => 0;

fn void* zone(int* bytes) @export("I_ZoneBase")
{
    int at = option("-mb", 1);
    int mb = at > 0 ? atoi(myargv[at+1]) : 6;
    *bytes = mb*1024*1024;
    void* base = malloc((usz)*bytes);
    if (!base) report_int("Unable to allocate %i MiB of RAM for zone", mb);
    zone_log(base, *bytes);
    return base;
}

fn void banner(char* message) @export("I_PrintBanner")
{
    int count = 35 - (int)strlen(message)/2;
    for (int i = 0; i < count; ++i) putchar(' ');
    puts(message);
}

fn void divider() @export("I_PrintDivider")
{
    for (int i = 0; i < 75; ++i) putchar('=');
    putchar('\n');
}

fn void startup(char* message) @export("I_PrintStartupBanner")
{
    divider();
    banner(message);
    divider();
    puts(" Doom Generic is free software, covered by the GNU General Public");
    puts(" License.  There is NO warranty; not even for MERCHANTABILITY or FITNESS");
    puts(" FOR A PARTICULAR PURPOSE. You are welcome to change and distribute");
    puts(" copies under certain conditions. See the source for more information.");
    divider();
}

char[10] dos = { 0x57, 0x92, 0x19, 0, 0xf4, 6, 0x70, 0, 0x16, 0 };
char[10] win = { 0x9e, 0x0f, 0xc9, 0, 0x65, 4, 0x70, 0, 0x16, 0 };
char[10] dosbox = { 0, 0, 0, 0xf1, 0, 0, 0, 0, 7, 0 };
char[10] custom;
char* memory;

fn char* select_memory()
{
    int pos = option("-setmem", 1);
    if (!pos) return &dos[0];
    char* arg = myargv[pos+1];
    if (!strcasecmp(arg, "dos622")) return &dos[0];
    if (!strcasecmp(arg, "dos71")) return &win[0];
    if (!strcasecmp(arg, "dosbox")) return &dosbox[0];
    // The two increments per argument in the original leave odd bytes zero.
    for (int i = 0; i < 10; i += 2)
    {
        if (++pos >= myargc || myargv[pos][0] == '-') break;
        int v = 0;
        number(myargv[pos], &v);
        custom[i] = (char)v;
    }
    return &custom[0];
}

fn int read_memory(uint start, char* dest, int n) @export("I_GetMemoryValue")
{
    if (!memory) memory = select_memory();
    if (n != 1 && n != 2 && n != 4) return 0;
    if (start > (uint)(10-n)) return 0;
    for (int i = 0; i < n; ++i) dest[i] = memory[(int)start+i];
    return 1;
}
