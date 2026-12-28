import SwiftUI
import Foundation
import UserNotifications
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum DojoAPI {
    static var base:URL? {
        let configured=Bundle.main.object(forInfoDictionaryKey:"FIREBASE_FUNCTIONS_URL") as? String
        let project=FirebaseApp.app()?.options.projectID
        let raw=configured?.isEmpty == false ? configured! : (project.map{"https://us-central1-\($0).cloudfunctions.net/learnyApi"} ?? "")
        guard let url=URL(string:raw),url.scheme=="https",url.host != nil else{return nil}
        return url
    }
    static func request<T:Decodable>(_ path:String,method:String="GET",body:[String:Any]?=nil) async -> T? {
        guard let base,let user=Auth.auth().currentUser else{return nil}
        let clean=path.trimmingCharacters(in:CharacterSet(charactersIn:"/"))
        let url=base.appendingPathComponent(clean)
        func makeRequest(_ token:String)->URLRequest {
            var req=URLRequest(url:url)
            req.httpMethod=method
            req.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")
            if let body { req.setValue("application/json",forHTTPHeaderField:"Content-Type");req.httpBody=try? JSONSerialization.data(withJSONObject:body) }
            return req
        }
        guard let token=try? await user.getIDToken() else{return nil}
        var result=try? await URLSession.shared.data(for:makeRequest(token))
        if let http=result?.1 as? HTTPURLResponse,http.statusCode==401,let fresh=try? await user.getIDToken(forcingRefresh:true) {
            result=try? await URLSession.shared.data(for:makeRequest(fresh))
        }
        guard let (data,response)=result,let http=response as? HTTPURLResponse,(200..<300).contains(http.statusCode) else{return nil}
        return try? JSONDecoder().decode(T.self,from:data)
    }
}
struct ProgressSyncResult:Decodable { let completed:Bool;let lesson:ProgressLesson?;let walletBalance:Int? }
struct ProgressLesson:Decodable { let lesson_id:String;let completed_at:String;let xp:Int }
private struct ChessRating:Decodable { let rating:Int;let games:Int;let wins:Int;let losses:Int;let draws:Int }
private struct ChessQueueResponse:Decodable { let status:String;let rating:Int?;let searchRange:Int?;let waitSeconds:Int?;let opponentRating:Int?;let ratingDifference:Int?;let match:ChessMatchData?;let yourColor:String? }
private struct ChessMatchData:Decodable,Identifiable { let id:String;let white_id:String;let black_id:String;let status:String;let result:String?;let current_fen:String;let moves:[ChessMove];var created_at:String? }
private struct ChessMove:Decodable,Identifiable { var id:String { at+san };let from:String;let to:String;let san:String;let fen:String;let by:String;let at:String }
private struct FriendsResponse:Decodable { let friends:[FriendData] }
private struct FriendStreaksResponse:Decodable { let streaks:[FriendStreak] }
private struct FriendStreak:Decodable,Identifiable { let id:String;let name:String;let streak:Int }
private struct FriendData:Decodable,Identifiable { let id:String;let name:String;let email:String }
private struct FriendRequestsResponse:Decodable { let requests:[FriendRequestData] }
private struct SocialUsersResponse:Decodable { let users:[SocialUserData] }
private struct SocialUserData:Decodable,Identifiable {
 let id:String;let name:String;let avatar_url:String?;let course_ids:[String]?
 let followers_count:Int?;let friends_count:Int?;var is_following:Bool?;var is_friend:Bool?;var friend_request_sent:Bool?
}
private struct WalletGiftResponse:Decodable { let sent:Int;let senderBalance:Int;let recipientBalance:Int }
private struct NotificationsResponse:Decodable { let notifications:[LearnyNotification];let unread_count:Int }
private struct LearnyNotification:Decodable,Identifiable { let id:String;let kind:String;let title:String;let body:String;let actor_name:String;let actor_avatar:String?;let read_at:String? }
private struct ChessInvitationsResponse:Decodable { let invitations:[ChessInvitationData] }
private struct ChessInvitationData:Decodable,Identifiable { let id:String;let sender_id:String;let recipient_id:String;let status:String;let match_id:String?;let sender_name:String;let recipient_name:String }
private struct FriendRequestData:Decodable,Identifiable { let id:String;let sender_id:String;let name:String;let email:String }
private struct LeaderboardResponse:Decodable { let players:[PlayerData] }
private struct PlayerData:Decodable,Identifiable { let id:String;let name:String;let rating:Int;let games:Int;let wins:Int }

