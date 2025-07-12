const std = @import("std");
const value = @import("value.zig");
const Allocator = std.mem.Allocator;

pub const OpCode = enum(u8) {
    op_return,
    constant,
    nil,
    _true,
    _false,
    negate,
    add,
    subtract,
    multiply,
    divide,
    not,
    equal,
    greater,
    less,
};

pub const ChunkError = error{TooManyConstantsInOneChunk};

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
        if (self.constants.items.len == 256) {
            // Cannot add more constants
            return ChunkError.TooManyConstantsInOneChunk;
        }
        try self.constants.append(val);
        return @as(u8, @intCast(self.constants.items.len)) - 1;
    }
};

test "adding basic instruction works" {
    const expect = std.testing.expect;
    const allocator = std.testing.allocator;

    var bytecode = Chunk.init(allocator);
    defer bytecode.deinit();

    try bytecode.append(@intFromEnum(OpCode.op_return), 123);
    try expect(bytecode.code.items.len == 1);
    try expect(bytecode.code.items[0] == 0);
    try expect(bytecode.constants.items.len == 0);
    try expect(bytecode.line_numbers.items.len == 1);
    try expect(bytecode.line_numbers.items[0] == 123);
}

test "adding multiple instructions and constants works" {
    const expect = std.testing.expect;
    const allocator = std.testing.allocator;

    var bytecode = Chunk.init(allocator);
    defer bytecode.deinit();

    const constant_offset = try bytecode.addConstant(value.Value.number(1.2));
    try bytecode.append(@intFromEnum(OpCode.constant), 123);
    try bytecode.append(constant_offset, 123);

    try bytecode.append(@intFromEnum(OpCode.op_return), 123);
    const expected_code = [_]u8{ 1, 0, 0 };
    try expect(std.mem.eql(u8, bytecode.code.items, expected_code[0..]));

    try expect(bytecode.constants.items.len == 1);
    try expect(bytecode.constants.items[0].as_number().? == 1.2);

    const expected_line_numbers = [_]u32{ 123, 123, 123 };
    try expect(std.mem.eql(u32, bytecode.line_numbers.items, expected_line_numbers[0..]));
}
