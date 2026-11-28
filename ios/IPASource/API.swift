import Foundation

enum APIError: LocalizedError {
    case noServer, badURL, server(String)
    var errorDescription: String? {
        switch self {
        case .noServer: return "أدخل رابط السيرفر في الإعدادات"
        case .badURL: return "رابط غير صحيح"
        case .server(let m): return m
        }
    }
}

enum API {
    static var base: String {
        (UserDefaults.standard.string(forKey: "serverURL") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
    static var key: String { UserDefaults.standard.string(forKey: "apiKey") ?? "" }

    static func enc(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? s
    }

    static func req(_ path: String, _ method: String = "GET", json: [String: Any]? = nil) throws -> URLRequest {
        guard !base.isEmpty else { throw APIError.noServer }
        guard let url = URL(string: base + path) else { throw APIError.badURL }
        var r = URLRequest(url: url)
        r.httpMethod = method
        r.timeoutInterval = 60
        r.setValue(key, forHTTPHeaderField: "X-API-Key")
        if let json = json {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        return r
    }

    static func check(_ resp: URLResponse, _ data: Data) throws {
        guard let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) else { return }
        let msg = (try? JSONDecoder().decode([String: String].self, from: data))?["detail"]
        throw APIError.server(msg ?? "خطأ من السيرفر (\(h.statusCode))")
    }

    static func send<T: Decodable>(_ r: URLRequest, _ type: T.Type) async throws -> T {
        let (d, resp) = try await URLSession.shared.data(for: r)
        try check(resp, d)
        return try JSONDecoder().decode(T.self, from: d)
    }

    static func obj(_ r: URLRequest) async throws -> [String: Any] {
        let (d, resp) = try await URLSession.shared.data(for: r)
        try check(resp, d)
        return (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) ?? [:]
    }

    // MARK: Apps
    static func apps() async throws -> [AppItem] {
        try await send(try req("/api/apps"), [AppItem].self)
    }

    static func updateApp(_ a: AppItem) async throws -> AppItem {
        let j: [String: Any] = [
            "name": a.name,
            "developerName": a.developerName ?? "",
            "subtitle": a.subtitle ?? "",
            "localizedDescription": a.localizedDescription ?? "",
            "iconURL": a.iconURL ?? "",
            "tintColor": a.tintColor ?? "",
        ]
        return try await send(try req("/api/apps/\(enc(a.bundleIdentifier))", "PUT", json: j), AppItem.self)
    }

    static func deleteApp(_ bundle: String) async throws {
        _ = try await obj(try req("/api/apps/\(enc(bundle))", "DELETE"))
    }

    static func deleteVersion(_ bundle: String, _ version: String) async throws {
        _ = try await obj(try req("/api/apps/\(enc(bundle))/versions/\(enc(version))", "DELETE"))
    }

    static func upload(_ file: URL) async throws -> AppItem {
        guard !base.isEmpty else { throw APIError.noServer }
        var c = URLComponents(string: base + "/api/upload")
        c?.queryItems = [URLQueryItem(name: "filename", value: file.lastPathComponent)]
        guard let url = c?.url else { throw APIError.badURL }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.timeoutInterval = 3600
        r.setValue(key, forHTTPHeaderField: "X-API-Key")
        r.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        let (d, resp) = try await URLSession.shared.upload(for: r, fromFile: file)
        try check(resp, d)
        return try JSONDecoder().decode(AppItem.self, from: d)
    }

    // MARK: Channel
    static func scan(link: String, limit: Int, onlyNew: Bool) async throws {
        _ = try await obj(try req("/api/channel/scan", "POST",
                                  json: ["link": link, "limit": limit, "only_new": onlyNew]))
    }

    static func jobs() async throws -> [Job] {
        try await send(try req("/api/jobs"), [Job].self)
    }

    // MARK: Telegram login
    static func tgStatus() async throws -> Bool {
        let o = try await obj(try req("/api/tg/status"))
        return o["authorized"] as? Bool ?? false
    }

    static func sendCode(phone: String) async throws {
        _ = try await obj(try req("/api/tg/send-code", "POST", json: ["phone": phone]))
    }

    static func verify(code: String, password: String) async throws {
        var j: [String: Any] = ["code": code]
        if !password.isEmpty { j["password"] = password }
        _ = try await obj(try req("/api/tg/verify", "POST", json: j))
    }

    // MARK: Source info
    static func source() async throws -> SourceInfo {
        try await send(try req("/api/source"), SourceInfo.self)
    }

    static func saveSource(_ s: SourceInfo) async throws {
        _ = try await obj(try req("/api/source", "PUT", json: [
            "name": s.name, "identifier": s.identifier, "subtitle": s.subtitle,
            "description": s.description, "iconURL": s.iconURL,
        ]))
    }
}
