import AppKit
import CoreAudio
import AudioToolbox
import Darwin

// Local-only compatibility adapters. Load by name so unavailable controls can fail gracefully.
@MainActor enum Devices {
    private typealias BrightRead = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias BrightWrite = @convention(c) (UInt32, Float) -> Int32
    private typealias Send = @convention(c) (UInt32, CFDictionary?) -> Bool
    private static let display = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices",RTLD_LAZY)
    private static let media = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",RTLD_LAZY)
    private static var screen:UInt32? {
        NSScreen.screens.compactMap { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value }.first { CGDisplayIsBuiltin($0) != 0 }
    }
    static var brightness: Float? {
        guard let screen, let display, let read = dlsym(display,"DisplayServicesGetBrightness"),
              dlsym(display,"DisplayServicesSetBrightness") != nil else {return nil}
        var v: Float = 0
        guard unsafeBitCast(read,to:BrightRead.self)(screen,&v) == 0, (0...1).contains(v) else {return nil}
        return v
    }
    static func setBrightness(_ v:Float) ->Bool {
        guard let screen,let display,let write = dlsym(display,"DisplayServicesSetBrightness") else {return false}
        return unsafeBitCast(write,to:BrightWrite.self)(screen,max(0.05,min(v,1))) == 0
    }
    private static var mediaSend: Send? {
        guard let media, let fn = dlsym(media,"MRMediaRemoteSendCommand") else {return nil}
        return unsafeBitCast(fn,to:Send.self)
    }
    // Optional page scrolling is the only action that posts system input.
    // Never request access at startup or forward the held trigger modifier.
    // This check takes several milliseconds, so keep the answer for a whole gesture.
    static var canScroll:Bool { CGPreflightPostEventAccess() }
    // Shows the system prompt. Call it only from a button the user pressed.
    static func requestScroll() { _ = CGRequestPostEventAccess() }
    static func scroll(_ pixels:Int32) -> Bool {
        guard pixels != 0,
              let event = CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:1,wheel1:pixels,wheel2:0,wheel3:0) else {return false}
        event.flags = []
        event.post(tap:.cghidEventTap)
        return true
    }
    static var hasMedia:Bool {mediaSend != nil}
    static func playPause()->Bool {mediaSend?(2,nil) ?? false}
    private static var output:AudioDeviceID? {
        var a = AudioObjectPropertyAddress(mSelector:kAudioHardwarePropertyDefaultOutputDevice,mScope:kAudioObjectPropertyScopeGlobal,mElement:kAudioObjectPropertyElementMain)
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout.size(ofValue:id))
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),&a,0,nil,&size,&id) == noErr, id != 0 else {return nil}
        return id
    }
    private static func property(_ selector:AudioObjectPropertySelector, write:UInt32? = nil) ->UInt32? {
        guard let id = output else {return nil}
        var a = AudioObjectPropertyAddress(mSelector:selector,mScope:kAudioDevicePropertyScopeOutput,mElement:kAudioObjectPropertyElementMain)
        var editable:DarwinBoolean = false
        guard AudioObjectHasProperty(id,&a), AudioObjectIsPropertySettable(id,&a,&editable)==noErr,editable.boolValue else {return nil}
        var data = write ?? 0
        var size = UInt32(MemoryLayout.size(ofValue:data))
        if write != nil {
            guard AudioObjectSetPropertyData(id,&a,0,nil,size,&data) == noErr else {return nil}
        } else if AudioObjectGetPropertyData(id,&a,0,nil,&size,&data) != noErr {return nil}
        return data
    }
    static var volume:Float? {
        guard let bits = property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume) else {return nil}
        let v = Float(bitPattern:bits)
        return (0...1).contains(v) ? v : nil
    }
    static func setVolume(_ value:Float) ->Bool {
        property(kAudioHardwareServiceDeviceProperty_VirtualMainVolume,write:min(max(value,0),1).bitPattern) != nil
    }
    static var muted:Bool? { property(kAudioDevicePropertyMute).map { $0 != 0 } }
    static func toggleMute()->Bool {
        guard let muted else {return false}
        return setMuted(!muted)
    }
    static func setMuted(_ on:Bool)->Bool { property(kAudioDevicePropertyMute,write:on ? 1 : 0) != nil }
}
