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

private struct CommonsVideoResponse: Decodable {
    let query: CommonsVideoQuery?
    let error: CommonsAPIError?
}
private struct CommonsAPIError: Decodable {
    let info: String?
}
private struct CommonsVideoQuery: Decodable {
    let pages: [CommonsVideoPage]?
}
private struct CommonsVideoPage: Decodable {
    let title: String
    let imageinfo: [CommonsVideoInfo]?
}
private struct CommonsVideoInfo: Decodable {
    let url: String?
    let mediatype: String?
    let extmetadata: [String: CommonsMetadataValue]?
}
private struct CommonsMetadataValue: Decodable {
    let value: String?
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
            let firstPass = try await requestVideos(query: cleaned)
            var results = firstPass
            if results.isEmpty {
                let broadQuery = cleaned + " filetype:video"
                results = try await requestVideos(query: broadQuery)
            }

            videos = Array(results.prefix(30))
            if videos.isEmpty {
                errorMessage = "Wikimedia returned no matching reusable video files for “\(cleaned)”. Try a broader search such as “boxing training” or “karate”."
            }
        } catch {
            videos = []
            errorMessage = "Video search could not be completed. Check your connection and try again. Details: \(error.localizedDescription)"
        }
    }

    private func requestVideos(query: String) async throws -> [OpenLicensedVideo] {
        var components = URLComponents(string: "https://commons.wikimedia.org/w/api.php")
        components?.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "generator", value: "search"),
            URLQueryItem(name: "gsrsearch", value: query),
            URLQueryItem(name: "gsrnamespace", value: "6"),
            URLQueryItem(name: "gsrlimit", value: "50"),
            URLQueryItem(name: "prop", value: "imageinfo"),
            URLQueryItem(name: "iiprop", value: "url|mediatype|extmetadata"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "formatversion", value: "2")
        ]
        guard let url = components?.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Learny iOS learning app (video search)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw URLError(.init(rawValue: http.statusCode))
        }

        let decoded = try JSONDecoder().decode(CommonsVideoResponse.self, from: data)
        if let apiError = decoded.error?.info, !apiError.isEmpty {
            throw NSError(domain: "LearnyVideoSearch", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: apiError])
        }

        return (decoded.query?.pages ?? []).compactMap { page in
            guard let info = page.imageinfo?.first,
                  info.mediatype?.caseInsensitiveCompare("VIDEO") == .orderedSame,
                  let rawURL = info.url,
                  let videoURL = URL(string: rawURL),
                  ["upload.wikimedia.org", "commons.wikimedia.org"].contains(videoURL.host?.lowercased() ?? "")
            else { return nil }

            let metadata = info.extmetadata ?? [:]
            let licenseName = plain(metadata["LicenseShortName"]?.value ?? "")
            let licenseText = plain(metadata["LicenseUrl"]?.value ?? "")
            let lowerLicense = (licenseText + " " + licenseName).lowercased()
            let allowed = lowerLicense.contains("creativecommons.org/licenses/by/") ||
                          lowerLicense.contains("creativecommons.org/licenses/by-sa/") ||
                          lowerLicense.contains("creativecommons.org/publicdomain/zero/") ||
                          lowerLicense.contains("creativecommons.org/publicdomain/mark/") ||
                          lowerLicense.contains("public domain") ||
                          lowerLicense.contains("cc0")
            let prohibited = lowerLicense.contains("by-nc") ||
                             lowerLicense.contains("noncommercial") ||
                             lowerLicense.contains("by-nd") ||
                             lowerLicense.contains("no derivatives")
            guard allowed && !prohibited else { return nil }

            var pageComponents = URLComponents()
            pageComponents.scheme = "https"
            pageComponents.host = "commons.wikimedia.org"
            pageComponents.path = "/wiki/" + page.title.replacingOccurrences(of: " ", with: "_")
            guard let pageURL = pageComponents.url else { return nil }

            let creator = plain(metadata["Artist"]?.value ?? "")
            let title = page.title.replacingOccurrences(of: "File:", with: "")
            return OpenLicensedVideo(
                id: pageURL.absoluteString,
                title: title,
                pageURL: pageURL,
                videoURL: videoURL,
                licenseName: licenseName.isEmpty ? "Open licence · verify source" : licenseName,
                licenseURL: URL(string: licenseText),
                creator: creator.isEmpty ? "Creator not listed" : creator
            )
        }
    }

    private func plain(_ value: String) -> String {
        value.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
