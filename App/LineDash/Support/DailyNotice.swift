import UserNotifications

/// "Today's course is ready": one local notification a day. Permission is asked only after the first endless run.
enum DailyNotice {
    static let hour = 18   // local time; the course itself changes at 5:00 JST
    static let id = "nazotterun.daily"

    static func afterEndlessRun() {
        let c = UNUserNotificationCenter.current()
        c.getNotificationSettings { s in
            switch s.authorizationStatus {
            case .notDetermined:
                c.requestAuthorization(options: [.alert, .sound]) { ok, _ in if ok { schedule() } }
            case .authorized, .provisional, .ephemeral: schedule()
            default: break
            }
        }
    }

    static func schedule() {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "今日のコース")
        content.body = String(localized: "エンドレスのコースが新しくなった。今日の1位をねらおう")
        var when = DateComponents(); when.hour = hour; when.minute = 0
        let req = UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true))
        UNUserNotificationCenter.current().add(req)
    }
}
