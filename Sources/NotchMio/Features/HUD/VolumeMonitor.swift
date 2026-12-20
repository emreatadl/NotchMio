import AudioToolbox
import CoreAudio
import Foundation

/// Watches the default output device's volume and mute state through Core Audio property listeners.
/// No permission is needed and nothing is polled.
@MainActor
final class VolumeMonitor {
    /// Level in 0...1 and whether the device is muted.
    var onChange: (@MainActor (Double, Bool) -> Void)?

    private var device = AudioObjectID(kAudioObjectUnknown)
    private var lastVolume: Float32?
    private var lastMuted: Bool?
    private var defaultDeviceListener: AudioObjectPropertyListenerBlock?
    private var deviceListener: AudioObjectPropertyListenerBlock?
    private var listenedAddresses: [AudioObjectPropertyAddress] = []

    private static var defaultOutputAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain
    )

    func start() {
        guard defaultDeviceListener == nil else { return }
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            onMain { self?.attachToDefaultDevice() }
        }
        var address = Self.defaultOutputAddress
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main, listener)
        defaultDeviceListener = listener
        attachToDefaultDevice()
    }

    private func attachToDefaultDevice() {
        detachFromDevice()

        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = Self.defaultOutputAddress
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        guard status == noErr, deviceID != AudioObjectID(kAudioObjectUnknown) else { return }
        device = deviceID

        // Switching devices is not a volume change: take the new values as the baseline silently.
        lastVolume = readVolume()
        lastMuted = readMuted()

        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            onMain { self?.deviceChanged() }
        }
        for selector in [AudioObjectPropertySelector(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), AudioObjectPropertySelector(kAudioDevicePropertyVolumeScalar), AudioObjectPropertySelector(kAudioDevicePropertyMute)] {
            var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectHasProperty(deviceID, &address) else { continue }
            if AudioObjectAddPropertyListenerBlock(deviceID, &address, .main, listener) == noErr {
                listenedAddresses.append(address)
            }
        }
        deviceListener = listener
    }

    private func detachFromDevice() {
        guard device != AudioObjectID(kAudioObjectUnknown), let listener = deviceListener else { return }
        for var address in listenedAddresses {
            AudioObjectRemovePropertyListenerBlock(device, &address, .main, listener)
        }
        listenedAddresses = []
        deviceListener = nil
        device = AudioObjectID(kAudioObjectUnknown)
    }

    private func deviceChanged() {
        let volume = readVolume()
        let muted = readMuted() ?? false
        guard volume != lastVolume || muted != lastMuted else { return }
        lastVolume = volume
        lastMuted = muted
        onChange?(Double(volume ?? 0), muted)
    }

    private func readVolume() -> Float32? {
        // The virtual main volume is what the volume keys change; fall back to the main element's scalar.
        for selector in [AudioObjectPropertySelector(kAudioHardwareServiceDeviceProperty_VirtualMainVolume), AudioObjectPropertySelector(kAudioDevicePropertyVolumeScalar)] {
            var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectHasProperty(device, &address) else { continue }
            var value = Float32(0)
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr {
                return value
            }
        }
        return nil
    }

    private func readMuted() -> Bool? {
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value != 0
    }
}
