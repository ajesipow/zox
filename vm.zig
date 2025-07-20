const std = @import("std");
const Allocator = std.mem.Allocator;
const chk = @import("chunk.zig");
const Chunk = chk.Chunk;
const OpCode = chk.OpCode;
const val = @import("value.zig");
const Value = val.Value;
const common = @import("common.zig");
const debug = @import("debug.zig");
const compiler = @import("compiler.zig");
const obj = @import("object.zig");
const Obj = obj.Obj;
const ObjHead = obj.ObjHead;

pub const InterpreterError = compiler.CompileError || RunTimeError;
pub const RunTimeError = error{ Stack_overflow, Unknown_opcode, Overflow, OperandMustBeNumber, OperandMustBeNumberOrString };

const stackMax = 256;

/// A virtual machine that can execute bytecode
pub const VM = struct {
    allocator: Allocator,
    chunk: ?Chunk = null,
    // The instruction pointer to keep track of which instruction to execute next
    ip: ?[*]const u8 = null,
    stack: [stackMax]Value = undefined,
    // Index into the stack, pointing **past** the last element.
    // Not using a pointer to `stack` as that would be invalid if `Self` is moved.
    stack_top: u8 = 0,
    // Head of the intrusive linked list of allocated objects
    objects: ObjHead,

    const Self = @This();

    pub fn init(allocator: Allocator) Self {
        return Self{
            .allocator = allocator,
            .objects = ObjHead{},
        };
    }

    pub fn deinit(self: Self) void {
        var object = self.objects.head;
        while (object) |ob| {
            const next = ob.*.next;
            object = next;
        }
    }

    /// Reads the next byte from the bytecode
    fn read_byte(self: *Self) u8 {
        const instruction = self.ip.?[0];
        self.ip.? += 1;
        return instruction;
    }

    pub fn interpret(self: *Self, source: [*:0]const u8) !void {
        // TODO: may need to move chunk into compiler.compile and return it from there
        var chunk = Chunk.init(self.allocator);
        defer chunk.deinit();

        try compiler.compile(&self.allocator, source, &chunk, &self.objects);

        self.chunk = chunk;
        self.ip = self.chunk.?.code.items.ptr;

        return self.run();
    }

    /// Interpret the bytecode
    fn run(self: *Self) InterpreterError!void {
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
                _ = debug.disassembleInstruction(&self.chunk.?, self.ip.? - self.chunk.?.code.items.ptr);
            }
            const instruction = self.read_byte();
            const op_code = std.meta.intToEnum(OpCode, (instruction)) catch |err| {
                std.debug.print("failed interpreting op_code {d}: {}", .{ instruction, err });
                return RunTimeError.Unknown_opcode;
            };
            switch (op_code) {
                .op_return => {
                    val.printValue(self.pop().?);
                    std.debug.print("\n", .{});
                    return;
                },
                .constant => {
                    const constant_ref = self.read_byte();
                    const constant: val.Value = self.chunk.?.constants.items[constant_ref];
                    try self.push(constant);
                    val.printValue(constant);
                    std.debug.print("\n", .{});
                },
                .negate => {
                    // Maybe peek first instead of directly popping?
                    const number = self.pop().?.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    try self.push(Value.number(-number));
                },
                .add => {
                    if (self.peek(0).?.is_string() and self.peek(1).?.is_string()) {
                        const b = self.pop().?;
                        const a = self.pop().?;
                        const concat = try Value.concatenate(&self.allocator, a, b, &self.objects);
                        try self.push(concat);
                    } else if (self.peek(0).?.is_number() and self.peek(1).?.is_number()) {
                        const lhs, const rhs = self.binary_operands();
                        const lhs_number = lhs.as_number().?;
                        const rhs_number = rhs.as_number().?;
                        try self.push(Value.number(lhs_number + rhs_number));
                    } else {
                        return RunTimeError.OperandMustBeNumberOrString;
                    }
                },
                .subtract => {
                    const lhs, const rhs = self.binary_operands();
                    const lhs_number = lhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    const rhs_number = rhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    try self.push(Value.number(lhs_number - rhs_number));
                },
                .multiply => {
                    const lhs, const rhs = self.binary_operands();
                    const lhs_number = lhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    const rhs_number = rhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    try self.push(Value.number(lhs_number * rhs_number));
                },
                .divide => {
                    const lhs, const rhs = self.binary_operands();
                    const lhs_number = lhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    const rhs_number = rhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    try self.push(Value.number(lhs_number / rhs_number));
                },
                .nil => {
                    try self.push(Value.nil());
                },
                ._true => {
                    try self.push(Value.boolean(true));
                },
                ._false => {
                    try self.push(Value.boolean(false));
                },
                .not => {
                    const value = self.pop().?;
                    try self.push(Value.boolean(value.is_falsey()));
                },
                .equal => {
                    const a = self.pop().?;
                    const b = self.pop().?;
                    try self.push(Value.boolean(Value.eql(a, b)));
                },
                .greater => {
                    const lhs, const rhs = self.binary_operands();
                    const lhs_number = lhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    const rhs_number = rhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    try self.push(Value.boolean(lhs_number > rhs_number));
                },
                .less => {
                    const lhs, const rhs = self.binary_operands();
                    const lhs_number = lhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    const rhs_number = rhs.as_number() orelse return RunTimeError.OperandMustBeNumber;
                    try self.push(Value.boolean(lhs_number < rhs_number));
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

    /// Push a value onto the stack. Errors on stack overflow.
    fn push(self: *Self, value: Value) RunTimeError!void {
        if (self.stack_top == stackMax) {
            return RunTimeError.Stack_overflow;
        }
        self.stack[self.stack_top] = value;
        self.stack_top += 1;
    }

    /// Pop a value from the stack.
    fn pop(self: *Self) ?Value {
        if (self.stack_top == 0) {
            return null;
        }
        self.stack_top -= 1;
        return self.stack[self.stack_top];
    }

    /// Returns a value from the stack without popping.
    /// `distance` corresponds to how far down from the stack to look.
    /// A `distance` of `0` is the top.
    /// Returns `null` if the stack is empty or `distance` tries to reach too far down
    /// the stack.
    fn peek(self: *Self, distance: u8) ?Value {
        if (self.stack_top == 0 or distance > self.stack_top - 1) {
            return null;
        }
        return self.stack[self.stack_top - distance - 1];
    }
};
