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
        
        // Check and request Accessibility permissions - PROMPT if not granted
        let hasAccessibility = checkAccessibilityPermissions()
        if !hasAccessibility {
            promptForAccessibilityPermissions()
        }
        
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

        let statusItem = NSMenuItem(title: isWaitingForResponse ? "⏳ Waiting for Claude..." : "✅ Ready", action: nil, keyEquivalent: "")
        statusItem.tag = 100
        menu.addItem(statusItem)

        menu.addItem(NSMenuItem.separator())
        
        // Add permissions status item
        let hasAccessibility = AXIsProcessTrusted()
        let permissionStatus = hasAccessibility ? "✅ Permissions: Granted" : "⚠️ Permissions: Required"
        let permissionItem = NSMenuItem(title: permissionStatus, action: hasAccessibility ? nil : #selector(openAccessibilityPreferences), keyEquivalent: "")
        menu.addItem(permissionItem)
        
        // Add restart option if permissions are not granted
        if !hasAccessibility {
            let restartItem = NSMenuItem(title: "🔄 Restart App", action: #selector(restartAppMenuItem), keyEquivalent: "r")
            menu.addItem(restartItem)
        }
        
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

        // Check accessibility permissions - BLOCK if not granted
        let hasPermission = checkAccessibilityPermissions()
        if !hasPermission {
            print("❌ Accessibility permissions required!")
            showNotification(title: "Permission Required", body: "Please grant Accessibility permissions in System Settings")
            
            // Show alert and open settings
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "Accessibility Permission Required"
                alert.informativeText = "Claude Prompt Refiner needs Accessibility permissions to capture selected text and simulate keyboard shortcuts.\n\nAfter granting permissions in System Settings, you MUST restart the app."
                alert.alertStyle = .warning
                alert.addButton(withTitle: "Open Settings")
                alert.addButton(withTitle: "Cancel")
                
                if alert.runModal() == .alertFirstButtonReturn {
                    self.openAccessibilityPreferences()
                    
                    // Start monitoring for permission changes
                    self.startPermissionMonitoring()
                }
            }
            return
        }

        // Get the currently active app (before we activate our app)
        targetApp = NSWorkspace.shared.frontmostApplication

        // Get selected text asynchronously
        getSelectedText { [weak self] selectedText in
            guard let self = self else { return }
            
            guard let selectedText = selectedText else {
                self.showNotification(title: "No Text Selected", body: "Please select some text first")
                return
            }

            print("📝 Selected text: \(selectedText.prefix(50))...")

            // Store original pasteboard content
            self.originalPasteboardContent = NSPasteboard.general.string(forType: .string)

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
            self.openClaude(withMessage: promptRequest)

            // Start waiting for response
            self.isWaitingForResponse = true
            self.updateMenuStatus()

            self.showNotification(title: "Sent to Claude", body: "Waiting for response...")

            print("⏳ Waiting for Claude's response...")

            // Start automatic response extraction
            self.responseExtractor = ClaudeResponseExtractor(
                onResponseExtracted: { [weak self] extractedResponse in
                    self?.handleExtractedResponse(extractedResponse)
                },
                onTimeout: { [weak self] in
                    self?.handleTimeout()
                }
            )

            // Wait a bit for Claude to load, then start monitoring
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                self.responseExtractor?.startMonitoring()
            }
        }
    }

    func getSelectedText(completion: @escaping (String?) -> Void) {
        print("📋 Attempting to capture selected text via AppleScript...")

        // Try AppleScript approach first (more reliable, no permission issues)
        // Added 'launch' to ensure System Events is running to avoid FSFindFolder errors
        let script = """
        tell application "System Events"
            if not (exists process "System Events") then launch
            keystroke "c" using command down
        end tell

        delay 0.2

        return the clipboard
        """

        var error: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            let output = appleScript.executeAndReturnError(&error)

            if error == nil, let result = output.stringValue, !result.isEmpty {
                print("✅ Captured text via AppleScript: \(result.prefix(50))...")
                completion(result)
                return
            } else if let err = error {
                print("⚠️ AppleScript error: \(err)")
            }
        }

        print("⚠️  AppleScript method failed, trying CGEvent fallback...")

        // Fallback to CGEvent method
        let savedClipboard = NSPasteboard.general.string(forType: .string)
        let savedChangeCount = NSPasteboard.general.changeCount

        let source = CGEventSource(stateID: .hidSystemState)
        print("📋 Simulating ⌘C keystroke...")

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

        // Wait for clipboard to update (increased from 0.1 to 0.3 seconds)
        // Try multiple times with exponential backoff
        var attempts = 0
        let maxAttempts = 5
        
        func checkClipboard() {
            attempts += 1
            print("📋 Attempt \(attempts)/\(maxAttempts)...")

            let currentChangeCount = NSPasteboard.general.changeCount
            let selectedText = NSPasteboard.general.string(forType: .string)
            print("📋   Change count: \(currentChangeCount) (was: \(savedChangeCount))")
            print("📋   Clipboard content: \(selectedText?.prefix(30) ?? "nil")")

            // Check if clipboard actually changed
            if currentChangeCount > savedChangeCount,
               let text = selectedText,
               !text.isEmpty,
               text != savedClipboard {
                // Success! We got new text
                print("✅ Successfully copied selected text after \(attempts) attempt(s)")
                print("✅ Captured: \(text.prefix(100))")
                completion(text)
                return
            }

            print("📋   No change detected yet...")
            
            // If we haven't exceeded max attempts, try again
            if attempts < maxAttempts {
                let delay = 0.05 * Double(attempts) // 50ms, 100ms, 150ms, etc.
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    checkClipboard()
                }
            } else {
                // Failed to get selected text
                print("❌ Failed to copy selected text after \(maxAttempts) attempts")
                
                // Restore original clipboard
                if let saved = savedClipboard {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(saved, forType: .string)
                }
                
                completion(nil)
            }
        }
        
        // Start checking after initial delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            checkClipboard()
        }
    }

    func openClaude(withMessage message: String) {
        // Try Claude Desktop first
        if let claudeApp = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claude") {
            print("🖥️  Opening Claude Desktop...")
            NSWorkspace.shared.open(claudeApp)

            // Wait a bit then paste
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.pasteText()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.pressEnter()
                }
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.pressEnter()
                }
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

    func pressEnter() {
        let source = CGEventSource(stateID: .hidSystemState)
        let enterDown = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: true)
        let enterUp = CGEvent(keyboardEventSource: source, virtualKey: 0x24, keyDown: false)

        enterDown?.post(tap: .cghidEventTap)
        enterUp?.post(tap: .cghidEventTap)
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
    
    func handleTimeout() {
        print("⚠️ Response extraction timed out")
        
        isWaitingForResponse = false
        updateMenuStatus()
        
        responseExtractor = nil
        
        showNotification(title: "⏱️ Timeout", body: "Claude didn't respond in time. Please check the browser.")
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
    
    @discardableResult
    func checkAccessibilityPermissions() -> Bool {
        // Check without prompting - just get the actual status
        let accessEnabled = AXIsProcessTrusted()

        if accessEnabled {
            print("✅ Accessibility permissions granted")
        } else {
            print("❌ Accessibility permissions NOT granted")
        }

        return accessEnabled
    }
    
    func promptForAccessibilityPermissions() {
        // Prompt user with options to check and potentially request permissions
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)
        
        if !accessEnabled {
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = "Accessibility Permission Required"
                alert.informativeText = "Claude Prompt Refiner needs Accessibility permissions to:\n• Capture selected text\n• Simulate keyboard shortcuts\n• Paste refined prompts\n\nAfter granting permissions, you MUST restart the app for changes to take effect."
                alert.alertStyle = .informational
                alert.addButton(withTitle: "Open System Settings")
                alert.addButton(withTitle: "I'll Do It Later")
                
                if alert.runModal() == .alertFirstButtonReturn {
                    self.openAccessibilityPreferences()
                    
                    // Start monitoring for permission changes
                    self.startPermissionMonitoring()
                }
            }
        }
    }
    
    func startPermissionMonitoring() {
        // Check every 2 seconds if permissions were granted
        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] timer in
            guard let self = self else {
                timer.invalidate()
                return
            }
            
            // Check if permissions are now granted
            if AXIsProcessTrusted() {
                timer.invalidate()
                
                // Permissions granted! Prompt to restart
                DispatchQueue.main.async {
                    self.promptForRestart()
                }
            }
        }
    }
    
    func promptForRestart() {
        let alert = NSAlert()
        alert.messageText = "Permissions Granted!"
        alert.informativeText = "Accessibility permissions have been granted. The app must be restarted for changes to take effect.\n\nWould you like to restart now?"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Restart Now")
        alert.addButton(withTitle: "Restart Later")
        
        if alert.runModal() == .alertFirstButtonReturn {
            restartApp()
        }
    }
    
    func restartApp() {
        // Get the path to the app bundle
        guard let bundlePath = Bundle.main.bundlePath as String? else {
            print("❌ Could not get bundle path")
            return
        }
        
        // Use NSTask/Process to relaunch
        let task = Process()
        task.launchPath = "/usr/bin/open"
        task.arguments = [bundlePath]
        
        // Launch and quit current instance
        do {
            try task.run()
            
            // Small delay to ensure the new instance starts
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                NSApplication.shared.terminate(self)
            }
        } catch {
            print("❌ Failed to restart: \(error.localizedDescription)")
        }
    }
    
    @objc func openAccessibilityPreferences() {
        // Try modern macOS 13+ URL first
        if let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
            print("🔓 Opening Accessibility settings...")
            return
        }
        
        // Fallback to older macOS URL
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
            print("🔓 Opening Accessibility settings...")
            return
        }
        
        // Last resort - just open Security & Privacy
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/PreferencePanes/Security.prefPane"))
        print("🔓 Opening Security & Privacy settings...")
    }

    @objc func openSettings() {
        // Show a simple alert for now (you can create a proper settings window later)
        let alert = NSAlert()
        alert.messageText = "Settings"
        alert.informativeText = "Settings window coming soon!\n\nCurrent features:\n• Hotkey: ⌘⇧P\n• Automatic response detection\n• Clipboard management"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
    
    @objc func restartAppMenuItem() {
        let alert = NSAlert()
        alert.messageText = "Restart App"
        alert.informativeText = "Are you sure you want to restart Claude Prompt Refiner?\n\nThis is useful after granting Accessibility permissions."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Restart")
        alert.addButton(withTitle: "Cancel")
        
        if alert.runModal() == .alertFirstButtonReturn {
            restartApp()
        }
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
