//
//  AppKitContainerDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitContainerDetail {
    case table(NSTableView)
    case outline(NSOutlineView)
    case collection(NSCollectionView)
    case splitView(NSSplitView)
    case tabView(NSTabView)
    case scroll(NSScrollView, document: NSView)
    case scrollViewport(NSScrollView, document: NSView)

    static func matching(_ object: AnyObject) -> [Self] {
        switch object {
        case let outline as NSOutlineView:
            return [.table(outline), .outline(outline)]
        case let table as NSTableView:
            return [.table(table)]
        case let collection as NSCollectionView:
            return [.collection(collection)]
        case let splitView as NSSplitView:
            return [.splitView(splitView)]
        case let tabView as NSTabView:
            return [.tabView(tabView)]
        case let scroll as NSScrollView:
            guard let document = scroll.documentView else { return [] }
            return [.scroll(scroll, document: document), .scrollViewport(scroll, document: document)]
        default:
            return []
        }
    }

    var category: String {
        switch self {
        case .table: return "macos.table"
        case .outline: return "macos.outline"
        case .collection: return "macos.collection"
        case .splitView: return "macos.splitView"
        case .tabView: return "macos.tabView"
        case .scroll: return "common.scroll"
        case .scrollViewport: return "macos.scroll"
        }
    }

    var attributes: [(String, RuntimeAttributeValue)] {
        switch self {
        case let .table(table):
            return Self.tableAttributes(table)
        case let .outline(outline):
            return [("visibleRows", Self.outlineRows(outline))]
        case let .collection(collection):
            return Self.collectionAttributes(collection)
        case let .splitView(splitView):
            return Self.splitViewAttributes(splitView)
        case let .tabView(tabView):
            return Self.tabViewAttributes(tabView)
        case let .scroll(scroll, document):
            let viewport = scroll.documentVisibleRect
            let size = document.bounds.size
            return [
                ("contentSize", .size(RuntimeMeasuredSize(width: size.width, height: size.height, unit: .logical))),
                ("contentOffset", Self.scrollOffset(viewport, in: document))
            ]
        case let .scrollViewport(scroll, document):
            return [("visibleRect", Self.visibleRect(scroll.documentVisibleRect, in: document))]
        }
    }

    private static func splitViewAttributes(_ splitView: NSSplitView) -> [(String, RuntimeAttributeValue)] {
        let panes = splitView.arrangedSubviews
        return [
            ("dividerOrientation", .string(splitView.isVertical ? "vertical" : "horizontal")),
            ("paneCount", .integer(Int64(panes.count))),
            ("panes", .array(panes.enumerated().map { index, pane in
                let frameSize = pane.frame.size
                let size: RuntimeJSONValue = frameSize.width.isFinite && frameSize.height.isFinite
                    ? .object([
                        "width": .number(frameSize.width),
                        "height": .number(frameSize.height),
                        "unit": .string(RuntimeMeasurementUnit.logical.rawValue)
                    ])
                    : .null
                return .object([
                    "index": .integer(Int64(index)),
                    "size": size,
                    "collapsed": .boolean(splitView.isSubviewCollapsed(pane))
                ])
            }))
        ]
    }

    private static func tabViewAttributes(_ tabView: NSTabView) -> [(String, RuntimeAttributeValue)] {
        let tabs = tabView.tabViewItems
        let selectedItem = tabView.selectedTabViewItem
        let selectedIndex = tabs.firstIndex { $0 === selectedItem }
        let permitsText = AppKitTextPrivacy.permitsTextRead(from: tabView)
        return [
            ("tabCount", .integer(Int64(tabs.count))),
            ("selectedIndex", selectedIndex.map { .integer(Int64($0)) } ?? .null),
            ("tabs", .array(tabs.enumerated().map { index, item in
                .object([
                    "index": .integer(Int64(index)),
                    "label": permitsText ? .string(item.label) : .null,
                    "selected": .boolean(index == selectedIndex)
                ])
            }))
        ]
    }

    private static func tableAttributes(_ table: NSTableView) -> [(String, RuntimeAttributeValue)] {
        let visibleRows = visibleRows(in: table)
        let visibleRowRange: RuntimeAttributeValue
        if let first = visibleRows.first, let last = visibleRows.last {
            visibleRowRange = .object(["location": .integer(Int64(first)), "length": .integer(Int64(last - first + 1))])
        } else {
            visibleRowRange = .null
        }
        return [
            ("rowCount", .integer(Int64(table.numberOfRows))),
            ("columnCount", .integer(Int64(table.numberOfColumns))),
            ("selectedRowIndexes", indexes(table.selectedRowIndexes)),
            ("selectedColumnIndexes", indexes(table.selectedColumnIndexes)),
            ("visibleRowRange", visibleRowRange),
            ("visibleRowIndexes", indexes(visibleRows)),
            ("visibleColumnIndexes", indexes(table.columnIndexes(in: table.visibleRect)))
        ]
    }

    private static func visibleRows(in table: NSTableView) -> IndexSet {
        let viewport = table.visibleRect
        let range = table.rows(in: viewport)
        guard range.length > 0, let indexes = Range(range) else { return [] }
        let candidates = IndexSet(integersIn: indexes).subtracting(table.hiddenRowIndexes)
        return IndexSet(candidates.filter { !table.rect(ofRow: $0).intersection(viewport).isEmpty })
    }

    private static func indexes(_ values: IndexSet) -> RuntimeAttributeValue {
        .array(values.map { .integer(Int64($0)) })
    }

    private static func outlineRows(_ outline: NSOutlineView) -> RuntimeAttributeValue {
        .array(visibleRows(in: outline).compactMap { row -> RuntimeJSONValue? in
            guard let item = outline.item(atRow: row) else { return nil }
            let parentRow = outline.parent(forItem: item).map { outline.row(forItem: $0) } ?? -1
            return .object([
                "row": .integer(Int64(row)),
                "level": .integer(Int64(outline.level(forRow: row))),
                "parentRow": parentRow >= 0 ? .integer(Int64(parentRow)) : .null,
                "expandable": .boolean(outline.isExpandable(item)),
                "expanded": .boolean(outline.isItemExpanded(item))
            ])
        })
    }

    private static func collectionAttributes(_ collection: NSCollectionView) -> [(String, RuntimeAttributeValue)] {
        let sectionCount = collection.numberOfSections
        let viewport = collection.visibleRect
        // AppKit may retain managed views that just scrolled out of the viewport.
        let visible = collection.indexPathsForVisibleItems().filter { indexPath in
            guard let view = collection.item(at: indexPath)?.view,
                  view.isDescendant(of: collection), !view.isHiddenOrHasHiddenAncestor else { return false }
            let itemFrame = collection.convert(view.bounds, from: view)
            return !itemFrame.intersection(viewport).isEmpty
        }
        return [
            ("sectionCount", .integer(Int64(sectionCount))),
            ("itemCountsBySection", .array((0..<sectionCount).map {
                .integer(Int64(collection.numberOfItems(inSection: $0)))
            })),
            ("selectedIndexPaths", indexPaths(collection.selectionIndexPaths)),
            ("visibleIndexPaths", indexPaths(visible))
        ]
    }

    private static func indexPaths(_ paths: Set<IndexPath>) -> RuntimeAttributeValue {
        .array(paths.sorted().map {
            .object(["section": .integer(Int64($0.section)), "item": .integer(Int64($0.item))])
        })
    }

    private static func scrollOffset(_ viewport: NSRect, in document: NSView) -> RuntimeAttributeValue {
        guard !viewport.isNull else { return .null }
        let origin = topLeftOrigin(of: viewport, in: document)
        return .point(RuntimeCoordinatePoint(x: origin.x, y: origin.y, coordinateSpace: .local, unit: .logical))
    }

    private static func visibleRect(_ viewport: NSRect, in document: NSView) -> RuntimeAttributeValue {
        let visible = viewport.intersection(document.bounds)
        guard !visible.isEmpty else { return .null }
        let origin = topLeftOrigin(of: visible, in: document)
        return .rect(RuntimeCoordinateRect(
            x: origin.x, y: origin.y, width: visible.width, height: visible.height,
            coordinateSpace: .local, unit: .logical
        ))
    }

    private static func topLeftOrigin(of rect: NSRect, in document: NSView) -> NSPoint {
        let bounds = document.bounds
        let y = document.isFlipped ? rect.minY - bounds.minY : bounds.maxY - rect.maxY
        return NSPoint(x: rect.minX - bounds.minX, y: y)
    }
}
#endif
