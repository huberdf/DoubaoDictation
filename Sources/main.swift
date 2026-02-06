import Cocoa
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    var panel: FloatingPanel!
    var statusItem: NSStatusItem!
    var hotkey: GlobalHotkey!

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel = FloatingPanel()
        panel.contentView = NSHostingView(rootView: ContentView())
        panel.setContentSize(NSSize(width: 88, height: 88))

        // 初始位置：屏幕右下角
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: f.maxX - 108, y: f.minY + 120))
        }
        panel.orderFrontRegardless()

        // 状态栏图标
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = statusItem.button {
            btn.image = NSImage(systemSymbolName: "mic.circle.fill", accessibilityDescription: "豆包听写")
            btn.target = self
            btn.action = #selector(statusBarClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // 监听面板大小变化
        NotificationCenter.default.addObserver(
            forName: .init("PanelResize"), object: nil, queue: .main
        ) { [weak self] notif in
            guard let self = self,
                  let size = notif.userInfo?["size"] as? NSSize else { return }
            let cur = self.panel.frame
            // 底部固定，向上扩展
            let newFrame = NSRect(x: cur.origin.x, y: cur.origin.y,
                                  width: size.width, height: size.height)
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.25
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                self.panel.animator().setFrame(newFrame, display: true)
            }
        }

        // 监听录音开始/停止事件
        NotificationCenter.default.addObserver(
            forName: .init("ToggleRecording"), object: nil, queue: .main
        ) { [weak self] _ in
            self?.triggerRecording()
        }

        // 注册全局快捷键（双击 Fn）
        hotkey = GlobalHotkey()
        hotkey.register { [weak self] in
            self?.triggerRecording()
        }
    }

    func triggerRecording() {
        // 显示浮窗
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
        // 触发录音
        NotificationCenter.default.post(name: .init("TriggerRecording"), object: nil)
    }

    @objc func statusBarClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent!
        if event.type == .rightMouseUp {
            showMenu()
        } else {
            togglePanel()
        }
    }

    @objc func togglePanel() {
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    @objc func showMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "显示/隐藏", action: #selector(togglePanel), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出豆包听写", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
