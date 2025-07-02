const std = @import("std");
const memory = @import("memory.zig");
const Allocator = std.mem.Allocator;

pub const OpCode = enum { op_return };

/// A sequence of bytecode
pub const Chunk = struct {
    code: ?[]u8 = null,
    count: usize = 0,

    pub fn init() @This() {
        return Chunk{};
    }

    pub fn deinit(self: *@This(), allocator: Allocator) void {
        if (self.code) |code| {
            allocator.free(code);
        }
    }

    pub fn write(self: *@This(), byte: u8, allocator: Allocator) !void {
        const capacity = if (self.code) |code| code.len else 0;
        if (capacity < self.count + 1) {
            const new_capacity = memory.growCapacity(capacity);
            if (self.code) |code| {
                self.code = try allocator.realloc(code, new_capacity);
            } else {
                self.code = try allocator.alloc(u8, new_capacity);
            }
        }
        self.code.?[self.count] = byte;
        self.count += 1;
    }
};

test "Chunk init does not allocate memory" {
    const expect = std.testing.expect;

    const allocator = std.testing.allocator;
    var bytecode = Chunk.init();
    defer bytecode.deinit(allocator);

    try expect(bytecode.code == null); // Nothing allocated after init
}

test "writing to Chunk works" {
    const expect = std.testing.expect;

    const allocator = std.testing.allocator;
    var bytecode = Chunk.init();
    defer bytecode.deinit(allocator);

    try bytecode.write(0, allocator);
    try expect(bytecode.code.?.len == 8); // Capacity after first allocation
    try expect(bytecode.code.?[0] == 0);
}

test "writing to Chunk works after multiple allocations" {
    const expect = std.testing.expect;

    const allocator = std.testing.allocator;
    var bytecode = Chunk.init();
    defer bytecode.deinit(allocator);

    const n = 17;
    var i: u8 = 0;
    while (i < n) {
        try bytecode.write(i, allocator);
        i += 1;
    }

    const expected_code = [_]u8{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16};
    try expect(std.mem.eql(u8, bytecode.code.?[0..bytecode.count], expected_code[0..]));
    try expect(bytecode.code.?.len == 32); // Capacity after multiple allocations
}