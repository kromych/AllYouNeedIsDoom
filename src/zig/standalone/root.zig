// SPDX-License-Identifier: GPL-2.0-or-later
// Keep safety checks in Debug without linking a second runtime or TLS.
// Each standalone compilation gets the same trap handler.
pub const panic = @import("std").debug.no_panic;
comptime {
    _ = @import("unit");
}
