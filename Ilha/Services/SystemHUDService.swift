import AppKit
import CoreAudio
import AudioToolbox
import IOKit.ps

/// Observa volume, brilho, bateria e troca de saída de áudio para mostrar HUDs no notch.
@MainActor
final class SystemHUDService: ObservableObject {
    @Published private(set) var batteryLevel = 100
    @Published private(set) var isPluggedIn = true
    @Published private(set) var lowBattery = false

    var onEvent: ((HUDEvent) -> Void)?

    private var outputDevice = AudioDeviceID(0)
    private var volumeListener: AudioObjectPropertyListenerBlock?
    private var lastVolume: Float = -1
    private var lastMuted = false

    private var lastBrightness: Float = -1
    private var lastPlugged: Bool?
    private var lastLowNotice: Int?
    private var ready = false

    private var batteryTimer: Timer?
    private var brightnessTimer: Timer?

    func start() {
        outputDevice = Self.defaultOutputDevice()
        installVolumeListeners()
        installDeviceListener()

        updateBattery(initial: true)
        batteryTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
            Task { @MainActor in self.updateBattery(initial: false) }
        }

        lastBrightness = Self.readBrightness() ?? -1
        brightnessTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
            Task { @MainActor in self.pollBrightness() }
        }

        // Evita HUDs falsos logo ao abrir o app.
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            self.ready = true
        }
    }

    // MARK: - Volume

    private static var volumeAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                   mScope: kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static var muteAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                   mScope: kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private func installVolumeListeners() {
        let block: AudioObjectPropertyListenerBlock = { _, _ in
            Task { @MainActor in self.volumeChanged() }
        }
        volumeListener = block
        var volume = Self.volumeAddress
        var mute = Self.muteAddress
        AudioObjectAddPropertyListenerBlock(outputDevice, &volume, DispatchQueue.main, block)
        AudioObjectAddPropertyListenerBlock(outputDevice, &mute, DispatchQueue.main, block)
        lastVolume = Self.volume(of: outputDevice) ?? -1
        lastMuted = Self.isMuted(outputDevice)
    }

    private func removeVolumeListeners() {
        guard let block = volumeListener else { return }
        var volume = Self.volumeAddress
        var mute = Self.muteAddress
        AudioObjectRemovePropertyListenerBlock(outputDevice, &volume, DispatchQueue.main, block)
        AudioObjectRemovePropertyListenerBlock(outputDevice, &mute, DispatchQueue.main, block)
        volumeListener = nil
    }

    private func volumeChanged() {
        let level = Self.volume(of: outputDevice) ?? 0
        let muted = Self.isMuted(outputDevice)
        defer {
            lastVolume = level
            lastMuted = muted
        }
        guard ready, Prefs.bool(Prefs.hudVolume) else { return }
        if abs(level - lastVolume) < 0.001 && muted == lastMuted { return }
        onEvent?(.volume(level: level, muted: muted))
    }

    // MARK: - Saída de áudio (AirPods etc.)

    private func installDeviceListener() {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, DispatchQueue.main) { _, _ in
            Task { @MainActor in self.deviceChanged() }
        }
    }

    private func deviceChanged() {
        let newDevice = Self.defaultOutputDevice()
        guard newDevice != outputDevice else { return }
        removeVolumeListeners()
        outputDevice = newDevice
        installVolumeListeners()

        guard ready, Prefs.bool(Prefs.hudAudioDevice) else { return }
        let name = Self.deviceName(newDevice) ?? "Saída de áudio"
        let transport = Self.transportType(newDevice)
        let bluetooth = transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
        onEvent?(.audioDevice(name: name, icon: Self.icon(forDevice: name, bluetooth: bluetooth)))
    }

    private static func icon(forDevice name: String, bluetooth: Bool) -> String {
        let lower = name.lowercased()
        if lower.contains("airpods max") { return "airpodsmax" }
        if lower.contains("airpods pro") { return "airpodspro" }
        if lower.contains("airpods") { return "airpods" }
        if lower.contains("beats") { return "beats.headphones" }
        if bluetooth { return "headphones" }
        if lower.contains("macbook") || lower.contains("speaker") || lower.contains("alto-falante") {
            return "laptopcomputer"
        }
        return "hifispeaker.fill"
    }

    // MARK: - Bateria

    private func updateBattery(initial: Bool) {
        guard let info = Self.readBattery() else { return }
        batteryLevel = info.level
        isPluggedIn = info.plugged
        lowBattery = !info.plugged && info.level <= 20

        defer { lastPlugged = info.plugged }
        if initial { return }
        if info.plugged { lastLowNotice = nil }
        guard Prefs.bool(Prefs.hudBattery) else { return }

        if let last = lastPlugged, last != info.plugged {
            onEvent?(.battery(level: info.level, charging: info.plugged, low: false))
        } else if !info.plugged, [20, 10, 5].contains(info.level), lastLowNotice != info.level {
            lastLowNotice = info.level
            onEvent?(.battery(level: info.level, charging: false, low: true))
        }
    }

    private static func readBattery() -> (level: Int, plugged: Bool)? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let cfList = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() else { return nil }
        let list = cfList as NSArray
        for source in list {
            guard let raw = IOPSGetPowerSourceDescription(blob, source as CFTypeRef)?.takeUnretainedValue(),
                  let desc = (raw as NSDictionary) as? [String: Any] else { continue }
            if let type = desc[kIOPSTypeKey] as? String, type != kIOPSInternalBatteryType { continue }
            let current = desc[kIOPSCurrentCapacityKey] as? Int ?? 0
            let maximum = desc[kIOPSMaxCapacityKey] as? Int ?? 100
            let state = desc[kIOPSPowerSourceStateKey] as? String
            let level = maximum > 0 ? Int((Double(current) / Double(maximum) * 100).rounded()) : current
            return (level, state == kIOPSACPowerValue)
        }
        return nil
    }

    // MARK: - Brilho

    private func pollBrightness() {
        guard let value = Self.readBrightness() else { return }
        defer { lastBrightness = value }
        guard ready, lastBrightness >= 0, Prefs.bool(Prefs.hudBrightness) else { return }
        // Mudanças pequenas costumam ser o ajuste automático; só mostramos as das teclas.
        if abs(value - lastBrightness) >= 0.02 {
            onEvent?(.brightness(level: value))
        }
    }

    private typealias GetBrightnessFunction = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32

    private static let getBrightness: GetBrightnessFunction? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let symbol = dlsym(handle, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(symbol, to: GetBrightnessFunction.self)
    }()

    private static func builtInDisplay() -> CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        var count: UInt32 = 0
        CGGetActiveDisplayList(8, &ids, &count)
        return ids.prefix(Int(count)).first(where: { CGDisplayIsBuiltin($0) != 0 }) ?? CGMainDisplayID()
    }

    private static func readBrightness() -> Float? {
        guard let function = getBrightness else { return nil }
        var value: Float = 0
        return function(builtInDisplay(), &value) == 0 ? value : nil
    }

    // MARK: - Core Audio helpers

    private static func defaultOutputDevice() -> AudioDeviceID {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device)
        return device
    }

    private static func volume(of device: AudioDeviceID) -> Float? {
        var address = volumeAddress
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    private static func isMuted(_ device: AudioDeviceID) -> Bool {
        var address = muteAddress
        guard AudioObjectHasProperty(device, &address) else { return false }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return status == noErr && value != 0
    }

    private static func deviceName(_ device: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(device, &address, 0, nil, &size, &name)
        guard status == noErr, let value = name?.takeRetainedValue() else { return nil }
        return value as String
    }

    private static func transportType(_ device: AudioDeviceID) -> UInt32 {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyTransportType,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value)
        return value
    }
}
