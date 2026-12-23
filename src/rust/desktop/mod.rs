// SPDX-License-Identifier: GPL-2.0-or-later
use crate::doomgeneric::{SCREEN, create};
use core::ffi::{c_char, c_void};
use core::ptr;

mod audio;
mod music;
mod preferences;

type Text = *const c_char;
#[repr(C)]
struct Texture {
    id: u32,
    width: i32,
    height: i32,
    levels: i32,
    format: i32,
}

#[repr(C)]
struct Image {
    data: *mut u32,
    width: i32,
    height: i32,
    levels: i32,
    format: i32,
}

#[repr(C)]
struct Rect {
    x: f32,
    y: f32,
    w: f32,
    h: f32,
}

unsafe extern "C" {
    fn doomgeneric_Tick();
    fn I_Quit();
    fn I_AtExit(run: extern "C" fn(), error: i32);
    fn D_GrabMouseCallback() -> i32;
    fn D_PostEvent(event: *const [i32; 5]);
    static mut mousex: i32;
    fn M_CheckParm(key: Text) -> i32;
    fn exit(status: i32) -> !;
    fn strdup(path: Text) -> *mut c_char;
    fn free(data: *mut c_void);
    fn GetWorkingDirectory() -> Text;
    fn GetApplicationDirectory() -> Text;
    fn D_SetGameDirectory(path: Text);
    fn ChangeDirectory(path: Text) -> i32;
    fn SetConfigFlags(bits: u32);
    fn InitWindow(w: i32, h: i32, title: Text);
    fn IsWindowReady() -> bool;
    fn SetExitKey(key: i32);
    fn CloseWindow();
    fn WindowShouldClose() -> bool;
    fn IsWindowFocused() -> bool;
    fn GetScreenWidth() -> i32;
    fn GetScreenHeight() -> i32;
    fn GetRenderWidth() -> i32;
    fn GetRenderHeight() -> i32;
    fn GetTime() -> f64;
    fn WaitTime(seconds: f64);
    fn BeginDrawing();
    fn EndDrawing();
    fn rlClearToBlack();
    fn rlLoadImageTexture(tex: *mut Texture, src: *const Image);
    fn rlRefreshTexture(tex: *const Texture, pixels: *const u32);
    fn rlDrawImageTexture(tex: *const Texture, src: *const Rect, dst: *const Rect);
    fn rlReleaseTexture(tex: *const Texture);
    fn rlDrawRenderBatchActive();
    fn rlReadScreenPixels(w: i32, h: i32) -> *mut c_void;
    fn rlImageColors(src: *const Image) -> *mut c_void;
    fn UnloadImageColors(data: *mut c_void);
    fn SaveFileData(name: Text, data: *const c_void, n: i32) -> bool;
    fn IsKeyDown(key: i32) -> bool;
    fn IsMouseButtonDown(index: i32) -> bool;
    fn rlGetMouseWheelMove(delta: *mut [f32; 2]);
    fn rlGetMouseDelta(delta: *mut [f32; 2]);
    fn DisableCursor();
    fn EnableCursor();
}

const PIXELS: usize = 640 * 400;
static mut RGBA: [u32; 1280 * 800] = [0; 1280 * 800];
static mut TEXTURE: Texture = Texture {
    id: 0,
    width: 0,
    height: 0,
    levels: 1,
    format: 7,
};
static mut LETTER: i32 = -1;
static mut SOURCES: [i32; 256] = [0; 256];
static mut HELP_TEST: bool = false;
static mut CHEAT_TEST: bool = false;
static mut TESTING: bool = false;
static mut CYCLE_TEST: bool = false;
static mut TIMED: bool = false;
static mut FINISHED: bool = false;
static mut CAPTURED: bool = false;
static mut SCROLL: f32 = 0.0;
static mut TURN: f32 = 0.0;
static mut POSTED: i32 = 0;
static mut POLLING: bool = false;
static mut FRAMES: i32 = 0;
static mut CHANGES: i32 = 0;
static mut CLOCK: u64 = 35000;
static mut HELD: [Option<u8>; 347] = [None; 347];

fn image() -> Image {
    Image {
        data: (&raw mut RGBA).cast(),
        width: if unsafe { crate::art::ENABLED } {
            1280
        } else {
            640
        },
        height: if unsafe { crate::art::ENABLED } {
            800
        } else {
            400
        },
        levels: 1,
        format: 7,
    }
}

