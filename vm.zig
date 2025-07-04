const std = @import("std");
const chk = @import("chunk.zig");
const Chunk = chk.Chunk;
const OpCode = chk.OpCode;
const val = @import("value.zig");
const Value = val.Value;
const common = @import("common.zig");
const debug = @import("debug.zig");

const InterpreterError = CompileError || RunTimeError;
const CompileError = error{};
const RunTimeError = error{ Stack_overflow, Unknown_opcode, Overflow };

const stackMax = 256;

/// A virtual machine that can execute bytecode
pub const VM = struct {
    // The instruction pointer to keep track of which instruction to execute next
    ip: ?[*]const u8 = null,
    stack: [stackMax]Value,
    // Index into the stack, pointing **past** the last element.
    // Not using a pointer to `stack` as that would be invalid if `Self` is moved.
    stack_top: u8,

    const Self = @This();

    pub fn init() Self {
        const stack = [_]Value{0} ** stackMax;
        return Self{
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
                // Show the current contents of the stack
                std.debug.print("        ", .{});
                for (self.stack, 0..) |value, idx| {
                    if (idx >= self.stack_top) {
                        break;
                    }
                    std.debug.print("[ ", .{});
                    val.printValue(value);
                    std.debug.print(" ]", .{});
                }
                std.debug.print("\n", .{});
                _ = debug.disassembleInstruction(&chunk, self.ip.? - chunk.code.items.ptr);
            }
            const instruction = self.read_byte();
            const op_code = std.meta.intToEnum(OpCode, (instruction)) catch |err| {
                std.debug.print("failed interpreting op_code {d}: {}", .{ instruction, err });
                return RunTimeError.Unknown_opcode;
            };
            switch (op_code) {
                OpCode.op_return => {
                    val.printValue(self.pop());
                    std.debug.print("\n", .{});
                    return;
                },
                OpCode.constant => {
                    const constant_ref = self.read_byte();
                    const constant: val.Value = chunk.constants.items[constant_ref];
                    try self.push(constant);
                    val.printValue(constant);
                    std.debug.print("\n", .{});
                },
                OpCode.negate => {
                    if (self.pop()) |value| {
                        try self.push(-value);
                    }
                },
                OpCode.add => {
                    const lhs, const rhs = self.binary_operands();
                    try self.push(lhs + rhs);
                },
                OpCode.subtract => {
                    const lhs, const rhs = self.binary_operands();
                    try self.push(lhs - rhs);
                },
                OpCode.multiply => {
                    const lhs, const rhs = self.binary_operands();
                    try self.push(lhs * rhs);
                },
                OpCode.divide => {
                    const lhs, const rhs = self.binary_operands();
                    try self.push(lhs / rhs);
                },
            }
        }
    }

    fn binary_operands(self: *Self) struct { Value, Value } {
        // The order of `pop()`s matters.
        // When operands themselves are calculated, the left one gets pushed onto the
        // stack first and therefore the right one is on top.
        const rhs = self.pop().?;
        const lhs = self.pop().?;
        return .{ lhs, rhs };
    }

    pub fn push(self: *Self, value: Value) RunTimeError!void {
        if (self.stack_top == stackMax) {
            return RunTimeError.Stack_overflow;
        }
        self.stack[self.stack_top] = value;
        self.stack_top += 1;
    }

    pub fn pop(self: *Self) ?Value {
        if (self.stack_top == 0) {
            return null;
        }
        self.stack_top -= 1;
        return self.stack[self.stack_top];
    }
};
