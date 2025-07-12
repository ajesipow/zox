const std = @import("std");
const chk = @import("chunk.zig");
const value = @import("value.zig");
const Chunk = chk.Chunk;
const OpCode = chk.OpCode;

pub fn disassembleChunk(chunk: *const Chunk, name: []const u8) void {
    std.debug.print("== {s} ==\n", .{name});
    var offset: usize = 0;
    while (offset < chunk.code.items.len) {
        offset = disassembleInstruction(chunk, offset);
    }
}

pub fn disassembleInstruction(chunk: *const Chunk, offset: usize) usize {
    std.debug.print("{:0>4} ", .{offset});

    if (offset > 0 and chunk.line_numbers.items[offset] == chunk.line_numbers.items[offset - 1]) {
        // To make output easier to parse visually for multiple instructions from the same
        // line in the source code.
        std.debug.print("   | ", .{});
    } else {
        std.debug.print("{:0>4} ", .{chunk.line_numbers.items[offset]});
    }

    const instruction = chunk.code.items[offset];
    const op_code = std.meta.intToEnum(OpCode, instruction) catch {
        std.debug.print("Unknown opcode {d}\n", .{instruction});
        return offset + 1;
    };
    switch (op_code) {
        OpCode.op_return => {
            return simpleInstruction("OP_RETURN", offset);
        },
        OpCode.constant => {
            return constantInstruction("OP_CONSTANT", chunk, offset);
        },
        OpCode.negate => {
            return simpleInstruction("OP_NEGATE", offset);
        },
        OpCode.add => {
            return simpleInstruction("OP_ADD", offset);
        },
        OpCode.subtract => {
            return simpleInstruction("OP_SUBTRACT", offset);
        },
        OpCode.multiply => {
            return simpleInstruction("OP_MULTIPLY", offset);
        },
        OpCode.divide => {
            return simpleInstruction("OP_DIVIDE", offset);
        },
        OpCode.nil => {
            return simpleInstruction("OP_NIL", offset);
        },
        OpCode._true => {
            return simpleInstruction("OP_TRUE", offset);
        },
        OpCode._false => {
            return simpleInstruction("OP_FALSE", offset);
        },
        OpCode.not => {
            return simpleInstruction("OP_NOT", offset);
        },
        OpCode.equal => {
            return simpleInstruction("OP_EQUAL", offset);
        },
        OpCode.greater => {
            return simpleInstruction("OP_GREATER", offset);
        },
        OpCode.less => {
            return simpleInstruction("OP_LESS", offset);
        },
    }
}

/// Handle a simple instruction.
/// Returns the offset for the next instruction.
fn simpleInstruction(name: []const u8, offset: usize) usize {
    std.debug.print("{s: <16}\n", .{name});
    return offset + 1;
}

/// Handle a constant instruction.
/// Returns the offset for the next instruction.
fn constantInstruction(name: []const u8, chunk: *const Chunk, offset: usize) usize {
    // The reference to the constant follows directly the current instruction
    const constant_reference = chunk.code.items[offset + 1];
    std.debug.print("{s: <16} {d} '", .{ name, constant_reference });
    value.printValue(chunk.constants.items[constant_reference]);
    std.debug.print("'\n", .{});
    return offset + 2;
}
