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
    init(at folder:URL) throws {
        self.folder=folder
        try fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    }
    static func day(_ date:Date)->String {
        let c=Prompt.calendar.dateComponents([.year,.month,.day],from:date)
        return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)
    }
    func hasEntry(_ date:Date)->Bool {
        fm.fileExists(atPath:folder.appendingPathComponent(Self.day(date)+"/entry.json").path)
    }
    func read(_ day:String)->Entry? {
        guard day.utf8.count == 10, day.range(of:"^[0-9]{4}-[0-9]{2}-[0-9]{2}$",options:.regularExpression) != nil,
            let data=try? Data(contentsOf:folder.appendingPathComponent(day+"/entry.json")),
            let item=try? JSONDecoder().decode(Entry.self, from:data),item.day==day else {return nil}
        return item
    }
    func entries() throws ->[Entry] {
        try fm.contentsOfDirectory(atPath:folder.path).sorted(by:>).compactMap(read)
    }
    private func ticket(_ file:URL)->String {
        if let t=byPath[file] {return t}
        let t="/photo/"+UUID().uuidString
        tickets[t]=file;byPath[file]=t
        return t
    }
    func getImage(_ path:String)->WebResponse{
        guard let url=tickets[path],let data=try? Data(contentsOf:url) else{return .error("Photo unavailable.",404)}
        return WebResponse(200,"image/jpeg",data)
    }
    func object(_ item:Entry)->[String:Any]{
        let dir=folder.appendingPathComponent(item.day)
        return ["id":item.id,"day":item.day,"caption":item.caption,"taken":item.taken,"late":item.late,"favorite":item.favorite,"face":ticket(dir.appendingPathComponent("face.jpg")),"screen":ticket(dir.appendingPathComponent("screen.jpg"))]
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
            let temp=folder.appendingPathComponent(".saving-"+item.id)
            try fm.createDirectory(at:temp,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700])
            defer{if fm.fileExists(atPath:temp.path){try? fm.removeItem(at:temp)}}
            try face.write(to:temp.appendingPathComponent("face.jpg"),options:.atomic)
            try screen.write(to:temp.appendingPathComponent("screen.jpg"),options:.atomic)
            try JSONEncoder().encode(item).write(to:temp.appendingPathComponent("entry.json"),options:.atomic)
            try fm.moveItem(at:temp,to:folder.appendingPathComponent(day))
            return .json(object(item),201)
        }
        guard let id=form["id"] as? String, var item=try entries().first(where:{$0.id==id}) else{return .error("That Peek isn’t available.",404)}
        let dir=folder.appendingPathComponent(item.day)
        switch action{
        case "favorite": item.favorite=form["favorite"] as? Bool ?? item.favorite
        case "caption": item.caption=caption
        case "delete":
            try fm.removeItem(at:dir)
            for k in ["face.jpg","screen.jpg"] {
                if let old=byPath.removeValue(forKey:dir.appendingPathComponent(k)){tickets.removeValue(forKey:old)}
            }
            return .json(["ok":true])
        default:return .error("Unknown action.")
        }
        try JSONEncoder().encode(item).write(to:dir.appendingPathComponent("entry.json"),options:.atomic)
        return .json(object(item))
    }
}
