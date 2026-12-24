import AppKit
import Carbon.HIToolbox
import ServiceManagement

/// The menu bar icon. As `cover` goes from 0 to 1 the moon slides over the sun, until only a thin ring of light is left.
func eclipse(_ cover: Double) -> NSImage {
    func mix(_ from: Double, _ to: Double) -> Double { from + (to - from) * cover }
    func disc(_ x: Double, _ y: Double, _ radius: Double) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
    let image = NSImage(size: NSSize(width: 21, height: 18), flipped: false) { _ in
        let moon = (x: mix(15.5, 9.5), y: mix(10.8, 8.1))
        disc(mix(7.5, 10.5), mix(8.2, 9), mix(7.4, 8.4)).fill()
        NSGraphicsContext.current?.compositingOperation = .clear
        disc(moon.x, moon.y, mix(6.6, 6.2)).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        let rim = disc(moon.x, moon.y, mix(4.5, 5.3))
        rim.lineWidth = mix(1.8, 0)
        if cover < 1 { rim.stroke() }  // a width of 0 would still draw a hairline
        return true
    }
    image.isTemplate = true
    return image
}

/// A running program and the app it belongs to (a helper inside Claude.app belongs to Claude).
struct Program: Equatable {
    let id: String
    let owner: String
}

/// Everything that stays visible: Apple's items, this app, and the apps the user keeps.
func visible(_ programs: [Program], keeping kept: Set<String>, own: String) -> [String] {
    programs.filter { $0.owner.hasPrefix("com.apple.") || $0.owner == own || kept.contains($0.owner) }.map(\.id)
        + ["com.apple.controlcenter", "com.apple.MenuBarAgent", "com.apple.systemuiserver", own]
}

/// Safari and Finder number their copies: "Totality (1).dmg", "Totality 1".
func isInstaller(image: String, volume: String) -> Bool {
    let file = URL(fileURLWithPath: image)
    return volume.hasPrefix("/Volumes/Totality") && file.lastPathComponent.hasPrefix("Totality") && file.pathExtension == "dmg"
}

