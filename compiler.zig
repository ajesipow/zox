const std = @import("std");
const Allocator = std.mem.Allocator;
const val = @import("value.zig");
const Value = val.Value;
const scn = @import("scanner.zig");
const chk = @import("chunk.zig");
const common = @import("common.zig");
const debug = @import("debug.zig");
const object = @import("object.zig");
const Obj = object.Obj;
const ObjString = object.ObjString;
const ObjHead = object.ObjHead;

const Chunk = chk.Chunk;
const ChunkError = chk.ChunkError;
const OpCode = chk.OpCode;
const Token = scn.Token;
const TokenType = scn.TokenType;
const Scanner = scn.Scanner;

// TODO
pub const CompileError = ChunkError || error{ todo, UnknownPrecedence, ExpectExpression, CannotEmitByte, InvalidCharacter, OutOfMemory };

pub fn compile(allocator: *Allocator, source: [*:0]const u8, chunk: *Chunk, object_head: *ObjHead) !void {
    var parser = Parser.init(allocator, source, chunk, object_head);
    try parser.parse();
    if (parser.hadError) {
        return CompileError.todo;
    }
}

const Parser = struct {
    allocator: *Allocator,
    scanner: Scanner,
    compiling_chunk: *Chunk,
    current: ?Token = null,
    previous: ?Token = null,
    hadError: bool = false,
    object_head: *ObjHead,
    // TODO panic mode?, reset on synchronization point (p.310)

    const Self = @This();

    fn init(allocator: *Allocator, source: [*:0]const u8, chunk: *Chunk, object_head: *ObjHead) Self {
        const scanner = scn.Scanner.init(source);
        return Self{
            .allocator = allocator,
            .scanner = scanner,
            .compiling_chunk = chunk,
            .object_head = object_head,
        };
    }

    fn parse(self: *Self) !void {
        self.advance();
        try self.expression();
        self.consume(._eof, "Expect end of expression");
        try self.endCompiler();
    }

    fn advance(self: *Self) void {
        self.previous = self.current;

        while (true) {
            if (self.scanner.scanToken()) |token| {
                self.current = token;
                break;
            } else |_| {
                self.errorAtCurrent(self.current.?.start[0..self.current.?.length]);
            }
        }
    }

    fn consume(self: *Self, token_type: TokenType, message: []const u8) void {
        if (self.current.?.type == token_type) {
            self.advance();
            return;
        }
        self.errorAtCurrent(message);
    }

    fn emitByte(self: *Self, byte: u8) CompileError!void {
        self.compiling_chunk.append(byte, self.previous.?.line) catch |err| {
            std.debug.print("{}", .{err});
            return CompileError.CannotEmitByte;
        };
    }

    fn emitBytes(self: *Self, byte_1: u8, byte_2: u8) CompileError!void {
        try self.emitByte(byte_1);
        try self.emitByte(byte_2);
    }

    fn endCompiler(self: *Self) !void {
        try self.emitReturn();
        if (comptime common.Debug) {
            if (!self.hadError) {
                debug.disassembleChunk(self.compiling_chunk, "code");
            }
        }
    }

    fn number(self: *Self) CompileError!void {
        const value = try std.fmt.parseFloat(f64, self.previous.?.start[0..self.previous.?.length]);
        try self.emitConstant(Value.number(value));
    }

    fn emitConstant(self: *Self, constant: Value) CompileError!void {
        try self.emitBytes(@intFromEnum(OpCode.constant), try self.makeConstant(constant));
    }

    fn makeConstant(self: *Self, value: Value) CompileError!u8 {
        return try self.compiling_chunk.addConstant(value);
    }

    fn emitReturn(self: *Self) !void {
        try self.emitByte(@intFromEnum(OpCode.op_return));
    }

    fn grouping(self: *Self) CompileError!void {
        try self.expression();
        self.consume(.right_paren, "Expect ')' after expression");
    }

    fn unary(self: *Self) CompileError!void {
        const operator_type = self.previous.?.type;

        // Compile the operand
        try self.parsePrecedence(.unary);
        switch (operator_type) {
            .minus => try self.emitByte(@intFromEnum(OpCode.negate)),
            .bang => try self.emitByte(@intFromEnum(OpCode.not)),
            else => unreachable,
        }
    }

    fn binary(self: *Self) CompileError!void {
        const operator_type = self.previous.?.type;
        const rule = ParseRule.getRule(operator_type);
        const rule_precedence = @intFromEnum(rule.precedence);
        const precedence = std.meta.intToEnum(Precedence, (rule_precedence + 1)) catch |err| {
            std.debug.print("failed interpreting precedence {d}: {}", .{ rule_precedence + 1, err });
            return CompileError.UnknownPrecedence;
        };
        try self.parsePrecedence(precedence);
        switch (operator_type) {
            .plus => try self.emitByte(@intFromEnum(OpCode.add)),
            .minus => try self.emitByte(@intFromEnum(OpCode.subtract)),
            .star => try self.emitByte(@intFromEnum(OpCode.multiply)),
            .slash => try self.emitByte(@intFromEnum(OpCode.divide)),
            .bang_equal => try self.emitBytes(@intFromEnum(OpCode.equal), @intFromEnum(OpCode.not)),
            .equal_equal => try self.emitByte(@intFromEnum(OpCode.equal)),
            .greater => try self.emitByte(@intFromEnum(OpCode.greater)),
            .greater_equal => try self.emitBytes(@intFromEnum(OpCode.less), @intFromEnum(OpCode.not)),
            .less => try self.emitByte(@intFromEnum(OpCode.less)),
            .less_equal => try self.emitBytes(@intFromEnum(OpCode.greater), @intFromEnum(OpCode.not)),
            else => unreachable,
        }
    }

    fn literal(self: *Self) CompileError!void {
        const operator_type = self.previous.?.type;

        switch (operator_type) {
            ._false => try self.emitByte(@intFromEnum(OpCode._false)),
            ._true => try self.emitByte(@intFromEnum(OpCode._true)),
            ._nil => try self.emitByte(@intFromEnum(OpCode.nil)),
            else => unreachable,
        }
    }

    fn string(self: *Self) CompileError!void {
        const prev_token = self.previous.?;
        // +1 and -2 to remove the quotes
        const str = try ObjString.copyString(self.allocator, prev_token.start + 1, prev_token.length - 2, self.object_head);
        try self.emitConstant(Value.obj(@ptrCast(str)));
    }

    fn parsePrecedence(self: *Self, precedence: Precedence) !void {
        self.advance();
        const rule = ParseRule.getRule(self.previous.?.type);
        const prefix_rule = rule.prefix orelse return CompileError.ExpectExpression;
        try prefix_rule(self);

        while (@intFromEnum(precedence) <= @intFromEnum(ParseRule.getRule(self.current.?.type).precedence)) {
            self.advance();
            const infix_rule = ParseRule.getRule(self.previous.?.type).infix orelse return CompileError.ExpectExpression;
            try infix_rule(self);
        }
    }

    fn expression(self: *Self) !void {
        try self.parsePrecedence(.assignment);
    }

    fn errorAtCurrent(self: *Self, message: []const u8) void {
        self.errorAt(&self.current.?, message);
    }

    fn reportError(self: *Self, message: []const u8) void {
        self.errorAt(self.previous.?, message);
    }

    fn errorAt(self: *Self, token: *Token, message: []const u8) void {
        std.debug.print("[line {d}] Error", .{token.line});

        if (token.type == ._eof) {
            std.debug.print(" at end", .{});
        } else if (token.type == ._error) {
            // Nothing
        } else {
            std.debug.print(" at '{s}'", .{token.start[0..token.length]});
        }

        std.debug.print(": '{s}'\n", .{message});
        self.hadError = true;
    }
};

