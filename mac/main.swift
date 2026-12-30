import Cocoa
import CoreGraphics
import IOKit
import ServiceManagement

if CommandLine.arguments.contains("--self-test") {
    Prompt.tests()
    exit(0)
}
private let key = "peek.prompt.latest"
private let prefs = UserDefaults.standard

func lidOpen() -> Bool {
    let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    guard root != 0 else { return false }
    defer {IOObjectRelease(root)}
    if let lid = IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool { return !lid }
    // Fall back to the built-in panel, never a connected external monitor alone.
    return NSScreen.screens.contains { display in
        guard let n=display.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {return false}
        return CGDisplayIsBuiltin(n.uint32Value) != 0 && CGDisplayIsActive(n.uint32Value) != 0
    }
}
func unlocked() -> Bool {
    guard let info=CGSessionCopyCurrentDictionary() as? [String:Any] else { return false }
    return info["CGSSessionScreenIsLocked"] as? Bool != true && info["kCGSSessionOnConsoleKey"] as? Bool != false
}
func inUse() -> Bool {
    // Only event age is read, never key values, text or screen contents.
    let types:[CGEventType] = [.mouseMoved,.leftMouseDown,.rightMouseDown,.scrollWheel,.keyDown,.flagsChanged,.leftMouseDragged]
    return types.contains {CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType:$0)<75}
}
if CommandLine.arguments.contains("--check-lid") {
    print(lidOpen() ? "Open built-in display" : "Lid closed or display unavailable")
    exit(0)
}
final class PeekDelegate:NSObject,NSApplicationDelegate,NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    let menu = NSMenu()
    var server:LocalSite?
    var timer:Timer?
    var panel:NSPanel?
    var stamp:NSTextField?
    var last: Date? {
        get { prefs.object(forKey:key) as? Date }
        set { prefs.set(newValue,forKey:key) }
    }
    var screenAwake = true
    var previousLid = lidOpen()
    var paused = false
    let work = NSWorkspace.shared
    var today: Date? {
        guard let last=last,Prompt.calendar.isDateInToday(last) else {return nil}
        return last
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        NSApp.setActivationPolicy(.accessory)
        if let b=item.button {
            let icon=Bundle.main.url(forResource:"Peek",withExtension:"icns").flatMap { NSImage(contentsOf:$0) }
            icon?.size=NSSize(width:16,height:16)
            icon?.accessibilityDescription="Peek"
            b.image=icon ?? NSImage(systemSymbolName:"laptopcomputer",accessibilityDescription:"Peek")
            b.imagePosition = .imageLeading
            b.toolTip = "Peek"
        }
        menu.delegate=self;item.menu=menu
        let center=work.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self,selector:#selector(sleeping),name:name,object:nil)
        }
        for name in [NSWorkspace.screensDidWakeNotification,NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self,selector:#selector(waking),name:name,object:nil)
        }
        DistributedNotificationCenter.default().addObserver(self, selector:#selector(sleeping), name:Notification.Name("com.apple.screenIsLocked"), object:nil)
        DistributedNotificationCenter.default().addObserver(self, selector:#selector(waking), name:Notification.Name("com.apple.screenIsUnlocked"), object:nil)
        do {
            let support=try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let folder=support.appendingPathComponent("Peek/Memories",isDirectory:true)
            let archive=try Archive(at:folder)
            let site=LocalSite(archive:archive,contents:Bundle.main.resourceURL!.appendingPathComponent("www"))
            self.server=site
            try site.start { [weak self] ok in
                guard let self=self else{return}
                guard ok else{self.failure();return}
                let first = !prefs.bool(forKey:"peek.started")
                prefs.set(true,forKey:"peek.started")
                if first && self.isAvailable() && !archive.hasEntry(Date()) && self.today==nil {self.last=Date()}
                let login = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword:AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
                if !login {self.openPeek()}
                self.tick()
            }
        }catch{failure();return}
        let tickTimer = Timer(timeInterval:1,target:self,selector:#selector(tick),userInfo:nil,repeats:true)
        tickTimer.tolerance=0.25
        RunLoop.main.add(tickTimer,forMode:.common)
        timer=tickTimer
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{
        openPeek()
        return true
    }
    func failure(){
        let alert=NSAlert();alert.messageText="Peek couldn’t start"
        alert.informativeText="Check that this Mac has available space and can open a local browser connection, then reopen Peek."
        NSApp.activate(ignoringOtherApps:true);alert.runModal();NSApp.terminate(nil)
    }
    func applicationWillTerminate(_ notification:Notification){server?.stop()}
    @objc func sleeping(_ notification:Notification) {
        screenAwake=false
        server?.revoke()
        closePanel()
    }
    @objc func waking(_ notification:Notification) {
        screenAwake=true
        DispatchQueue.main.asyncAfter(deadline:.now()+1){[weak self] in self?.tick()}
    }
    func add(_ name:String,_ action:Selector?,key:String="")->NSMenuItem {
        let m=NSMenuItem(title:name,action:action,keyEquivalent:key);m.target=self;menu.addItem(m);return m
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        let details: String
        if server?.archive.hasEntry(Date())==true {details="Today’s Peek is saved"}
        else if paused { details="Reminders paused" }
        else if let date=today { details="Today’s prompt · "+DateFormatter.localizedString(from:date,dateStyle:.none,timeStyle:.short) }
        else { details="Waiting for today’s surprise" }
        _ = add(details,nil)
        _ = add("Open Peek",#selector(openPeek),key:"o")
        _ = add("View Memories",#selector(memories))
        _ = add("Show Archive in Finder",#selector(reveal))
        menu.addItem(.separator())
        _ = add(paused ? "Resume Reminders":"Pause Reminders",#selector(togglePause))
        let chime=add("Play a Sound",#selector(toggleSound))
        chime.state=prefs.bool(forKey:"peek.sound") ? .on:.off
        let login=add("Open at Login",#selector(toggleLogin))
        login.state=SMAppService.mainApp.status == .enabled ? .on:.off
        _ = add("About Peek",#selector(welcome))
        menu.addItem(.separator())
        _ = add("Quit Peek",#selector(end),key:"q")
    }
    @objc func togglePause(){paused.toggle();if paused{closePanel()}else{tick()}}
    @objc func toggleSound(){prefs.set(!prefs.bool(forKey:"peek.sound"),forKey:"peek.sound")}
    @objc func toggleLogin(){
        do {
            if SMAppService.mainApp.status == .enabled {try SMAppService.mainApp.unregister()}
            else {try SMAppService.mainApp.register()}
            if SMAppService.mainApp.status == .requiresApproval {SMAppService.openSystemSettingsLoginItems()}
        }catch{
            let alert=NSAlert();alert.messageText="Couldn’t change Open at Login"
            alert.informativeText="Move Peek to Applications and reopen it. You can also add it under System Settings › General › Login Items."
            NSApp.activate(ignoringOtherApps:true);alert.runModal()
        }
    }
    @objc func end(){NSApp.terminate(nil)}
    @objc func openPeek(){
        guard let server=server,!server.origin.isEmpty else{return}
        closePanel();work.open(server.launchURL)
    }
    @objc func memories(){
        guard let server=server,!server.origin.isEmpty else{return}
        closePanel();work.open(URL(string:server.launchURL.absoluteString+"&view=memories")!)
    }
    @objc func reveal(){if let folder=server?.archive.folder {work.open(folder)}}
    @objc func closePanel(){panel?.orderOut(nil);panel=nil;stamp=nil}
    @objc func welcome(){
        show(title:"Peek is ready",message:"One surprise a day while your Mac is open and in use. Open Peek to take a screen photo and selfie. Both photos stay on this Mac.",live:false)
    }
    func isAvailable()->Bool {
        screenAwake && CGDisplayIsAsleep(CGMainDisplayID()) == 0 && lidOpen() && unlocked() && inUse()
    }
    var nextCheck=Date.distantPast
    @objc func tick(){
        let now=Date()
        guard let server=server,!server.origin.isEmpty else{return}
        // Unknown lid state disables reminders, but still allows a manual tab.
        let lid = lidOpen()
        if !screenAwake || !unlocked() || CGDisplayIsAsleep(CGMainDisplayID()) != 0 || (previousLid && !lid) {
            server.revoke()
        }
        previousLid = lid
        if server.archive.hasEntry(now) {
            item.button?.title=""
            if stamp != nil {closePanel()}
            return
        }
        if let sent=today {
            let left=Prompt.remaining(now,since:sent)
            let value=String(format:"%d:%02d",left/60,left%60)
            item.button?.title=left>0 ? "  "+value:""
            stamp?.stringValue=value
            if stamp != nil && (left==0 || !screenAwake || !unlocked() || !lidOpen()){closePanel()}
            return
        }
        item.button?.title=""
        if paused || !screenAwake || now<nextCheck {return}
        let target=Prompt.target(now)
        guard now>=target else{nextCheck=min(target,now.addingTimeInterval(30));return}
        nextCheck=now.addingTimeInterval(4)
        guard Prompt.canPrompt(now,last:last,open:lidOpen(),awake:screenAwake && CGDisplayIsAsleep(CGMainDisplayID()) == 0,unlocked:unlocked(),active:inUse()) else{return}
        last=now
        show(title:"Time to Peek!",message:"Your screen and a selfie, in one shot. Late Peeks are welcome too.",live:true)
        if prefs.bool(forKey:"peek.sound"){NSSound(named:"Pop")?.play()}
    }
    func show(title:String,message:String,live:Bool){
        closePanel()
        guard let screen=NSScreen.main else { return }
        let height:CGFloat=live ? 156:180
        let frame=NSRect(x:screen.visibleFrame.maxX-396,y:screen.visibleFrame.maxY-height-14,width:380,height:height)
        let win=NSPanel(contentRect:frame,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        // The panel background stays light, so its native buttons need dark labels in either system appearance.
        win.appearance = NSAppearance(named: .aqua)
        win.level = .floating;win.hidesOnDeactivate=false;win.isOpaque=false;win.backgroundColor = .clear;win.hasShadow=true
        win.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
        let v=NSView(frame:NSRect(origin:.zero,size:frame.size));v.wantsLayer=true
        v.layer?.backgroundColor=NSColor(calibratedRed:0.91,green:0.966,blue:1,alpha:1).cgColor
        v.layer?.cornerRadius=18;win.contentView=v
        let icon=NSImageView(frame:NSRect(x:18,y:height-61,width:46,height:46))
        if let path=Bundle.main.path(forResource:"laptop",ofType:"png"){icon.image=NSImage(contentsOfFile:path)}
        icon.imageScaling = .scaleProportionallyUpOrDown;v.addSubview(icon)
        let h=NSTextField(labelWithString:title)
        h.font = .systemFont(ofSize:20,weight:.bold);h.textColor=NSColor(calibratedWhite:.init(0.11),alpha:1)
        h.frame=NSRect(x:78,y:height-48,width:253,height:30);v.addSubview(h)
        let copy=NSTextField(wrappingLabelWithString:message)
        copy.font = .systemFont(ofSize:14);copy.textColor=NSColor(calibratedRed:0.17,green:0.23,blue:0.3,alpha:1)
        copy.frame=NSRect(x:79,y:57,width:284,height:height-104);v.addSubview(copy)
        if live {
            let clock=NSTextField(labelWithString:"2:00");clock.font = .monospacedDigitSystemFont(ofSize:17,weight:.semibold);clock.textColor = .black
            clock.frame=NSRect(x:302,y:height-46,width:60,height:26);v.addSubview(clock);stamp=clock
        }
        let open=NSButton(title:live ? "Take a Peek":"Open Peek",target:self,action:#selector(openPeek))
        open.bezelStyle = .rounded;open.controlSize = .large;open.frame=NSRect(x:235,y:12,width:134,height:36);v.addSubview(open)
        let close=NSButton(title:live ? "Dismiss":"Done",target:self,action:#selector(closePanel))
        close.bezelStyle = .rounded;close.controlSize = .large;close.frame=NSRect(x:127,y:12,width:105,height:36);v.addSubview(close)
        panel=win;win.orderFrontRegardless()
    }
}
let application=NSApplication.shared
let delegate=PeekDelegate()
application.delegate=delegate
application.run()
