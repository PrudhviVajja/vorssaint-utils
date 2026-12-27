// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

// The Swift counterpart of ../main.blood, built against the original
// URLCleaning.swift by compare.sh.
import Foundation

let usage = "usage: url_cleaner clean URL [GLOBAL [SITE [DISABLED]]] | groups [GLOBAL [SITE [DISABLED]]] | site TEXT | name TEXT | store GLOBAL SITE\n"
let args = Array(CommandLine.arguments.dropFirst())

func arg(_ i: Int) -> String { i < args.count ? args[i] : "" }

func run() -> String? {
    let command = arg(0)
    var out = ""
    if command == "clean" && args.count >= 2 {
        let rules = URLCleaning.rules(globalNames: arg(2), siteNames: arg(3), disabledNames: arg(4))
        let result = URLCleaning.clean(args[1], rules: rules)
        switch URLCleaning.outcome(for: result, input: args[1]) {
        case .notAURL: out += "not-a-url\n"
        case .unchanged: out += "unchanged\n"
        case .rewritten: out += "rewritten\n"
        case .removed(let names): out += "removed \(names.joined(separator: ","))\n"
        }
        if let result { out += "\(result.url)\n" }
    } else if command == "groups" {
        let rules = URLCleaning.rules(globalNames: arg(1), siteNames: arg(2), disabledNames: arg(3))
        for group in URLCleaning.ruleGroups(rules: rules) {
            out += "[\(group.site)] \(group.enabledCount)/\(group.entries.count)\n"
            for entry in group.entries {
                let kind = entry.isBuiltIn ? "built-in" : "added"
                let state = entry.isEnabled ? "on" : "off"
                out += "  \(entry.name) \(kind) \(state)\n"
            }
        }
    } else if command == "site" && args.count == 2 {
        out += "\(URLCleaning.siteKey(from: args[1]) ?? "(invalid)")\n"
    } else if command == "name" && args.count == 2 {
        out += "\(URLCleaning.parameterName(from: args[1]) ?? "(invalid)")\n"
    } else if command == "store" && args.count == 3 {
        out += "\(URLCleaning.storageValue(forNames: URLCleaning.customParameters(from: args[1])))\n"
        out += "\(URLCleaning.storageValue(forTokens: URLCleaning.tokens(from: args[2])))\n"
    } else {
        return nil
    }
    return out
}

guard let out = run() else {
    FileHandle.standardError.write(Data(usage.utf8))
    exit(2)
}
FileHandle.standardOutput.write(Data(out.utf8))
