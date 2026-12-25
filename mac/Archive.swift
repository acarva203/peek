import Foundation

struct Entry: Codable {
    let id: String
    let day: String
    let taken: Int64
    let late: Int64
    var caption: String
    var favorite: Bool
}

struct WebResponse {
    var code: Int
    var type: String
    var data: Data
    init(_ code: Int, _ type:String, _ data:Data) {
        self.code=code;self.type=type;self.data=data
    }
    static func json(_ object:Any,_ code:Int=200)->WebResponse {
        WebResponse(code,"application/json; charset=utf-8",(try? JSONSerialization.data(withJSONObject:object)) ?? Data("{}".utf8))
    }
    static func error(_ text:String,_ status:Int=400)->WebResponse { .json(["error":text],status) }
}

final class Archive {
    let folder: URL
    private let fm = FileManager.default
    private var tickets=[String: URL]()
    private var byPath=[URL: String]()
    private let promptKey="peek.prompt.latest"
    private let vault: Vault
    private let names = ["face.jpg", "screen.jpg", "entry.json"]
    init(at folder: URL, vault: Vault = Vault()) throws {
        self.vault = vault
        self.folder=folder
        try fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try check(folder)
    }
    static func day(_ date:Date)->String {
        let c=Prompt.calendar.dateComponents([.year,.month,.day],from:date)
        return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)
    }
    private func check(_ url: URL) throws {
        if (try? fm.destinationOfSymbolicLink(atPath: url.path)) != nil { throw VaultError.unsafePath }
    }
    private func directory(_ day: String) throws -> URL {
        guard day.utf8.count == 10, day.range(of:"^[0-9]{4}-[0-9]{2}-[0-9]{2}$",options:.regularExpression) != nil else {
            throw VaultError.unsafePath
        }
        let dir = folder.appendingPathComponent(day)
        for path in [folder.deletingLastPathComponent(), folder, dir, dir.appendingPathComponent("sealed")] {
            try check(path)
        }
        return dir
    }
    private func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }
    private func encrypted(_ dir: URL) -> Bool { exists(dir.appendingPathComponent("sealed/entry.json.peek")) }
    func hasEntry(_ date: Date) -> Bool {
        guard let dir = try? directory(Self.day(date)) else { return false }
        return encrypted(dir) || exists(dir.appendingPathComponent("entry.json"))
    }
    private func readFile(_ url: URL) throws -> Data {
        try check(url)
        let attrs = try fm.attributesOfItem(atPath:url.path)
        guard attrs[.type] as? FileAttributeType == .typeRegular,
              let size = attrs[.size] as? NSNumber, size.intValue <= 5*1024*1024 else { throw VaultError.invalid }
        return try Data(contentsOf:url)
    }
    private func load(_ dir: URL, _ name: String) throws -> Data {
        if encrypted(dir) {
            let data = try readFile(dir.appendingPathComponent("sealed/"+name+".peek"))
            return try vault.open(data, context:dir.lastPathComponent+"/"+name)
        }
        return try readFile(dir.appendingPathComponent(name))
    }
    private func read(_ day:String) throws -> Entry? {
        guard day.utf8.count == 10, day.range(of:"^[0-9]{4}-[0-9]{2}-[0-9]{2}$",options:.regularExpression) != nil,
              let dir = try? directory(day), encrypted(dir) || exists(dir.appendingPathComponent("entry.json")) else {return nil}
        let data = try load(dir, "entry.json")
        guard let item = try? JSONDecoder().decode(Entry.self,from:data), item.day == day, !item.id.isEmpty else {
            throw VaultError.invalid
        }
        return item
    }
    func entries() throws ->[Entry] {
        try check(folder)
        return try fm.contentsOfDirectory(atPath:folder.path).sorted(by:>).compactMap(read)
    }
    // Publish the complete set together. No plaintext staging, even on first save.
    private func protect(_ dir: URL, face: Data, screen: Data, metadata: Data) throws {
        if !exists(dir) { try fm.createDirectory(at:dir,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700]) }
        let temp = dir.appendingPathComponent(".saving-"+UUID().uuidString)
        try fm.createDirectory(at:temp,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
        defer { if exists(temp) { try? fm.removeItem(at:temp) } }
        // Never issue a replacement key for a populated archive after key loss.
        let canCreate = try !fm.contentsOfDirectory(atPath:folder.path).contains { day in
            guard let path = try? directory(day) else { return false }
            return encrypted(path)
        }
        for (name, bytes) in zip(names, [face, screen, metadata]) {
            let context = dir.lastPathComponent+"/"+name
            let path = temp.appendingPathComponent(name+".peek")
            let sealed = try vault.seal(bytes, context:context, create:canCreate)
            try sealed.write(to:path,options:.atomic)
            guard try vault.open(readFile(path),context:context) == bytes else {throw VaultError.invalid}
        }
        try fm.moveItem(at:temp,to:dir.appendingPathComponent("sealed"))
    }
    private func removeFiles(_ dir:URL, sealed:Bool) throws {
        for name in names {
            let file = dir.appendingPathComponent(name+(sealed ? ".peek" : ""))
            try check(file)
            if exists(file) {
                guard try fm.attributesOfItem(atPath:file.path)[.type] as? FileAttributeType == .typeRegular else { throw VaultError.unsafePath }
                try fm.removeItem(at:file)
            }
        }
        // rmdir cannot remove a directory containing unrelated files.
        _ = rmdir(dir.path)
    }
    private func upgrade(_ dir:URL) throws {
        if !encrypted(dir) {
            try protect(dir,face:readFile(dir.appendingPathComponent("face.jpg")),
                        screen:readFile(dir.appendingPathComponent("screen.jpg")),
                        metadata:readFile(dir.appendingPathComponent("entry.json")))
        }
        // Also handles a crash between publication and removing the old copies.
        for name in names {
            let raw = dir.appendingPathComponent(name)
            if exists(raw) {
                guard try readFile(raw) == load(dir,name) else { throw VaultError.invalid }
            }
        }
        try removeFiles(dir,sealed:false)
    }
    func lock() {
        tickets.removeAll()
        byPath.removeAll()
        vault.clear()
    }
    private func ticket(_ file:URL)->String {
        if let t=byPath[file] {return t}
        let t="/photo/"+UUID().uuidString
        tickets[t]=file;byPath[file]=t
        return t
    }
    func getImage(_ path:String)->WebResponse{
        guard let url=tickets[path], let dir = try? directory(url.deletingLastPathComponent().lastPathComponent),
              let data=try? load(dir,url.lastPathComponent) else{return .error("Photo unavailable.",404)}
        return WebResponse(200,"image/jpeg",data)
    }
    func object(_ item:Entry)->[String:Any]{
        let dir=folder.appendingPathComponent(item.day)
        return ["legacy":exists(dir.appendingPathComponent("entry.json")),"id":item.id,"day":item.day,"caption":item.caption,"taken":item.taken,"late":item.late,"favorite":item.favorite,"face":ticket(dir.appendingPathComponent("face.jpg")),"screen":ticket(dir.appendingPathComponent("screen.jpg"))]
    }
    func promptTime(_ now:Date)->Int64 {
        guard let date = UserDefaults.standard.object(forKey:promptKey) as? Date, Prompt.calendar.isDate(now,inSameDayAs:date) else{return 0}
        return Int64(date.timeIntervalSince1970*1000)
    }
    func handle(_ method:String,_ path:String,_ bytes:Data) throws -> WebResponse {
        let now=Date()
        if path=="/api/prompt" {
            if method=="POST" && promptTime(now)==0 && !hasEntry(now) { UserDefaults.standard.set(now, forKey:promptKey) }
            return .json(["ring":promptTime(now),"saved":hasEntry(now),"day":Self.day(now)])
        }
        guard path=="/api/peeks" else{return .error("Not found.",404)}
        if method=="GET" { return .json(["posts":try entries().map(object)]) }
        guard method=="POST",let form=(try? JSONSerialization.jsonObject(with:bytes)) as? [String:Any],let action=form["action"] as? String else{return .error("Couldn’t read this request.")}
        let caption=String((form["caption"] as? String ?? "").prefix(180)).trimmingCharacters(in:.whitespacesAndNewlines)
        if action=="create" {
            guard let ms=Int64(form["taken"] as? String ?? "") else{return .error("Missing capture time.")}
            let taken=Date(timeIntervalSince1970:Double(ms)/1000)
            let day=Self.day(taken)
            guard abs(now.timeIntervalSince(taken))<48*3600, day==form["day"] as? String else{return .error("Check the date on this Mac and try again.")}
            guard !hasEntry(taken) else{return .error("There’s already a Peek for this day.",409)}
            func decode(_ key:String)->Data?{
                guard let photo=form[key] as? String,let blob=Data(base64Encoded:photo),blob.count>100,blob.count<=4*1024*1024,blob.prefix(3)==Data([255,216,255]),blob.suffix(2)==Data([255,217]) else{return nil}
                return blob
            }
            guard let face=decode("face"),let screen=decode("screen") else{return .error("Both a screenshot and a webcam photo are required.")}
            let trigger=promptTime(taken)
            let late=trigger>0 ? max(0,ms-trigger-120000):max(0,Int64(form["late"] as? String ?? "") ?? 0)
            let item=Entry(id:UUID().uuidString,day:day,taken:ms,late:late,caption:caption,favorite:false)
            let dir = try directory(day)
            guard !names.contains(where:{exists(dir.appendingPathComponent($0))}) else {return .error("Check the existing files for this date.",409)}
            try protect(dir,face:face,screen:screen,metadata:JSONEncoder().encode(item))
            return .json(object(item),201)
        }
        guard let id=form["id"] as? String, var item=try entries().first(where:{$0.id==id}) else{return .error("That Peek isn’t available.",404)}
        let dir = try directory(item.day)
        switch action{
        case "protect":
            try upgrade(dir)
            return .json(object(item))
        case "favorite": item.favorite=form["favorite"] as? Bool ?? item.favorite
        case "caption": item.caption=caption
        case "delete":
            let sealed = dir.appendingPathComponent("sealed")
            if exists(dir.appendingPathComponent("entry.json")) {try removeFiles(dir,sealed:false)}
            if encrypted(dir) {try removeFiles(sealed,sealed:true)}
            _ = rmdir(dir.path)
            for k in ["face.jpg","screen.jpg"] {
                if let old=byPath.removeValue(forKey:dir.appendingPathComponent(k)){tickets.removeValue(forKey:old)}
            }
            return .json(["ok":true])
        default:return .error("Unknown action.")
        }
        let metadata = try JSONEncoder().encode(item)
        if encrypted(dir) {
            if exists(dir.appendingPathComponent("entry.json")) {return .error("Finish protecting this memory first.",409)}
            try vault.seal(metadata,context:item.day+"/entry.json").write(to:dir.appendingPathComponent("sealed/entry.json.peek"),options:.atomic)
        } else {
            try metadata.write(to:dir.appendingPathComponent("entry.json"),options:.atomic)
        }
        return .json(object(item))
    }
}
