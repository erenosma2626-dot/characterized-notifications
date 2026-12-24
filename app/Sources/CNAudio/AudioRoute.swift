import CoreAudio
import Foundation

/// Mac'in şu anki ses çıkışı. Okuma yalnızca AirPods'a yapılır (FR-21).
public struct AudioRoute: Equatable, Sendable {
    public let deviceId: AudioDeviceID
    public let name: String
    public let isAirPods: Bool

    public init(deviceId: AudioDeviceID, name: String, isAirPods: Bool) {
        self.deviceId = deviceId
        self.name = name
        self.isAirPods = isAirPods
    }

    public static func current() -> AudioRoute? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = property(kAudioHardwarePropertyDefaultOutputDevice)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id) == noErr, id != 0 else { return nil }
        let name = string(id, kAudioObjectPropertyName) ?? "Bilinmeyen çıkış"
        return AudioRoute(deviceId: id, name: name, isAirPods: isAirPods(name: name, model: string(id, kAudioDevicePropertyModelUID) ?? "", transport: transport(id)))
    }

    /// Ad değiştirilmiş olabilir; bu yüzden model kimliğindeki Apple üretici koduna ("... 4c") da bakılır.
    static func isAirPods(name: String, model: String, transport: UInt32) -> Bool {
        let bluetooth = transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
        return bluetooth && (name.lowercased().contains("airpods") || model.lowercased().hasSuffix(" 4c"))
    }

    static func property(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    private static func string(_ id: AudioDeviceID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = property(selector), size = UInt32(MemoryLayout<CFString?>.size), value: Unmanaged<CFString>?
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    private static func transport(_ id: AudioDeviceID) -> UInt32 {
        var address = property(kAudioDevicePropertyTransportType), size = UInt32(4), value = UInt32(0)
        AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        return value
    }
}

/// Çıkış değişince haber verir.
public final class AudioRouteMonitor: @unchecked Sendable {
    private let queue = DispatchQueue(label: "cn.route")
    private var block: AudioObjectPropertyListenerBlock?

    public init(onChange: @escaping @Sendable (AudioRoute?) -> Void) {
        let block: AudioObjectPropertyListenerBlock = { _, _ in onChange(AudioRoute.current()) }
        self.block = block
        var address = AudioRoute.property(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue, block)
    }

    deinit {
        guard let block else { return }
        var address = AudioRoute.property(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue, block)
    }
}
