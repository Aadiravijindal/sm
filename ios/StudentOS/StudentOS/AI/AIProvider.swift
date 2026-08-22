import Foundation

/// A model-agnostic chat interface with tool use.
///
/// Two implementations ship: `AnthropicProvider` (cloud, high quality) and
/// `OnDeviceProvider` (deterministic, private, always available). The app is
/// fully functional with the second one — the cloud only makes it better.
protocol AIProvider: Sendable {
    var identifier: String { get }
    var isAvailable: Bool { get }
    func complete(_ request: AIRequest) async throws -> AIResponse
}

struct AIRequest: Sendable {
    var system: String
    var messages: [AIMessage]
    var tools: [AITool]
    var maxTokens: Int = 2048
    var temperature: Double = 0.4
    var model: String?
    /// Set when the caller needs a JSON object back matching a named shape.
    var jsonSchemaName: String?
}

struct AIMessage: Sendable, Hashable {
    enum Role: String, Sendable { case user, assistant }
    var role: Role
    var text: String
    /// Results of tools the assistant asked for on the previous turn.
    var toolResults: [AIToolResult] = []
}

struct AIResponse: Sendable {
    var text: String
    var toolCalls: [AIToolCall] = []
    var model: String = ""
    var stopReason: String = ""
}

struct AITool: Sendable, Hashable {
    var name: String
    var description: String
    /// JSON Schema for the tool's input.
    var schema: [String: JSONValue]
}

struct AIToolCall: Sendable, Hashable, Identifiable {
    var id: String
    var name: String
    var arguments: JSONValue
}

struct AIToolResult: Sendable, Hashable {
    var callID: String
    var content: String
    var isError: Bool = false
}

enum AIError: Error, LocalizedError {
    case notConfigured
    case consentRequired
    case transport(String)
    case badResponse(String)
    case rateLimited
    case cancelled

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "No AI provider is configured. Add a key in Settings, or keep using on-device planning."
        case .consentRequired: return "This needs to send data to the cloud, and you've asked to be consulted first."
        case .transport(let m): return m
        case .badResponse(let m): return "The model returned something unexpected: \(m)"
        case .rateLimited: return "The AI provider is rate limiting. Try again shortly."
        case .cancelled: return "Cancelled."
        }
    }
}

/// A minimal JSON value type so tool schemas and arguments can be expressed
/// without dragging in a dependency.
indirect enum JSONValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case integer(Int)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null; return }
        if let v = try? container.decode(Bool.self) { self = .bool(v); return }
        if let v = try? container.decode(Int.self) { self = .integer(v); return }
        if let v = try? container.decode(Double.self) { self = .number(v); return }
        if let v = try? container.decode(String.self) { self = .string(v); return }
        if let v = try? container.decode([JSONValue].self) { self = .array(v); return }
        if let v = try? container.decode([String: JSONValue].self) { self = .object(v); return }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let v): try container.encode(v)
        case .number(let v): try container.encode(v)
        case .integer(let v): try container.encode(v)
        case .bool(let v): try container.encode(v)
        case .array(let v): try container.encode(v)
        case .object(let v): try container.encode(v)
        case .null: try container.encodeNil()
        }
    }

    subscript(key: String) -> JSONValue? {
        if case let .object(dict) = self { return dict[key] }
        return nil
    }

    var stringValue: String? {
        switch self {
        case .string(let v): return v
        case .integer(let v): return String(v)
        case .number(let v): return String(v)
        case .bool(let v): return String(v)
        default: return nil
        }
    }

    var intValue: Int? {
        switch self {
        case .integer(let v): return v
        case .number(let v): return Int(v)
        case .string(let v): return Int(v)
        default: return nil
        }
    }

    var doubleValue: Double? {
        switch self {
        case .number(let v): return v
        case .integer(let v): return Double(v)
        case .string(let v): return Double(v)
        default: return nil
        }
    }

    var boolValue: Bool? {
        switch self {
        case .bool(let v): return v
        case .string(let v): return ["true", "yes", "1"].contains(v.lowercased())
        case .integer(let v): return v != 0
        default: return nil
        }
    }

    var arrayValue: [JSONValue]? {
        if case let .array(v) = self { return v }
        return nil
    }

    var objectValue: [String: JSONValue]? {
        if case let .object(v) = self { return v }
        return nil
    }

    var dateValue: Date? {
        guard let s = stringValue else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: s) { return d }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: s) { return d }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            f.dateFormat = format
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    func prettyString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(self), let s = String(data: data, encoding: .utf8) else { return "{}" }
        return s
    }

    static func from(_ data: Data) -> JSONValue? {
        try? JSONDecoder().decode(JSONValue.self, from: data)
    }
}

/// Convenience builders for tool schemas.
enum Schema {
    static func object(_ properties: [String: JSONValue], required: [String] = []) -> [String: JSONValue] {
        [
            "type": .string("object"),
            "properties": .object(properties),
            "required": .array(required.map { .string($0) })
        ]
    }

    static func string(_ description: String, enumValues: [String]? = nil) -> JSONValue {
        var dict: [String: JSONValue] = ["type": .string("string"), "description": .string(description)]
        if let enumValues { dict["enum"] = .array(enumValues.map { .string($0) }) }
        return .object(dict)
    }

    static func integer(_ description: String) -> JSONValue {
        .object(["type": .string("integer"), "description": .string(description)])
    }

    static func number(_ description: String) -> JSONValue {
        .object(["type": .string("number"), "description": .string(description)])
    }

    static func boolean(_ description: String) -> JSONValue {
        .object(["type": .string("boolean"), "description": .string(description)])
    }

    static func array(of item: JSONValue, description: String) -> JSONValue {
        .object(["type": .string("array"), "items": item, "description": .string(description)])
    }
}
