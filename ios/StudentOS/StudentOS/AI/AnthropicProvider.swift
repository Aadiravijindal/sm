import Foundation

/// Cloud provider backed by the Anthropic Messages API.
///
/// The API key lives in the Keychain and never in the snapshot, and nothing is
/// sent unless the user's `ProcessingLocation` allows it.
struct AnthropicProvider: AIProvider {
    let identifier = "anthropic"
    var baseURL: String
    var defaultModel: String
    var apiKeyProvider: @Sendable () -> String?
    var session: URLSession

    init(
        baseURL: String = "https://api.anthropic.com",
        defaultModel: String = "claude-sonnet-5",
        apiKeyProvider: @escaping @Sendable () -> String? = { KeyStore.secret(for: "anthropic") },
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.defaultModel = defaultModel
        self.apiKeyProvider = apiKeyProvider
        self.session = session
    }

    var isAvailable: Bool { apiKeyProvider()?.isEmpty == false }

    func complete(_ request: AIRequest) async throws -> AIResponse {
        guard let apiKey = apiKeyProvider(), !apiKey.isEmpty else { throw AIError.notConfigured }
        guard let url = URL(string: baseURL + "/v1/messages") else { throw AIError.notConfigured }

        var body: [String: JSONValue] = [
            "model": .string(request.model ?? defaultModel),
            "max_tokens": .integer(request.maxTokens),
            "temperature": .number(request.temperature),
            "system": .string(request.system),
            "messages": .array(request.messages.map(Self.encode))
        ]
        if !request.tools.isEmpty {
            body["tools"] = .array(request.tools.map { tool in
                .object([
                    "name": .string(tool.name),
                    "description": .string(tool.description),
                    "input_schema": .object(tool.schema)
                ])
            })
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        urlRequest.timeoutInterval = 90
        urlRequest.httpBody = try JSONEncoder().encode(JSONValue.object(body))

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch is CancellationError {
            throw AIError.cancelled
        } catch {
            throw AIError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else { throw AIError.badResponse("No HTTP response") }
        if http.statusCode == 429 { throw AIError.rateLimited }
        guard (200..<300).contains(http.statusCode) else {
            let message = JSONValue.from(data)?["error"]?["message"]?.stringValue
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \(http.statusCode)"
            throw AIError.transport(message)
        }

        guard let json = JSONValue.from(data) else { throw AIError.badResponse("Unparseable body") }
        var text = ""
        var calls: [AIToolCall] = []
        for part in json["content"]?.arrayValue ?? [] {
            switch part["type"]?.stringValue {
            case "text":
                text += part["text"]?.stringValue ?? ""
            case "tool_use":
                calls.append(AIToolCall(
                    id: part["id"]?.stringValue ?? UUID().uuidString,
                    name: part["name"]?.stringValue ?? "",
                    arguments: part["input"] ?? .object([:])
                ))
            default:
                break
            }
        }

        return AIResponse(
            text: text,
            toolCalls: calls,
            model: json["model"]?.stringValue ?? "",
            stopReason: json["stop_reason"]?.stringValue ?? ""
        )
    }

    private static func encode(_ message: AIMessage) -> JSONValue {
        if message.toolResults.isEmpty {
            return .object([
                "role": .string(message.role.rawValue),
                "content": .array([.object(["type": .string("text"), "text": .string(message.text)])])
            ])
        }
        var content: [JSONValue] = message.toolResults.map { result in
            .object([
                "type": .string("tool_result"),
                "tool_use_id": .string(result.callID),
                "content": .string(result.content),
                "is_error": .bool(result.isError)
            ])
        }
        if !message.text.isEmpty {
            content.append(.object(["type": .string("text"), "text": .string(message.text)]))
        }
        return .object([
            "role": .string(message.role.rawValue),
            "content": .array(content)
        ])
    }
}