struct ChessSocialScreen:View {
    @EnvironmentObject private var store:AcademyStore
    @State private var rating:ChessRating?
    @State private var friends:[FriendData]=[]
    @State private var friendStreaks:[FriendStreak]=[]
    @State private var requests:[FriendRequestData]=[]
    @State private var leaderboard:[PlayerData]=[]
    @State private var friendEmail=""
    @State private var status="Sign in to play rated global chess and add friends."
    @State private var searching=false
    @State private var activeMatch:ChessMatchData?
    @State private var followQuery=""
    @State private var searchResults:[SocialUserData]=[]
    @State private var followers:[SocialUserData]=[]
    @State private var following:[SocialUserData]=[]
    @State private var invitations:[ChessInvitationData]=[]
    @State private var notifications:[LearnyNotification]=[]
    @State private var unreadNotifications=0
    @State private var notificationsPermission=false
    @AppStorage("learny.chess.rating") private var adaptiveRating=1000
    var body:some View {
        NavigationStack {
            ZStack { Backdrop();ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    VStack(alignment:.leading,spacing:8) {
                        HStack { Image(systemName:"crown.fill").foregroundStyle(.red);Text("CHESS ARENA").font(.caption.bold()).tracking(1.8).foregroundStyle(.red) }
                        Text("Play the world.").font(.largeTitle.bold())
                        Text("Rated 1v1 matches, friends and global rankings.").foregroundStyle(.secondary)
                        NavigationLink { AdaptiveChessTrainingScreen() } label: { Label("ELO-adaptive lessons",systemImage:"brain.head.profile").font(.subheadline.bold()).frame(maxWidth:.infinity).padding(12).background(.red.opacity(0.10),in:RoundedRectangle(cornerRadius:12)) }.buttonStyle(.plain).foregroundStyle(.red)
                        HStack(spacing:12) {
                            metric("ELO","\(rating?.rating ?? 1000)")
                            metric("WINS","\(rating?.wins ?? 0)")
                            metric("GAMES","\(rating?.games ?? 0)")
                        }
                        Button { Task { await findMatch() } } label: {
                            HStack { if searching { ProgressView().tint(.white) };Text(searching ? "Finding opponent…":"Find global match");Spacer();Image(systemName:"globe") }
                                .font(.headline).foregroundStyle(.white).padding(16).frame(maxWidth:.infinity).background(.red,in:RoundedRectangle(cornerRadius:15))
                        }.disabled(searching || Auth.auth().currentUser == nil)
                        if searching { Button("Cancel matchmaking"){Task{await cancelQueue()}}.font(.footnote.bold()).foregroundStyle(.red) }
                        Text(status).font(.footnote).foregroundStyle(.secondary)
                    }.padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).stroke(.red.opacity(0.16),lineWidth:1))
                    VStack(alignment:.leading,spacing:10) {
                        Text("Friends").font(.title2.bold())
                        HStack { TextField("Friend's email address",text:$friendEmail).textInputAutocapitalization(.never).keyboardType(.emailAddress).padding(12).background(.white,in:RoundedRectangle(cornerRadius:12));Button("Add"){Task{await addFriend()}}.buttonStyle(.borderedProminent).tint(.red) }
                        ForEach(requests){r in HStack { VStack(alignment:.leading){Text(r.name).bold();Text(r.email).font(.caption).foregroundStyle(.secondary)};Spacer();Button("Accept"){Task{await accept(r)}}.buttonStyle(.borderedProminent).tint(.red) }}
                        ForEach(friends){f in HStack { Image(systemName:"person.crop.circle.fill").foregroundStyle(.red);VStack(alignment:.leading,spacing:2){Text(f.name);Text(f.email).font(.caption).foregroundStyle(.secondary)};Spacer();Button { Task { await sendJewels(to:f,amount:10) } } label: { Label("Gift 10 💎",systemImage:"gift.fill") }.font(.caption).buttonStyle(.bordered).tint(.pink);Button { Task { await sendJewels(to:f,amount:100) } } label: { Label("Streak help 100 💎",systemImage:"flame.fill") }.font(.caption).buttonStyle(.bordered).tint(.orange);Button { Task { await sendChessInvite(to:f) } } label: { Label(localized("Invite","Bjud in"),systemImage:"paperplane.fill") }.labelStyle(.iconOnly).buttonStyle(.bordered).tint(.red) }}
                        if friends.isEmpty && requests.isEmpty { Text("Add friends to build your training circle.").font(.footnote).foregroundStyle(.secondary) }
                        if !friendStreaks.isEmpty {
                            Divider()
                            Text("Friends streaks").font(.headline)
                            ForEach(friendStreaks){f in HStack{Text(f.name);Spacer();Label("\(f.streak) days",systemImage:"flame.fill").foregroundStyle(f.streak>0 ? .orange:.secondary).font(.caption.bold())}}
                        }
                    }.padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                    VStack(alignment:.leading,spacing:12) {
                        Text(localized("Followers & following","Följare och följer")).font(.title2.bold())
                        HStack {
                            TextField(localized("Search by username or email","Sök efter användarnamn eller e-post"),text:$followQuery)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .padding(12).background(.white,in:RoundedRectangle(cornerRadius:12))
                                .onChange(of:followQuery) { _, value in Task { await searchUsers(value) } }
                        }
                        ForEach(searchResults){user in
                            HStack { Group { if let raw=user.avatar_url,let url=URL(string:raw) { AsyncImage(url:url){ image in image.resizable().scaledToFill() } placeholder:{ Image(systemName:"person.crop.circle.fill").resizable().foregroundStyle(.red) }.frame(width:48,height:48).clipShape(Circle()) } else { Image(systemName:"person.crop.circle.fill").resizable().frame(width:44,height:44).foregroundStyle(.red) } }
                                VStack(alignment:.leading,spacing:3) { Text(user.name).font(.subheadline.bold());Text(courseNames(user.course_ids)).font(.caption).foregroundStyle(.secondary).lineLimit(1);Text("\(user.followers_count ?? 0) followers · \(user.friends_count ?? 0) friends").font(.caption2).foregroundStyle(.secondary) }
                                Spacer()
                                if user.is_friend != true && user.friend_request_sent != true { Button(localized("Add friend","Lägg till vän")){Task{await addFriend(user)}}.buttonStyle(.bordered).tint(.red) }
                                Button(user.is_following == true ? localized("Following","Följer"):localized("Follow","Följ")) { Task { await toggleFollow(user) } }
                                    .buttonStyle(.borderedProminent).tint(user.is_following == true ? .gray:.red)
                                Button {
                                    guard let reporter = Auth.auth().currentUser?.uid else { return }
                                    Firestore.firestore().collection("moderationQueue").addDocument(data: [
                                        "targetType": "profile",
                                        "targetId": user.id,
                                        "targetName": String(user.name.prefix(80)),
                                        "reason": "profile_report",
                                        "reporterId": reporter,
                                        "status": "pending",
                                        "createdAt": FieldValue.serverTimestamp()
                                    ])
                                } label: { Image(systemName: "flag") }
                                    .buttonStyle(.bordered).tint(.secondary)
                                    .disabled(Auth.auth().currentUser == nil)
                            }
                        }
                        HStack {
                            VStack(alignment:.leading){Text(localized("Followers","Följare")).font(.caption).foregroundStyle(.secondary);Text("\(followers.count)").font(.title2.bold())}
                            Spacer()
                            VStack(alignment:.trailing){Text(localized("Following","Följer")).font(.caption).foregroundStyle(.secondary);Text("\(following.count)").font(.title2.bold())}
                        }
                        if !followers.isEmpty { Text(localized("Recent followers","Senaste följare")).font(.headline);ForEach(followers.prefix(8)){u in Text(u.name).font(.subheadline)} }
                        if !following.isEmpty { Text("Following").font(.headline);ForEach(following.prefix(8)){u in Text(u.name).font(.subheadline)} }
                    }.padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                    if !invitations.isEmpty || !notifications.isEmpty {
                        VStack(alignment:.leading,spacing:10) {
                            Text(localized("Notifications","Aviseringar") + (unreadNotifications > 0 ? " · \(unreadNotifications)" : "")).font(.title2.bold())
                            ForEach(notifications){note in HStack(alignment:.top,spacing:10){if let raw=note.actor_avatar,let url=URL(string:raw){AsyncImage(url:url){$0.resizable().scaledToFill()}placeholder:{Image(systemName:"person.circle.fill")}.frame(width:36,height:36).clipShape(Circle())}else{Image(systemName:"bell.badge.fill").foregroundStyle(.red)};VStack(alignment:.leading,spacing:3){Text(note.title).font(.subheadline.bold());Text(note.actor_name+" "+note.body).font(.caption).foregroundStyle(.secondary)};Spacer();if note.read_at == nil { Circle().fill(.red).frame(width:7,height:7) }}.contentShape(Rectangle()).onTapGesture{Task{await markNotificationRead(note)}} }
                            Divider()
                            Text(localized("Chess invitations","Schackinbjudningar")).font(.headline)
                            ForEach(invitations.filter{$0.status == "pending"}){invite in
                                HStack {
                                    VStack(alignment:.leading,spacing:3) {
                                        Text(invite.sender_name == "" ? localized("Chess challenge","Schackutmaning"):invite.sender_name+localized(" challenged you"," utmanade dig")).font(.subheadline.bold())
                                        Text(localized("Chess game invitation","Inbjudan till schackparti")).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button(localized("Accept","Acceptera")){Task{await acceptInvite(invite)}}.buttonStyle(.borderedProminent).tint(.red)
                                    Button(localized("Decline","Avböj")){Task{await declineInvite(invite)}}.buttonStyle(.bordered)
                                }
                            }
                        }.padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                    }
                    VStack(alignment:.leading,spacing:10) {
                        Text("Global leaderboard").font(.title2.bold())
                        ForEach(Array(leaderboard.prefix(20).enumerated()),id:\.offset){i,p in HStack { Text("#\(i+1)").font(.caption.bold()).foregroundStyle(.secondary).frame(width:30);Text(p.name).font(.subheadline.bold());Spacer();Text("\(p.rating) ELO").font(.subheadline.monospacedDigit()).foregroundStyle(.red) }.padding(10).background(.white.opacity(0.6),in:RoundedRectangle(cornerRadius:10)) }
                    }.padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
                }.padding()
            }}
        }.task { await requestNotificationPermission(); await loadData(); await refreshInvitations(); await refreshNotifications(); while !Task.isCancelled { try? await Task.sleep(for:.seconds(15)); if !Task.isCancelled { await refreshInvitations(); await refreshNotifications() } } }
        .sheet(item:$activeMatch){match in ChessMatchScreen(matchID:match.id)}
    }
    private func localized(_ english:String,_ swedish:String)->String { store.appLanguage == "sv" ? swedish : english }
    private func courseNames(_ ids:[String]?)->String { guard let ids,!ids.isEmpty else{return localized("Learner","Elev")}; return ids.map { id in Curriculum.courses.first(where:{$0.id==id})?.title ?? id.replacingOccurrences(of:"-",with:" ").capitalized }.joined(separator:" · ") }
    private func metric(_ label:String,_ value:String)->some View { VStack(alignment:.leading,spacing:4){Text(label).font(.caption2.bold()).foregroundStyle(.secondary);Text(value).font(.title2.bold().monospacedDigit())}.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:12)) }
    private func loadData() async {
        rating=await DojoAPI.request("/chess/rating")
        if let current=rating?.rating { adaptiveRating=current }
        friends=(await DojoAPI.request("/friends") as FriendsResponse?)?.friends ?? []
        requests=(await DojoAPI.request("/friends/requests") as FriendRequestsResponse?)?.requests ?? []
        friendStreaks=(await DojoAPI.request("/friends/streaks") as FriendStreaksResponse?)?.streaks ?? []
        followers=(await DojoAPI.request("/social/followers") as SocialUsersResponse?)?.users ?? []
        following=(await DojoAPI.request("/social/following") as SocialUsersResponse?)?.users ?? []
        invitations=(await DojoAPI.request("/chess/invitations") as ChessInvitationsResponse?)?.invitations ?? []
        await refreshNotifications()
        leaderboard=(await DojoAPI.request("/chess/leaderboard") as LeaderboardResponse?)?.players ?? []
    }
    private func requestNotificationPermission() async {
        let settings=await UNUserNotificationCenter.current().notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            let granted=(try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.badge,.sound])) ?? false
            notificationsPermission=granted
            if granted { await MainActor.run { UIApplication.shared.registerForRemoteNotifications() } }
        } else { notificationsPermission=settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional; if notificationsPermission { await MainActor.run { UIApplication.shared.registerForRemoteNotifications() } } }
    }
    private func refreshNotifications() async {
        guard let result:NotificationsResponse=await DojoAPI.request("/notifications") else{return}
        let previous=Set(UserDefaults.standard.stringArray(forKey:"learny.seenNotifications") ?? [])
        let current=Set(result.notifications.map{$0.id})
        if notificationsPermission {
            for note in result.notifications where !previous.contains(note.id) {
                let content=UNMutableNotificationContent()
                content.title=note.title
                content.body=note.actor_name+" "+note.body
                content.sound = .default
                UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:note.id,content:content,trigger:nil))
            }
        }
        UserDefaults.standard.set(Array(current),forKey:"learny.seenNotifications")
        notifications=result.notifications
        unreadNotifications=result.unread_count
    }
    private func markNotificationRead(_ note:LearnyNotification) async {
        struct ReadResult:Decodable { let read:Bool }
        let _:ReadResult?=await DojoAPI.request("/notifications/\(note.id)/read",method:"POST",body:[:])
        await refreshNotifications()
    }
    private func addFriend(_ user:SocialUserData) async {
        struct Result:Decodable { let id:String;let status:String }
        let result:Result?=await DojoAPI.request("/friends/request",method:"POST",body:["userId":user.id])
        status=result == nil ? localized("Could not send friend request.","Kunde inte skicka vänförfrågan.") : localized("Friend request sent.","Vänförfrågan skickad.")
        await loadData();await searchUsers(followQuery)
    }
    private func sendJewels(to friend:FriendData,amount:Int) async {
        let result:WalletGiftResponse?=await DojoAPI.request("/wallet/gift",method:"POST",body:["friendId":friend.id,"amount":amount])
        if let result { store.jewels=result.senderBalance;UserDefaults.standard.set(result.senderBalance,forKey:"learny.jewels");status="Sent \(amount) jewels to "+friend.name+"." }
        else { status="Could not send jewels. Check your wallet balance and online connection." }
    }
    private func addFriend() async {
        guard !friendEmail.isEmpty else{return}
        struct Result:Decodable{let id:String;let status:String}
        let result:Result?=await DojoAPI.request("/friends/request",method:"POST",body:["email":friendEmail])
        status=result == nil ? localized("Could not send friend request. Check the email and try again.","Kunde inte skicka vänförfrågan. Kontrollera e-postadressen och försök igen.") : localized("Friend request sent.","Vänförfrågan skickad.")
        friendEmail=""
        await loadData()
    }
    private func accept(_ request:FriendRequestData) async {
        struct Result:Decodable{let accepted:Bool}
        let _:Result?=await DojoAPI.request("/friends/requests/\(request.id)/accept",method:"POST",body:[:])
        await loadData()
    }
    private func refreshInvitations() async { invitations=(await DojoAPI.request("/chess/invitations") as ChessInvitationsResponse?)?.invitations ?? [] }
    private func searchUsers(_ query:String) async {
        guard query.trimmingCharacters(in:.whitespacesAndNewlines).count >= 2 else { searchResults=[];return }
        searchResults=(await DojoAPI.request("/users/search?q="+(query.addingPercentEncoding(withAllowedCharacters:.urlQueryAllowed) ?? query)) as SocialUsersResponse?)?.users ?? []
    }
    private func toggleFollow(_ user:SocialUserData) async {
        let followingNow=user.is_following == true
        struct FollowResult:Decodable { let following:Bool }
        let result:FollowResult?=await DojoAPI.request("/users/\(user.id)/follow",method:followingNow ? "DELETE":"POST",body:[:])
        if result != nil {
            if let index=searchResults.firstIndex(where:{$0.id==user.id}) { searchResults[index].is_following = !followingNow }
            followers=(await DojoAPI.request("/social/followers") as SocialUsersResponse?)?.users ?? []
            following=(await DojoAPI.request("/social/following") as SocialUsersResponse?)?.users ?? []
        }
    }
    private func sendChessInvite(to friend:FriendData) async {
        struct InviteResult:Decodable { let id:String;let status:String }
        let result:InviteResult?=await DojoAPI.request("/chess/invitations",method:"POST",body:["friendId":friend.id])
        status=result == nil ? localized("Could not send chess invitation. Make sure you are friends.","Kunde inte skicka schackinbjudan. Kontrollera att ni är vänner.") : localized("Chess invitation sent to "+friend.name+".","Schackinbjudan skickad till "+friend.name+".")
        invitations=(await DojoAPI.request("/chess/invitations") as ChessInvitationsResponse?)?.invitations ?? []
    }
    private func acceptInvite(_ invite:ChessInvitationData) async {
        let result:ChessQueueResponse?=await DojoAPI.request("/chess/invitations/\(invite.id)/accept",method:"POST",body:[:])
        if let match=result?.match { activeMatch=match;status=localized("Chess invitation accepted. Game started!","Schackinbjudan accepterad. Spelet har startat!") }
        else { status=localized("Could not accept this invitation.","Kunde inte acceptera inbjudan.") }
        await loadData()
    }
    private func declineInvite(_ invite:ChessInvitationData) async {
        struct DeclineResult:Decodable { let declined:Bool }
        let _:DeclineResult?=await DojoAPI.request("/chess/invitations/\(invite.id)/decline",method:"POST",body:[:])
        await loadData()
    }
    private func findMatch() async {
        searching=true
        status=localized("Searching worldwide for a player close to your ELO…","Söker globalt efter en spelare med liknande ELO…")
        for _ in 0..<60 {
            let result:ChessQueueResponse?=await DojoAPI.request("/chess/queue",method:"POST",body:[:])
            if let result,result.status=="matched",let match=result.match {
                let gap=result.ratingDifference ?? 0
                let rival=result.opponentRating.map(String.init) ?? "?"
                activeMatch=match
                status=store.appLanguage == "sv" ? "Matchad! Motståndare: \(rival) ELO · skillnad: \(gap). Lycka till!" : "Matched! Opponent: \(rival) ELO · rating difference: \(gap). Good luck!"
                searching=false
                await loadData()
                return
            }
            if let result,result.status=="queued" {
                let range=result.searchRange ?? 100
                let waited=result.waitSeconds ?? 0
                status=store.appLanguage == "sv" ? "Söker globalt inom ±\(range) ELO · väntat \(waited) s. Sökintervallet utökas gradvis för en rättvis match." : "Searching globally within ±\(range) ELO · waiting \(waited)s. The range expands gradually to find a fair match."
            } else {
                status=localized("Connecting to global matchmaking…","Ansluter till global matchmaking…")
            }
            try? await Task.sleep(for:.seconds(2))
        }
        struct CancelResult:Decodable { let status:String }
        let _:CancelResult?=await DojoAPI.request("/chess/queue",method:"DELETE")
        searching=false
        status=localized("No close opponent found yet. Try again or keep your rating range open a little longer.","Hittade ingen motståndare med liknande ELO ännu. Försök igen eller vänta lite längre.")
    }
    private func cancelQueue() async {
        struct Result:Decodable{let status:String}
        let _:Result?=await DojoAPI.request("/chess/queue",method:"DELETE")
        searching=false;status=localized("Matchmaking cancelled.","Matchsökningen avbröts.")
    }
}

