import Foundation

struct Prompt {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }
    static func dayNumber(_ time: Date) -> Int {
        let cal = calendar
        let parts = cal.dateComponents([.year,.month,.day], from: time)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        return Int(floor(utc.date(from: parts)!.timeIntervalSince1970 / 86400))
    }
    static func target(_ time: Date) -> Date {
        let seed = sin(Double(dayNumber(time)) * 12.9898 + 78.233) * 43758.5453
        let minutes = 540 + Int(floor((seed - floor(seed)) * 690))
        return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: time)!
    }
    static func canPrompt(_ now: Date, last: Date?, open: Bool, awake: Bool, unlocked: Bool, active: Bool) -> Bool {
        guard open, awake, unlocked, active, now >= target(now) else { return false }
        return last.map { !calendar.isDate(now, inSameDayAs: $0) } ?? true
    }
    static func remaining(_ now: Date, since: Date) -> Int {
        return max(0, min(120, Int(ceil(since.addingTimeInterval(120).timeIntervalSince(now)))))
    }
    static func tests() {
        let day = Date(timeIntervalSince1970: 1797904500)
        let targetTime = target(day)
        for offset in 0..<730 {
            let d = calendar.date(byAdding: .day, value:offset, to: day)!
            let t = target(d)
            let minutes = calendar.component(.hour, from:t) * 60 + calendar.component(.minute, from:t)
            precondition(calendar.isDate(t, inSameDayAs:d) && minutes>=540 && minutes<1230)
        }
        func eligible(_ t: Date, _ open: Bool = true, _ awake: Bool = true, _ unlocked: Bool = true, _ active: Bool = true, last:Date? = nil) -> Bool {
            return canPrompt(t,last:last,open:open,awake:awake,unlocked:unlocked,active:active)
        }
        precondition(!eligible(targetTime.addingTimeInterval(-1)))
        precondition(!eligible(targetTime,false) && !eligible(targetTime,true,false))
        precondition(!eligible(targetTime,true,true,false) && !eligible(targetTime,true,true,true,false))
        let afterOpening = targetTime.addingTimeInterval(600)
        precondition(eligible(afterOpening))
        precondition(!eligible(afterOpening.addingTimeInterval(30), last:afterOpening))
        precondition(remaining(afterOpening,since:afterOpening)==120)
        precondition(remaining(afterOpening.addingTimeInterval(119),since:afterOpening)==1)
        precondition(remaining(afterOpening.addingTimeInterval(130),since:afterOpening)==0)
        print("OK — 730 dates, closed lid, sleeping display, locked and idle sessions, waking late, one prompt per day, two-minute boundary.")
    }
}
