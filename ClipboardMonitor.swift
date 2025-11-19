//
//  ClipboardMonitor.swift
//  ClaudePromptRefiner
//

import AppKit

class ClipboardMonitor {
    private var timer: Timer?
    private var lastChangeCount: Int
    private var onClipboardChange: (String) -> Void

    init(onClipboardChange: @escaping (String) -> Void) {
        self.onClipboardChange = onClipboardChange
        self.lastChangeCount = NSPasteboard.general.changeCount

        // Start monitoring
        startMonitoring()
    }

    func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkClipboard()
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    private func checkClipboard() {
        let currentChangeCount = NSPasteboard.general.changeCount

        if currentChangeCount != lastChangeCount {
            lastChangeCount = currentChangeCount

            if let clipboardContent = NSPasteboard.general.string(forType: .string) {
                onClipboardChange(clipboardContent)
            }
        }
    }

    deinit {
        stopMonitoring()
    }
}