@main
final class Totality: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let defaults = UserDefaults.standard
    private let own = Bundle.main.bundleIdentifier ?? "app.tarfee.totality"
    private var item: NSStatusItem!
    private var hiding: NSObject?
    private var overClock = false
    private var rehide: Timer?
    private var cover = -1.0  // what the icon shows now; below 0 before the first draw
    private var slide: Timer?

    private var hidden: Bool {
        get { defaults.object(forKey: "hidden") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "hidden") }
    }
    private var kept: Set<String> {
        get { Set(defaults.stringArray(forKey: "kept") ?? []) }
        set { defaults.set(newValue.sorted(), forKey: "kept") }
    }

    private var rehides: Bool {
        get { defaults.bool(forKey: "rehides") }
        set { defaults.set(newValue, forKey: "rehides") }
    }

    static func main() {
        if CommandLine.arguments.contains("--check") { return check() }
        let delegate = Totality()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard Bundle.main.bundlePath.hasPrefix("/Applications/") else { return offerToMove() }
        // macOS adds new items at the far left, where they can end up behind the notch.
        let position = "NSStatusItem Preferred Position Totality"
        if defaults.object(forKey: position) == nil { defaults.set(320, forKey: position) }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "Totality"
        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        // The list of visible apps is fixed when it is sent, so send it again when something opens.
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(update), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        // While items are hidden macOS blocks Notification Center, so show them while the pointer is on the clock.
        NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in self?.pointerMoved() }
        listenForShortcut()
        update()
        offerToCleanUp()
        welcome()
    }

    /// Anywhere else macOS shows no button, so hidden icons would have no way back.
    private func offerToMove() {
        let alert = NSAlert()
        alert.messageText = "Move Totality to Applications?"
        alert.informativeText = "Totality has to run from your Applications folder. "
            + (installer() == nil ? "It will copy itself there and open again." : "It will copy itself there, then eject the disk image and put it in the Trash.")
        alert.addButton(withTitle: "Move to Applications")
        alert.addButton(withTitle: "Quit")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return NSApp.terminate(nil) }
        do {
            let new = NSWorkspace.OpenConfiguration()
            new.createsNewApplicationInstance = true
            new.arguments = ["--clean-up"]
            NSWorkspace.shared.openApplication(at: try install(), configuration: new) { _, error in
                DispatchQueue.main.async {
                    if let error { NSAlert(error: error).runModal() }
                    NSApp.terminate(nil)
                }
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Totality couldn’t move itself"
            alert.informativeText = "Drag it onto your Applications folder instead.\n\n\(error.localizedDescription)"
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    /// Copies this app to Applications, in place of an older one.
    private func install() throws -> URL {
        let files = FileManager.default, target = URL(fileURLWithPath: "/Applications/Totality.app")
        let older = NSRunningApplication.runningApplications(withBundleIdentifier: own).filter { $0 != .current }
        older.forEach { $0.terminate() }
        let limit = Date.now + 3
        while older.contains(where: { !$0.isTerminated }), .now < limit { RunLoop.current.run(until: .now + 0.1) }

        let folder = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: target, create: true)
        defer { try? files.removeItem(at: folder) }
        let copy = folder.appendingPathComponent("Totality.app")
        try files.copyItem(at: Bundle.main.bundleURL, to: copy)
        // macOS has already let the user open this very app, so it shouldn't block the copy again.
        try run("/usr/bin/xattr", "-dr", "com.apple.quarantine", copy.path)
        if files.fileExists(atPath: target.path) {
            _ = try files.replaceItemAt(target, withItemAt: copy)
        } else {
            try files.moveItem(at: copy, to: target)
        }
        return target
    }

    /// The disk image Totality came on, if it is still open.
    private func installer() -> (image: URL, volume: URL)? {
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil) ?? []
        guard volumes.contains(where: { $0.lastPathComponent.hasPrefix("Totality") }),
              let info = try? PropertyListSerialization.propertyList(from: run("/usr/bin/hdiutil", "info", "-plist"), format: nil),
              let images = (info as? [String: Any])?["images"] as? [[String: Any]] else { return nil }
        for image in images {
            let path = image["image-path"] as? String ?? ""
            for part in image["system-entities"] as? [[String: Any]] ?? [] {
                if let volume = part["mount-point"] as? String, isInstaller(image: path, volume: volume) {
                    return (URL(fileURLWithPath: path), URL(fileURLWithPath: volume))
                }
            }
        }
        return nil
    }

    private func offerToCleanUp() {
        guard let disk = installer() else { return }
        if !CommandLine.arguments.contains("--clean-up") {  // dragged over by hand, so ask
            let alert = NSAlert()
            alert.messageText = "Totality is installed"
            alert.informativeText = "Eject the disk image and move “\(disk.image.lastPathComponent)” to the Trash?"
            alert.addButton(withTitle: "Move to Trash")
            alert.addButton(withTitle: "Keep")
            NSApp.activate()
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        cleanUp(disk, tries: 20)
    }

    /// The disk stays busy until the copy that ran from it has quit, so this tries for ten seconds.
    private func cleanUp(_ disk: (image: URL, volume: URL), tries: Int) {
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: disk.volume)
            NSWorkspace.shared.recycle([disk.image])
        } catch {
            guard tries > 1 else { return }  // something else uses it: leave it alone
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.cleanUp(disk, tries: tries - 1) }
        }
    }

    @discardableResult
    private func run(_ tool: String, _ arguments: String...) throws -> Data {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return data
    }

    private func welcome() {
        guard !defaults.bool(forKey: "welcomed") else { return }
        defaults.set(true, forKey: "welcomed")
        let alert = NSAlert()
        alert.messageText = "Your icons are hidden"
        alert.informativeText = "Click the ring in the menu bar to show your apps’ icons, and again to hide them.\n\nRight-click it to choose which apps always stay visible."
        NSApp.activate()
        alert.runModal()
    }

    /// ⌃⌥⌘T from any app. Carbon’s hot keys are the one kind that needs no permission.
    private func listenForShortcut() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, me in
            Unmanaged<Totality>.fromOpaque(me!).takeUnretainedValue().toggle()
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
        var key: EventHotKeyRef?
        RegisterEventHotKey(UInt32(kVK_ANSI_T), UInt32(controlKey | optionKey | cmdKey), EventHotKeyID(signature: 0x544F5400, id: 1),
                            GetApplicationEventTarget(), 0, &key)
    }

    @objc private func toggle() {
        hidden.toggle()
        update()
    }

    /// Hides again 10 seconds after showing, but never while something in the menu bar is in use.
    private func scheduleRehide() {
        rehide?.invalidate()
        guard rehides, !hidden else { return }
        rehide = .scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            guard let self, !self.menuBarInUse else { return }
            self.toggle()
        }
    }

    private var menuBarInUse: Bool {
        let point = NSEvent.mouseLocation
        if NSScreen.screens.contains(where: { $0.frame.contains(point) && point.y > $0.frame.maxY - 40 }) { return true }
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains {  // an open menu or a menu bar app’s panel
            let height = ($0[kCGWindowBounds as String] as? [String: Double])?["Height"] ?? 0
            return [25, 101].contains($0[kCGWindowLayer as String] as? Int) && height > 50
        }
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            let menu = NSMenu()
            menu.delegate = self
            fill(menu)
            item.menu = menu
            item.button?.performClick(nil)
        } else {
            toggle()
        }
    }

    func menuDidClose(_ menu: NSMenu) { item.menu = nil }  // so the next left click hides or shows again

    private func fill(_ menu: NSMenu) {
        menu.addItem(.sectionHeader(title: "Hide"))
        var seen = Set<String>()
        let apps = programs().map(\.owner).filter { !$0.hasPrefix("com.apple.") && $0 != own && seen.insert($0).inserted }
        let named = apps.compactMap { id in
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { (id, $0.deletingPathExtension().lastPathComponent, $0) }
        }
        for (id, name, url) in named.sorted(by: { $0.1.localizedStandardCompare($1.1) == .orderedAscending }) {
            let row = menu.addItem(withTitle: name, action: #selector(toggleApp), keyEquivalent: "")
            row.target = self
            row.representedObject = id
            row.state = kept.contains(id) ? .off : .on
            row.image = NSWorkspace.shared.icon(forFile: url.path)
            row.image?.size = NSSize(width: 16, height: 16)
        }
        menu.addItem(.separator())
        let shortcut = menu.addItem(withTitle: hidden ? "Show Icons" : "Hide Icons", action: #selector(toggle), keyEquivalent: "t")
        shortcut.keyEquivalentModifierMask = [.control, .option, .command]
        shortcut.target = self
        let again = menu.addItem(withTitle: "Hide Again After 10 Seconds", action: #selector(toggleRehide), keyEquivalent: "")
        again.target = self
        again.state = rehides ? .on : .off
        let login = menu.addItem(withTitle: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(withTitle: "Quit Totality", action: #selector(NSApplication.terminate), keyEquivalent: "q")
    }

    @objc private func toggleApp(_ row: NSMenuItem) {
        guard let id = row.representedObject as? String else { return }
        kept.formSymmetricDifference([id])
        update()
    }

    @objc private func toggleRehide() {
        rehides.toggle()
        scheduleRehide()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { NSAlert(error: error).runModal() }
    }

    private func pointerMoved() {
        let point = NSEvent.mouseLocation
        // shortcut: the clock is taken to be the right 150 points of the menu bar; read its real frame if it moves.
        let over = NSScreen.screens.contains {
            $0.frame.contains(point) && point.y > $0.frame.maxY - 40 && point.x > $0.frame.maxX - 150
        }
        guard over != overClock else { return }
        overClock = over
        update()
    }

    private func programs() -> [Program] {
        NSWorkspace.shared.runningApplications.compactMap { app in
            guard let id = app.bundleIdentifier else { return nil }
            let parts = app.bundleURL?.path.components(separatedBy: ".app/") ?? []
            let owner = parts.count > 1 ? Bundle(path: parts[0] + ".app")?.bundleIdentifier : nil
            return Program(id: id, owner: owner ?? id)
        }
    }

    @objc private func update() {
        let label = hidden ? "Show menu bar icons" : "Hide menu bar icons"
        item.button?.toolTip = label
        item.button?.setAccessibilityLabel(label)
        draw(hidden ? 1 : 0)
        scheduleRehide()

        let previous = hiding
        guard hidden, !overClock else {
            previous?.invalidate()
            hiding = nil
            return
        }
        // The old list goes only once the new one is in place, so nothing flashes.
        hiding = ShowOnly(visible(programs(), keeping: kept, own: own)) { error in
            DispatchQueue.main.async {
                previous?.invalidate()
                if let error { self.failed(error.localizedDescription) }
            }
        }
        if hiding == nil { failed("This version of macOS no longer lets apps hide menu bar items.") }
    }

    private func draw(_ target: Double) {
        slide?.invalidate()
        guard cover >= 0, cover != target, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            cover = target
            item.button?.image = eclipse(target)
            return
        }
        let start = cover, began = Date.now
        slide = .scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] timer in
            let t = min(Date.now.timeIntervalSince(began) / 0.35, 1)
            self?.cover = t < 1 ? start + (target - start) * t * t * (3 - 2 * t) : target
            self?.item.button?.image = eclipse(self?.cover ?? target)
            if t == 1 { timer.invalidate() }
        }
    }

    private func failed(_ reason: String) {
        hidden = false
        update()
        let alert = NSAlert()
        alert.messageText = "Totality can’t hide items"
        alert.informativeText = reason
        alert.runModal()
    }

    private static func check() {
        let running = [Program(id: "com.apple.Siri", owner: "com.apple.Siri"), Program(id: "a", owner: "a"),
                       Program(id: "a.helper", owner: "a"), Program(id: "b", owner: "b"), Program(id: "me", owner: "me")]
        let some = Set(visible(running, keeping: ["a"], own: "me"))
        precondition(some.isSuperset(of: ["com.apple.Siri", "a", "a.helper", "me"]) && !some.contains("b"))
        precondition(!visible(running, keeping: [], own: "me").contains("a.helper"))
        precondition(eclipse(0).tiffRepresentation != eclipse(1).tiffRepresentation)
        precondition(isInstaller(image: "/Users/me/Downloads/Totality (1).dmg", volume: "/Volumes/Totality 1"))
        precondition(!isInstaller(image: "/Users/me/Other.dmg", volume: "/Volumes/Totality") && !isInstaller(image: "/Totality.dmg", volume: "/Volumes/Other"))
        print("check passed")
    }
}
