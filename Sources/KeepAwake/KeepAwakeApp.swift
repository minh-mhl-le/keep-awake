import AppKit
import Combine
import SwiftUI

@MainActor
final class SleepModel: ObservableObject {
    @Published private(set) var keepAwake = false
    @Published private(set) var lidAwake: Bool?
    @Published private(set) var changingLid = false
    @Published var errorMessage: String?

    private var caffeinate: Process?
    private var lidRevision = 0

    var lidStatus: String {
        if lidAwake != nil { return "Stays on until switched off" }
        return errorMessage == nil ? "Checking setting…" : "Setting unavailable"
    }

    func setKeepAwake(_ enabled: Bool) {
        guard enabled != keepAwake else { return }
        errorMessage = nil

        if !enabled {
            stopCaffeinate()
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        process.arguments = ["-disu", "-w", String(ProcessInfo.processInfo.processIdentifier)]
        process.terminationHandler = { [weak self, weak process] _ in
            DispatchQueue.main.async {
                guard let self, let process, self.caffeinate === process else { return }
                self.caffeinate = nil
                self.keepAwake = false
                self.errorMessage = "Keep Awake stopped unexpectedly."
            }
        }
        do {
            try process.run()
            caffeinate = process
            keepAwake = true
        } catch {
            errorMessage = "Could not start Keep Awake: \(error.localizedDescription)"
        }
    }

    func stopCaffeinate() {
        let process = caffeinate
        caffeinate = nil
        keepAwake = false
        if let process, process.isRunning {
            process.terminate()
        }
    }

    func refreshLid() {
        guard !changingLid else { return }
        lidRevision += 1
        let revision = lidRevision
        Task {
            do {
                let value = try await Task.detached { try LidService.read() }.value
                guard revision == lidRevision else { return }
                lidAwake = value
            } catch {
                guard revision == lidRevision else { return }
                lidAwake = nil
                errorMessage = "Could not read lid sleep setting: \(error.localizedDescription)"
            }
        }
    }

    func setLidAwake(_ enabled: Bool) {
        guard !changingLid else { return }
        lidRevision += 1
        changingLid = true
        errorMessage = nil
        Task {
            do {
                lidAwake = try await LidService.set(enabled)
            } catch {
                errorMessage = "Could not change lid sleep setting: \(error.localizedDescription)"
                lidAwake = nil
            }
            changingLid = false
            refreshLid()
        }
    }
}

private struct MenuView: View {
    @ObservedObject var model: SleepModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Keep Awake")
                    .font(.headline)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.borderless)
            }
            .padding(.bottom, 16)

            Toggle(isOn: Binding(
                get: { model.keepAwake },
                set: { model.setKeepAwake($0) }
            )) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Keep Awake")
                    Text("Keep the display and Mac awake")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)

            Divider().padding(.vertical, 14)

            Toggle(isOn: Binding(
                get: { model.lidAwake ?? false },
                set: { model.setLidAwake($0) }
            )) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Stay Awake with Lid Closed")
                    Text(model.lidStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
            .disabled(model.lidAwake == nil || model.changingLid)

            if let errorMessage = model.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
            }
        }
        .padding(18)
        .frame(width: 330)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = SleepModel()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var subscriptions = Set<AnyCancellable>()
    private var refreshTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePopover)
        statusItem.button?.setAccessibilityLabel("Keep Awake")

        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuView(model: model))
        model.$keepAwake.combineLatest(model.$lidAwake)
            .receive(on: RunLoop.main)
            .sink { [weak self] keepAwake, lidAwake in
                let active = keepAwake || lidAwake == true
                self?.statusItem.button?.image = NSImage(systemSymbolName: active ? "cup.and.saucer.fill" : "cup.and.saucer", accessibilityDescription: active ? "Sleep prevention active" : "Sleep prevention off")
                self?.statusItem.button?.toolTip = active ? "Keep Awake is active" : "Keep Awake"
            }
            .store(in: &subscriptions)
        model.refreshLid()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.model.refreshLid() }
        }
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            model.refreshLid()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        model.stopCaffeinate()
    }
}

@main
struct KeepAwakeApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
        withExtendedLifetime(delegate) {}
    }
}
