"""Map independent source files to the engine units each one implements."""
EXTENSIONS = dict(hare='.ha', modula2='.mod', c3='.c3', zig='.zig', rust='.rs')

MODULES = dict(
    Fixed='m_fixed', Bounds='m_bbox', Events='d_event', Timer='i_timer', Random='m_random',
    Sky='r_sky', Cheats='m_cheat', DoomGeneric='doomgeneric', Draw='r_draw', Map='p_map',
    Thinkers='p_tick', WadFiles='w_file', Modes='d_mode', MemoryIO='memio', Wipe='f_wipe',
    Lights='p_lights', Sight='p_sight', Arguments='m_argv', Checksum='w_checksum',
    Items='d_items', Movers='p_ceilng', Floors='p_floor', Zone='z_zone', Devices='i_joystick',
    Widgets='st_lib', Archive='w_wad', HudText='hu_lib', Sha1='sha1', Display='i_video',
    Audio='i_sound', GameLoop='d_loop', Switches='p_switch', Messages='dstrings',
    Sounds='sounds', Tables='tables', Paths='p_maputl', Bsp='r_bsp', Planes='r_plane',
    Camera='r_main', Walls='r_segs', Materials='r_data', Sprites='r_things', Canvas='v_video',
    Scale='i_scale', Misc='m_misc', Host='i_system', Statistics='statdump', Mixer='s_sound',
    GameFiles='d_iwad', Controls='m_controls', Config='m_config', Hud='hu_stuff',
    Finale='f_finale', Weapons='p_pspr', Interaction='p_inter', Actors='p_mobj',
    Levels='p_setup', Saves='p_saveg', Specials='p_spec', Enemies='p_enemy', Automap='am_map',
    Status='st_stuff', Intermission='wi_stuff', Menus='m_menu', Game='g_game', Main='d_main',
    Definitions='info'
)

IMPORTS = dict(
    Timer='Clock', Random='Globals', Sky='Globals', DoomGeneric='Globals', Draw='Video',
    Map='MapAPI', Thinkers='Simulation', WadFiles='FileIO', MemoryIO='FileIO', Wipe='Video',
    Lights='MapAPI', Sight='MapAPI', Arguments='CommandLine', Checksum='Directory',
    Items='ItemTable', Movers='MapAPI', Floors='MapAPI', Zone='ZoneIO', Devices='DeviceIO',
    Widgets='BarIO', Modes='Identity', Events='Keyboard', Archive='Directory',
    HudText='TextIO', Display='ScreenIO', Audio='SoundIO', GameLoop='LoopIO',
    Switches='MapAPI', Messages='MessageTable', Sounds='SoundTable', Tables='TableData',
    Paths='MapAPI', Bsp='MapAPI', Planes='PlaneIO', Camera='MapAPI', Walls='MapAPI',
    Materials='MapAPI', Sprites='MapAPI', Canvas='Video', Scale='Video', Misc='MiscIO',
    Host='SystemIO', Statistics='StatIO', Mixer='SoundTable', GameFiles='CatalogIO',
    Controls='ControlIO', Config='ConfigIO', Hud='HudIO', Finale='FinaleIO', Weapons='MapAPI',
    Interaction='MapAPI', Actors='MapAPI', Levels='MapAPI', Saves='MapAPI', Specials='MapAPI',
    Enemies='MapAPI', Automap='MapAPI', Status='MapAPI', Intermission='MapAPI', Menus='MapAPI',
    Game='MapAPI', Main='MapAPI', Definitions='DefinitionData'
)

# Some ports implement several related units in the same module.
SHARED = dict(
    doomdef='g_game', d_net='d_loop', w_file_stdc='w_file', p_telept='p_map', p_user='p_map',
    p_plats='p_ceilng', p_doors='p_ceilng', i_endoom='i_joystick', i_cdmus='i_joystick',
    dummy='i_joystick', doomstat='d_mode', w_main='m_argv', i_input='d_event'
)
