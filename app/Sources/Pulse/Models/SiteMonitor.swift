import Foundation

enum HTTPMethod: String, Codable, CaseIterable, Equatable, Identifiable {
    case head = "HEAD"
    case get = "GET"
    case post = "POST"

    var id: String { rawValue }
}

struct HeaderEntry: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var value: String
}

enum ExtractionMode: String, Codable, CaseIterable, Equatable, Identifiable {
    case jsonPath
    case header
    case regex

    var id: String { rawValue }
}

struct ResponseMetadataExtraction: Codable, Equatable {
    var isEnabled: Bool
    var label: String
    var mode: ExtractionMode
    var pattern: String
}

struct SiteMonitor: Identifiable, Codable, Equatable {
    let id: UUID
    var url: URL
    var displayName: String
    var isEnabled: Bool
    var showInMenuBar: Bool
    var method: HTTPMethod
    var body: String
    var headers: [HeaderEntry]
    var allowInsecureSSL: Bool
    var thresholdMs: Int
    var keyword: String
    var responseMetadataExtraction: ResponseMetadataExtraction?
    var pausedUntil: Date?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        url: URL,
        displayName: String = "",
        isEnabled: Bool = true,
        showInMenuBar: Bool = true,
        method: HTTPMethod = .head,
        body: String = "",
        headers: [HeaderEntry] = [],
        allowInsecureSSL: Bool = false,
        thresholdMs: Int = 2000,
        keyword: String = "",
        responseMetadataExtraction: ResponseMetadataExtraction? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.displayName = displayName
        self.isEnabled = isEnabled
        self.showInMenuBar = showInMenuBar
        self.method = method
        self.body = body
        self.headers = headers
        self.allowInsecureSSL = allowInsecureSSL
        self.thresholdMs = thresholdMs
        self.keyword = keyword
        self.responseMetadataExtraction = responseMetadataExtraction
        self.pausedUntil = nil
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, url, displayName, isEnabled, showInMenuBar, method, body, headers
        case allowInsecureSSL, thresholdMs, keyword, responseMetadataExtraction, pausedUntil, createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        url = try container.decode(URL.self, forKey: .url)
        displayName = try container.decode(String.self, forKey: .displayName)
        isEnabled = try container.decode(Bool.self, forKey: .isEnabled)
        showInMenuBar = try container.decodeIfPresent(Bool.self, forKey: .showInMenuBar) ?? true
        method = try container.decode(HTTPMethod.self, forKey: .method)
        body = try container.decode(String.self, forKey: .body)
        headers = try container.decode([HeaderEntry].self, forKey: .headers)
        allowInsecureSSL = try container.decode(Bool.self, forKey: .allowInsecureSSL)
        thresholdMs = try container.decode(Int.self, forKey: .thresholdMs)
        keyword = try container.decode(String.self, forKey: .keyword)
        responseMetadataExtraction = try container.decodeIfPresent(ResponseMetadataExtraction.self, forKey: .responseMetadataExtraction)
        pausedUntil = try container.decodeIfPresent(Date.self, forKey: .pausedUntil)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
    }

    func isTemporarilyPaused(at date: Date = Date()) -> Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > date
    }

    var nameOrHost: String {
        if !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return displayName
        }
        return url.host ?? url.absoluteString
    }
}
