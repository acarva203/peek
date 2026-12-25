import Foundation
import CryptoKit
import Network

let fm=FileManager.default
let fixture = CommandLine.arguments.count == 3 ? URL(fileURLWithPath:CommandLine.arguments[2], isDirectory:true) : nil
let base = (fixture ?? fm.temporaryDirectory).appendingPathComponent(UUID().uuidString)
let fakeKey = SymmetricKey(size:.bits256)
let archive=try Archive(at:base,vault:Vault(testKey:fakeKey))
var credential = ""
let site=LocalSite(archive:archive,contents:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
func test(_ ok:Bool,_ name:String){
    if !ok {print("FAIL",name);exit(1)}
}
struct Reply{let data:Data;let status:Int
    var json:[String:Any]{(try? JSONSerialization.jsonObject(with:data) as? [String:Any]) ?? [:]}}
func call(_ path:String,_ body:[String:Any]?=nil,_ auth:Bool=true,_ origin:String?=nil) async throws ->Reply{
    var request=URLRequest(url:URL(string:site.origin+path)!)
    request.timeoutInterval=10
    if auth {request.setValue(credential,forHTTPHeaderField:"x-peek")}
    if let origin=origin{request.setValue(origin,forHTTPHeaderField:"Origin")}
    if let body=body{
        request.httpMethod="POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody=try JSONSerialization.data(withJSONObject:body)
    }
    let (data,response)=try await URLSession.shared.data(for:request)
    return Reply(data:data,status:(response as! HTTPURLResponse).statusCode)
}
func exercise() async throws{
    if ProcessInfo.processInfo.environment["PEEK_TEST_KEYCHAIN"] == "1" {
        // This service is unique to the disposable CI runner.
        let service = "local.peek.tests."+UUID().uuidString
        let sample = Data("sample".utf8)
        let bytes = try Vault(service:service).seal(sample,context:"test",create:true)
        test(try Vault(service:service).open(bytes,context:"test") == sample, "keychain reload")
    }
    var time = Date()
    let clock = Sessions(clock:{time})
    let expired = clock.launch()
    time.addTimeInterval(61)
    test(clock.exchange(expired) == nil,"launch expiry")
    let session = clock.exchange(clock.launch())!
    time.addTimeInterval(599)
    test(clock.valid(session),"session available")
    time.addTimeInterval(2)
    test(!clock.valid(session),"polling never extends idle session")
    credential = site.sessions.launch()
    let handshake = try await call("/api/session",[:])
    test(handshake.status==200,"session opened")
    test(try await call("/api/session",[:]).status==401,"single-use launch")
    credential = handshake.json["session"] as! String
    test(try await call("/").status==200,"served app bundle")
    test(try await call("/peek.js").data.count>100000,"JS bundle")
    test(try await call("/api/peeks",nil,false).status==401,"read protection")
    test(try await call("/api/peeks",nil,true,"https://example.com").status==403,"origin protection")
    test(try await call("/api/prompt").status==200,"daily state")
    let jpg=try Data(contentsOf:site.contents.appendingPathComponent("examples/window.jpg"))
    var large=Data()
    for _ in 1...29 {large.append(jpg)}
    let date=Date()
    var input:[String:Any]=["taken":String(Int64(date.timeIntervalSince1970*1000)),"day":Archive.day(date),"action":"create","caption":"Hello","screen":large.base64EncodedString()]
    test(try await call("/api/peeks",input).status==400,"webcam required")
    input["face"]=jpg.base64EncodedString()
    let saved=try await call("/api/peeks",input,true,site.origin)
    test(saved.status==201,"save")
    let item=saved.json["id"] as! String
    let screen=saved.json["screen"] as! String,face=saved.json["face"] as! String
    let day = base.appendingPathComponent(Archive.day(date))
    let file = day.appendingPathComponent("sealed/screen.jpg.peek")
    test(try await call(screen).data==large && Data(contentsOf:file) != large,"encrypted screen round trip")
    test(!fm.fileExists(atPath:day.appendingPathComponent("face.jpg").path),"no raw photo")
    test(try await call(face,nil,false).status==401,"image requires session")
    let boxed = try Data(contentsOf:file)
    var altered = boxed
    altered[altered.count-1] ^= 1
    try altered.write(to:file)
    test(try await call(screen).status==404,"damaged image rejected")
    try boxed.write(to:file)
    let extra = day.appendingPathComponent("keep.txt")
    try Data([123]).write(to:extra)
    test(try await call(face).data==jpg,"webcam round trip")
    test(try await call("/api/peeks",input).status==409,"daily limit")
    test(try await call("/api/peeks",["id":item,"action":"favorite","favorite":true]).json["favorite"] as? Bool == true,"favorite")
    test(try await call("/api/peeks",["id":item,"action":"caption","caption":"Changed"]).json["caption"] as? String == "Changed","edit")
    let after=try Archive(at:base,vault:Vault(testKey:fakeKey))
    test(try after.entries().first?.caption=="Changed","reload")
    test(try await call("/api/peeks",["id":item,"action":"share"]).status==400,"no sharing")
    test(try await call("/api/peeks",["id":item,"action":"delete"]).status==200,"delete")
    test(try await call(face).status==404,"removed image inaccessible")
    test(try after.entries().isEmpty,"both photos removed")
    test(try Data(contentsOf:extra)==Data([123]),"preserve unrelated file")
    test(try await call("/api/peeks",input).status==201,"reuse date with unrelated file")
    let replacement = try after.entries().first!
    test(try await call("/api/peeks",["id":replacement.id,"action":"delete"]).status==200,"remove replacement")
    try jpg.write(to:day.appendingPathComponent("face.jpg"))
    try large.write(to:day.appendingPathComponent("screen.jpg"))
    let legacy = day.appendingPathComponent("entry.json")
    try JSONEncoder().encode(replacement).write(to:legacy)
    test(try after.entries().first?.id == replacement.id,"legacy read")
    let upgrade = try await call("/api/peeks",["id":replacement.id,"action":"protect"])
    test(upgrade.status==200 && !fm.fileExists(atPath:legacy.path),"verified upgrade")
    test(try await call(upgrade.json["screen"] as! String).data==large,"upgrade kept screen")
    let first = credential
    credential = site.sessions.exchange(site.sessions.launch())!
    test(try await call("/api/lock",[:]).status == 200,"lock tab")
    test(try await call("/api/peeks").status == 401,"tab credential removed")
    credential = first
    test(try await call("/api/peeks").status == 200,"second tab remains usable")
    let outstanding = site.sessions.launch()
    site.revoke()
    test(site.sessions.exchange(outstanding)==nil,"revoke outstanding launch")
    test(try await call("/api/peeks").status==401,"lock ends session")
    test(try await call(upgrade.json["screen"] as! String).status==401,"lock ends image access")
    print("PASS — loopback, launch key, origin, both media, JPEG transfer, day limit, edits, restart, no sharing, deletion")
}
try site.start(port:0){ok in
    test(ok,"start local listener")
    if let fixture = fixture {
        try! site.launchURL.absoluteString.write(to: fixture.appendingPathComponent("url"), atomically:true, encoding:.utf8)
        return
    }
    Task {
        do {
            try await exercise();site.stop();try fm.removeItem(at:base);exit(0)
        }catch{print("Test failed",error.localizedDescription);exit(1)}
    }
}
dispatchMain()
