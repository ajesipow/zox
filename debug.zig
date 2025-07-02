const std = @import("std");
const chk = @import("chunk.zig");
const Chunk = chk.Chunk;
const OpCode = chk.OpCode;

pub fn disassembleChunk(chunk: *Chunk, name: []const u8) void {
    std.debug.print("== {s} ==\n", .{name});
    var offset: usize = 0;
    while (offset < chunk.items.len) {
        offset = disassembleInstruction(chunk, offset);
    }
}

fn disassembleInstruction(chunk: *Chunk, offset: usize) usize {
    std.debug.print("{:0>4}\n", .{offset});

    const instruction = chunk.items[offset];
    const op_code = std.meta.intToEnum(OpCode, instruction) catch {
        std.debug.print("Unknown opcode {d}\n", .{instruction});
        return offset + 1;
    };
    switch (op_code) {
        OpCode.op_return => {
            return simpleInstruction("OP_RETURN", offset);
        }
    }
}

fn simpleInstruction(name: []const u8, offset: usize) usize {
    std.debug.print("{s}\n", .{name});
    return offset + 1;
}