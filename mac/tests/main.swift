import Foundation
import Network

let fm=FileManager.default
let base=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let archive=try Archive(at:base)
let site=LocalSite(archive:archive,contents:URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
func test(_ ok:Bool,_ name:String){
    if !ok {print("FAIL",name);exit(1)}
}
struct Reply{let data:Data;let status:Int
    var json:[String:Any]{(try? JSONSerialization.jsonObject(with:data) as? [String:Any]) ?? [:]}}
func call(_ path:String,_ body:[String:Any]?=nil,_ auth:Bool=true,_ origin:String?=nil) async throws ->Reply{
    var request=URLRequest(url:URL(string:site.origin+path)!)
    request.timeoutInterval=10
    if auth {request.setValue(site.key,forHTTPHeaderField:"x-peek")}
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
    test(try await call(screen).data==large && fm.fileExists(atPath:base.appendingPathComponent(Archive.day(date)+"/screen.jpg").path),"screen round trip")
    test(try await call(face).data==jpg,"webcam round trip")
    test(try await call("/api/peeks",input).status==409,"daily limit")
    test(try await call("/api/peeks",["id":item,"action":"favorite","favorite":true]).json["favorite"] as? Bool == true,"favorite")
    test(try await call("/api/peeks",["id":item,"action":"caption","caption":"Changed"]).json["caption"] as? String == "Changed","edit")
    let after=try Archive(at:base)
    test(try after.entries().first?.caption=="Changed","reload")
    test(try await call("/api/peeks",["id":item,"action":"share"]).status==400,"no sharing")
    test(try await call("/api/peeks",["id":item,"action":"delete"]).status==200,"delete")
    test(try await call(face).status==404,"removed image inaccessible")
    test(try after.entries().isEmpty,"both photos removed")
    test(try fm.contentsOfDirectory(atPath:base.path).isEmpty,"no residual files")
    print("PASS — loopback, launch key, origin, both media, JPEG transfer, day limit, edits, restart, no sharing, deletion")
}
try site.start(port:0){ok in
    test(ok,"start local listener")
    Task {
        do {
            try await exercise();site.stop();try fm.removeItem(at:base);exit(0)
        }catch{print("Test failed",error.localizedDescription);exit(1)}
    }
}
dispatchMain()
