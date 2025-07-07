const std = @import("std");

pub const ScannigError = error{UnexpectedCharacter};

/// The kind of Token.
pub const TokenType = enum(u6) {
    // Single-character tokens
    left_paren,
    right_paren,
    left_brace,
    right_brace,
    comma,
    dot,
    minus,
    plus,
    semicolon,
    slash,
    star,
    // One or two character tokens
    bang,
    bang_equal,
    equal,
    equal_equal,
    greater,
    greater_equal,
    less,
    less_equal,
    // Literals
    identifier,
    string,
    number,
    // Keywords
    _and,
    _class,
    _else,
    _false,
    _for,
    _fun,
    _if,
    _nil,
    _or,
    _print,
    _return,
    _super,
    _this,
    _true,
    _var,
    _while,

    _error,
    _eof,
};

pub const Token = struct {
    type: TokenType,
    start: [*:0]const u8,
    length: usize,
    line: u32,
};

pub const Scanner = struct {
    // `start` pointer marks the beginning of the current lexeme being scanned
    start: [*:0]const u8,
    // `current` points to the current character being looked at
    current: [*:0]const u8,
    // Tracks the current line for error reporting
    line: u32,

    const Self = @This();

    pub fn init(source: [*:0]const u8) Self {
        return Self{
            .start = source,
            .current = source,
            .line = 1,
        };
    }

    pub fn scanToken(self: *Self) ScannigError!Token {
        self.skipWhitespace();
        self.start = self.current;
        if (self.isAtEnd()) return self.makeToken(TokenType._eof);
        const c = self.advance();
        if (Self.isDigit(c)) return self.number();
        if (Self.isAlpha(c)) return self.identifier();
        switch (c) {
            '(' => return self.makeToken(.left_paren),
            ')' => return self.makeToken(.right_paren),
            '{' => return self.makeToken(.left_brace),
            '}' => return self.makeToken(.right_brace),
            ';' => return self.makeToken(.semicolon),
            ',' => return self.makeToken(.comma),
            '.' => return self.makeToken(.dot),
            '-' => return self.makeToken(.minus),
            '+' => return self.makeToken(.plus),
            '/' => return self.makeToken(.slash),
            '*' => return self.makeToken(.star),
            '!' => {
                const kind = if (self.match('=')) TokenType.bang_equal else TokenType.bang;
                return self.makeToken(kind);
            },
            '=' => {
                const kind = if (self.match('=')) TokenType.equal_equal else TokenType.equal;
                return self.makeToken(kind);
            },
            '<' => {
                const kind = if (self.match('=')) TokenType.less_equal else TokenType.less;
                return self.makeToken(kind);
            },
            '>' => {
                const kind = if (self.match('=')) TokenType.greater_equal else TokenType.greater;
                return self.makeToken(kind);
            },
            '"' => {
                return self.string();
            },
            else => return ScannigError.UnexpectedCharacter,
        }
    }

    fn makeToken(self: *Self, kind: TokenType) Token {
        return Token{ .type = kind, .start = self.start, .length = self.current - self.start, .line = self.line };
    }

    fn errorToken(self: *Self, message: [:0]const u8) Token {
        return Token{ .type = ._eof, .start = message.ptr, .length = message.len, .line = self.line };
    }

    fn string(self: *Self) Token {
        while (self.peek() != '"' and !self.isAtEnd()) {
            if (self.peek() == '\n') {
                self.line += 1;
            }
            _ = self.advance();
        }
        if (self.isAtEnd()) return self.errorToken("Unterminated string");
        _ = self.advance();
        return self.makeToken(.string);
    }

    fn peek(self: *Self) u8 {
        return self.current[0];
    }

    fn peekNext(self: *Self) u8 {
        if (self.isAtEnd()) return 0;
        return self.current[1];
    }

    pub fn advance(self: *Self) u8 {
        const c = self.current[0];
        self.current += 1;
        return c;
    }

    /// Checks if the end of the sequence has been reached.
    fn isAtEnd(self: *Self) bool {
        return self.current[0] == 0;
    }

    /// Checks if the next character matches `expected`
    fn match(self: *Self, expected: u8) bool {
        if (self.isAtEnd()) return false;
        if (self.current[0] != expected) return false;
        self.current += 1;
        return true;
    }

    fn skipWhitespace(self: *Self) void {
        while (true) {
            const c = self.peek();
            switch (c) {
                ' ', '\r', '\t' => {
                    _ = self.advance();
                },
                '\n' => {
                    self.line += 1;
                    _ = self.advance();
                },
                '/' => {
                    if (self.peekNext() == '/') {
                        // Handle comment until the end of the line
                        while (self.peek() != '\n' and !self.isAtEnd()) {
                            _ = self.advance();
                        }
                    } else {
                        return;
                    }
                },
                else => return,
            }
        }
    }

    fn isAlpha(c: u8) bool {
        return ('a' <= c and c <= 'z') or ('A' <= c and c <= 'Z') or (c == '_');
    }

    fn isDigit(c: u8) bool {
        return '0' <= c and c <= '9';
    }

    fn identifier(self: *Self) Token {
        while (Self.isAlpha(self.peek()) or Self.isDigit(self.peek())) {
            _ = self.advance();
        }
        return self.makeToken(self.identifierType());
    }

    fn number(self: *Self) Token {
        while (Self.isDigit(self.peek())) {
            _ = self.advance();
        }

        // Look for a fractional part
        if (self.peek() == '.' and Self.isDigit(self.peekNext())) {
            // Consume the '.'
            _ = self.advance();
        }
        while (Self.isDigit(self.peek())) {
            _ = self.advance();
        }
        return self.makeToken(.number);
    }

    fn identifierType(self: *Self) TokenType {
        switch (self.start[0]) {
            'a' => return self.checkKeyword(1, 2, "nd", ._and),
            'c' => return self.checkKeyword(1, 4, "lass", ._class),
            'e' => return self.checkKeyword(1, 3, "lse", ._else),
            'f' => {
                if (self.current - self.start > 1) {
                    switch (self.start[1]) {
                        'a' => return self.checkKeyword(2, 3, "lse", ._false),
                        'o' => return self.checkKeyword(2, 1, "r", ._for),
                        'u' => return self.checkKeyword(2, 1, "n", ._fun),
                        else => return .identifier,
                    }
                }
                return .identifier;
            },
            'i' => return self.checkKeyword(1, 1, "f", ._if),
            'n' => return self.checkKeyword(1, 2, "il", ._nil),
            'o' => return self.checkKeyword(1, 1, "r", ._or),
            'p' => return self.checkKeyword(1, 4, "rint", ._print),
            'r' => return self.checkKeyword(1, 5, "eturn", ._return),
            's' => return self.checkKeyword(1, 4, "uper", ._super),
            't' => {
                if (self.current - self.start > 1) {
                    switch (self.start[1]) {
                        'h' => return self.checkKeyword(2, 2, "is", ._this),
                        'r' => return self.checkKeyword(2, 2, "ue", ._true),
                        else => return .identifier,
                    }
                }
                return .identifier;
            },
            'v' => return self.checkKeyword(1, 2, "ar", ._var),
            'w' => return self.checkKeyword(1, 4, "hile", ._while),
            else => return .identifier,
        }
    }

    fn checkKeyword(self: *Self, start: u32, length: u32, rest: [:0]const u8, token_type: TokenType) TokenType {
        if (self.current - self.start == start + length and std.mem.eql(u8, self.start[start .. start + length], rest)) {
            return token_type;
        }
        return .identifier;
    }
};

