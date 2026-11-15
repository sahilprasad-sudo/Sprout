import Foundation

/// OpenAI `ChatModel` implementation (equivalent to `ChatOpenAI(model="gpt-4o-mini")`).
struct OpenAIService: ChatModel, Sendable {
    let provider: LLMProvider = .openAI
    private let modelName = "gpt-4o-mini"

    func invoke(systemPrompt: String, userPrompt: String) async throws -> String {
        guard let apiKey = EnvLoader.openAIKey, !apiKey.isEmpty else {
            throw AIError.missingAPIKey(.openAI)
        }

        guard let url = URL(string: "https://api.openai.com/v1/chat/completions") else {
            throw AIError.invalidURL
        }

        let requestBody: [String: Any] = [
            "model": modelName,
            "temperature": 0.7,
            "response_format": ["type": "json_object"],
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIError.networkError("Invalid server response from OpenAI.")
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let errorText = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw AIError.networkError("OpenAI API error (\(httpResponse.statusCode)): \(errorText)")
        }

        let decoded = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
        guard let text = decoded.choices.first?.message.content else {
            throw AIError.decodingFailed("No content returned by OpenAI.")
        }
        return text
    }
}

private struct OpenAIChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let content: String?
        }
        let message: Message
    }
    let choices: [Choice]
}
