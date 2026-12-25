import Foundation
import Network

private let responseCodes:[Int:String]=[200:"OK",201:"Created",400:"Bad Request",401:"Unauthorized",403:"Forbidden",404:"Not Found",405:"Method Not Allowed",409:"Conflict",413:"Payload Too Large",500:"Error"]
private let limit=12*1024*1024
private let split=Data([13,10,13,10])

final class LocalSite {
    let archive: Archive
    let contents: URL
    let queue = DispatchQueue(label:"local.peek.web")
    let sessions = Sessions()
    private var listener:NWListener?
    private(set) var origin=""
    var launchURL:URL { URL(string:origin+"/#open="+sessions.launch())! }
    init(archive:Archive,contents:URL){self.archive=archive;self.contents=contents}
    func start(port:UInt16=47631,done:@escaping (Bool)->Void) throws {
        let params=NWParameters.tcp
        params.requiredInterfaceType = .loopback
        params.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:NWEndpoint.Port(rawValue:port)!)
        params.allowLocalEndpointReuse = false
        let service=try NWListener(using:params)
        listener=service
        service.newConnectionHandler={[weak self] conn in
            guard let self=self else{conn.cancel();return}
            let http=HTTPConnection(conn,self)
            http.begin()
        }
        service.stateUpdateHandler={[weak self,weak service] state in
            guard let self=self,let service=service else{return}
            switch state {
            case .ready:
                guard let p=service.port else {return}
                self.origin="http://127.0.0.1:"+String(p.rawValue)
                DispatchQueue.main.async{done(true)}
            case .failed:
                service.cancel()
                if port != 0 {do{try self.start(port:0,done:done)}catch{DispatchQueue.main.async{done(false)}}}
                else{DispatchQueue.main.async{done(false)}}
            default:break
            }
        }
        service.start(queue:queue)
    }
    func revoke() { sessions.revoke(); queue.async { [weak self] in self?.archive.lock() } }
    func stop(){revoke(); listener?.cancel()}
    func reply(_ method:String,_ path:String,_ headers:[String:String],_ body:Data)->WebResponse{
        guard "http://"+(headers["host"] ?? "")==origin,
            headers["origin"]==nil || headers["origin"]==origin,
            !["cross-site","same-site"].contains(headers["sec-fetch-site"] ?? "") else {return .error("This request is not from Peek.",403)}
        guard method=="GET" || method=="POST" else{return .error("Method unavailable.",405)}
        let credential = headers["x-peek"] ?? ""
        if path == "/api/session", method == "POST", let key = sessions.exchange(credential) {
            return .json(["session":key])
        }
        if path.hasPrefix("/api/") || path.hasPrefix("/photo/") {
            guard sessions.valid(credential, active: headers["x-peek-active"] == "1") else {
                return .error("Open Peek from your Mac menu bar to reconnect.",401)
            }
        }
        if path == "/api/lock", method == "POST" {
            sessions.close(credential)
            return .json(["ok":true])
        }
        if path.hasPrefix("/api/") {
            if method == "POST" && !(headers["content-type"] ?? "").lowercased().hasPrefix("application/json") {
                return .error("Expected JSON.",400)
            }
            do {return try archive.handle(method,path,body)}catch is VaultError {return .error("Couldn’t unlock a memory. Check your Mac login Keychain and the archive files.",500)}catch{return .error("Couldn’t access the local archive. Check your Mac’s free space and try again.",500)}
        }
        guard method=="GET" else{return .error("Not found.",404)}
        if path.hasPrefix("/photo/"){return archive.getImage(path)}
        let name=path=="/" ? "index.html" : String(path.dropFirst())
        let mime=["html":"text/html; charset=utf-8","css":"text/css","js":"text/javascript","woff2":"font/woff2","webp":"image/webp","svg":"image/svg+xml","jpg":"image/jpeg","txt":"text/plain; charset=utf-8"]
        let ext=(name as NSString).pathExtension
        guard let type=mime[ext],name.range(of:"^(?:examples/|fonts/)?[a-zA-Z0-9_-]+[.][a-zA-Z0-9]+$",options:.regularExpression) != nil,
              let body=try? Data(contentsOf:contents.appendingPathComponent(name)) else{return .error("Not found.",404)}
        return WebResponse(200,type,body)
    }
}
private final class HTTPConnection {
    let connection:NWConnection
    let server:LocalSite
    var input=Data()
    var head:Int?
    var verb="",path="",headers=[String:String](),length=0
    init(_ conn:NWConnection,_ site:LocalSite){connection=conn;server=site}
    func begin(){
        connection.start(queue:server.queue)
        server.queue.asyncAfter(deadline:.now()+30){[weak self] in self?.connection.cancel()}
        receive()
    }
    func receive(){
        connection.receive(minimumIncompleteLength:1,maximumLength:131072){[self] data,_,complete,error in
            if let data=data {input.append(data)}
            if error != nil {connection.cancel();return}
            if input.count>limit+32768{send(.error("File too large.",413));return}
            if head==nil {
                if let div=input.range(of:split){
                    guard div.lowerBound<32768,let text=String(data:input.prefix(div.lowerBound),encoding:.utf8) else{send(.error("Invalid headers."));return}
                    head=div.upperBound
                    let lines=text.components(separatedBy:"\r\n")
                    let first=lines[0].components(separatedBy:" ")
                    guard first.count==3,first[1].hasPrefix("/") else{send(.error("Invalid request."));return}
                    verb=first[0];path=String(first[1].prefix(while:{$0 != "?"}))
                    for line in lines.dropFirst(){
                        guard let colon=line.firstIndex(of:":") else{send(.error("Invalid request."));return}
                        let k=String(line[..<colon]).lowercased()
                        if headers[k] != nil { send(.error("Duplicate header.",400)); return }
                        headers[k]=String(line[line.index(after:colon)...]).trimmingCharacters(in:.whitespaces)
                    }
                    guard headers["transfer-encoding"]==nil,let n=Int(headers["content-length"] ?? "0"),n>=0,n<=limit else{send(.error("Invalid content size.",413));return}
                    length=n
                }else if input.count>32768{send(.error("Invalid headers."));return}
            }
            if let start=head,input.count>=start+length{
                send(server.reply(verb,path,headers,input.subdata(in:start..<(start+length))));return
            }
            if complete{connection.cancel();return}
            receive()
        }
    }
    func send(_ response:WebResponse){
        let info=[
            "HTTP/1.1 "+String(response.code)+" "+(responseCodes[response.code] ?? "Error"),
            "Content-Type: "+response.type,"Content-Length: "+String(response.data.count),
            "Connection: close","Cache-Control: no-store, private","Referrer-Policy: no-referrer",
            "X-Content-Type-Options: nosniff","X-Frame-Options: DENY","Cross-Origin-Resource-Policy: same-origin",
            "Permissions-Policy: camera=(self), display-capture=(self), microphone=(), geolocation=()",
            "Content-Security-Policy: default-src 'self'; img-src 'self' blob:; media-src 'self' blob:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; object-src 'none'; form-action 'none'"
        ].joined(separator:"\r\n")+"\r\n\r\n"
        var data=Data(info.utf8);data.append(response.data)
        connection.send(content:data,completion:.contentProcessed{[self] _ in connection.cancel()})
    }
}
