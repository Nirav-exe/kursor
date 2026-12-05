import Foundation
import IOKit
import IOKit.hid

/// Tells you when a USB HID device from one of the given vendors is plugged in or removed.
/// Uses IOKit notifications, so nothing is polled and no device is opened.
public final class DeviceWatcher: @unchecked Sendable {
    private let port: IONotificationPortRef
    private var iterators: [io_iterator_t] = []
    private let onChange: () -> Void

    /// `onChange` runs on the main queue, once per burst of changes (a device has several interfaces).
    public init(vendorIDs: [Int], onChange: @escaping () -> Void) {
        self.onChange = onChange
        port = IONotificationPortCreate(kIOMainPortDefault)
        IONotificationPortSetDispatchQueue(port, .main)
        let context = Unmanaged.passUnretained(self).toOpaque()
        for vendor in vendorIDs {
            for type in [kIOFirstMatchNotification, kIOTerminatedNotification] {
                let matching = IOServiceMatching(kIOHIDDeviceKey) as NSMutableDictionary
                matching[kIOHIDVendorIDKey] = vendor
                var iterator: io_iterator_t = 0
                let result = IOServiceAddMatchingNotification(port, type, matching, { context, iterator in
                    guard let context else { return }
                    let watcher = Unmanaged<DeviceWatcher>.fromOpaque(context).takeUnretainedValue()
                    watcher.drain(iterator)
                    watcher.scheduleChange()
                }, context, &iterator)
                guard result == KERN_SUCCESS else { continue }
                drain(iterator)   // arms the notification; devices already present are not a change
                iterators.append(iterator)
            }
        }
    }

    deinit {
        iterators.forEach { IOObjectRelease($0) }
        IONotificationPortDestroy(port)
    }

    private var pending = false

    private func scheduleChange() {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.pending = false
            self?.onChange()
        }
    }

    private func drain(_ iterator: io_iterator_t) {
        while case let object = IOIteratorNext(iterator), object != 0 { IOObjectRelease(object) }
    }
}
