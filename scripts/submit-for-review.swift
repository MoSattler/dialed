// Submits a TestFlight build of Dialed for App Review through the App Store Connect API
// (https://developer.apple.com/documentation/appstoreconnectapi). .github/workflows/submit.yml runs it when
// started by hand:
//
//   ASC_KEY_PATH=AuthKey.p8 ASC_KEY_ID=… ASC_ISSUER_ID=… [VERSION=1.2.0] [WHATS_NEW=…] swift scripts/submit-for-review.swift
//
// Without VERSION it takes the newest version uploaded to TestFlight. It makes that version the app's editable
// App Store version with its newest processed build, sets What's New from CHANGELOG.md (every release since the
// version on the App Store) and submits it, to be released as soon as Apple approves it. WHATS_NEW, if set, is
// used as What's New instead, with \n starting a new line.
//
//   swift scripts/submit-for-review.swift --whats-new 1.0.0 1.2.0
//
// prints the What's New it would use for 1.2.0 after 1.0.0, without calling App Store Connect.
//
// .github/workflows/release.yml also runs it after each TestFlight upload, to fill in What to Test with that
// version's notes, under Features and Bug Fixes as in Cabs:
//
//   ASC_KEY_PATH=… ASC_KEY_ID=… ASC_ISSUER_ID=… swift scripts/submit-for-review.swift --what-to-test 1.4.2 1
//
//   swift scripts/submit-for-review.swift --what-to-test 1.4.2
//
// prints those notes without calling App Store Connect.

import CryptoKit
import Foundation

typealias JSON = [String: Any]

let bundleID = "com.mosattler.Daymark"

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(1)
}

func environment(_ name: String) -> String? {
    guard let value = ProcessInfo.processInfo.environment[name], !value.isEmpty else { return nil }
    return value
}

/// Orders "1.10.0" after "1.9.0".
func isNewer(_ a: String, than b: String) -> Bool {
    a.compare(b, options: .numeric) == .orderedDescending
}

