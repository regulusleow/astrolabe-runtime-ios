//
//  AppKitInspectionRunLoop.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit
import CoreFoundation

enum AppKitInspectionRunLoop {
    static func read<Value: Sendable>(
        _ operation: @escaping @MainActor @Sendable () throws -> Value
    ) async throws -> Value {
        try Task.checkCancellation()
        let value: Value = try await withCheckedThrowingContinuation { continuation in
            let loop = CFRunLoopGetMain()
            // AppKit pauses normal main queue work during menu tracking while the current run loop mode continues to run.
            let modes = [RunLoop.Mode.default.rawValue, RunLoop.Mode.eventTracking.rawValue,
                         RunLoop.Mode.modalPanel.rawValue] as CFArray
            CFRunLoopPerformBlock(loop, modes) {
                MainActor.assumeIsolated {
                    continuation.resume(with: Result(catching: operation))
                }
            }
            CFRunLoopWakeUp(loop)
        }
        try Task.checkCancellation()
        return value
    }
}
#endif
