//
//  AppKitMenuTracker.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
final class AppKitMenuTracker {
    private static let maximumDepth = 16
    private static let maximumItemCount = 1_000

    private weak var activeMenu: NSMenu?
    private var observations: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default
        observations = [
            center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { [weak self] note in
                guard Thread.isMainThread, let menu = note.object as? NSMenu else { return }
                MainActor.assumeIsolated { self?.activeMenu = menu }
            },
            center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: nil) { [weak self] note in
                guard Thread.isMainThread, let menu = note.object as? NSMenu else { return }
                MainActor.assumeIsolated {
                    if self?.activeMenu === menu {
                        self?.activeMenu = nil
                    }
                }
            }
        ]
    }

    deinit {
        for observation in observations {
            NotificationCenter.default.removeObserver(observation)
        }
    }

    func snapshot(windowId: (NSWindow) -> String?) throws -> RuntimeExtensionMap? {
        guard let trackingRoot = activeMenu else { return nil }
        let isMainMenu = trackingRoot === NSApp.mainMenu
        // Tracking notifications only identify the menu bar root. Users can switch top-level menus during the same tracking session.
        let highlightedItem = isMainMenu ? trackingRoot.highlightedItem : nil
        guard let menu = isMainMenu ? highlightedItem?.submenu : trackingRoot else { return nil }

        var remaining = Self.maximumItemCount
        var truncated = false
        var value: [String: RuntimeJSONValue] = [
            "kind": .string(isMainMenu ? "mainMenu" : "popup"),
            "title": .string(highlightedItem?.title ?? menu.title),
            "items": .array(items(in: menu, depth: 0, remaining: &remaining, truncated: &truncated)),
            "truncated": .boolean(truncated)
        ]
        if !isMainMenu {
            let parent = menu.accessibilityParent()
            let owner = (parent as? NSWindow) ?? (parent as? NSView)?.window ?? (parent as? NSCell)?.controlView?.window
            if let owner, let ownerId = windowId(owner) {
                value["ownerWindowId"] = .string(ownerId)
            }
        }
        return try RuntimeExtensionMap(values: ["macos.menu.active": .object(value)])
    }

    private func items(in menu: NSMenu, depth: Int, remaining: inout Int, truncated: inout Bool) -> [RuntimeJSONValue] {
        guard depth < Self.maximumDepth else {
            truncated = true
            return []
        }
        var items: [RuntimeJSONValue] = []
        for item in menu.items where !item.isHidden && !item.isSeparatorItem {
            guard remaining > 0 else {
                truncated = true
                break
            }
            remaining -= 1
            var value: [String: RuntimeJSONValue] = [
                "title": .string(item.title),
                "enabled": .boolean(item.isEnabled),
                "state": AppKitSelectionState(item.state).map { .string($0.rawValue) } ?? .null
            ]
            if let submenu = item.submenu {
                value["submenu"] = .array(self.items(in: submenu, depth: depth + 1, remaining: &remaining,
                                                     truncated: &truncated))
            }
            items.append(.object(value))
        }
        return items
    }
}
#endif
