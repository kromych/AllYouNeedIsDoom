// SPDX-License-Identifier: GPL-2.0-or-later
#![no_std]
#![cfg_attr(all(doom_standalone, target_vendor = "apple"), no_builtins)]

#[path = "../src/rust/desktop/music.rs"]
mod music;
#[path = "../src/rust/runtime/mod.rs"]
mod runtime;
