import Foundation

enum GoalAPIError: LocalizedError, Equatable {
    case invalidBaseURL
    case invalidResponse
    case serverError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The backend server URL is invalid. Example: http://localhost:3000"
        case .invalidResponse:
            return "Received an invalid response from the backend server."
        case let .serverError(statusCode, message):
            if message.isEmpty {
                return "Server returned HTTP \(statusCode)."
            }
            return "Server error (\(statusCode)): \(message)"
        }
    }
}

protocol GoalAPIClientProtocol {
    func checkHealth() async throws
    func fetchGoals() async throws -> [FitnessGoal]
    func replaceGoals(_ goals: [FitnessGoal]) async throws -> [FitnessGoal]
    func createGoal(_ goal: FitnessGoal) async throws -> FitnessGoal
    func updateGoal(_ goal: FitnessGoal) async throws -> FitnessGoal
    func toggleGoal(id: UUID) async throws -> FitnessGoal
    func deleteGoal(id: UUID) async throws
    func resetDailyProgress() async throws -> [FitnessGoal]
    func fetchSummary() async throws -> DailySummary
}

final class GoalAPIClient: GoalAPIClientProtocol {
    private let baseURL: URL
    private let session: URLSession
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(baseURLString: String, session: URLSession = .shared) throws {
        let trimmed = baseURLString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard
            let components = URLComponents(string: trimmed),
            let scheme = components.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            let host = components.host,
            !host.isEmpty,
            let url = components.url
        else {
            throw GoalAPIError.invalidBaseURL
        }

        self.baseURL = url
        self.session = session
    }

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func checkHealth() async throws {
        let _: HealthResponse = try await request(path: "health", method: "GET")
    }

    func fetchGoals() async throws -> [FitnessGoal] {
        let response: GoalsResponse = try await request(path: "api/v1/goals", method: "GET")
        return response.goals
    }

    func replaceGoals(_ goals: [FitnessGoal]) async throws -> [FitnessGoal] {
        let body = GoalsPayload(goals: goals)
        let response: GoalsResponse = try await request(path: "api/v1/goals", method: "PUT", body: body)
        return response.goals
    }

    func createGoal(_ goal: FitnessGoal) async throws -> FitnessGoal {
        let response: GoalResponse = try await request(path: "api/v1/goals", method: "POST", body: goal)
        return response.goal
    }

    func updateGoal(_ goal: FitnessGoal) async throws -> FitnessGoal {
        let response: GoalResponse = try await request(
            path: "api/v1/goals/\(goal.id.uuidString)",
            method: "PUT",
            body: goal
        )
        return response.goal
    }

    func toggleGoal(id: UUID) async throws -> FitnessGoal {
        let response: GoalResponse = try await request(
            path: "api/v1/goals/\(id.uuidString)/toggle",
            method: "PATCH"
        )
        return response.goal
    }

    func deleteGoal(id: UUID) async throws {
        try await requestVoid(path: "api/v1/goals/\(id.uuidString)", method: "DELETE")
    }

    func resetDailyProgress() async throws -> [FitnessGoal] {
        let response: GoalsResponse = try await request(path: "api/v1/goals/reset", method: "POST")
        return response.goals
    }

    func fetchSummary() async throws -> DailySummary {
        try await request(path: "api/v1/summary", method: "GET")
    }

    // MARK: - Networking Helpers

    private func makeURL(path: String) throws -> URL {
        guard let url = URL(string: path, relativeTo: baseURL)?.absoluteURL else {
            throw GoalAPIError.invalidBaseURL
        }
        return url
    }

    private func perform(request: URLRequest) async throws -> Data {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw GoalAPIError.invalidResponse
        }

        guard (200...299).contains(http.statusCode) else {
            let apiError = try? decoder.decode(APIErrorResponse.self, from: data)
            throw GoalAPIError.serverError(
                statusCode: http.statusCode,
                message: apiError?.error ?? ""
            )
        }
        return data
    }

    private func request<Response: Decodable>(
        path: String,
        method: String
    ) async throws -> Response {
        var req = URLRequest(url: try makeURL(path: path))
        req.httpMethod = method
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await perform(request: req)
        return try decoder.decode(Response.self, from: data)
    }

    private func request<Body: Encodable, Response: Decodable>(
        path: String,
        method: String,
        body: Body
    ) async throws -> Response {
        var req = URLRequest(url: try makeURL(path: path))
        req.httpMethod = method
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try encoder.encode(body)
        let data = try await perform(request: req)
        return try decoder.decode(Response.self, from: data)
    }

    private func requestVoid(path: String, method: String) async throws {
        var req = URLRequest(url: try makeURL(path: path))
        req.httpMethod = method
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        _ = try await perform(request: req)
    }
}

// MARK: - API Envelopes

private struct HealthResponse: Decodable {
    let status: String
}

private struct GoalResponse: Decodable {
    let goal: FitnessGoal
}

private struct GoalsResponse: Decodable {
    let goals: [FitnessGoal]
}

private struct GoalsPayload: Encodable {
    let goals: [FitnessGoal]
}

private struct APIErrorResponse: Decodable {
    let error: String
}
