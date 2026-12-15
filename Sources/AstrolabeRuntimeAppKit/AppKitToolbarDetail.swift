//
//  AppKitToolbarDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/12.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitToolbarDetail {
    /// Toolbar detail category on the owning window node.
    static let category = "macos.toolbar"

    static func attributes(for toolbar: NSToolbar) -> [(String, RuntimeAttributeValue)] {
        let visible = toolbar.isVisible
        let items = toolbar.items
        return [
            ("identifier", .string(toolbar.identifier)),
            ("visible", .boolean(visible)),
            ("itemCount", .integer(Int64(items.count))),
            ("items", .array(items.enumerated().map { index, item in
                .object([
                    "index": .integer(Int64(index)),
                    "identifier": .string(item.itemIdentifier.rawValue),
                    "label": .string(item.label),
                    "enabled": .boolean(item.isEnabled),
                    // Native visibility distinguishes inline and overflow items without invoking validation or actions.
                    "visible": .boolean(visible && item.isVisible)
                ])
            }))
        ]
    }
}
#endif
