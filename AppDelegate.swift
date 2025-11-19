//
//  AppDelegate.swift
//  ClaudePromptRefiner
//

import Cocoa
import Carbon
import AppKit
import UserNotifications

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var hotKeyRef: EventHotKeyRef?
    var clipboardMonitor: ClipboardMonitor?
    var responseExtractor: ClaudeResponseExtractor?
    var originalPasteboardContent: String?
    var isWaitingForResponse = false
    var targetApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Request notification permissions
        requestNotificationPermissions()
        
        // Create menu bar item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "wand.and.stars", accessibilityDescription: "Claude Prompt Refiner")
        }

        setupMenu()
        registerHotKey()

        // Initialize clipboard monitor
        clipboardMonitor = ClipboardMonitor { [weak self] newContent in
            self?.handleClipboardChange(newContent)
        }

        print("✅ Claude Prompt Refiner started")
        print("📋 Press ⌘⇧P to refine a selected prompt")
    }

    func setupMenu() {
        let menu = NSMenu()

        menu.addItem(NSMenuItem(title: "Refine Prompt (⌘⇧P)", action: #selector(refinePrompt), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())

        let statusItem = NSMenuItem(title: isWaitingForResponse ? "⏳ Waiting for Claude..." : "Ready", action: nil, keyEquivalent: "")
        statusItem.tag = 100
        menu.addItem(statusItem)

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))

        self.statusItem.menu = menu
    }

    func registerHotKey() {
        // Register ⌘⇧P (Command+Shift+P)
        let hotKeyID = EventHotKeyID(signature: OSType(0x52454650), id: 1) // 'REFP'
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: OSType(kEventHotKeyPressed))

        InstallEventHandler(GetApplicationEventTarget(), { (nextHandler, theEvent, userData) -> OSStatus in
            let appDelegate = Unmanaged<AppDelegate>.fromOpaque(userData!).takeUnretainedValue()
            appDelegate.refinePrompt()
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), nil)

        RegisterEventHotKey(35, // P key code
                          UInt32(cmdKey | shiftKey),
                          hotKeyID,
                          GetApplicationEventTarget(),
                          0,
                          &hotKeyRef)

        print("✅ Hotkey registered: ⌘⇧P")
    }

    @objc func refinePrompt() {
        print("\n🔥 Hotkey triggered!")

        // Get the currently active app (before we activate our app)
        targetApp = NSWorkspace.shared.frontmostApplication

        // Get selected text
        guard let selectedText = getSelectedText() else {
            showNotification(title: "No Text Selected", body: "Please select some text first")
            return
        }

        print("📝 Selected text: \(selectedText.prefix(50))...")

        // Store original pasteboard content
        originalPasteboardContent = NSPasteboard.general.string(forType: .string)

        // Create the prompt refinement request
        let promptRequest = """
        You are an expert prompt engineer. Refine and improve the following prompt to make it clearer, more specific, and more effective. Return ONLY the refined prompt without any explanations or meta-commentary.

        Original prompt:
        \(selectedText)
        """

        // Copy to clipboard
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(promptRequest, forType: .string)

        // Open Claude
        openClaude(withMessage: promptRequest)

        // Start waiting for response
        isWaitingForResponse = true
        updateMenuStatus()

        showNotification(title: "Sent to Claude", body: "Waiting for response...")

        print("⏳ Waiting for Claude's response...")

        // Start automatic response extraction
        responseExtractor = ClaudeResponseExtractor { [weak self] extractedResponse in
            self?.handleExtractedResponse(extractedResponse)
        }

        // Wait a bit for Claude to load, then start monitoring
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            self.responseExtractor?.startMonitoring()
        }
    }

    func getSelectedText() -> String? {
        // Save current clipboard
        let savedClipboard = NSPasteboard.general.string(forType: .string)

        // Simulate Cmd+C to copy selected text
        let source = CGEventSource(stateID: .hidSystemState)

        let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: true) // Cmd
        let cDown = CGEvent(keyboardEventSource: source, virtualKey: 0x08, keyDown: true)   // C
        let cUp = CGEvent(keyboardEventSource: source, virtualKey: 0x08, keyDown: false)
        let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: false)

        cmdDown?.flags = .maskCommand
        cDown?.flags = .maskCommand
        cUp?.flags = .maskCommand

        cmdDown?.post(tap: .cghidEventTap)
        cDown?.post(tap: .cghidEventTap)
        cUp?.post(tap: .cghidEventTap)
        cmdUp?.post(tap: .cghidEventTap)

        // Wait a bit for clipboard to update
        Thread.sleep(forTimeInterval: 0.1)

        let selectedText = NSPasteboard.general.string(forType: .string)

        // Restore original clipboard if nothing was selected
        if selectedText == savedClipboard || selectedText?.isEmpty == true {
            return nil
        }

        return selectedText
    }

    func openClaude(withMessage message: String) {
        // Try Claude Desktop first
        if let claudeApp = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claude") {
            print("🖥️  Opening Claude Desktop...")
            NSWorkspace.shared.open(claudeApp)

            // Wait a bit then paste
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.pasteText()
            }
        } else {
            // Fallback to Claude web
            print("🌐 Opening Claude.ai in browser...")
            if let url = URL(string: "https://claude.ai/new") {
                NSWorkspace.shared.open(url)
            }

            // Wait longer for browser to open
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.pasteText()
            }
        }
    }

    func pasteText() {
        // Simulate Cmd+V to paste
        let source = CGEventSource(stateID: .hidSystemState)

        let cmdDown = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: true)
        let vDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true)
        let vUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false)
        let cmdUp = CGEvent(keyboardEventSource: source, virtualKey: 0x37, keyDown: false)

        cmdDown?.flags = .maskCommand
        vDown?.flags = .maskCommand
        vUp?.flags = .maskCommand

        cmdDown?.post(tap: .cghidEventTap)
        vDown?.post(tap: .cghidEventTap)
        vUp?.post(tap: .cghidEventTap)
        cmdUp?.post(tap: .cghidEventTap)
    }

    func handleExtractedResponse(_ response: String) {
        print("✅ Automatically extracted Claude's response!")
        print("📝 Response: \(response.prefix(100))...")

        // Stop waiting
        isWaitingForResponse = false
        updateMenuStatus()

        // Stop the extractor
        responseExtractor?.stopMonitoring()
        responseExtractor = nil

        // Copy to clipboard instead of auto-pasting
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(response, forType: .string)

        showNotification(title: "✅ Refined Prompt Ready", body: "Copied to clipboard! Paste with ⌘V")
        print("📋 Refined prompt copied to clipboard!")
    }

    func handleClipboardChange(_ newContent: String) {
        guard isWaitingForResponse else { return }

        // Check if this looks like Claude's response (not our original request)
        if newContent.contains("You are an expert prompt engineer") {
            print("⏭️  Skipping our own request")
            return
        }

        // Check if this is substantially different from original
        if let original = originalPasteboardContent, newContent == original {
            print("⏭️  Clipboard unchanged")
            return
        }

        print("✅ Detected Claude's response!")
        print("📝 Response: \(newContent.prefix(100))...")

        // Stop waiting
        isWaitingForResponse = false
        updateMenuStatus()

        // Stop the extractor if running
        responseExtractor?.stopMonitoring()
        responseExtractor = nil

        // Wait a bit, then go back to original app and paste
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.pasteBackToOriginalApp(newContent)
        }
    }

    func pasteBackToOriginalApp(_ text: String) {
        guard let targetApp = targetApp else {
            print("❌ No target app stored")
            return
        }

        print("🎯 Returning to original app: \(targetApp.localizedName ?? "Unknown")")

        // Activate original app
        targetApp.activate(options: .activateIgnoringOtherApps)

        // Wait a bit then paste
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            // Text is already in clipboard, just paste
            self.pasteText()

            self.showNotification(title: "✅ Prompt Refined", body: "The refined prompt has been pasted")
            print("✅ Done!")
        }
    }

    func updateMenuStatus() {
        if let menu = statusItem.menu,
           let statusItem = menu.item(withTag: 100) {
            statusItem.title = isWaitingForResponse ? "⏳ Waiting for Claude..." : "✅ Ready"
        }
    }

    func showNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Failed to show notification: \(error.localizedDescription)")
            }
        }
    }
    
    func requestNotificationPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, error in
            if granted {
                print("✅ Notification permissions granted")
            } else if let error = error {
                print("❌ Notification permission error: \(error.localizedDescription)")
            }
        }
    }

    @objc func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func quit() {
        NSApplication.shared.terminate(self)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
    }
}
