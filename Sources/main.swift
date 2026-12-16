import AppKit
import SwiftUI
import IOKit.pwr_mgt
import ServiceManagement

final class AwakeEngine {
    private var assertions: [IOPMAssertionID] = []
    private var activity: IOPMAssertionID = 0
    var activeCount: Int { assertions.count }

    func start(sleep: Bool, session: Bool) throws {
        stop()
        do {
            if sleep { try acquire(kIOPMAssertionTypePreventUserIdleSystemSleep) }
            if session {
                try acquire(kIOPMAssertionTypePreventUserIdleDisplaySleep)
                try pulse()
            }
        } catch { stop(); throw error }
    }
    private func acquire(_ type: String) throws {
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Stay Awake — active session" as CFString, &id)
        guard result == kIOReturnSuccess else { throw NSError(domain: "Power assertion", code: Int(result)) }
        guard IOPMAssertionCopyProperties(id)?.takeRetainedValue() != nil else {
            IOPMAssertionRelease(id)
            throw NSError(domain: "Power assertion verification", code: 1)
        }
        assertions.append(id)
    }
    func pulse() throws {
        let result = IOPMAssertionDeclareUserActivity("Stay Awake — keep session active" as CFString, kIOPMUserActiveLocal, &activity)
        guard result == kIOReturnSuccess else { throw NSError(domain: "User activity", code: Int(result)) }
    }
    func stop() {
        for id in assertions { IOPMAssertionRelease(id) }
        assertions.removeAll()
        if activity != 0 { IOPMAssertionRelease(activity); activity = 0 }
    }
    deinit { stop() }
}

// Executable checks run without opening a window or modifying the user's preferences.
if CommandLine.arguments.contains("--self-test") {
    do {
        let engine = AwakeEngine()
        for mode in [(true, false), (false, true), (true, true)] {
            try engine.start(sleep: mode.0, session: mode.1)
            precondition(engine.activeCount == (mode.0 && mode.1 ? 2 : 1))
            engine.stop(); precondition(engine.activeCount == 0)
        }
        print("PASS: all three modes acquire and release native power assertions")
        print("VERSION: \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "source")")
        exit(0)
    } catch { fputs("Self-test failed: \(error)\n", stderr); exit(1) }
}
if let index = CommandLine.arguments.firstIndex(of: "--preferences-test"), CommandLine.arguments.count > index + 2 {
    let suite = CommandLine.arguments[index + 1]
    guard suite.hasPrefix("com.michaelbrandonfalk.stay-awake.test."), let defaults = UserDefaults(suiteName: suite) else { exit(2) }
    switch CommandLine.arguments[index + 2] {
    case "write":
        defaults.set(true, forKey: "resume"); defaults.set("both", forKey: "mode"); defaults.set(0, forKey: "minutes")
        defaults.synchronize()
    case "read":
        guard defaults.bool(forKey: "resume"), defaults.string(forKey: "mode") == "both", defaults.object(forKey: "minutes") != nil, defaults.integer(forKey: "minutes") == 0 else { exit(3) }
    case "clear": defaults.removePersistentDomain(forName: suite)
    default: exit(2)
    }
    print("PASS: preferences \(CommandLine.arguments[index + 2])"); exit(0)
}

final class AppModel: ObservableObject {
    @Published var active = false
    @Published var message = "Ready when you are."
    @Published var mode: String { didSet { defaults.set(mode, forKey: "mode"); if active { start() } } }
    @Published var minutes: Int { didSet { defaults.set(minutes, forKey: "minutes"); if active { start() } } }
    @Published var resume: Bool { didSet { defaults.set(resume, forKey: "resume") } }
    @Published var login = false
    @Published var loginNeedsApproval = false
    @Published var end: Date?
    let defaults: UserDefaults
    let engine = AwakeEngine()
    var timer: Timer?
    var onChange: (() -> Void)?
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: "mode") ?? "sleep"
        mode = ["sleep", "session", "both"].contains(saved) ? saved : "sleep"
        let duration = defaults.integer(forKey: "minutes")
        minutes = [0, 30, 60, 120, 240].contains(duration) ? duration : 0
        resume = defaults.bool(forKey: "resume")
        refreshLogin()
    }
    func refreshLogin() {
        login = SMAppService.mainApp.status == .enabled
        loginNeedsApproval = SMAppService.mainApp.status == .requiresApproval
    }
    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            refreshLogin()
            message = loginNeedsApproval ? "Allow Stay Awake in System Settings → Login Items." : "Login preference updated."
        } catch { refreshLogin(); message = "Could not change login setting: \(error.localizedDescription)" }
    }
    func start() {
        stop()
        do {
            try engine.start(sleep: mode != "session", session: mode != "sleep")
            active = true
            end = minutes == 0 ? nil : Date().addingTimeInterval(Double(minutes) * 60)
            message = minutes == 0 ? "Keeping awake until you pause or quit." : "Keeping awake for \(minutes) minutes."
            timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }
        } catch { message = "Could not start: \(error.localizedDescription)" }
        onChange?()
    }
    func tick() {
        if let end, Date() >= end { stop(); message = "Your awake session has finished."; return }
        if mode != "sleep" {
            do { try engine.pulse() } catch { stop(); message = "Session stopped: \(error.localizedDescription)" }
        }
    }
    func stop() {
        timer?.invalidate(); timer = nil; engine.stop(); active = false; end = nil
        message = "Paused. Your Mac uses its normal sleep settings."
        onChange?()
    }
    func toggle() { active ? stop() : start() }
}

