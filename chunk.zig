const std = @import("std");
const memory = @import("memory.zig");
const Allocator = std.mem.Allocator;

pub const OpCode = enum { op_return };

pub const Chunk = std.ArrayList(u8);