private struct ChessMatchResponse:Decodable { let id:String;let white_id:String;let black_id:String;let status:String;let result:String?;let current_fen:String;let moves:[ChessMove] }
private struct ChessMoveResponse:Decodable { let matchId:String;let fen:String;let moves:[ChessMove];let result:String?;let check:Bool;let checkmate:Bool }

struct ChessMatchScreen:View {
    let matchID:String
    @State private var match:ChessMatchResponse?
    @State private var selected:String?
    @State private var message="Loading match…"
    @State private var matchListener:ListenerRegistration?
    private let files=Array("abcdefgh")
    var body:some View {
        NavigationStack { ZStack { Backdrop();ScrollView {
            VStack(spacing:14) {
                Text("ONLINE CHESS").font(.caption.bold()).tracking(2).foregroundStyle(.red)
                Text(match?.status=="finished" ? "Match complete":"Your match").font(.largeTitle.bold())
                if let match {
                    Text(match.result=="draw" ? "Draw":match.result==nil ? "Live game":(match.result=="white" ? "White wins":"Black wins")).font(.headline)
                    board(match.current_fen)
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                    VStack(alignment:.leading,spacing:6){Text("Move history").font(.headline);ForEach(Array(match.moves.enumerated()),id:\.offset){i,m in Text("\(i+1). \(m.san)").font(.caption.monospaced()).foregroundStyle(.secondary)}}
                }
                Button("Refresh board"){Task{await refresh()}}.buttonStyle(.bordered).tint(.red)
            }.padding()
        }} }.navigationTitle("Chess match").navigationBarTitleDisplayMode(.inline)
        .task { await refresh();connectRealtime() }
        .onDisappear { matchListener?.remove() }
    }
    private func board(_ fen:String)->some View {
        let squares=fen.split(separator:" ").first.map(String.init) ?? ""
        let rows=squares.split(separator:"/")
        return VStack(spacing:0) {
            ForEach(0..<8,id:\.self){r in HStack(spacing:0){ForEach(0..<8,id:\.self){f in
                let square="\(files[f])\(8-r)"
                let piece=pieceAt(rows:rows,row:r,file:f)
                Button { Task { await tap(square,piece:piece) } } label: {
                    ZStack { Rectangle().fill((r+f).isMultiple(of:2) ? Color(red:0.94,green:0.86,blue:0.75):Color(red:0.55,green:0.35,blue:0.26))
                        if selected==square { Rectangle().stroke(.yellow,lineWidth:4) }
                        Text(piece).font(.system(size:28)).foregroundStyle(Color.white).shadow(color:.black.opacity(0.4),radius:1)
                    }.frame(maxWidth:.infinity).aspectRatio(1,contentMode:.fit)
                }.buttonStyle(.plain)
            }}}
        }.clipShape(RoundedRectangle(cornerRadius:10)).overlay(RoundedRectangle(cornerRadius:10).stroke(.red.opacity(0.3),lineWidth:2))
    }
    private func pieceAt(rows:[Substring],row:Int,file:Int)->String {
        guard rows.count==8 else{return ""}
        var expanded=""
        for char in rows[row] { if let n=char.wholeNumberValue { expanded += String(repeating:" ",count:n) } else { expanded.append(char) } }
        guard file<expanded.count else{return ""}
        let ch=Array(expanded)[file]
        let map:[Character:String]=["K":"♔","Q":"♕","R":"♖","B":"♗","N":"♘","P":"♙","k":"♚","q":"♛","r":"♜","b":"♝","n":"♞","p":"♟"]
        return map[ch] ?? ""
    }
    private func tap(_ square:String,piece:String) async {
        guard match?.status=="active" else{return}
        if selected==nil { if !piece.isEmpty {selected=square};return }
        guard let from=selected else{return}
        selected=nil
        struct MoveResult:Decodable { let matchId:String;let fen:String;let result:String?;let check:Bool;let checkmate:Bool }
        let result:MoveResult?=await DojoAPI.request("/chess/matches/\(matchID)/move",method:"POST",body:["from":from,"to":square])
        if result == nil {message="Move rejected. It may be your opponent's turn or the move may be illegal."}
        else {message=result?.checkmate==true ? "Checkmate!":result?.check==true ? "Check!":"Move sent.";await refresh()}
    }
    private func refresh() async {
        match=await DojoAPI.request("/chess/matches/\(matchID)")
        if match?.status=="finished" { message=match?.result=="draw" ? "The game ended in a draw.":"The game has ended." }
    }
    private func connectRealtime() {
        let matchID=self.matchID
        matchListener?.remove()
        matchListener=Firestore.firestore().collection("chessMatches").document(matchID).addSnapshotListener { snapshot,error in
            guard error == nil,let data=snapshot?.data(),
                  let white=data["white_id"] as? String,let black=data["black_id"] as? String,
                  let status=data["status"] as? String,let fen=data["current_fen"] as? String else{return}
            let moves=(data["moves"] as? [[String:Any]] ?? []).compactMap { item -> ChessMove? in
                guard let from=item["from"] as? String,let to=item["to"] as? String,
                      let san=item["san"] as? String,let moveFen=item["fen"] as? String,
                      let by=item["by"] as? String,let at=item["at"] as? String else{return nil}
                return ChessMove(from:from,to:to,san:san,fen:moveFen,by:by,at:at)
            }
            let updated=ChessMatchResponse(id:matchID,white_id:white,black_id:black,status:status,result:data["result"] as? String,current_fen:fen,moves:moves)
            DispatchQueue.main.async { match=updated }
        }
    }
}