/// What's New for `version`: the Features and Bug Fixes lines of every CHANGELOG.md release after `live` up to
/// and including `version`, newest first, as plain text. Documentation and other sections aren't for users.
/// With `headings`, the two kinds go under "Features" and "Bug Fixes", as TestFlight's What to Test shows them.
func whatsNew(changelog: String, after live: String?, upTo version: String, headings: Bool = false) -> String {
    var features: [String] = [], fixes: [String] = []
    var release: String?
    var section: String?
    for rawLine in changelog.components(separatedBy: .newlines) {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("## ") {
            // "## [1.2.0](compare link) (date)"
            release = line.firstMatch(of: #/\[([0-9.]+)\]/#).map { String($0.output.1) }
            section = nil
        } else if line.hasPrefix("### ") {
            section = String(line.dropFirst(4))
        } else if line.hasPrefix("* "), let release,
                  !isNewer(release, than: version), live.map({ isNewer(release, than: $0) }) ?? true {
            var text = String(line.dropFirst(2))
            text = text.replacing(#/ \(\[[^\]]*\]\([^)]*\)\)/#, with: "") // " ([#27](PR link))", " ([3d99c00](commit link))"
            text = text.replacing(#/\[([^\]]*)\]\([^)]*\)/#) { String($0.output.1) } // other links keep their text
            text = text.replacing("**", with: "")
            // Capitalised, unless it starts with a name like iCloud or iPhone.
            if !(text.dropFirst().first?.isUppercase ?? false) { text = text.prefix(1).uppercased() + text.dropFirst() }
            switch section {
            case "Features": features.append("• " + text)
            case "Bug Fixes": fixes.append("• " + text)
            default: break
            }
        }
    }
    if features.isEmpty && fixes.isEmpty { return "Small fixes and improvements." }
    guard headings else { return (features + fixes).joined(separator: "\n") }
    let groups = [("Features", features), ("Bug Fixes", fixes)].filter { !$0.1.isEmpty }
    return groups.map { ([$0.0] + $0.1).joined(separator: "\n") }.joined(separator: "\n\n")
}

/// The release CHANGELOG.md lists right before `version`, nil for the first.
func release(before version: String, in changelog: String) -> String? {
    changelog.matches(of: #/^## \[([0-9.]+)\]/#.anchorsMatchLineEndings())
        .map { String($0.output.1) }
        .filter { isNewer(version, than: $0) }
        .max { isNewer($1, than: $0) }
}

/// What to Test for one TestFlight build: that version's notes alone.
func whatToTest(changelog: String, version: String) -> String {
    whatsNew(changelog: changelog, after: release(before: version, in: changelog), upTo: version, headings: true)
}

guard let changelog = try? String(contentsOfFile: "CHANGELOG.md", encoding: .utf8) else {
    fail("CHANGELOG.md not found; run from the repository root")
}

if CommandLine.arguments.count == 4, CommandLine.arguments[1] == "--whats-new" {
    print(whatsNew(changelog: changelog, after: CommandLine.arguments[2], upTo: CommandLine.arguments[3]))
    exit(0)
}
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--what-to-test" {
    print(whatToTest(changelog: changelog, version: CommandLine.arguments[2]))
    exit(0)
}

struct AppStoreConnect {
    let keyID: String
    let issuerID: String
    let key: P256.Signing.PrivateKey

    /// A token for one request. Apple accepts tokens that expire at most 20 minutes after they're made.
    func token() throws -> String {
        func base64URL(_ data: Data) -> String {
            data.base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        let now = Int(Date().timeIntervalSince1970)
        let header = try JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": keyID, "typ": "JWT"])
        let payload = try JSONSerialization.data(withJSONObject: [
            "iss": issuerID, "iat": now, "exp": now + 10 * 60, "aud": "appstoreconnect-v1",
        ])
        let signed = base64URL(header) + "." + base64URL(payload)
        return signed + "." + base64URL(try key.signature(for: Data(signed.utf8)).rawRepresentation)
    }

    @discardableResult
    func call(_ method: String, _ path: String, query: [String: String] = [:], body: JSON? = nil) async throws -> JSON {
        var components = URLComponents(string: "https://api.appstoreconnect.apple.com" + path)!
        if !query.isEmpty { components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.setValue("Bearer \(try token())", forHTTPHeaderField: "Authorization")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? JSON ?? [:]
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let errors = (json["errors"] as? [JSON] ?? []).map { "\($0["title"] ?? "") \($0["detail"] ?? "")" }
            fail("\(method) \(path) answered \(status). \(errors.joined(separator: " "))")
        }
        return json
    }

    func list(_ path: String, query: [String: String] = [:]) async throws -> [JSON] {
        try await call("GET", path, query: query)["data"] as? [JSON] ?? []
    }
}

func id(_ resource: JSON?) -> String? { resource?["id"] as? String }
func attribute(_ name: String, of resource: JSON) -> Any? { (resource["attributes"] as? JSON)?[name] }

guard let keyPath = environment("ASC_KEY_PATH"), let keyID = environment("ASC_KEY_ID"), let issuerID = environment("ASC_ISSUER_ID") else {
    fail("ASC_KEY_PATH, ASC_KEY_ID and ASC_ISSUER_ID must be set")
}
let api = try AppStoreConnect(
    keyID: keyID, issuerID: issuerID,
    key: P256.Signing.PrivateKey(pemRepresentation: String(contentsOfFile: keyPath, encoding: .utf8))
)

guard let appID = id(try await api.list("/v1/apps", query: ["filter[bundleId]": bundleID]).first) else {
    fail("App Store Connect has no app with the bundle ID \(bundleID)")
}

// After an upload: TestFlight's What to Test for that build. App Store Connect lists a build once it starts
// processing it, a few minutes after the upload.
if CommandLine.arguments.count == 4, CommandLine.arguments[1] == "--what-to-test" {
    let version = CommandLine.arguments[2], build = CommandLine.arguments[3]
    let notes = whatToTest(changelog: changelog, version: version)
    print("What to Test for \(version) (\(build)):\n\(notes)\n")
    var buildID: String?
    for _ in 1...40 {
        buildID = id(try await api.list("/v1/builds", query: [
            "filter[app]": appID, "filter[preReleaseVersion.version]": version, "filter[version]": build,
            "filter[preReleaseVersion.platform]": "IOS",
        ]).first)
        if buildID != nil { break }
        print("Waiting for App Store Connect to list \(version) (\(build))…")
        try await Task.sleep(for: .seconds(30))
    }
    guard let buildID else { fail("App Store Connect didn't list \(version) (\(build)) within 20 minutes") }
    // The notes are in English: they go in each language the build already has, or in a new en-US one.
    let localizations = try await api.list("/v1/builds/\(buildID)/betaBuildLocalizations").compactMap(id)
    for localizationID in localizations {
        try await api.call("PATCH", "/v1/betaBuildLocalizations/\(localizationID)", body: [
            "data": ["type": "betaBuildLocalizations", "id": localizationID, "attributes": ["whatsNew": notes]] as JSON,
        ])
    }
    if localizations.isEmpty {
        try await api.call("POST", "/v1/betaBuildLocalizations", body: [
            "data": [
                "type": "betaBuildLocalizations",
                "attributes": ["locale": "en-US", "whatsNew": notes],
                "relationships": ["build": ["data": ["type": "builds", "id": buildID]]],
            ] as JSON,
        ])
    }
    print("TestFlight shows these notes with \(version) (\(build)).")
    exit(0)
}

// The version on the App Store now, whose release notes users have already seen.
let released = try await api.list("/v1/apps/\(appID)/appStoreVersions", query: [
    "filter[platform]": "IOS", "filter[appStoreState]": "READY_FOR_SALE", "limit": "1",
]).first
let live = released.flatMap { attribute("versionString", of: $0) as? String }

// The version to submit: the one asked for, or the newest one uploaded to TestFlight.
let version: String
if let asked = environment("VERSION") {
    version = asked
} else {
    let uploaded = try await api.list("/v1/preReleaseVersions", query: [
        "filter[app]": appID, "filter[platform]": "IOS", "fields[preReleaseVersions]": "version", "limit": "200",
    ]).compactMap { attribute("version", of: $0) as? String }
    guard let newest = uploaded.max(by: { isNewer($1, than: $0) }) else { fail("TestFlight has no builds of Dialed") }
    version = newest
}
if let live, !isNewer(version, than: live) { fail("\(version) isn't newer than \(live), which is on the App Store") }
print("Submitting \(version)\(live.map { ", after \($0) on the App Store" } ?? "").")

// The newest build of that version. Right after a release it may still be processing, which takes minutes.
var buildID: String?
let deadline = Date().addingTimeInterval(60 * 60)
while buildID == nil {
    let build = try await api.list("/v1/builds", query: [
        "filter[app]": appID,
        "filter[preReleaseVersion.version]": version,
        "filter[preReleaseVersion.platform]": "IOS",
        "sort": "-uploadedDate",
        "limit": "1",
    ]).first
    switch build.flatMap({ attribute("processingState", of: $0) as? String }) {
    case "VALID": buildID = id(build)
    case nil: fail("TestFlight has no build of \(version)")
    case "PROCESSING":
        guard Date() < deadline else { fail("the build of \(version) still wasn't processed after an hour") }
        print("Waiting for App Store Connect to process the build of \(version)…")
        try await Task.sleep(for: .seconds(30))
    case let state?: fail("App Store Connect says build \(id(build) ?? "") of \(version) is \(state)")
    }
}
print("Build \(buildID!) of \(version) is processed.")

// App Store Connect keeps one editable version at a time. If there is one (made by hand, left by a run that
// stopped, or rejected), it becomes this version; otherwise this version is made.
let versionChanges: JSON = [
    "attributes": ["versionString": version, "releaseType": "AFTER_APPROVAL"],
    "relationships": ["build": ["data": ["type": "builds", "id": buildID!]]],
]
let editable = try await api.list("/v1/apps/\(appID)/appStoreVersions", query: [
    "filter[platform]": "IOS",
    "filter[appVersionState]": "PREPARE_FOR_SUBMISSION,DEVELOPER_REJECTED,REJECTED,METADATA_REJECTED,INVALID_BINARY",
]).first
let versionID: String
if let existing = id(editable) {
    versionID = existing
    try await api.call("PATCH", "/v1/appStoreVersions/\(versionID)", body: [
        "data": versionChanges.merging(["type": "appStoreVersions", "id": versionID]) { $1 },
    ])
} else {
    let created = try await api.call("POST", "/v1/appStoreVersions", body: [
        "data": [
            "type": "appStoreVersions",
            "attributes": ["platform": "IOS", "versionString": version, "releaseType": "AFTER_APPROVAL"],
            "relationships": [
                "app": ["data": ["type": "apps", "id": appID]],
                "build": ["data": ["type": "builds", "id": buildID!]],
            ],
        ] as JSON,
    ])
    guard let createdID = id(created["data"] as? JSON) else { fail("App Store Connect returned no ID for version \(version)") }
    versionID = createdID
}
print("App Store version \(version) has build \(buildID!).")

// What's New exists only once a version is on the App Store, so the first version has none.
if live == nil, environment("WHATS_NEW") != nil { print("The first version has no What's New, so the text given is left out.") }
if live != nil {
    // Typed in the Run workflow form, which has one line: "\n" there starts a new one.
    let notes = environment("WHATS_NEW").map { $0.replacingOccurrences(of: "\\n", with: "\n") }
        ?? whatsNew(changelog: changelog, after: live, upTo: version)
    for localization in try await api.list("/v1/appStoreVersions/\(versionID)/appStoreVersionLocalizations") {
        guard let localizationID = id(localization) else { continue }
        try await api.call("PATCH", "/v1/appStoreVersionLocalizations/\(localizationID)", body: [
            "data": ["type": "appStoreVersionLocalizations", "id": localizationID, "attributes": ["whatsNew": notes]] as JSON,
        ])
        print("What's New for \(attribute("locale", of: localization) ?? localizationID):\n\(notes)")
    }
}

// A submission that isn't sent yet, or one Apple sent back, is reused, as App Store Connect does when resubmitting.
let open = try await api.call("GET", "/v1/reviewSubmissions", query: [
    "filter[app]": appID,
    "filter[platform]": "IOS",
    "filter[state]": "READY_FOR_REVIEW,UNRESOLVED_ISSUES",
    "include": "appStoreVersionForReview",
])
let reused = (open["data"] as? [JSON])?.first
let submissionID: String
if let reusedID = id(reused) {
    submissionID = reusedID
} else {
    let created = try await api.call("POST", "/v1/reviewSubmissions", body: [
        "data": [
            "type": "reviewSubmissions",
            "attributes": ["platform": "IOS"],
            "relationships": ["app": ["data": ["type": "apps", "id": appID]]],
        ] as JSON,
    ])
    guard let createdID = id(created["data"] as? JSON) else { fail("App Store Connect returned no ID for the review submission") }
    submissionID = createdID
}
let versionForReview = ((reused?["relationships"] as? JSON)?["appStoreVersionForReview"] as? JSON)?["data"] as? JSON
if id(versionForReview) != versionID {
    try await api.call("POST", "/v1/reviewSubmissionItems", body: [
        "data": [
            "type": "reviewSubmissionItems",
            "relationships": [
                "reviewSubmission": ["data": ["type": "reviewSubmissions", "id": submissionID]],
                "appStoreVersion": ["data": ["type": "appStoreVersions", "id": versionID]],
            ],
        ] as JSON,
    ])
}
try await api.call("PATCH", "/v1/reviewSubmissions/\(submissionID)", body: [
    "data": ["type": "reviewSubmissions", "id": submissionID, "attributes": ["submitted": true]] as JSON,
])
print("Submitted \(version) for review. The App Store releases it once Apple approves it.")
