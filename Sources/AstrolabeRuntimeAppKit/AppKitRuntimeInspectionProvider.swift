//
//  AppKitRuntimeInspectionProvider.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/11/20.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol
import AstrolabeRuntimeCore

@MainActor
final class AppKitRuntimeInspectionProvider:
    RuntimeAppInfoProviding,
    RuntimeHierarchyProviding,
    RuntimeNodeDetailProviding
{
    private let targetID: RuntimeOpaqueIdentifier
    private let registry = RuntimeNodeRegistry()
    private let menuTracker = AppKitMenuTracker()

    init(targetID: RuntimeOpaqueIdentifier) {
        self.targetID = targetID
    }

    nonisolated func appInfo(runtime: RuntimeDescriptor) async throws -> RuntimeApplicationInfoPayload {
        try await AppKitInspectionRunLoop.read { try self.readAppInfo(runtime: runtime) }
    }

    nonisolated func hierarchySnapshot() async throws -> RuntimeHierarchySnapshotPayload {
        try await AppKitInspectionRunLoop.read { try self.readHierarchy() }
    }

    nonisolated func nodeDetail(for nodeID: RuntimeOpaqueIdentifier) async throws -> RuntimeNodeDetailPayload {
        try await AppKitInspectionRunLoop.read { try self.readNodeDetail(for: nodeID) }
    }

    private func readAppInfo(runtime: RuntimeDescriptor) throws -> RuntimeApplicationInfoPayload {
        guard let bundleID = Bundle.main.bundleIdentifier, let screen = NSScreen.screens.first else {
            throw unavailableTarget()
        }
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return RuntimeApplicationInfoPayload(
            application: RuntimeApplication(
                identifier: bundleID,
                displayName: bundleString("CFBundleDisplayName") ?? bundleString("CFBundleName") ?? bundleID,
                version: bundleString("CFBundleShortVersionString"),
                buildVersion: bundleString("CFBundleVersion")
            ),
            target: RuntimeTarget(
                identifier: runtime.instanceID,
                processIdentifier: String(ProcessInfo.processInfo.processIdentifier),
                kind: "application",
                primary: true
            ),
            environment: RuntimeEnvironment(
                platform: "macos",
                operatingSystemVersion: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
                deviceCategory: "desktop",
                deviceName: nil,
                deviceModel: nil,
                virtualDevice: false,
                locale: Locale.current.identifier,
                layoutDirection: NSApp.userInterfaceLayoutDirection == .rightToLeft ? .rightToLeft : .leftToRight,
                display: displayInfo(screen)
            ),
            extensions: nil
        )
    }

    private func readHierarchy() throws -> RuntimeHierarchySnapshotPayload {
        let screens = NSScreen.screens
        guard let primaryScreen = screens.first else { throw unavailableTarget() }
        let windows = AppKitWindowSurface.capture(on: screens)
        guard !windows.isEmpty else { throw unavailableTarget() }

        registry.pruneReleasedObjects()
        let viewport = windows.reduce(NSRect.null) { $0.union($1.window.frame) }
        let roots = try windows.enumerated().map { index, surface in
            let window = surface.window
            let id = registry.nodeID(for: window)
            let geometry = windowGeometry(window, primaryScreen: primaryScreen)
            let content: [RuntimeNode]
            if let view = window.contentView {
                content = [try collect(view, parentID: id, index: 0, primaryScreen: primaryScreen,
                                       displays: screens.map(\.frame), ancestorAlpha: window.alphaValue,
                                       ancestorHidden: false, ancestorClipInScreen: window.frame)]
            } else {
                content = []
            }
            let visibility = try makeVisibility(hidden: false, ancestorHidden: false, alpha: window.alphaValue,
                                                inheritedAlpha: 1, intersects: true, clipped: false)
            let facts = windowFacts(surface)
            var extensions = Dictionary(uniqueKeysWithValues: facts.map { ("macos.window.\($0.0)", RuntimeJSONValue.string($0.1)) })
            if window.windowNumber > 0 {
                extensions["macos.window.number"] = .integer(Int64(window.windowNumber))
            }
            var detailCategories = facts.isEmpty ? [] : ["macos.window"]
            if window.toolbar != nil {
                detailCategories.append(AppKitToolbarDetail.category)
            }
            return try makeNode(object: window, id: id, parentID: nil, index: index, role: "window",
                                geometry: geometry, visibility: visibility, clips: true,
                                text: window.title, interaction: interaction(for: window),
                                additionalDetailCategories: detailCategories,
                                extensions: extensions, children: content)
        }
        let menu = try menuTracker.snapshot { window in
            guard windows.contains(where: { $0.window === window }) else { return nil }
            return registry.nodeID(for: window).rawValue
        }
        return RuntimeHierarchySnapshotPayload(
            snapshotID: try RuntimeOpaqueIdentifier(rawValue: UUID().uuidString),
            capturedAtUnixTime: Date().timeIntervalSince1970,
            targetIdentifier: targetID,
            orientation: "desktop",
            display: displayInfo(primaryScreen),
            viewport: screenRect(viewport, primaryScreen: primaryScreen),
            roots: roots,
            extensions: menu
        )
    }

    private func readNodeDetail(for nodeID: RuntimeOpaqueIdentifier) throws -> RuntimeNodeDetailPayload {
        let screens = NSScreen.screens
        guard let screen = screens.first, let object = registry.object(for: nodeID) else {
            throw nodeNotFound()
        }
        let windows = AppKitWindowSurface.capture(on: screens)
        let geometry: RuntimeNodeGeometry
        let text: String?
        let facts: [(String, String)]
        let layout: AppKitLayoutDetail?
        let style: AppKitViewStyleDetail?
        let accessibilityAttributes: [(String, RuntimeAttributeValue)]?
        if let window = object as? NSWindow, let surface = windows.first(where: { $0.window === window }) {
            geometry = windowGeometry(window, primaryScreen: screen)
            text = window.title
            facts = windowFacts(surface)
            layout = nil
            style = nil
            accessibilityAttributes = nil
        } else if let view = object as? NSView, let window = view.window,
                  windows.contains(where: { $0.window === window }), let root = window.contentView,
                  view === root || view.isDescendant(of: root) {
            let permitsText = AppKitTextPrivacy.permitsTextRead(from: view)
            geometry = viewGeometry(view, window: window, primaryScreen: screen)
            text = textPreview(view, permitsText: permitsText)
            facts = []
            style = AppKitViewStyleDetail(view)
            accessibilityAttributes = AppKitAccessibilityDetail.attributes(for: view, permitsText: permitsText)
            layout = try AppKitLayoutDetail(for: view, within: root) { candidate in
                guard candidate === root || candidate.isDescendant(of: root) else { return nil }
                return registry.existingNodeID(for: candidate)
            }
        } else {
            throw nodeNotFound()
        }

        var layoutAttributes: [(String, RuntimeAttributeValue)] = [
            ("bounds", .rect(geometry.bounds)),
            ("frameInParent", geometry.frameInParent.map(RuntimeAttributeValue.rect) ?? .null),
            ("frameInScreen", .rect(geometry.frameInScreen))
        ]
        if let layout {
            layoutAttributes.append(("relations", .layoutRelations(layout.relations)))
        }
        var sections = [try section("common.layout", layoutAttributes)]
        if let layout {
            sections.append(try section(AppKitLayoutDetail.category, [("constraints", .array(layout.constraints))]))
        }
        if let style {
            sections.append(try section(AppKitViewStyleDetail.category, style.attributes))
        }
        if let accessibilityAttributes {
            sections.append(try section(AppKitAccessibilityDetail.category, accessibilityAttributes))
        }
        if let text, !text.isEmpty {
            let styles = try AppKitTextStyleDetail.attributes(for: object, text: text)
            sections.append(try section("common.text", [("content", .string(text))] + styles))
        }
        if let control = AppKitControlDetail(object) {
            sections.append(try section(AppKitControlDetail.category, control.attributes))
        }
        for container in AppKitContainerDetail.matching(object) {
            sections.append(try section(container.category, container.attributes))
        }
        if !facts.isEmpty {
            sections.append(try section("macos.window", facts.map { ($0.0, .string($0.1)) }))
        }
        if let window = object as? NSWindow, let toolbar = window.toolbar {
            sections.append(try section(AppKitToolbarDetail.category, AppKitToolbarDetail.attributes(for: toolbar)))
        }
        return RuntimeNodeDetailPayload(nodeID: nodeID, sections: sections)
    }

    private func collect(
        _ view: NSView,
        parentID: RuntimeOpaqueIdentifier,
        index: Int,
        primaryScreen: NSScreen,
        displays: [NSRect],
        ancestorAlpha: CGFloat,
        ancestorHidden: Bool,
        ancestorClipInScreen: NSRect
    ) throws -> RuntimeNode {
        guard let window = view.window else { throw unavailableTarget() }
        let id = registry.nodeID(for: view)
        let bounds = view.bounds
        let frameInScreen = window.convertToScreen(view.convert(bounds, to: nil))
        let frameInWindow = frameInScreen.intersection(window.frame)
        let intersectsViewport = displays.contains { $0.intersects(frameInWindow) }
        let visibleBounds = view.visibleRect
        // visibleRect can extend beyond bounds. Compare the node's bounds with its ancestor clipping region.
        let visibleFrame = window.convertToScreen(view.convert(visibleBounds, to: nil))
            .intersection(frameInScreen).intersection(ancestorClipInScreen)
        var clipped = visibleBounds.isEmpty || visibleFrame.isEmpty
        if intersectsViewport, !clipped {
            clipped = !displays.contains { $0.intersects(visibleFrame) }
        }
        let visibility = try makeVisibility(
            hidden: view.isHidden, ancestorHidden: ancestorHidden, alpha: view.alphaValue,
            inheritedAlpha: ancestorAlpha, intersects: intersectsViewport,
            clipped: clipped && !bounds.isEmpty && !view.isHidden && !ancestorHidden
        )
        let style = AppKitViewStyleDetail(view)
        let childClipInScreen = style.clipsContent ? ancestorClipInScreen.intersection(frameInScreen) : ancestorClipInScreen
        let children = try view.subviews.enumerated().map { childIndex, child in
            try collect(child, parentID: id, index: childIndex, primaryScreen: primaryScreen, displays: displays,
                        ancestorAlpha: visibility.effectiveOpacity, ancestorHidden: view.isHidden || ancestorHidden,
                        ancestorClipInScreen: childClipInScreen)
        }
        let control = AppKitControlDetail(view)
        let permitsText = AppKitTextPrivacy.permitsTextRead(from: view)
        var detailCategories = [
            AppKitLayoutDetail.category, AppKitViewStyleDetail.category, AppKitAccessibilityDetail.category
        ]
        detailCategories += AppKitContainerDetail.matching(view).map(\.category)
        if control != nil {
            detailCategories.append(AppKitControlDetail.category)
        }
        return try makeNode(
            object: view, id: id, parentID: parentID, index: index,
            role: control?.role ?? role(of: view, permitsText: permitsText),
            geometry: viewGeometry(view, window: window, primaryScreen: primaryScreen),
            visibility: visibility, clips: style.clipsContent, backgroundColor: style.backgroundColor,
            text: textPreview(view, permitsText: permitsText),
            accessibility: AppKitAccessibilityDetail.snapshot(of: view, permitsText: permitsText),
            interaction: interaction(for: view, selected: control?.selected),
            additionalDetailCategories: detailCategories, children: children
        )
    }

    private func makeNode(
        object: AnyObject,
        id: RuntimeOpaqueIdentifier,
        parentID: RuntimeOpaqueIdentifier?,
        index: Int,
        role: String,
        geometry: RuntimeNodeGeometry,
        visibility: RuntimeNodeVisibility,
        clips: Bool,
        backgroundColor: RuntimeColor? = nil,
        text: String?,
        accessibility: RuntimeAccessibility? = nil,
        interaction: RuntimeInteraction,
        additionalDetailCategories: [String] = [],
        extensions: [String: RuntimeJSONValue] = [:],
        children: [RuntimeNode]
    ) throws -> RuntimeNode {
        var categories = [try RuntimeNamespacedIdentifier(rawValue: "common.layout")]
        if let text, !text.isEmpty {
            categories.append(try RuntimeNamespacedIdentifier(rawValue: "common.text"))
        }
        categories += try additionalDetailCategories.map { try RuntimeNamespacedIdentifier(rawValue: $0) }
        var ancestors = [String]()
        var parentClass: AnyClass? = class_getSuperclass(type(of: object))
        while let current = parentClass {
            ancestors.append(NSStringFromClass(current))
            parentClass = class_getSuperclass(current)
        }
        return RuntimeNode(
            nodeID: id, parentID: parentID, siblingIndex: index, role: role,
            runtimeType: RuntimeType(name: NSStringFromClass(type(of: object)), ancestors: ancestors),
            geometry: geometry, visibility: visibility, clipsContent: clips, backgroundColor: backgroundColor,
            text: text, accessibility: accessibility, interaction: interaction, availableDetailCategories: categories,
            extensions: try RuntimeExtensionMap(values: extensions), children: children
        )
    }

    private func windowFacts(_ surface: AppKitWindowSurface) -> [(String, String)] {
        guard let owner = surface.owner else { return [] }
        var facts = [
            ("kind", surface.kind.rawValue),
            ("ownerWindowId", registry.nodeID(for: owner).rawValue)
        ]
        if let anchor = surface.anchor {
            facts.append(("anchorNodeId", registry.nodeID(for: anchor).rawValue))
        }
        return facts
    }

    private func textPreview(_ view: NSView, permitsText: Bool) -> String? {
        guard permitsText else { return nil }
        if let field = view as? NSTextField {
            return field.stringValue
        }
        if let textView = view as? NSTextView {
            return textView.string
        }
        return (view as? NSButton)?.title
    }

    private func role(of view: NSView, permitsText: Bool) -> String {
        switch view {
        case is NSButton: return "button"
        case is NSTextField, is NSTextView: return permitsText ? "text" : "input"
        case is NSScrollView: return "scroll"
        case is NSTableView, is NSCollectionView: return "list"
        case is NSStackView: return "stack"
        case is NSImageView: return "image"
        default: return "container"
        }
    }

    private func interaction(for object: AnyObject, selected: Bool? = nil) -> RuntimeInteraction {
        let view = object as? NSView
        let control = object as? NSControl
        let textView = view as? NSTextView
        let interactive = control.map { !($0 is NSTextField) || ($0 as? NSTextField)?.isEditable == true }
            ?? (textView?.isEditable == true || textView?.isSelectable == true)
        let focused = view?.window.map { window in
            guard NSApp.isActive, window.isKeyWindow, let responder = window.firstResponder else { return false }
            return responder === view || responder === (control as? NSTextField)?.currentEditor()
        }
        return RuntimeInteraction(interactive: interactive, enabled: control?.isEnabled, selected: selected,
                                  focused: focused)
    }

    private func makeVisibility(
        hidden: Bool,
        ancestorHidden: Bool,
        alpha: CGFloat,
        inheritedAlpha: CGFloat,
        intersects: Bool,
        clipped: Bool
    ) throws -> RuntimeNodeVisibility {
        let effective = alpha * inheritedAlpha
        return try RuntimeNodeVisibility(
            hidden: hidden, hiddenByAncestor: ancestorHidden, opacity: alpha, effectiveOpacity: effective,
            intersectsViewport: intersects, fullyClippedByAncestor: clipped,
            onscreen: !hidden && !ancestorHidden && effective > 0.01 && intersects && !clipped
        )
    }

    private func windowGeometry(_ window: NSWindow, primaryScreen: NSScreen) -> RuntimeNodeGeometry {
        RuntimeNodeGeometry(bounds: coordinateRect(NSRect(origin: .zero, size: window.frame.size), space: .local),
                            frameInParent: nil, frameInScreen: screenRect(window.frame, primaryScreen: primaryScreen))
    }

    private func viewGeometry(_ view: NSView, window: NSWindow, primaryScreen: NSScreen) -> RuntimeNodeGeometry {
        let frame = window.convertToScreen(view.convert(view.bounds, to: nil))
        let parentFrame: NSRect
        if view === window.contentView {
            parentFrame = NSRect(x: frame.minX - window.frame.minX, y: window.frame.maxY - frame.maxY,
                                 width: frame.width, height: frame.height)
        } else if let parent = view.superview, !parent.isFlipped {
            parentFrame = NSRect(x: view.frame.minX, y: parent.bounds.minY + parent.bounds.maxY - view.frame.maxY,
                                 width: view.frame.width, height: view.frame.height)
        } else {
            parentFrame = view.frame
        }
        return RuntimeNodeGeometry(bounds: coordinateRect(view.bounds, space: .local),
                                   frameInParent: coordinateRect(parentFrame, space: .parent),
                                   frameInScreen: screenRect(frame, primaryScreen: primaryScreen))
    }

    private func screenRect(_ rect: NSRect, primaryScreen: NSScreen) -> RuntimeCoordinateRect {
        // Keep cross-display logical coordinates relative to the top-left corner of the primary display.
        coordinateRect(NSRect(x: rect.minX - primaryScreen.frame.minX, y: primaryScreen.frame.maxY - rect.maxY,
                             width: rect.width, height: rect.height), space: .screen)
    }

    private func coordinateRect(_ rect: NSRect, space: RuntimeCoordinateSpace) -> RuntimeCoordinateRect {
        RuntimeCoordinateRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height,
                              coordinateSpace: space, unit: .logical)
    }

    private func displayInfo(_ screen: NSScreen) -> RuntimeDisplayInfo {
        let scale = screen.backingScaleFactor
        return RuntimeDisplayInfo(
            logicalSize: RuntimeMeasuredSize(width: screen.frame.width, height: screen.frame.height, unit: .logical),
            pixelSize: RuntimeMeasuredSize(width: screen.frame.width * scale, height: screen.frame.height * scale, unit: .pixel),
            logicalToPixelScale: RuntimeScale(x: scale, y: scale),
            maximumRefreshRate: screen.maximumFramesPerSecond > 0 ? Double(screen.maximumFramesPerSecond) : nil
        )
    }

    private func section(_ category: String, _ values: [(String, RuntimeAttributeValue)]) throws -> RuntimeAttributeSection {
        try RuntimeAttributeSection(
            category: RuntimeAttributeCategory(rawValue: category),
            attributes: values.map { name, value in
                RuntimeAttribute(identifier: try RuntimeAttributeIdentifier(rawValue: "\(category).\(name)"), value: value)
            }
        )
    }

    private func bundleString(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
        return value
    }

    private func unavailableTarget() -> RuntimeError {
        RuntimeError(code: .internalFailure, message: "No AppKit window or display is available for inspection.", recoverySuggestion: nil)
    }

    private func nodeNotFound() -> RuntimeError {
        RuntimeError(code: .nodeNotFound, message: "The AppKit node is no longer in an inspectable window.", recoverySuggestion: nil)
    }
}
#endif
