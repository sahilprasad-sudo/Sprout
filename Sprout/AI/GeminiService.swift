import Foundation

/// Google Gemini `ChatModel` implementation (equivalent to `ChatGoogleGenerativeAI`),
/// supporting both text prompts and multimodal vision (parchi/fridge scanning).
struct GeminiService: ChatModel, Sendable {
    let provider: LLMProvider = .gemini
    private let modelName = "gemini-4-hydrogen"

    func invoke(systemPrompt: String, userPrompt: String) async throws -> String {
        let requestBody: [String: Any] = [
            "system_instruction": [
                "parts": [["text": systemPrompt]]
            ],
            "contents": [
                [
                    "role": "user",
                    "parts": [["text": userPrompt]]
                ]
            ],
            "generationConfig": [
                "temperature": 0.7,
                "responseMimeType": "application/json"
            ]
        ]

        return try await sendRequest(body: requestBody)
    }

    func invokeWithImage(
        systemPrompt: String,
        userPrompt: String,
        imageData: Data,
        mimeType: String = "image/jpeg"
    ) async throws -> String {
        let base64 = imageData.base64EncodedString()
        let requestBody: [String: Any] = [
            "system_instruction": [
                "parts": [["text": systemPrompt]]
            ],
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": userPrompt],
                        [
                            "inline_data": [
                                "mime_type": mimeType,
                                "data": base64
                            ]
                        ]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.3,
                "responseMimeType": "application/json"
            ]
        ]

        return try await sendRequest(body: requestBody)
    }

    private func sendRequest(body: [String: Any]) async throws -> String {
        guard let apiKey = EnvLoader.googleAPIKey, !apiKey.isEmpty else {
            throw AIError.missingAPIKey(.gemini)
        }

        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(modelName):generateContent?key=\(apiKey)") else {
            throw AIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIError.networkError("Invalid server response from Gemini.")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let errorText = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw AIError.networkError("Gemini API error (\(httpResponse.statusCode)): \(errorText)")
        }

        let decoded = try JSONDecoder().decode(GeminiAPIResponse.self, from: data)
        guard let text = decoded.candidates?.first?.content.parts.first?.text else {
            throw AIError.decodingFailed("No text returned by Gemini.")
        }
        return text
    }
}

private struct GeminiAPIResponse: Decodable {
    struct Candidate: Decodable {
        struct Content: Decodable {
            struct Part: Decodable {
                let text: String?
            }
            let parts: [Part]
        }
        let content: Content
    }
    let candidates: [Candidate]?
}
