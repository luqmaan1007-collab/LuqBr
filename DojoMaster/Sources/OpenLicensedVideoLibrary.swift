import Foundation
import SwiftUI

struct OpenLicensedVideo:Identifiable {
    let id:String
    let title:String
    let pageURL:URL
    let licenseName:String
    let licenseURL:URL?
    let creator:String
}

private struct CommonsVideoResponse:Decodable {
    let query:CommonsVideoQuery?
}
private struct CommonsVideoQuery:Decodable {
    let pages:[String:CommonsVideoPage]?
}
private struct CommonsVideoPage:Decodable {
    let title:String
    let imageinfo:[CommonsVideoInfo]?
}
private struct CommonsVideoInfo:Decodable {
    let mediatype:String?
    let extmetadata:[String:CommonsMetadataValue]?
}
private struct CommonsMetadataValue:Decodable {
    let value:String?
}

@MainActor final class OpenLicensedVideoLibrary:ObservableObject {
    @Published private(set) var videos:[OpenLicensedVideo]=[]
    @Published private(set) var isLoading=false
    @Published var errorMessage:String?
    
    func search(topic:String) async {
        let cleaned=topic.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !cleaned.isEmpty else { errorMessage="Enter a technique to search.";return }
        isLoading=true
        errorMessage=nil
        defer { isLoading=false }
        
        var components=URLComponents(string:"https://commons.wikimedia.org/w/api.php")
        components?.queryItems=[
            URLQueryItem(name:"action",value:"query"),
            URLQueryItem(name:"generator",value:"search"),
            URLQueryItem(name:"gsrsearch",value:"\(cleaned) filetype:video"),
            URLQueryItem(name:"gsrnamespace",value:"6"),
            URLQueryItem(name:"gsrlimit",value:"30"),
            URLQueryItem(name:"prop",value:"imageinfo"),
            URLQueryItem(name:"iiprop",value:"mediatype|extmetadata"),
            URLQueryItem(name:"format",value:"json"),
            URLQueryItem(name:"origin",value:"*")
        ]
        guard let url=components?.url else { errorMessage="Could not create the video search.";return }
        do {
            var request=URLRequest(url:url)
            request.setValue("DojoMaster/1.0 (open-licensed martial arts learning app)",forHTTPHeaderField:"User-Agent")
            let (data,response)=try await URLSession.shared.data(for:request)
            guard let http=response as? HTTPURLResponse,(200..<300).contains(http.statusCode) else {
                errorMessage="The open video library is temporarily unavailable.";return
            }
            let decoded=try JSONDecoder().decode(CommonsVideoResponse.self,from:data)
            let pages=decoded.query?.pages?.values ?? Dictionary<String,CommonsVideoPage>().values
            let found=pages.compactMap { page -> OpenLicensedVideo? in
                guard let info=page.imageinfo?.first,
                      info.mediatype?.uppercased()=="VIDEO",
                      let metadata=info.extmetadata else { return nil }
                let licenseName=plain(metadata["LicenseShortName"]?.value ?? "")
                let licenseText=(metadata["LicenseUrl"]?.value ?? "").lowercased()
                let label=licenseName.lowercased()
                let allowed=(licenseText.contains("creativecommons.org/licenses/by/") ||
                             licenseText.contains("creativecommons.org/licenses/by-sa/") ||
                             licenseText.contains("creativecommons.org/publicdomain/zero/") ||
                             licenseText.contains("creativecommons.org/publicdomain/mark/") ||
                             label.contains("public domain"))
                let prohibited=licenseText.contains("by-nc") || label.contains("noncommercial")
                guard allowed && !prohibited else { return nil }
                var pageComponents=URLComponents()
                pageComponents.scheme="https"
                pageComponents.host="commons.wikimedia.org"
                pageComponents.path="/wiki/"+page.title.replacingOccurrences(of:" ",with:"_")
                guard let pageURL=pageComponents.url else { return nil }
                let creator=plain(metadata["Artist"]?.value ?? "")
                return OpenLicensedVideo(id:pageURL.absoluteString,title:page.title.replacingOccurrences(of:"File:",with:""),pageURL:pageURL,licenseName:licenseName.isEmpty ? "Open licence" : licenseName,licenseURL:URL(string:licenseText),creator:creator.isEmpty ? "Creator not listed" : creator)
            }
            videos=found.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            if videos.isEmpty { errorMessage="No videos with a recognised reusable CC BY, CC BY-SA or public-domain licence were found. Try another search." }
        } catch {
            errorMessage="Could not load videos: \(error.localizedDescription)"
        }
    }
    
    private func plain(_ value:String)->String {
        value.replacingOccurrences(of:"<[^>]+>",with:" ",options:.regularExpression)
            .replacingOccurrences(of:"&nbsp;",with:" ")
            .trimmingCharacters(in:.whitespacesAndNewlines)
    }
}
