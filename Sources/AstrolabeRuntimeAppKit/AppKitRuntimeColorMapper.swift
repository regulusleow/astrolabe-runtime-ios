//
//  AppKitRuntimeColorMapper.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/10.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

enum AppKitRuntimeColorMapper {
    static func color(from color: NSColor?) -> RuntimeColor? {
        guard let color = color?.usingColorSpace(.sRGB) else { return nil }
        let components = [color.redComponent, color.greenComponent, color.blueComponent, color.alphaComponent]
        guard components.allSatisfy(\.isFinite) else { return nil }
        let rgba = components.map { min(max(Double($0), 0), 1) }
        return RuntimeColor(colorSpace: "srgb", red: rgba[0], green: rgba[1], blue: rgba[2], alpha: rgba[3])
    }

    static func color(from color: CGColor?) -> RuntimeColor? {
        guard let color else { return nil }
        return self.color(from: NSColor(cgColor: color))
    }
}
#endif
