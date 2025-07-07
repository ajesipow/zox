const std = @import("std");
const chunk = @import("chunk.zig");
const debug = @import("debug.zig");
const virtual = @import("vm.zig");
const Allocator = std.mem.Allocator;
const Chunk = chunk.Chunk;
const OpCode = chunk.OpCode;

// TODOs
// 1. use log instead of std.debug.print
// 2. More comments
// 3. Tests
// 4. linting: ensure enum fields conform
// 5. Proper / better error handling

pub fn main() !void {
    const args = std.os.argv;
    if (args.len > 2) {
        const stderr = std.io.getStdErr().writer();
        try stderr.print("Usage: zox [path]\n", .{});
        return;
    }

    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer _ = arena.deinit();
    const allocator = arena.allocator();
    var vm = virtual.VM.init(allocator);

    if (args.len == 1) {
        try repl(&vm);
    } else if (args.len == 2) {
        try runFile(args[1], allocator, &vm);
    }
}

/// For interacting with the interpreter via a repl.
fn repl(vm: *virtual.VM) !void {
    var line: [1024]u8 = undefined;
    const stdout = std.io.getStdOut().writer();
    const stdin = std.io.getStdIn().reader();

    while (true) {
        try stdout.print("> ", .{});
        const bytes_read = try stdin.readUntilDelimiterOrEof(&line, '\n');
        if (bytes_read) |input| {
            // Need to add a '0' sentinel
            line[input.len] = 0;
            try vm.interpret(line[0..input.len :0].ptr);
        } else {
            break;
        }
    }
}

fn runFile(path: [*:0]const u8, allocator: Allocator, vm: *virtual.VM) !void {
    const file = try std.fs.openFileAbsoluteZ(path, .{ .mode = .read_only });
    defer file.close();
    const source = try std.fs.File.readToEndAllocOptions(file, allocator, 1024 * 1024, null, .of(u8), 0);
    try vm.interpret(source);
}