/// Precedence levels from lowest to highest
const Precedence = enum {
    none,
    assignment, // =
    _or, // or
    _and, // and
    equality, // == !=
    comparison, // < > <= >=
    term, // + -
    factor, // * /
    unary, // ! -
    call, // . ()
    primary,
};

/// Represents a single row in the parser table
const ParseRule = struct {
    /// The function to compile a prefix expression starting with a token of that type
    prefix: ?ParseFn = null,
    /// The function to compile an infix expression whose left operand is followed by
    /// a token of that type
    infix: ?ParseFn = null,
    /// The precedence of an infix expression that uses that token as an operator
    precedence: Precedence = .none,

    const Self = @This();

    /// Get a parse rule by `TokenType`.
    fn getRule(token_type: TokenType) Self {
        // Gets the rule at the index corresponding to the ordinal value of `token_type`.
        // `buildRules` ensures they are set correctly.
        return rules[@intFromEnum(token_type)];
    }
};

const ParseFn = *const fn (*Parser) CompileError!void;

/// The parse rules. Indexes correspond to the ordinal values of `TokenType`.
const rules: [std.meta.fields(TokenType).len]ParseRule = buildRules();

/// Builds the parse rules so that the ordinal value of `TokenType` corresponds to its index in returned array.
fn buildRules() [std.meta.fields(TokenType).len]ParseRule {
    var table: [std.meta.fields(TokenType).len]ParseRule = undefined;

    // Defaults
    for (&table) |*rule| {
        rule.* = ParseRule{
            .prefix = null,
            .infix = null,
            .precedence = .none,
        };
    }

    // Non-defaults
    table[@intFromEnum(TokenType.left_paren)] = ParseRule{
        .prefix = Parser.grouping,
    };
    table[@intFromEnum(TokenType.minus)] = ParseRule{
        .prefix = Parser.unary,
        .infix = Parser.binary,
        .precedence = .term,
    };
    table[@intFromEnum(TokenType.plus)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .term,
    };
    table[@intFromEnum(TokenType.slash)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .factor,
    };
    table[@intFromEnum(TokenType.star)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .factor,
    };
    table[@intFromEnum(TokenType.number)] = ParseRule{
        .prefix = Parser.number,
    };
    table[@intFromEnum(TokenType._false)] = ParseRule{
        .prefix = Parser.literal,
    };
    table[@intFromEnum(TokenType._true)] = ParseRule{
        .prefix = Parser.literal,
    };
    table[@intFromEnum(TokenType._nil)] = ParseRule{
        .prefix = Parser.literal,
    };
    table[@intFromEnum(TokenType.bang)] = ParseRule{
        .prefix = Parser.unary,
    };
    table[@intFromEnum(TokenType.bang_equal)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .equality,
    };
    table[@intFromEnum(TokenType.equal_equal)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .equality,
    };
    table[@intFromEnum(TokenType.greater)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .comparison,
    };
    table[@intFromEnum(TokenType.greater_equal)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .comparison,
    };
    table[@intFromEnum(TokenType.less)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .comparison,
    };
    table[@intFromEnum(TokenType.less_equal)] = ParseRule{
        .infix = Parser.binary,
        .precedence = .comparison,
    };
    table[@intFromEnum(TokenType.string)] = ParseRule{
        .prefix = Parser.string,
    };

    return table;
}

