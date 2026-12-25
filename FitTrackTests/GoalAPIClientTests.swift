import XCTest
@testable import FitTrack

final class GoalAPIClientTests: XCTestCase {
    override func tearDown() {
        StubURLProtocol.requestHandler = nil
        super.tearDown()
    }

    func testRejectsInvalidBaseURL() {
        XCTAssertThrowsError(try GoalAPIClient(baseURLString: "not-a-url")) { error in
            XCTAssertEqual(error as? GoalAPIError, .invalidBaseURL)
        }
        XCTAssertThrowsError(try GoalAPIClient(baseURLString: "ftp://example.com")) { error in
            XCTAssertEqual(error as? GoalAPIError, .invalidBaseURL)
        }
    }

    func testFetchGoalsDecodesCamelCaseJSON() async throws {
        let expectedID = UUID()
        let json = """
        {
          "goals": [
            {
              "id": "\(expectedID.uuidString)",
              "title": "Morning Walk",
              "category": "Walking",
              "targetMinutes": 30,
              "targetCalories": 180,
              "isCompleted": true
            }
          ]
        }
        """

        StubURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.path, "/api/v1/goals")
            XCTAssertEqual(request.httpMethod, "GET")
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(json.utf8))
        }

        let client = try GoalAPIClient(baseURLString: "http://localhost:3000", session: makeStubSession())
        let goals = try await client.fetchGoals()

        XCTAssertEqual(goals.count, 1)
        XCTAssertEqual(goals[0].id, expectedID)
        XCTAssertEqual(goals[0].category, .walking)
        XCTAssertEqual(goals[0].targetMinutes, 30)
        XCTAssertTrue(goals[0].isCompleted)
    }

    func testSurfacesBackendValidationErrorMessage() async throws {
        let json = #"{"error":"Minutes must be between 1 and 1440."}"#

        StubURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 400,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(json.utf8))
        }

        let client = try GoalAPIClient(baseURLString: "http://localhost:3000", session: makeStubSession())

        do {
            _ = try await client.createGoal(
                FitnessGoal(title: "Invalid", category: .cardio, targetMinutes: 0, targetCalories: 100)
            )
            XCTFail("Expected serverError")
        } catch let error as GoalAPIError {
            XCTAssertEqual(
                error,
                .serverError(statusCode: 400, message: "Minutes must be between 1 and 1440.")
            )
        }
    }

    private func makeStubSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }
}

private final class StubURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = StubURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
