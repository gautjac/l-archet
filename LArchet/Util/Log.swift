import OSLog

enum Log {
    static let app = Logger(subsystem: "com.jac.LArchet", category: "app")
    static let audio = Logger(subsystem: "com.jac.LArchet", category: "audio")
    static let pencil = Logger(subsystem: "com.jac.LArchet", category: "pencil")
}
