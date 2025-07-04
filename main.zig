const std = @import("std");
const chunk = @import("chunk.zig");
const debug = @import("debug.zig");
const virtual = @import("vm.zig");
const Chunk = chunk.Chunk;
const OpCode = chunk.OpCode;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    var bytecode = Chunk.init(allocator);
    defer bytecode.deinit();

    var vm = virtual.VM.init();

    const constant_offset = try bytecode.addConstant(1.2);
    try bytecode.append(@intFromEnum(OpCode.constant), 123);
    try bytecode.append(constant_offset, 123);

    const constant_offset_2 = try bytecode.addConstant(3.4);
    try bytecode.append(@intFromEnum(OpCode.constant), 123);
    try bytecode.append(constant_offset_2, 123);

    try bytecode.append(@intFromEnum(OpCode.add), 123);

    const constant_offset_3 = try bytecode.addConstant(5.6);
    try bytecode.append(@intFromEnum(OpCode.constant), 123);
    try bytecode.append(constant_offset_3, 123);

    try bytecode.append(@intFromEnum(OpCode.divide), 123);

    try bytecode.append(@intFromEnum(OpCode.negate), 123);

    try bytecode.append(@intFromEnum(OpCode.op_return), 123);
    // debug.disassembleChunk(&bytecode, "test chunk");

    try vm.interpret(bytecode);
}
