const std = @import("std");
const chunk = @import("chunk.zig");
const Chunk = chunk.Chunk;

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    var bytecode = Chunk.init();
    defer bytecode.deinit(allocator);
    std.debug.print("Chunk size {}\n", .{@sizeOf(Chunk)});

    const capacity_1 = if (bytecode.code) |code| code.len else 0;
    std.debug.print("bc code {any} count {} capacity {}\n", .{ bytecode.code, bytecode.count,  capacity_1});
    try bytecode.write(1, allocator);
    const capacity_2 = if (bytecode.code) |code| code.len else 0;
    std.debug.print("bc code {any} count {} capacity {}\n", .{ bytecode.code.?, bytecode.count, capacity_2 });
    std.debug.print("alloc {}\n", .{ allocator });
    try bytecode.write(2, allocator);
    try bytecode.write(3, allocator);
    try bytecode.write(4, allocator);
    try bytecode.write(5, allocator);
    try bytecode.write(6, allocator);
    try bytecode.write(7, allocator);
    try bytecode.write(8, allocator);
    try bytecode.write(9, allocator);
    const capacity_3 = if (bytecode.code) |code| code.len else 0;
    std.debug.print("bc code {any} count {} capacity {}\n", .{ bytecode.code.?, bytecode.count, capacity_3 });
}
