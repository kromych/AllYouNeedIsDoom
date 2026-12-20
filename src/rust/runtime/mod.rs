// SPDX-License-Identifier: GPL-2.0-or-later
#[cfg(not(test))]
unsafe extern "C" {
    fn abort() -> !;
}

#[cfg(not(test))]
#[panic_handler]
fn panic(_: &core::panic::PanicInfo<'_>) -> ! {
    unsafe { abort() }
}

// A precompiled core may reference an unwind personality even with
// panic=abort. No Rust exception may cross the engine ABI.
#[cfg(not(any(test, target_env = "msvc")))]
#[unsafe(no_mangle)]
pub extern "C" fn rust_eh_personality() -> ! {
    unsafe { abort() }
}

// Some Windows compiler_builtins objects retain a language handler in
// their unwind tables. These standalone images use panic=abort and have
// no C++ exception runtime. Stop if a foreign exception reaches Rust.
#[cfg(all(not(test), target_env = "msvc", doom_standalone))]
#[unsafe(export_name = "__CxxFrameHandler3")]
pub extern "system" fn abort_on_exception(
    _record: *mut core::ffi::c_void,
    _frame: *mut core::ffi::c_void,
    _context: *mut core::ffi::c_void,
    _dispatcher: *mut core::ffi::c_void,
) -> ! {
    unsafe { abort() }
}