#[unsafe(no_mangle)]
unsafe extern "C" fn DG_Init() {
    unsafe {
        D_SetGameDirectory(GetApplicationDirectory());
        ptr::write_bytes(SCREEN, 0, PIXELS);
        TESTING = M_CheckParm(c"-smoke".as_ptr()) != 0;
        CYCLE_TEST = TESTING && M_CheckParm(c"-cycle-scales".as_ptr()) != 0;
        TIMED = M_CheckParm(c"-window-test".as_ptr()) != 0;
        HELP_TEST = TESTING && M_CheckParm(c"-test-help".as_ptr()) != 0;
        CHEAT_TEST = TESTING && M_CheckParm(c"-test-cheats".as_ptr()) != 0;
        if !(TESTING || TIMED) || M_CheckParm(c"-test-prefs".as_ptr()) != 0 {
            preferences::restore();
        }
        crate::art::configure();
        if TESTING {
            return;
        }
        let cwd = strdup(GetWorkingDirectory());
        SetConfigFlags(if TIMED { 0x2084 } else { 0x2004 });
        InitWindow(960, 720, c"All You Need Is Doom".as_ptr());
        ChangeDirectory(cwd);
        free(cwd.cast());
        if !IsWindowReady() {
            exit(1);
        }
        SetExitKey(0);
        rlLoadImageTexture(&raw mut TEXTURE, &image());
        if TEXTURE.id == 0 {
            exit(1);
        }
    }
}

// Keep the application title when the engine announces the IWAD.
#[unsafe(no_mangle)]
extern "C" fn DG_SetWindowTitle(_: Text) {}

#[unsafe(no_mangle)]
unsafe extern "C" fn DG_GetTicksMs() -> u32 {
    unsafe {
        if TESTING {
            CLOCK.div_ceil(35) as u32
        } else {
            1000 + (GetTime() * 1000.0) as u32
        }
    }
}

#[unsafe(no_mangle)]
unsafe extern "C" fn DG_SleepMs(ms: u32) {
    unsafe {
        if TESTING {
            CLOCK += u64::from(ms) * 35;
        } else {
            WaitTime(f64::from(ms) / 1000.0);
        }
    }
}

unsafe fn mouse() {
    unsafe {
        let active = IsWindowFocused() && D_GrabMouseCallback() != 0;
        if active != CAPTURED {
            if active {
                DisableCursor()
            } else {
                EnableCursor()
            }
            CAPTURED = active;
            SCROLL = 0.0;
            TURN = 0.0;
            POSTED = 0;
            D_PostEvent(&[2, 0, 0, 0, 0]);
        } else if active {
            let mut delta = [0.0; 2];
            rlGetMouseDelta(&mut delta);
            TURN += delta[0];
            rlGetMouseWheelMove(&mut delta);
            SCROLL += delta[1];
        }
    }
}

/// The game keeps the last movement it was sent and clears it on use.
/// Send the unused movement again, or an event without any would erase it.
/// An open menu would take the buttons for a choice.
unsafe fn post_mouse() {
    unsafe {
        if !CAPTURED || D_GrabMouseCallback() == 0 {
            return;
        }
        let buttons = IsMouseButtonDown(0) as i32 | ((IsMouseButtonDown(1) as i32) << 1);
        if SCROLL.abs() >= 1.0 {
            let bit = if SCROLL > 0.0 { 8 } else { 16 };
            D_PostEvent(&[2, buttons | bit, 0, 0, 0]);
            SCROLL = 0.0;
        }
        if mousex == 0 {
            TURN -= POSTED as f32;
        }
        POSTED = TURN as i32;
        D_PostEvent(&[2, buttons, POSTED, 0, 0]);
    }
}

/// The melt draws frames without asking for input.
#[unsafe(no_mangle)]
unsafe extern "C" fn DG_DropMouse() {
    unsafe {
        TURN = 0.0;
        POSTED = 0;
        SCROLL = 0.0;
    }
}

unsafe fn snapshot(path: Text, pixels: *mut c_void, size: i32) {
    unsafe {
        if !SaveFileData(path, pixels, size) {
            exit(2);
        }
        UnloadImageColors(pixels);
    }
}

#[unsafe(no_mangle)]
unsafe extern "C" fn DG_DrawFrame() {
    unsafe {
        FRAMES += 1;
        if TESTING {
            CLOCK += 1000;
            if FRAMES != 120 {
                return;
            }
        }
        if crate::art::ENABLED {
            crate::art::present((&raw mut RGBA).cast());
        } else {
            for (i, out) in RGBA[..PIXELS].iter_mut().enumerate() {
                let [b, g, r, _] = (*SCREEN.add(i)).to_le_bytes();
                *out = u32::from_le_bytes([r, g, b, 255]);
            }
        }
        if TESTING {
            snapshot(
                c"video.rgba".as_ptr(),
                rlImageColors(&image()),
                if crate::art::ENABLED {
                    4096000
                } else {
                    1024000
                },
            );
            return;
        }
        rlRefreshTexture(&raw const TEXTURE, (&raw const RGBA).cast());
        let w = GetScreenWidth() as f32;
        let h = GetScreenHeight() as f32;
        let unit = (w / 4.0).min(h / 3.0);
        let src = Rect {
            x: 0.0,
            y: 0.0,
            w: image().width as f32,
            h: image().height as f32,
        };
        let dst = Rect {
            x: w / 2.0 - 2.0 * unit,
            y: h / 2.0 - 1.5 * unit,
            w: 4.0 * unit,
            h: 3.0 * unit,
        };
        BeginDrawing();
        rlClearToBlack();
        rlDrawImageTexture(&raw const TEXTURE, &src, &dst);
        if TIMED && FRAMES == 120 {
            rlDrawRenderBatchActive();
            let (rw, rh) = (GetRenderWidth(), GetRenderHeight());
            snapshot(
                c"window.rgba".as_ptr(),
                rlReadScreenPixels(rw, rh),
                rw * rh * 4,
            );
        }
        EndDrawing();
        audio::I_UpdateSound(); // Wipes can present many frames in one game tick.
        if !TIMED {
            mouse();
        }
    }
}