test "parse some arithmetics" {
    const source = "1 + 2 * ( 3 - 4) / -5";
    const alloc = std.testing.allocator;
    const expect = std.testing.expect;
    var chunk = Chunk.init(alloc);
    defer chunk.deinit();
    var parser = Parser.init(source, &chunk);
    try parser.parse();

    const expected_code = [_]u8{
        @intFromEnum(OpCode.constant),
        0, // the index of the constant `1` in the constant pool
        @intFromEnum(OpCode.constant),
        1, // the index of the constant `2` in the constant pool
        @intFromEnum(OpCode.constant),
        2, // the index of the constant `3` in the constant pool
        @intFromEnum(OpCode.constant),
        3, // the index of the constant `4` in the constant pool
        @intFromEnum(OpCode.subtract),
        @intFromEnum(OpCode.multiply),
        @intFromEnum(OpCode.constant),
        4, // the index of the constant `5` in the constant pool
        @intFromEnum(OpCode.negate),
        @intFromEnum(OpCode.divide),
        @intFromEnum(OpCode.add),
        @intFromEnum(OpCode.op_return),
    };
    const expected_constants = [_]Value{
        Value.number(1),
        Value.number(2),
        Value.number(3),
        Value.number(4),
        Value.number(5),
    };
    try std.testing.expect(std.mem.eql(u8, chunk.code.items, &expected_code));
    for (expected_constants, chunk.constants.items) |val_exp_const, val_const| {
        switch (val_const) {
            ._bool => |value| try expect(value == val_exp_const.as_bool().?),
            ._number => |value| try expect(value == val_exp_const.as_number().?),
            ._nil => try expect(val_exp_const.is_nil()),
        }
    }
}
