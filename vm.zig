const std = @import("std");
const chk = @import("chunk.zig");
const Chunk = chk.Chunk;
const OpCode = chk.OpCode;
const val = @import("value.zig");
const Value = val.Value;
const common = @import("common.zig");
const debug = @import("debug.zig");

const InterpreterError = error{
    compile,
    runtime
};

const stackMax = 256;

/// A virtual machine that can execute bytecode
pub const VM = struct {
    // The instruction pointer to keep track of which instruction to execute next
    ip: ?[*]const u8 = null,
    stack: [stackMax]Value,
    // Stack pointer, pointing **past** the last element
    stack_top: u8,

    const Self = @This();

    pub fn init() Self {
        const stack = [_]Value{0} ** stackMax;
        return Self {
            .stack = stack,
            .stack_top = 0,
        };
    }

    fn read_byte(self: *Self) u8 {
        const instruction = self.ip.?[0];
        self.ip.? += 1;
        return instruction;
    }

    /// Interpret the bytecode
    pub fn interpret(self: *Self, chunk: Chunk) InterpreterError!void {
        // Initialise the instruction pointer as it cannot be initialised in `init` in
        // case the bytecode was modified after `init` was called.
        self.ip = chunk.code.items.ptr;
        while (true) {
            if (comptime common.Debug) {
                _ = debug.disassembleInstruction(&chunk, self.ip.? - chunk.code.items.ptr);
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
                    const constant: val.Value = chunk.constants.items[constant_ref];
                    val.printValue(constant);
                    std.debug.print("\n", .{});
                    break;
                }
            }
        }
    }

    pub fn push(self: *Self, value: Value) void {
        self.stack[self.stack_top] = value;
        self.stack_top += 1;
    }

    pub fn pop(self: *Self) Value {
        self.stack_top -= 1;
        return self.stack[self.stack_top];
    }
};


