//
//  AppKitTextPrivacy.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/10.
//

#if os(macOS)
import AppKit

@MainActor
enum AppKitTextPrivacy {
    static func permitsTextRead(from view: NSView) -> Bool {
        // Shared editors and internal input subviews may also hold a value being edited.
        var ancestor: NSView? = view
        while let current = ancestor {
            if let field = current as? NSTextField,
               field.isEditable || field is NSSecureTextField || field.cell is NSSecureTextFieldCell {
                return false
            }
            if let textView = current as? NSTextView, textView.isEditable || textView.isFieldEditor {
                return false
            }
            ancestor = current.superview
        }
        return true
    }
}
#endif
