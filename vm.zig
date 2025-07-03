const std = @import("std");
const chk = @import("chunk.zig");
const Chunk = chk.Chunk;
const OpCode = chk.OpCode;
const val = @import("value.zig");
const common = @import("common.zig");
const debug = @import("debug.zig");

const InterpreterError = error{
    compile,
    runtime
};

/// A virtual machine that can execute bytecode
pub const VM = struct {
    chunk: *Chunk,
    // The instruction pointer to keep track of which instruction to execute next
    ip: ?[*]const u8,

    pub const Self = @This();

    pub fn init(chunk: *Chunk) Self {
        return Self {
            .chunk = chunk,
            .ip = null
        };
    }

    fn read_byte(self: *Self) u8 {
        const instruction = self.ip.?[0];
        self.ip.? += 1;
        return instruction;
    }

    pub fn interpret(self: *Self) InterpreterError!void {
        // Initialise the instruction pointer as it cannot be initialised in `init` in
        // case the bytecode was modified after `init` was called.
        self.ip = self.chunk.code.items.ptr;
        while (true) {
            if (comptime common.Debug) {
                _ = debug.disassembleInstruction(self.chunk, self.ip.? - self.chunk.code.items.ptr);
            }
            const instruction = self.read_byte();
            const op_code = std.meta.intToEnum(OpCode ,(instruction)) catch |err| {
                std.debug.print("failed interpreting op_code {d}: {}", .{instruction, err});
                return InterpreterError.runtime;
            };
            switch (op_code) {
                OpCode.op_return => {
                    return;
                },
                OpCode.op_constant => {
                    const constant_ref = self.read_byte();
                    const constant: val.Value = self.chunk.constants.items[constant_ref];
                    val.printValue(constant);
                    std.debug.print("\n", .{});
                    break;
                }
            }
        }
    }
};