test "keywords are recognised" {
    const sources = [_]struct { [:0]const u8, TokenType }{
        .{ "and", ._and },
        .{ "class", ._class },
        .{ "else", ._else },
        .{ "false", ._false },
        .{ "for", ._for },
        .{ "fun", ._fun },
        .{ "if", ._if },
        .{ "nil", ._nil },
        .{ "or", ._or },
        .{ "print", ._print },
        .{ "return", ._return },
        .{ "super", ._super },
        .{ "this", ._this },
        .{ "true", ._true },
        .{ "var", ._var },
        .{ "while", ._while },
    };

    for (sources) |value| {
        const source, const expected = value;
        var scanner = Scanner.init(source);
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}

test "single character tokens are recognised" {
    const sources = [_]struct { [:0]const u8, TokenType }{
        .{ "(", .left_paren },
        .{ ")", .right_paren },
        .{ "{", .left_brace },
        .{ "}", .right_brace },
        .{ ",", .comma },
        .{ ".", .dot },
        .{ "-", .minus },
        .{ "+", .plus },
        .{ ";", .semicolon },
        .{ "/", .slash },
        .{ "*", .star },
    };

    for (sources) |value| {
        const source, const expected = value;
        var scanner = Scanner.init(source);
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}

test "one or two character tokens are recognised" {
    const sources = [_]struct { [:0]const u8, TokenType }{
        .{ "!", .bang },
        .{ "!=", .bang_equal },
        .{ "=", .equal },
        .{ "==", .equal_equal },
        .{ ">", .greater },
        .{ ">=", .greater_equal },
        .{ "<", .less },
        .{ "<=", .less_equal },
    };

    for (sources) |value| {
        const source, const expected = value;
        var scanner = Scanner.init(source);
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}

test "literal tokens are recognised" {
    const sources = [_]struct { [:0]const u8, TokenType }{
        .{ "abc", .identifier },
        .{ "_abc", .identifier },
        .{ "_abc123", .identifier },
        .{ "_abc_123", .identifier },
        .{ "1", .number },
        .{ "123", .number },
        .{ "\"123\"", .string },
        .{ "\"123 abc\"", .string },
    };

    for (sources) |value| {
        const source, const expected = value;
        var scanner = Scanner.init(source);
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}

test "whitespaces are skipped" {
    const sources = [_]struct { [:0]const u8, TokenType }{
        .{ "    and", ._and },
        .{ "\t\t\r  and", ._and },
        .{ "  \n and", ._and },
    };

    for (sources) |value| {
        const source, const expected = value;
        var scanner = Scanner.init(source);
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}

test "comments are ignored" {
    const sources = [_]struct { [:0]const u8, TokenType }{
        .{ "// some comment \n    and", ._and },
        .{ "// some comment \n // more comments \n    and", ._and },
    };

    for (sources) |value| {
        const source, const expected = value;
        var scanner = Scanner.init(source);
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}

test "multiple tokens" {
    const source = "var abc = 0;\n print abc;";
    const expected_tokens = [_]TokenType{ ._var, .identifier, .equal, .number, .semicolon, ._print, .identifier, .semicolon, ._eof };
    var scanner = Scanner.init(source);
    for (expected_tokens) |expected| {
        const token = try scanner.scanToken();
        try std.testing.expect(token.type == expected);
    }
}
