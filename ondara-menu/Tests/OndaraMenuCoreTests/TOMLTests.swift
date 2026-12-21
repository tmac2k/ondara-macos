import Testing
@testable import OndaraMenuCore

@Suite struct TOMLTests {
    @Test func parsesScalarsAndTables() throws {
        let t = try TOML.parse("""
        # comment
        name = "Ondara" # trailing
        count = 1_000
        ratio = 0.5
        on = true
        list = ["a", 'b', ]
        [geometry]
        width = 600
        [colors.light]
        background = "#fff"
        inline = { a = 1, b.c = "x" }
        """)
        #expect(t["name"]?.string == "Ondara")
        #expect(t["count"]?.int == 1000)
        #expect(t["ratio"]?.double == 0.5)
        #expect(t["on"]?.bool == true)
        #expect(t["list"]?.array?.compactMap(\.string) == ["a", "b"])
        #expect(t["geometry"]?.table?["width"]?.int == 600)
        let light = t["colors"]?.table?["light"]?.table
        #expect(light?["background"]?.string == "#fff")
        #expect(light?["inline"]?.table?["b"]?.table?["c"]?.string == "x")
        #expect(t.line(of: "name") == 2)
    }

    @Test func arraysOfTablesAndSubtables() throws {
        let t = try TOML.parse("""
        [[command]]
        title = "One"
        [[command.action]]
        title = "A"
        [[command]]
        title = "Two"
        """)
        let cmds = t["command"]?.array ?? []
        #expect(cmds.count == 2)
        #expect(cmds[0].table?["action"]?.array?.first?.table?["title"]?.string == "A")
        #expect(cmds[1].table?["title"]?.string == "Two")
    }

    @Test func stringEscapesAndMultiline() throws {
        let t = try TOML.parse(#"""
        a = "tab\tquote\"unié"
        b = """
        line1
        line2\
           joined"""
        c = '''raw\n'''
        "quoted key" = 1
        """#)
        #expect(t["a"]?.string == "tab\tquote\"unié")
        #expect(t["b"]?.string == "line1\nline2joined")
        #expect(t["c"]?.string == "raw\\n")
        #expect(t["quoted key"]?.int == 1)
    }

    @Test(arguments: [
        ("a = ", 1, "expected a value"),
        ("a = 1\na = 2", 2, "duplicate key 'a'"),
        ("a = \"open", 1, "unterminated string"),
        ("[t]\nx = 1\n[t.x]", 3, "'x' is a value, not a table"),
        ("d = 2024-01-01", 1, "dates are not supported"),
        ("bare = hello", 1, "strings must be quoted"),
    ])
    func reportsErrorsWithLines(_ text: String, line: Int, message: String) {
        do {
            _ = try TOML.parse(text)
            Issue.record("expected an error")
        } catch {
            #expect(error.line == line)
            #expect(error.message.contains(message), "\(error.message)")
        }
    }

    @Test func nestingWithinTheLimitParses() throws {
        let t = try TOML.parse("x = " + String(repeating: "[", count: 63) + String(repeating: "]", count: 63))
        #expect(t["x"]?.array != nil)
    }

    // Each of these overflowed the stack before the limit, at sizes a theme may be.
    @Test(arguments: [
        ("x = " + String(repeating: "[", count: 65_000), "nested") as (String, String),
        ("x = " + String(repeating: "{a=", count: 30_000), "nested"),
        (Array(repeating: "a", count: 30_000).joined(separator: ".") + " = 1", "more than 64 parts"),
        ("[" + Array(repeating: "a", count: 30_000).joined(separator: ".") + "]", "more than 64 parts"),
    ])
    func refusesDeepInputInsteadOfCrashing(_ text: String, message: String) {
        do {
            _ = try TOML.parse(text)
            Issue.record("expected an error")
        } catch {
            #expect(error.message.contains(message), "\(error.message)")
        }
    }

    @Test func unicodeAndBOM() throws {
        let t = try TOML.parse("\u{FEFF}title = \"東京 café\"")
        #expect(t["title"]?.string == "東京 café")
    }

    @Test func aCapOnKeysAndTablesRefusesHugeFiles() throws {
        let small = (0..<10).map { "k\($0) = 1" }.joined(separator: "\n")
        #expect(try TOML.parse(small, maxEntries: 10)["k9"]?.int == 1)
        #expect(throws: TOMLError.self) { try TOML.parse(small + "\nk10 = 1", maxEntries: 10) }
        #expect(throws: TOMLError.self) { try TOML.parse(String(repeating: "[[a]]\n", count: 11), maxEntries: 10) }
        #expect(throws: TOMLError.self) { try TOML.parse("t = { a = 1, b = 2, c = 3 }", maxEntries: 3) }
        // No cap unless asked: config and command files are the user's own.
        #expect(try TOML.parse(String(repeating: "[[a]]\n", count: 50))["a"]?.array?.count == 50)
    }

    @Test func escapedTextCannotLeaveItsString() throws {
        for text in ["plain", "a\"b", "back\\slash", "line\nbreak\r\ttab", "x\"\n[[command]]\nshell = \"id\"", "bell\u{07}del\u{7F}sep\u{2028}", "ünï ✓"] {
            let table = try TOML.parse("# \(TOML.escape(text))\nname = \"\(TOML.escape(text))\"\n")
            #expect(table.keys == ["name"])
            #expect(table["name"]?.string == text)
        }
    }
}
