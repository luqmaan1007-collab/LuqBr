import Foundation
import SwiftUI

struct OpenLicensedVideo: Identifiable {
    let id: String
    let title: String
    let pageURL: URL
    let videoURL: URL
    let licenseName: String
    let licenseURL: URL?
    let creator: String
}

@MainActor
final class OpenLicensedVideoLibrary: ObservableObject {
    @Published private(set) var videos: [OpenLicensedVideo] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    func search(topic: String) async {
        let cleaned = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            errorMessage = "Enter a technique to search."
            return
        }

        isLoading = true
        errorMessage = nil
        videos = []
        defer { isLoading = false }

        do {
            var results = try await requestVideos(query: cleaned)
            if results.isEmpty {
                results = try await requestVideos(query: broadSearch(for: cleaned))
            }
            videos = Array(results.prefix(30))
            if videos.isEmpty {
                errorMessage = "Wikimedia Commons returned no playable video files for “\(cleaned)”. Try “boxing training”, “karate kata” or “kickboxing tutorial”."
            }
        } catch {
            videos = []
            errorMessage = "Wikimedia video search failed: \(error.localizedDescription). Please try again."
        }
    }

    private func broadSearch(for topic: String) -> String {
        let words = topic.split(whereSeparator: \.isWhitespace)
        let meaningful = words.filter { $0.count > 2 }.prefix(3).joined(separator: " ")
        return meaningful.isEmpty ? "filetype:video martial arts training" : "filetype:video " + meaningful
    }

    private func requestVideos(query: String) async throws -> [OpenLicensedVideo] {
        var components = URLComponents(string: "https://commons.wikimedia.org/w/api.php")
        components?.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "generator", value: "search"),
            URLQueryItem(name: "gsrsearch", value: query.hasPrefix("filetype:video") ? query : "filetype:video " + query),
            URLQueryItem(name: "gsrnamespace", value: "6"),
            URLQueryItem(name: "gsrlimit", value: "50"),
            URLQueryItem(name: "prop", value: "imageinfo"),
            URLQueryItem(name: "iiprop", value: "url|mediatype|extmetadata"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "formatversion", value: "2")
        ]
        guard let url = components?.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Learny/1.0 (https://github.com/luqmaan1007-collab/LuqBr; iOS app)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "LearnyWikimedia", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "Wikimedia returned HTTP \(http.statusCode)."])
        }

        let root: Any
        do {
            root = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            let preview = String(data: data.prefix(180), encoding: .utf8) ?? "non-text response"
            throw NSError(domain: "LearnyWikimedia", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Wikimedia did not return JSON. Response: \(preview)"])
        }

        guard let object = root as? [String: Any] else {
            throw NSError(domain: "LearnyWikimedia", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "Wikimedia JSON root was not an object."])
        }
        if let apiError = object["error"] as? [String: Any],
           let info = apiError["info"] as? String {
            throw NSError(domain: "LearnyWikimedia", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: info])
        }
        guard let queryObject = object["query"] as? [String: Any],
              let rawPages = queryObject["pages"] else {
            return []
        }

        let pages: [[String: Any]]
        if let array = rawPages as? [[String: Any]] {
            pages = array
        } else if let dictionary = rawPages as? [String: Any] {
            pages = dictionary.values.compactMap { $0 as? [String: Any] }
        } else {
            throw NSError(domain: "LearnyWikimedia", code: 5,
                          userInfo: [NSLocalizedDescriptionKey: "Wikimedia returned an unsupported pages format."])
        }

        return pages.compactMap { page in
            guard let pageTitle = page["title"] as? String,
                  let imageInfo = (page["imageinfo"] as? [[String: Any]])?.first,
                  let rawURL = imageInfo["url"] as? String,
                  let videoURL = URL(string: rawURL),
                  let host = videoURL.host?.lowercased(),
                  host == "upload.wikimedia.org" || host == "commons.wikimedia.org",
                  isVideoFile(videoURL, mediaType: imageInfo["mediatype"] as? String)
            else { return nil }

            let metadata = imageInfo["extmetadata"] as? [String: Any] ?? [:]
            let licenseName = metadataValue(metadata, key: "LicenseShortName")
            let licenseText = metadataValue(metadata, key: "LicenseUrl")
            let licenseCombined = (licenseName + " " + licenseText).lowercased()
            let normalizedLicense = licenseName.lowercased()
            let allowed = licenseCombined.contains("creativecommons.org/licenses/by/") ||
                          licenseCombined.contains("creativecommons.org/licenses/by-sa/") ||
                          normalizedLicense.contains("cc by") ||
                          normalizedLicense.contains("cc0") ||
                          normalizedLicense.contains("public domain") ||
                          licenseCombined.contains("creativecommons.org/publicdomain/")
            let prohibited = licenseCombined.contains("by-nc") ||
                             licenseCombined.contains("noncommercial") ||
                             licenseCombined.contains("by-nd") ||
                             licenseCombined.contains("no derivatives")
            guard allowed && !prohibited else { return nil }

            var pageComponents = URLComponents()
            pageComponents.scheme = "https"
            pageComponents.host = "commons.wikimedia.org"
            pageComponents.path = "/wiki/" + pageTitle.replacingOccurrences(of: " ", with: "_")
            guard let pageURL = pageComponents.url else { return nil }

            let creator = metadataValue(metadata, key: "Artist")
            return OpenLicensedVideo(
                id: pageURL.absoluteString,
                title: pageTitle.replacingOccurrences(of: "File:", with: ""),
                pageURL: pageURL,
                videoURL: videoURL,
                licenseName: licenseName.isEmpty ? "Licence details on source page" : licenseName,
                licenseURL: URL(string: licenseText),
                creator: creator.isEmpty ? "Creator not listed" : creator
            )
        }
    }

    private func isVideoFile(_ url: URL, mediaType: String?) -> Bool {
        if mediaType?.caseInsensitiveCompare("VIDEO") == .orderedSame { return true }
        let ext = url.pathExtension.lowercased()
        return ["webm", "ogv", "ogg", "ogm", "mp4", "m4v", "mov"].contains(ext)
    }

    private func metadataValue(_ metadata: [String: Any], key: String) -> String {
        guard let item = metadata[key] as? [String: Any],
              let raw = item["value"] as? String else { return "" }
        return raw.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
