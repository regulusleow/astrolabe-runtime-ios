//
//  AppKitWindowSurface.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit

@MainActor
struct AppKitWindowSurface {
    enum Kind: String {
        case window
        case sheet
        case popover
    }

    /// Window captured as a standalone node tree.
    let window: NSWindow
    /// Surface type determined from native window properties.
    let kind: Kind
    /// Immediate owner reported by AppKit.
    let owner: NSWindow?
    /// Native anchor in the owner's content tree.
    let anchor: NSView?

    static func capture(on screens: [NSScreen]) -> [Self] {
        let candidates = NSApp.windows.compactMap { candidate(for: $0, on: screens) }
        let byWindow = Dictionary(uniqueKeysWithValues: candidates.map { (ObjectIdentifier($0.window), $0) })
        return candidates.filter { surface in
            var visited: Set<ObjectIdentifier> = [ObjectIdentifier(surface.window)]
            var nextOwner = surface.owner
            while let owner = nextOwner {
                let id = ObjectIdentifier(owner)
                guard visited.insert(id).inserted, let ownerSurface = byWindow[id] else { return false }
                nextOwner = ownerSurface.owner
            }
            return true
        }
    }

    private static func candidate(for window: NSWindow, on screens: [NSScreen]) -> Self? {
        guard window.isVisible, !window.isMiniaturized, window.alphaValue > 0,
              window.contentView != nil, screens.contains(where: { $0.frame.intersects(window.frame) }) else {
            return nil
        }
        if window.isSheet {
            guard let owner = window.sheetParent, owner.attachedSheet === window else { return nil }
            return Self(window: window, kind: .sheet, owner: owner, anchor: nil)
        }
        if window.accessibilityRole() == .popover {
            guard let owner = window.parent else { return nil }
            return Self(window: window, kind: .popover, owner: owner, anchor: popoverAnchor(window, in: owner))
        }
        guard window.level == .normal, window.canBecomeMain, window.parent == nil else { return nil }
        return Self(window: window, kind: .window, owner: nil, anchor: nil)
    }

    private static func popoverAnchor(_ window: NSWindow, in owner: NSWindow) -> NSView? {
        let parent = window.accessibilityParent()
        let view = (parent as? NSView) ?? (parent as? NSCell)?.controlView
        guard let view, let content = owner.contentView, view.window === owner,
              view === content || view.isDescendant(of: content) else { return nil }
        return view
    }
}
#endif