fn key_code(k: usize, gameplay: bool) -> u8 {
    if gameplay && let Some(code) = preferences::binding(k) {
        return code;
    }
    match k {
        256 => 27,
        257 => 13,
        258 => 9,
        259 => 127,
        262 => 174,
        263 => 172,
        264 => 175,
        265 => 173,
        284 => 255,
        290..=299 => (k - 103) as u8,
        300 | 301 => (k - 85) as u8,
        340 | 344 => 182,
        341 | 345 => 163,
        342 | 346 => 184,
        32 if gameplay => 162,
        0..=127 => (k as u8).to_ascii_lowercase(),
        _ => 0,
    }
}

#[unsafe(no_mangle)]
extern "C" fn DesktopInputText() -> i32 {
    unsafe { LETTER }
}

fn simulated(i: usize, frame: i32) -> bool {
    unsafe {
        if HELP_TEST {
            return i == 290 && (55..60).contains(&frame);
        }
        if CHEAT_TEST {
            let t = frame - 55;
            return (0..30).contains(&t) && t % 6 < 2 && usize::from(b"IDDQD"[t as usize / 6]) == i;
        }
        (i == 87 && (55..73).contains(&frame))
            || (i == 341 && (65..101).contains(&frame))
            || (CYCLE_TEST
                && ((i == 300 && (75..80).contains(&frame))
                    || (i == 301 && ((85..90).contains(&frame) || (95..100).contains(&frame)))))
    }
}

#[unsafe(no_mangle)]
unsafe extern "C" fn DG_GetKey(pressed: *mut i32, key: *mut u8) -> i32 {
    unsafe {
        // The mouse goes first, as a key can open the menu. A release ends the poll.
        if !POLLING {
            post_mouse();
        }
        POLLING = false;
        for (i, key_state) in HELD[..].iter_mut().enumerate().skip(32) {
            let active = if TESTING {
                simulated(i, FRAMES)
            } else {
                IsWindowFocused() && IsKeyDown(i as i32)
            };
            if active == key_state.is_some() {
                continue;
            }
            if i == 268 {
                if active && D_GrabMouseCallback() != 0 {
                    preferences::toggle_run();
                }
                *key_state = active.then_some(0);
                continue;
            }
            if crate::art::ENABLED && matches!(i, 300 | 301) {
                if active {
                    crate::art::cycle(i);
                }
                *key_state = active.then_some(0);
                continue;
            }
            let code = if active {
                let value = key_code(i, TESTING || D_GrabMouseCallback() != 0);
                *key_state = Some(value);
                value
            } else {
                key_state.take().unwrap_or_default()
            };
            if code != 0 {
                let count = &mut SOURCES[usize::from(code)];
                *count += if active { 1 } else { -1 };
                if *count != i32::from(active) {
                    continue;
                }
                LETTER = if (65..=90).contains(&i) {
                    i as i32 + 32
                } else {
                    -1
                };
                *pressed = i32::from(active);
                *key = code;
                CHANGES += 1;
                POLLING = active;
                return 1;
            }
        }
        0
    }
}

extern "C" fn finish() {
    unsafe { FINISHED = true }
}

#[unsafe(export_name = "main")]
unsafe extern "C" fn run(argc: i32, argv: *mut *mut c_char) -> i32 {
    unsafe {
        create(argc, argv);
        I_AtExit(finish, 0);
        I_AtExit(preferences::remember, 0);
        while !FINISHED {
            if TESTING && FRAMES >= 120 {
                preferences::remember();
                let expected = if HELP_TEST {
                    2
                } else if CHEAT_TEST {
                    10
                } else {
                    4
                };
                if CHEAT_TEST && !crate::st_stuff::god_mode() {
                    return 4;
                }
                return if CHANGES == expected { 0 } else { 3 };
            }
            if !TESTING && (WindowShouldClose() || (TIMED && FRAMES >= 120)) {
                I_Quit();
                break;
            }
            doomgeneric_Tick();
        }
        if !TESTING {
            rlReleaseTexture(&raw const TEXTURE);
            CloseWindow();
        }
        0
    }
}
