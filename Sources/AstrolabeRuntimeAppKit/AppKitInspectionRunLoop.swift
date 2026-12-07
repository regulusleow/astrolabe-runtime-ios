//
//  AppKitInspectionRunLoop.swift
//  astrolabe-runtime-ios
//
//  Created by 轩辕十四 on 2026/12/07.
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
            // AppKit 在跟踪菜单时暂停普通主队列任务，但仍执行当前模式下的 RunLoop 工作。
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
