const std = @import("std");
const chunk = @import("chunk.zig");
const debug = @import("debug.zig");
const Chunk = chunk.Chunk;
const OpCode = chunk.OpCode;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    var bytecode = Chunk.init();
    defer bytecode.deinit(allocator);
    try bytecode.write(@intFromEnum(OpCode.op_return), allocator);

    debug.disassembleChunk(&bytecode, "test chunk");
}
