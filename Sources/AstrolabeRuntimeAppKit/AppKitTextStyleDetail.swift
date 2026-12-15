//
//  AppKitTextStyleDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitTextStyleDetail {
    private struct Style: Equatable {
        /// Font name reported by AppKit.
        let fontName: String?
        /// Font family reported by AppKit.
        let fontFamilyName: String?
        /// Native font size in points.
        let fontSize: RuntimeMeasurement?
        /// Text color resolved for the control's current appearance.
        let color: RuntimeColor?
        /// Paragraph alignment.
        let alignment: String?
        /// Paragraph wrapping or truncation mode.
        let lineBreakMode: String?
    }

    static func attributes(for object: AnyObject, text: String) throws -> [(String, RuntimeAttributeValue)] {
        guard let control = object as? NSControl else { return [] }

        var ranges: [(range: NSRange, style: Style)] = []
        control.effectiveAppearance.performAsCurrentDrawingAppearance {
            let attributed: NSAttributedString
            switch control {
            case let label as NSTextField: attributed = label.attributedStringValue
            case let button as NSButton: attributed = button.attributedTitle
            default: return
            }
            guard attributed.string.utf16.elementsEqual(text.utf16) else { return }

            attributed.enumerateAttributes(in: NSRange(location: 0, length: attributed.length)) { attrs, range, _ in
                let font = attrs[.font] as? NSFont
                let paragraph = attrs[.paragraphStyle] as? NSParagraphStyle
                let style = Style(
                    fontName: font?.fontName,
                    fontFamilyName: font?.familyName,
                    fontSize: font.map { RuntimeMeasurement(value: $0.pointSize, unit: .scaledLogical) },
                    color: AppKitRuntimeColorMapper.color(from: attrs[.foregroundColor] as? NSColor),
                    alignment: paragraph.map { alignmentName($0.alignment) },
                    lineBreakMode: paragraph.map { lineBreakModeName($0.lineBreakMode) }
                )
                if let last = ranges.last, last.style == style {
                    ranges[ranges.count - 1].range.length += range.length
                } else {
                    ranges.append((range, style))
                }
            }
        }
        guard let first = ranges.first?.style else { return [] }

        func uniform<Value: Equatable>(_ field: KeyPath<Style, Value?>) -> Value? {
            guard let value = first[keyPath: field],
                  ranges.dropFirst().allSatisfy({ $0.style[keyPath: field] == value }) else { return nil }
            return value
        }

        let fields: [(String, RuntimeAttributeValue?)] = [
            ("fontName", uniform(\.fontName).map(RuntimeAttributeValue.string)),
            ("fontFamilyName", uniform(\.fontFamilyName).map(RuntimeAttributeValue.string)),
            ("fontSize", uniform(\.fontSize).map(RuntimeAttributeValue.measurement)),
            ("color", uniform(\.color).map(RuntimeAttributeValue.color)),
            ("alignment", uniform(\.alignment).map(RuntimeAttributeValue.string)),
            ("lineBreakMode", uniform(\.lineBreakMode).map(RuntimeAttributeValue.string))
        ]
        var attributes = fields.compactMap { name, value in value.map { (name, $0) } }
        if ranges.count > 1 {
            let content = text as NSString
            let runs = try ranges.map { range, style in
                var paragraph: [String: RuntimeJSONValue] = [:]
                paragraph["macos.paragraphStyle.alignment"] = style.alignment.map(RuntimeJSONValue.string)
                paragraph["macos.paragraphStyle.lineBreakMode"] = style.lineBreakMode.map(RuntimeJSONValue.string)
                return RuntimeTextRun(
                    range: RuntimeTextRange(location: Int64(range.location), length: Int64(range.length)),
                    text: content.substring(with: range),
                    fontName: style.fontName,
                    fontFamilyName: style.fontFamilyName,
                    fontSize: style.fontSize,
                    color: style.color,
                    extensions: try RuntimeExtensionMap(values: paragraph)
                )
            }
            attributes.append(("runs", .textRuns(runs)))
        }
        return attributes
    }

    private static func alignmentName(_ alignment: NSTextAlignment) -> String {
        switch alignment {
        case .left: return "left"
        case .center: return "center"
        case .right: return "right"
        case .justified: return "justified"
        case .natural: return "natural"
        @unknown default: return "unknown:\(alignment.rawValue)"
        }
    }

    private static func lineBreakModeName(_ mode: NSLineBreakMode) -> String {
        switch mode {
        case .byWordWrapping: return "wordWrapping"
        case .byCharWrapping: return "characterWrapping"
        case .byClipping: return "clipping"
        case .byTruncatingHead: return "truncatingHead"
        case .byTruncatingTail: return "truncatingTail"
        case .byTruncatingMiddle: return "truncatingMiddle"
        @unknown default: return "unknown:\(mode.rawValue)"
        }
    }
}
#endif
