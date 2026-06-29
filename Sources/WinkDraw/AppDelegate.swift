import Cocoa
import AVFoundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let camera = CameraManager()
    private let vision = VisionProcessor()
    private var overlay: OverlayWindowController!

    private var isRunning = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        overlay = OverlayWindowController()

        // Wire the pipeline: camera frames -> vision -> overlay drawing.
        camera.onFrame = { [weak self] pixelBuffer in
            self?.vision.process(pixelBuffer: pixelBuffer)
        }
        vision.onResult = { [weak self] result in
            DispatchQueue.main.async {
                self?.overlay.handle(result)
            }
        }

        updateMenu()
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "hand.draw", accessibilityDescription: "WinkDraw")
            button.image?.isTemplate = true
        }
    }

    private func updateMenu() {
        let menu = NSMenu()

        let toggle = NSMenuItem(
            title: isRunning ? "Stop Drawing" : "Start Drawing",
            action: #selector(toggleRunning),
            keyEquivalent: ""
        )
        toggle.target = self
        menu.addItem(toggle)

        let clear = NSMenuItem(title: "Clear Canvas", action: #selector(clearCanvas), keyEquivalent: "k")
        clear.target = self
        menu.addItem(clear)

        menu.addItem(.separator())

        let status = NSMenuItem(
            title: isRunning ? "● Watching you wink…" : "○ Idle",
            action: nil,
            keyEquivalent: ""
        )
        status.isEnabled = false
        menu.addItem(status)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit WinkDraw", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
    }

    // MARK: - Actions

    @objc private func toggleRunning() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    private func start() {
        requestCameraAccess { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.showCameraDeniedAlert()
                return
            }
            self.isRunning = true
            self.overlay.show()
            self.camera.start()
            self.updateMenu()
            if let button = self.statusItem.button {
                button.contentTintColor = .systemPink
            }
        }
    }

    private func stop() {
        isRunning = false
        camera.stop()
        overlay.hide()
        updateMenu()
        statusItem.button?.contentTintColor = nil
    }

    @objc private func clearCanvas() {
        overlay.clear()
    }

    @objc private func quit() {
        camera.stop()
        NSApp.terminate(nil)
    }

    // MARK: - Permissions

    private func requestCameraAccess(_ completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        default:
            completion(false)
        }
    }

    private func showCameraDeniedAlert() {
        let alert = NSAlert()
        alert.messageText = "Camera access needed"
        alert.informativeText = "WinkDraw needs your webcam to track your finger and winks.\nEnable it in System Settings ▸ Privacy & Security ▸ Camera."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
