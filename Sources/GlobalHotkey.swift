import Cocoa
import Carbon

class GlobalHotkey {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var lastFnKeyTime: TimeInterval = 0
    private let doubleTapInterval: TimeInterval = 0.4
    private var callback: (() -> Void)?

    func register(callback: @escaping () -> Void) {
        self.callback = callback

        let eventMask = (1 << CGEventType.flagsChanged.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { proxy, type, event, refcon in
                let this = Unmanaged<GlobalHotkey>.fromOpaque(refcon!).takeUnretainedValue()
                return this.handleEvent(proxy: proxy, type: type, event: event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            print("Failed to create event tap")
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        guard type == .flagsChanged else { return Unmanaged.passUnretained(event) }

        let flags = event.flags
        let isFnPressed = flags.contains(.maskSecondaryFn)

        if isFnPressed {
            let now = Date.timeIntervalSinceReferenceDate
            if now - lastFnKeyTime < doubleTapInterval {
                // 双击 Fn 检测到
                DispatchQueue.main.async { [weak self] in
                    self?.callback?()
                }
                lastFnKeyTime = 0 // 重置，避免三击触发
            } else {
                lastFnKeyTime = now
            }
        }

        return Unmanaged.passUnretained(event)
    }

    func unregister() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            }
        }
    }

    deinit {
        unregister()
    }
}
