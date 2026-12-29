import Foundation

struct OllamaModelInfo: Identifiable, Hashable, Sendable {
    let name: String
    let sizeBytes: Int64

    var id: String { name }

    var formattedSize: String {
        let gb = Double(sizeBytes) / 1_073_741_824.0
        return String(format: "%.1f GB", gb)
    }
}

struct OllamaStreamUpdate: Sendable {
    let delta: String
    let done: Bool
    let evalCount: Int?
    let evalDurationNs: Int64?
}

enum OllamaError: LocalizedError {
    case invalidURL
    case unreachable(String)
    case httpError(Int, String)
    case decodingError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid Ollama server URL."
        case .unreachable(let detail):
            return "Cannot connect to local Ollama server. Make sure Ollama is running (`brew services start ollama` or `ollama serve`). Details: \(detail)"
        case .httpError(let code, let body):
            return "Ollama returned HTTP \(code): \(body)"
        case .decodingError(let detail):
            return "Failed to parse Ollama response: \(detail)"
        }
    }
}

actor OllamaClient {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 300
        config.timeoutIntervalForResource = 600
        self.session = URLSession(configuration: config)
    }

    func listModels(baseURL: String) async throws -> [OllamaModelInfo] {
        guard let url = URL(string: "\(baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")))/api/tags") else {
            throw OllamaError.invalidURL
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(from: url)
        } catch {
            throw OllamaError.unreachable(error.localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw OllamaError.httpError(http.statusCode, body)
        }

        struct TagsResponse: Decodable {
            struct ModelEntry: Decodable {
                let name: String
                let size: Int64?
            }
            let models: [ModelEntry]
        }

        do {
            let decoded = try JSONDecoder().decode(TagsResponse.self, from: data)
            return decoded.models.map { OllamaModelInfo(name: $0.name, sizeBytes: $0.size ?? 0) }
        } catch {
            throw OllamaError.decodingError(error.localizedDescription)
        }
    }

    func streamNote(
        baseURL: String,
        model: String,
        systemPrompt: String,
        userDictation: String,
        temperature: Double
    ) -> AsyncThrowingStream<OllamaStreamUpdate, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let trimmed = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                    guard let url = URL(string: "\(trimmed)/api/chat") else {
                        throw OllamaError.invalidURL
                    }

                    struct ChatMessage: Encodable {
                        let role: String
                        let content: String
                    }
                    struct ChatOptions: Encodable {
                        let temperature: Double
                        let num_ctx: Int
                        let top_p: Double
                    }
                    struct ChatRequest: Encodable {
                        let model: String
                        let messages: [ChatMessage]
                        let stream: Bool
                        let think: Bool
                        let options: ChatOptions
                    }

                    let payload = ChatRequest(
                        model: model,
                        messages: [
                            ChatMessage(role: "system", content: systemPrompt),
                            ChatMessage(
                                role: "user",
                                content: "Here is my raw clinical dictation. Please produce the completed CTU Admission Note following the template and instructions:\n\n\(userDictation)"
                            )
                        ],
                        stream: true,
                        think: false,
                        options: ChatOptions(
                            temperature: temperature,
                            num_ctx: 8192,
                            top_p: 0.9
                        )
                    )

                    var request = URLRequest(url: url)
                    request.httpMethod = "POST"
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.httpBody = try JSONEncoder().encode(payload)

                    let (bytes, response): (URLSession.AsyncBytes, URLResponse)
                    do {
                        (bytes, response) = try await self.session.bytes(for: request)
                    } catch {
                        throw OllamaError.unreachable(error.localizedDescription)
                    }

                    if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        var bodyText = ""
                        for try await line in bytes.lines {
                            bodyText += line
                        }
                        throw OllamaError.httpError(http.statusCode, bodyText)
                    }

                    struct StreamChunk: Decodable {
                        struct MessageChunk: Decodable {
                            let content: String?
                        }
                        let message: MessageChunk?
                        let done: Bool?
                        let eval_count: Int?
                        let eval_duration: Int64?
                    }

                    let decoder = JSONDecoder()
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleaned.isEmpty, let lineData = cleaned.data(using: .utf8) else { continue }

                        if let chunk = try? decoder.decode(StreamChunk.self, from: lineData) {
                            let update = OllamaStreamUpdate(
                                delta: chunk.message?.content ?? "",
                                done: chunk.done ?? false,
                                evalCount: chunk.eval_count,
                                evalDurationNs: chunk.eval_duration
                            )
                            continuation.yield(update)
                            if update.done {
                                break
                            }
                        }
                    }

                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}
