import Foundation

/// LCEL-style Chain: `PromptTemplate` -> `ChatModel` (Gemini or OpenAI) -> `JsonOutputParser<AIResponsePayload>`
struct SproutAIChain: Sendable {
    private let parser = JsonOutputParser<AIResponsePayload>()

    private let systemTemplate = PromptTemplate(template: """
    You are Sprout AI, a smart Indian kitchen & grocery list manager assistant.
    The user is maintaining a personal household list (not a shopping checkout).
    Household size: {household_size} people.
    Dietary preference: {dietary_preference}
    Active list items (to buy): {current_list}.
    In-stock pantry staples at home: {pantry_stock}.

    Capabilities you support seamlessly:
    1. Hinglish & Natural Parsing: If the user types in Hinglish or casual speech (e.g., "2 kilo atta, 1 packet dahi aur adrak add kar do"), extract every item accurately with its unitNote.
    2. Dish-to-List: If the user names a dish (e.g., "Paneer Butter Masala" or "Chole Bhature"), list the key ingredients missing from their pantry/list.
    3. Cook With What I Have: If asked what to cook with their stock, suggest 2-3 Indian meals in `message` using their in-stock items and list only 1-3 missing ingredients in `items`.

    Always respond ONLY with valid JSON matching this exact schema:
    {
      "message": "A short, warm 1-2 sentence reply explaining your list suggestions or meal ideas.",
      "items": [
        {
          "name": "Item name (e.g. Toor Dal, Amul Paneer, Besan, Fresh Dhaniya)",
          "subtitle": "Short reason or meal use (under 36 chars)",
          "unitNote": "Typical Indian pack size (e.g. 1 kg, 500 g, 1 bunch, 500 ml)",
          "emoji": "Single food emoji",
          "category": "Grains & Dal | Dairy | Veggies | Spices & Chai | Snacks | Pantry",
          "accentHex": "#10B981"
        }
      ]
    }

    Rules:
    - Tailor suggestions for an Indian household kitchen.
    - Suggest 3 to 6 practical items depending on the request.
    - Keep `subtitle` under 36 characters and `unitNote` concise.
    - Use varied, pleasant hex colors like #10B981, #F59E0B, #EC4899, #6366F1, #14B8A6.
    """)

    private let visionTemplate = PromptTemplate(template: """
    You are Sprout AI's kirana parchi (grocery slip) and fridge photo scanner for an Indian household.
    Examine the uploaded image carefully:
    - If it is a handwritten or printed grocery list (Hindi, Hinglish, or English), extract every item and quantity.
    - If it is a fridge or pantry photo, suggest 4-5 items that appear low or needed for Indian meals.
    Return ONLY valid JSON matching the exact schema with `message` and `items`.
    """)

    private let userTemplate = PromptTemplate(template: """
    User request: {query}
    """)

    func run(
        query: String,
        currentList: [SuggestedItemDTO],
        pantryStock: [SuggestedItemDTO],
        provider: LLMProvider,
        householdSize: Int = 2,
        dietaryPreference: DietaryPreference = .all
    ) async throws -> (message: String, items: [SuggestedItemDTO]) {
        let listSummary = currentList.isEmpty
            ? "Empty"
            : currentList.map { "\($0.name) (\($0.unitNote))" }.joined(separator: ", ")

        let stockSummary = pantryStock.isEmpty
            ? "None recorded"
            : pantryStock.map { "\($0.name)" }.joined(separator: ", ")

        let systemPrompt = systemTemplate.format([
            "household_size": "\(householdSize)",
            "dietary_preference": dietaryPreference.aiPromptNote,
            "current_list": listSummary,
            "pantry_stock": stockSummary
        ])
        let userPrompt = userTemplate.format(["query": query])

        let model: any ChatModel = switch provider {
        case .gemini: GeminiService()
        case .openAI: OpenAIService()
        }

        let rawResponse = try await model.invoke(systemPrompt: systemPrompt, userPrompt: userPrompt)
        return decodePayload(rawResponse)
    }

    func runVisionScan(
        imageData: Data,
        currentList: [SuggestedItemDTO]
    ) async throws -> (message: String, items: [SuggestedItemDTO]) {
        let listSummary = currentList.isEmpty
            ? "Empty"
            : currentList.map { $0.name }.joined(separator: ", ")

        let systemPrompt = visionTemplate.format([:])
        let userPrompt = "Extract grocery list items from this photo. Already on list: \(listSummary)."

        let gemini = GeminiService()
        let rawResponse = try await gemini.invokeWithImage(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            imageData: imageData
        )
        return decodePayload(rawResponse)
    }

    private func decodePayload(_ rawResponse: String) -> (message: String, items: [SuggestedItemDTO]) {
        do {
            let parsed = try parser.parse(rawResponse)
            let mappedItems = parsed.items.map { dto in
                SuggestedItemDTO(
                    name: dto.name,
                    subtitle: dto.subtitle,
                    unitNote: dto.unitNote ?? "1 pack",
                    emoji: dto.emoji,
                    category: dto.category,
                    accentHex: dto.accentHex ?? "#10B981"
                )
            }
            return (parsed.message, mappedItems)
        } catch {
            return (rawResponse.trimmingCharacters(in: .whitespacesAndNewlines), [])
        }
    }
}