if CommandLine.arguments.contains("--model-test") {
    let suite = "com.michaelbrandonfalk.stay-awake.test." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    let model = AppModel(defaults: defaults)
    precondition(!model.resume && model.minutes == 0 && !model.active)
    model.start(); precondition(model.active && model.end == nil)
    model.mode = "both"; precondition(model.engine.activeCount == 2)
    model.minutes = 30; precondition(model.active && model.end != nil)
    model.end = Date().addingTimeInterval(-1); model.tick()
    precondition(!model.active && model.engine.activeCount == 0)
    model.resume = true; model.minutes = 0
    defaults.synchronize()
    let reopened = AppModel(defaults: defaults)
    precondition(reopened.resume && reopened.minutes == 0 && reopened.mode == "both")
    if reopened.resume { reopened.start() }
    precondition(reopened.active && reopened.end == nil)
    reopened.toggle(); precondition(!reopened.active && reopened.engine.activeCount == 0)
    defaults.removePersistentDomain(forName: suite)
    print("PASS: pause, mode changes, timer expiry, saved preferences, indefinite resume")
    exit(0)
}

struct ContentView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 66, height: 66)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Stay Awake").font(.system(size: 29, weight: .bold, design: .rounded))
                    Text("A little more time, on your terms.").foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack {
                Circle().fill(model.active ? Color.green : Color.secondary).frame(width: 9, height: 9)
                Text(model.active ? "Keeping your Mac awake" : "Taking a break").font(.headline)
                Spacer()
                Button(model.active ? "Pause" : "Keep awake") { model.toggle() }.buttonStyle(.borderedProminent).controlSize(.large)
            }.padding(18).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 14) {
                Picker("Keep awake", selection: $model.mode) {
                    Text("Computer").tag("sleep")
                    Text("Screen & session").tag("session")
                    Text("Both").tag("both")
                }.pickerStyle(.segmented)
                Text(model.mode == "sleep" ? "Prevent idle sleep while allowing your display to turn off." : "Keep the display on and periodically declare user activity. This also prevents idle sleep.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Picker("Duration", selection: $model.minutes) {
                    Text("Until I pause — no daily reset").tag(0)
                    Text("30 minutes").tag(30); Text("1 hour").tag(60)
                    Text("2 hours").tag(120); Text("4 hours").tag(240)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Launch at login", isOn: Binding(get: { model.login }, set: { model.setLogin($0) }))
                Toggle("Resume keeping awake when the app opens", isOn: $model.resume)
                Text("Enable both options and choose no daily reset to keep your routine automatic.").font(.caption).foregroundStyle(.secondary)
                if model.loginNeedsApproval {
                    Button("Allow in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            Text(model.message).font(.callout).foregroundStyle(model.active ? Color.green : Color.secondary).accessibilityIdentifier("sessionStatus")
            if let end = model.end { Text("Finishes \(end.formatted(date: .omitted, time: .shortened))").font(.caption) }
            Spacer(minLength: 0)
            Text("Closing this window keeps Stay Awake in the menu bar. Quit releases all sleep prevention. Manual lock, logout, lid closure, and managed security policies still apply. Idle logout prevention depends on your Mac’s settings.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") · Made for Mikey’s Sweet Suite").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.font(.caption)
            }
        }.padding(28).frame(width: 510, height: 590).background(Color(nsColor: .windowBackgroundColor)).onAppear { model.refreshLogin() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = AppModel()
    var window: NSWindow!
    var status: NSStatusItem!
    var toggleItem: NSMenuItem!
    func applicationDidFinishLaunching(_ notification: Notification) {
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.michaelbrandonfalk.stay-awake").filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        if let other = others.first { other.activate(); NSApp.terminate(nil); return }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 510, height: 590), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.title = "Stay Awake"; window.contentView = NSHostingView(rootView: ContentView(model: model)); window.center(); window.delegate = self
        window.isReleasedWhenClosed = false
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        status.button?.image = NSImage(systemSymbolName: "cup.and.saucer", accessibilityDescription: "Stay Awake")
        let menu = NSMenu()
        toggleItem = NSMenuItem(title: "Keep awake", action: #selector(toggle), keyEquivalent: "")
        toggleItem.target = self; menu.addItem(toggleItem)
        let showItem = NSMenuItem(title: "Open Stay Awake…", action: #selector(show), keyEquivalent: "")
        showItem.target = self; menu.addItem(showItem); menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Stay Awake", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")); status.menu = menu
        model.onChange = { [weak self] in
            guard let self else { return }
            self.toggleItem.title = self.model.active ? "Pause" : "Keep awake"
            self.status.button?.image = NSImage(systemSymbolName: self.model.active ? "cup.and.saucer.fill" : "cup.and.saucer", accessibilityDescription: self.model.active ? "Stay Awake is active" : "Stay Awake is paused")
        }
        if model.resume { model.start() }
        show()
        if let index = CommandLine.arguments.firstIndex(of: "--preview"), CommandLine.arguments.count > index + 1 {
            let path = CommandLine.arguments[index + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                guard let view = self.window.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(4) }
                view.cacheDisplay(in: view.bounds, to: bitmap)
                do { try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)); NSApp.terminate(nil) }
                catch { exit(5) }
            }
        }
    }
    @objc func toggle() { model.toggle() }
    @objc func show() { model.refreshLogin(); NSApp.activate(ignoringOtherApps: true); window.makeKeyAndOrderFront(nil) }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { show(); return true }
    func applicationWillTerminate(_ notification: Notification) { model.stop() }
}
let application = NSApplication.shared
application.setActivationPolicy(.regular)
let delegate = AppDelegate()
application.delegate = delegate
application.run()
