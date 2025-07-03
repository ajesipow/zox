const std = @import("std");
const memory = @import("memory.zig");
const value = @import("value.zig");
const Allocator = std.mem.Allocator;

pub const OpCode = enum(u8) { op_return, op_constant };

/// A bytecode sequence.
/// Initialize with `init`.
/// This struct internally stores a `std.mem.Allocator` for memory management.
pub const Chunk = struct {
    const Self = @This();
    /// The actual bytecode
    code: std.ArrayList(u8),
    /// A pool of constants referenced in `code`
    constants: value.ValueArray,
    /// The line numbers of the source code. Kept in sync with `code`, i.e. the
    /// bytecode `code[i]` has line number `line_numbers[i]`.
    line_numbers: std.ArrayList(u32),

    /// Deinitialize with `deinit`
    pub fn init(allocator: Allocator) Self {
        return Self{ .code = std.ArrayList(u8).init(allocator), .constants = value.ValueArray.init(allocator), .line_numbers = std.ArrayList(u32).init(allocator) };
    }

    /// Release all allocated memory.
    pub fn deinit(self: Self) void {
        self.code.deinit();
        self.constants.deinit();
        self.line_numbers.deinit();
    }

    /// Add an item to the bytecode.
    pub fn append(self: *Self, val: u8, line_number: u32) !void {
        try self.code.append(val);
        try self.line_numbers.append(line_number);
    }

    /// Add a constant to the pool.
    /// Returns the index it was stored at in the pool.
    pub fn addConstant(self: *Self, val: value.Value) !u8 {
        try self.constants.append(val);
        return @as(u8, @intCast(self.constants.items.len)) - 1;
    }
};
