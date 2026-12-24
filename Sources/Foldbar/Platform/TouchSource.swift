import Foundation
import CoreGraphics
import Darwin
import os

enum Contact:Sendable {
    // A touch has just landed. A point may have been resting before the stream started.
    case touch(CGPoint), point(CGPoint), lifted, cancel
    static func decode(_ data:UnsafeRawPointer?, _ count:Int)->Contact? {
        if count == 0 { return .lifted }
        // Only inspect the first contact. Never assume an array stride on a new OS.
        guard count == 1, let data else {return .cancel}
        let state = data.loadUnaligned(fromByteOffset:20,as:Int32.self)
        if state == 5 || state == 6 || state == 7 {return .lifted}
        guard state == 3 || state == 4 else { return nil }
        let x = data.loadUnaligned(fromByteOffset:32,as:Float.self)
        let y = data.loadUnaligned(fromByteOffset:36,as:Float.self)
        guard (0...1).contains(x), (0...1).contains(y) else {return .cancel}
        let place = CGPoint(x:Double(x),y:1-Double(y))
        return state == 3 ? .touch(place) : .point(place)
    }
}

// The macOS 26 multitouch interface is undocumented. Keep the device in-process
// and stream only for a focused physical map or a deliberate key hold.
@MainActor final class TouchSource {
    private typealias Device = UnsafeMutableRawPointer
    private typealias Callback = @convention(c) (Device?,UnsafeRawPointer?,Int,Double,Int)->Void
    private typealias Create = @convention(c) ()->Device?
    private typealias Attach = @convention(c) (Device,Callback)->Void
    private typealias Release = @convention(c) (Device)->Void
    private typealias Start = @convention(c) (Device,Int32)->Int32
    private typealias Stop = @convention(c) (Device)->Int32
    private typealias Check = @convention(c) (Device)->Bool
    private var device:Device?
    private var startDevice:Start?
    private var stopDevice:Stop?
    private var running:Check?
    private var detach:Attach?
    private var release:Release?
    // Held while a frame is read. Closing it guarantees that no callback still uses a
    // device's memory, and frames from a retired device are dropped.
    private nonisolated static let intake = OSAllocatedUnfairLock(initialState:false)
    private nonisolated static let callback:Callback = { _,data,count,_,_ in
        let received = ProcessInfo.processInfo.systemUptime
        guard let frame = TouchSource.intake.withLockUnchecked({ open in open ? Contact.decode(data,count) : nil }) else { return }
        DispatchQueue.main.async {
            let reader = TouchSource.shared
            if received >= reader.epoch { reader.sink?(frame) }
        }
    }
    private var handle: UnsafeMutableRawPointer?
    private var sink:((Contact)->Void)?
    private var epoch:TimeInterval = 0
    private var started = false
    var live: Bool {if let device {return running?(device) == true};return false}
    private var stopRequest: DispatchWorkItem?
    static let shared = TouchSource()
    var available:Bool {device != nil}
    private init(){prepare()}
    private func prepare() {
        guard device == nil, ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 26,
              let h = handle ?? dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",RTLD_LAZY) else {return}
        handle = h
        guard let make = dlsym(h,"MTDeviceCreateDefault"),
              let attach = dlsym(h,"MTRegisterContactFrameCallback"),
              let detach = dlsym(h,"MTUnregisterContactFrameCallback"),
              let start = dlsym(h,"MTDeviceStart"), let stop = dlsym(h,"MTDeviceStop"),
              let release = dlsym(h,"MTDeviceRelease"),
              let check = dlsym(h,"MTDeviceIsRunning"),
              let builtIn = dlsym(h,"MTDeviceIsBuiltIn"),
              let d = unsafeBitCast(make,to:Create.self)() else { return }
        let free = unsafeBitCast(release,to:Release.self)
        guard unsafeBitCast(builtIn,to:Check.self)(d) else {free(d);return}
        device = d
        self.release = free
        self.detach = unsafeBitCast(detach,to:Attach.self)
        startDevice = unsafeBitCast(start,to:Start.self)
        stopDevice = unsafeBitCast(stop,to:Stop.self)
        running = unsafeBitCast(check,to:Check.self)
        unsafeBitCast(attach,to:Attach.self)(d,Self.callback)
        Self.intake.withLock{$0 = true}
    }
    // Stopping and starting the same device doesn't clear every fault, for example after
    // the trackpad service restarts. Drop the device completely and create it again.
    func rebuild() {
        stopRequest?.cancel()
        stopRequest=nil
        sink=nil
        if let d=device {
            Self.intake.withLock{$0 = false}
            detach?(d,Self.callback)
            if started || live {_ = stopDevice?(d)}
            started=false
            device=nil
            // The framework may still be returning from its last callback.
            if let release {
                let retired=UInt(bitPattern:d)
                DispatchQueue.main.asyncAfter(deadline:.now()+1) {
                    if let old=UnsafeMutableRawPointer(bitPattern:retired) {release(old)}
                }
            }
        }
        prepare()
    }
    func start(_ handler:@escaping(Contact)->Void) -> Bool {
        prepare()
        guard let d = device, let startDevice else {return false}
        stopRequest?.cancel()
        stopRequest=nil
        epoch = ProcessInfo.processInfo.systemUptime
        sink = handler
        if !started || !live {
            let status=startDevice(d,0)
            started = status==0 || live
            if !started {sink=nil}
        }
        return started
    }
    // A sleep transition may suspend the delayed shutdown block. Do it synchronously
    // and clear ownership before waking so the next connection really starts a stream.
    func reset() {
        stopRequest?.cancel()
        stopRequest=nil
        sink=nil
        if let d=device,started,live {_ = stopDevice?(d)}
        started=false
    }
    func stop() {
        sink = nil
        guard started else {return}
        stopRequest?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.sink == nil, self.started else {return}
            self.reset()
        }
        stopRequest = item
        DispatchQueue.main.asyncAfter(deadline:.now()+0.8,execute:item)
    }
}
