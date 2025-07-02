const std = @import("std");
const chunk = @import("chunk.zig");
const debug = @import("debug.zig");
const Chunk = chunk.Chunk;
const OpCode = chunk.OpCode;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    var bytecode = std.ArrayList(u8).init(allocator);
    defer bytecode.deinit();
    try bytecode.append(@intFromEnum(OpCode.op_return));

    debug.disassembleChunk(&bytecode, "test chunk");
}
