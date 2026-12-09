import Foundation
import IOKit.ps
import Observation

/// Czy Mac pracuje na baterii lub w trybie niskiego zużycia energii.
@Observable
@MainActor
final class PowerMonitor {
    private(set) var isOnBattery = false
    private(set) var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored var onChange: (() -> Void)?

    func start() {
        refresh()
        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        observer = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
    }

    func refresh() {
        let battery = Self.currentlyOnBattery()
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        guard battery != isOnBattery || lowPower != isLowPowerMode else { return }
        isOnBattery = battery
        isLowPowerMode = lowPower
        onChange?()
    }

    nonisolated static func currentlyOnBattery() -> Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else { return false }
        return type == kIOPMBatteryPowerKey
    }
}
