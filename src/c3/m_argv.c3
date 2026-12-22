// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::arguments;

int myargc @export("myargc");
char** myargv @export("myargv");
extern fn int strcasecmp(char* a, char* b);
extern fn int separator() @cname("DoomPathSeparator");
extern fn char* strrchr(char* s, int c);

fn int find(char* name, int required) @export("M_CheckParmWithArgs")
{
    for (int i = 1; i < myargc - required; i++)
    {
        if (!strcasecmp(name, myargv[i])) return i;
    }
    return 0;
}

fn int index(char* name) @export("M_CheckParm") => find(name, 0);
fn int has(char* name) @export("M_ParmExists") => (int)(index(name) != 0);

// ORIGCODE is disabled, so @files remain literal arguments.
fn void expand() @export("M_FindResponseFile") {}

fn char* executable() @export("M_GetExecutableName")
{
    char* sep = strrchr(myargv[0], separator());
    return sep ? sep + 1 : myargv[0];
}

extern fn char* locate(char* name) @cname("D_TryFindWADByName");
extern fn void* add_file(char* path) @cname("W_AddFile");
extern fn void print_file(char* fmt, char* path) @cname("DoomPrintText");
extern fn void error_text(char* fmt, char* path) @cname("DoomErrorText");
extern fn void fail(char* fmt, ...) @cname("I_Error");

fn int load_files() @export("W_ParseCommandLine")
{
    bool loading = false;
    bool modified = false;
    for (int i = 1; i < myargc; i++)
    {
        char* arg = myargv[i];
        if (*arg == '-' || !loading)
        {
            loading = !strcasecmp(arg, "-file");
            if (loading && (i+1 == myargc || myargv[i+1][0] == '-'))
            {
                fail("-file requires a filename");
            }
            continue;
        }
        if (!*arg) fail("-file requires a filename");
        char* path = locate(arg);
        print_file(" adding %s\n", path);
        if (!add_file(path)) error_text("Cannot load -file '%s'", path);
        modified = true;
    }
    return (int)modified;
}
