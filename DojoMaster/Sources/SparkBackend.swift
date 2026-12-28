import Foundation
import FirebaseAuth
import FirebaseFirestore
import CryptoKit

enum SparkBackend {
    private static let db = Firestore.firestore()
    private static var uid: String? { Auth.auth().currentUser?.uid }

    static func request<T: Decodable>(_ rawPath: String, method: String = "GET", body: [String: Any]? = nil) async -> T? {
        guard let uid else { return nil }
        do {
            let components = URLComponents(string: "https://learny.invalid" + rawPath)
            let path = components?.path ?? rawPath
            let query = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            let value: Any
            switch (method.uppercased(), path) {
            case ("GET", "/wallet"):
                let ref = db.collection("wallets").document(uid)
                let snap = try await ref.getDocument()
                if !snap.exists { try await ref.setData(["balance": 0, "updatedAt": FieldValue.serverTimestamp()]) }
                let fresh = try await ref.getDocument()
                value = ["balance": fresh.data()?["balance"] as? Int ?? 0]
            case ("POST", "/wallet/spend"):
                guard let purpose = body?["purpose"] as? String else { return nil }
                let costs = ["energy_refill": 20, "double_xp": 50, "streak_restore": 100]
                guard let cost = costs[purpose] else { return nil }
                let ref = db.collection("wallets").document(uid)
                let snap = try await ref.getDocument()
                let balance = snap.data()?["balance"] as? Int ?? 0
                guard snap.exists, balance >= cost else { return nil }
                try await ref.updateData(["balance": FieldValue.increment(Int64(-cost)), "updatedAt": FieldValue.serverTimestamp()])
                value = ["balance": balance - cost, "purpose": purpose, "cost": cost]
            case ("POST", "/progress/complete"):
                guard let lessonId = body?["lessonId"] as? String, !lessonId.isEmpty else { return nil }
                let safeLessonId = String(lessonId.prefix(160)).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? UUID().uuidString
                let lessonRef = db.collection("users").document(uid).collection("completedLessons").document(safeLessonId)
                let walletRef = db.collection("wallets").document(uid)
                let old = try await lessonRef.getDocument()
                if old.exists {
                    let wallet = try await walletRef.getDocument()
                    value = ["completed": false, "lesson": NSNull(), "walletBalance": wallet.data()?["balance"] as? Int ?? 0]
                } else {
                    let batch = db.batch()
                    batch.setData(["lessonId": String(lessonId.prefix(160)), "completedAt": FieldValue.serverTimestamp(), "xp": 25], forDocument: lessonRef)
                    let wallet = try await walletRef.getDocument()
                    if wallet.exists {
                        let balance = wallet.data()?["balance"] as? Int ?? 0
                        batch.updateData(["balance": FieldValue.increment(10), "lastRewardLessonId": safeLessonId, "updatedAt": FieldValue.serverTimestamp()], forDocument: walletRef)
                    } else {
                        batch.setData(["balance": 10, "lastRewardLessonId": safeLessonId, "updatedAt": FieldValue.serverTimestamp()], forDocument: walletRef)
                    }
                    try await batch.commit()
                    let fresh = try await walletRef.getDocument()
                    value = ["completed": true, "lesson": ["lesson_id": lessonId, "completed_at": ISO8601DateFormatter().string(from: Date()), "xp": 25], "walletBalance": fresh.data()?["balance"] as? Int ?? 0]
                }
            case ("GET", "/progress"):
                let snap = try await db.collection("users").document(uid).collection("completedLessons").order(by: "completedAt", descending: true).limit(to: 5000).getDocuments()
                let lessons: [[String: Any]] = snap.documents.map { doc in
                    ["lesson_id": doc.data()["lessonId"] as? String ?? doc.documentID,
                     "completed_at": (doc.data()["completedAt"] as? Timestamp)?.dateValue().ISO8601Format() ?? ISO8601DateFormatter().string(from: Date()),
                     "xp": doc.data()["xp"] as? Int ?? 25]
                }
                value = ["lessons": lessons, "totalXP": lessons.reduce(0) { $0 + ($1["xp"] as? Int ?? 25) }]
            case ("GET", "/profile"):
                let snap = try await db.collection("users").document(uid).getDocument()
                let d = snap.data() ?? [:]
                value = ["id": uid, "name": d["displayName"] as? String ?? Auth.auth().currentUser?.displayName ?? "Learny member",
                         "email": Auth.auth().currentUser?.email ?? "", "avatar_url": d["avatarUrl"] ?? NSNull(),
                         "course_ids": d["courseIds"] ?? [], "followers_count": 0, "friends_count": 0]
            case ("PUT", "/profile"):
                var data: [String: Any] = ["email": Auth.auth().currentUser?.email ?? "", "updatedAt": FieldValue.serverTimestamp()]
                if let ids = body?["courseIds"] as? [String] { data["courseIds"] = ids }
                if let avatar = body?["avatarUrl"] { data["avatarUrl"] = avatar }
                let publicRef = db.collection("publicProfiles").document(uid)
                let existingPublic = try await publicRef.getDocument()
                let name = Auth.auth().currentUser?.displayName ?? existingPublic.data()?["displayName"] as? String ?? "Learny member"
                data["displayName"] = name
                data["nameLower"] = name.lowercased()
                try await db.collection("users").document(uid).setData(data, merge: true)
                var publicData: [String: Any] = ["displayName": name, "nameLower": name.lowercased()]
                if let avatar = body?["avatarUrl"] { publicData["avatarUrl"] = avatar }
                else if let avatar = existingPublic.data()?["avatarUrl"] { publicData["avatarUrl"] = avatar }
                if let ids = body?["courseIds"] { publicData["courseIds"] = ids }
                else { publicData["courseIds"] = existingPublic.data()?["courseIds"] ?? [] }
                try await publicRef.setData(publicData, merge: true)
                if let email = Auth.auth().currentUser?.email?.lowercased() {
                    let digest = SHA256.hash(data: Data(email.utf8)).map { String(format: "%02x", $0) }.joined()
                    try await db.collection("emailLookup").document(digest).setData(["userId": uid])
                }
                value = ["id": uid]
            case ("GET", "/friends"):
                let a = try await db.collection("friendships").whereField("userA", isEqualTo: uid).getDocuments()
                let b = try await db.collection("friendships").whereField("userB", isEqualTo: uid).getDocuments()
                let ids = (a.documents.compactMap { $0.data()["userB"] as? String } + b.documents.compactMap { $0.data()["userA"] as? String })
                let friends = await userSummaries(ids)
                value = ["friends": friends]
            case ("GET", "/friends/requests"):
                let snap = try await db.collection("friendRequests").whereField("recipientId", isEqualTo: uid).whereField("status", isEqualTo: "pending").order(by: "createdAt", descending: true).getDocuments()
                let requests = await withTaskGroup(of: [String: Any].self) { group in
                    for doc in snap.documents {
                        let sender = doc.data()["senderId"] as? String ?? ""
                        group.addTask { let user = try? await db.collection("publicProfiles").document(sender).getDocument(); return ["id": doc.documentID, "sender_id": sender, "name": user?.data()?["displayName"] as? String ?? "Learny member", "email": user?.data()?["email"] as? String ?? ""] }
                    }
                    var result: [[String: Any]] = []; for await item in group { result.append(item) }; return result
                }
                value = ["requests": requests]
            case ("POST", _) where path.hasPrefix("/friends/requests/") && path.hasSuffix("/accept"):
                let requestId = String(path.dropFirst("/friends/requests/".count).dropLast("/accept".count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                let requestRef = db.collection("friendRequests").document(requestId)
                let requestSnap = try await requestRef.getDocument()
                guard requestSnap.exists,
                      requestSnap.data()?["recipientId"] as? String == uid,
                      requestSnap.data()?["status"] as? String == "pending",
                      let sender = requestSnap.data()?["senderId"] as? String else { return nil }
                let pair = [uid, sender].sorted()
                let batch = db.batch()
                batch.updateData(["status": "accepted", "updatedAt": FieldValue.serverTimestamp()], forDocument: requestRef)
                batch.setData(["userA": pair[0], "userB": pair[1], "createdAt": FieldValue.serverTimestamp()], forDocument: db.collection("friendships").document(pair.joined(separator: "__")))
                try await batch.commit()
                value = ["accepted": true]
            case ("POST", "/wallet/gift"):
                guard let target = body?["friendId"] as? String,
                      let amount = body?["amount"] as? Int,
                      target != uid, amount > 0, amount <= 1000 else { return nil }
                let pair = [uid, target].sorted()
                let friendship = try await db.collection("friendships").document(pair.joined(separator: "__")).getDocument()
                let senderRef = db.collection("wallets").document(uid)
                let recipientRef = db.collection("wallets").document(target)
                let sender = try await senderRef.getDocument()
                let senderBalance = sender.data()?["balance"] as? Int ?? 0
                guard friendship.exists, sender.exists, senderBalance >= amount else { return nil }
                let transferId = UUID().uuidString
                let transferRef = db.collection("jewelTransfers").document(transferId)
                let batch = db.batch()
                batch.updateData(["balance": FieldValue.increment(Int64(-amount)), "lastTransferId": transferId, "updatedAt": FieldValue.serverTimestamp()], forDocument: senderRef)
                batch.setData(["balance": FieldValue.increment(Int64(amount)), "lastTransferId": transferId, "updatedAt": FieldValue.serverTimestamp()], forDocument: recipientRef, merge: true)
                batch.setData(["senderId": uid, "recipientId": target, "amount": amount, "createdAt": FieldValue.serverTimestamp()], forDocument: transferRef)
                try await batch.commit()
                value = ["sent": amount, "senderBalance": senderBalance - amount, "recipientBalance": 0]
            case ("POST", "/friends/request"):
                var targetId = body?["userId"] as? String ?? ""
                if targetId.isEmpty, let email = body?["email"] as? String {
                    let matches = try await db.collection("users").whereField("email", isEqualTo: email.lowercased()).limit(to: 1).getDocuments()
                    let digest = SHA256.hash(data: Data(email.lowercased().utf8)).map { String(format: "%02x", $0) }.joined()
                    let lookup = try await db.collection("emailLookup").document(digest).getDocument()
                    targetId = lookup.data()?["userId"] as? String ?? ""
                }
                guard !targetId.isEmpty, targetId != uid else { return nil }
                let id = uid + "__" + targetId
                try await db.collection("friendRequests").document(id).setData(["senderId": uid, "recipientId": targetId, "status": "pending", "createdAt": FieldValue.serverTimestamp(), "updatedAt": FieldValue.serverTimestamp()])
                value = ["id": id, "status": "pending"]
            case ("GET", "/social/followers"), ("GET", "/social/following"):
                let field = path == "/social/followers" ? "followedId" : "followerId"
                let other = path == "/social/followers" ? "followerId" : "followedId"
                let snap = try await db.collection("follows").whereField(field, isEqualTo: uid).order(by: "createdAt", descending: true).limit(to: 200).getDocuments()
                value = ["users": await userSummaries(snap.documents.compactMap { $0.data()[other] as? String })]
            case ("POST", _) where path.hasPrefix("/users/") && path.hasSuffix("/follow"):
                let target = path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
                guard !target.isEmpty, target != uid else { return nil }
                try await db.collection("follows").document(uid + "__" + target).setData(["followerId": uid, "followedId": target, "createdAt": FieldValue.serverTimestamp()])
                value = ["following": true]
            case ("DELETE", _) where path.hasPrefix("/users/") && path.hasSuffix("/follow"):
                let target = path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
                try await db.collection("follows").document(uid + "__" + target).delete()
                value = ["following": false]
            case ("GET", "/users/search"):
                let term = (query["q"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard term.count >= 2 else { value = ["users": []]; break }
                let snap = try await db.collection("publicProfiles").order(by: "nameLower").start(at: [term]).end(at: [term + "\u{f8ff}"]).limit(to: 25).getDocuments()
                var profileDocs = snap.documents
                if term.contains("@") {
                    let digest = SHA256.hash(data: Data(term.utf8)).map { String(format: "%02x", $0) }.joined()
                    let lookup = try await db.collection("emailLookup").document(digest).getDocument()
                    if let target = lookup.data()?["userId"] as? String, target != uid,
                       let profile = try? await db.collection("publicProfiles").document(target).getDocument(),
                       profile.exists, !profileDocs.contains(where: { $0.documentID == target }) {
                        profileDocs.append(profile)
                    }
                }
                var users: [[String: Any]] = []
                for doc in profileDocs where doc.documentID != uid {
                    let follow = try await db.collection("follows").document(uid + "__" + doc.documentID).getDocument()
                    let friendshipId = [uid, doc.documentID].sorted().joined(separator: "__")
                    let friend = try await db.collection("friendships").document(friendshipId).getDocument()
                    let sent = try await db.collection("friendRequests").document(uid + "__" + doc.documentID).getDocument()
                    users.append(["id": doc.documentID, "name": doc.data()["displayName"] as? String ?? "Learny member",
                                  "avatar_url": doc.data()["avatarUrl"] ?? NSNull(), "course_ids": doc.data()["courseIds"] ?? [],
                                  "is_following": follow.exists,
                                  "is_friend": friend.exists, "friend_request_sent": sent.data()?["status"] as? String == "pending"])
                }
                value = ["users": users]
            case ("POST", "/devices/fcm"):
                guard let token = body?["token"] as? String, token.count >= 20, token.count <= 4096 else { return nil }
                try await db.collection("users").document(uid).collection("devices").document("primary").setData(["token": token, "updatedAt": FieldValue.serverTimestamp()], merge: true)
                value = ["registered": true]
            case ("GET", "/notifications"):
                let snap = try await db.collection("users").document(uid).collection("notifications").order(by: "createdAt", descending: true).limit(to: 100).getDocuments()
                let notes: [[String: Any]] = snap.documents.map { doc in
                    ["id": doc.documentID, "kind": doc.data()["kind"] as? String ?? "general",
                     "title": doc.data()["title"] as? String ?? "Learny",
                     "body": doc.data()["body"] as? String ?? "",
                     "actor_name": doc.data()["actorName"] as? String ?? "Learny member",
                     "actor_avatar": doc.data()["actorAvatar"] ?? NSNull(),
                     "read_at": ((doc.data()["readAt"] as? Timestamp)?.dateValue().ISO8601Format() as Any?) ?? NSNull()]
                }
                value = ["notifications": notes, "unread_count": snap.documents.filter { $0.data()["readAt"] == nil }.count]
            case ("POST", _) where path.hasPrefix("/notifications/") && path.hasSuffix("/read"):
                let noteId = String(path.dropFirst("/notifications/".count).dropLast("/read".count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                try await db.collection("users").document(uid).collection("notifications").document(noteId).updateData(["readAt": FieldValue.serverTimestamp()])
                value = ["read": true]
            case ("GET", _) where path.hasPrefix("/chess/matches/"):
                let matchId = String(path.dropFirst("/chess/matches/".count))
                let match = try await db.collection("chessMatches").document(matchId).getDocument()
                guard match.exists, let data = match.data(),
                      [data["white_id"] as? String, data["black_id"] as? String].compactMap({ $0 }).contains(uid) else { return nil }
                value = ["id": matchId, "white_id": data["white_id"] ?? "", "black_id": data["black_id"] ?? "",
                         "status": data["status"] ?? "active", "result": data["result"] ?? NSNull(),
                         "current_fen": data["current_fen"] ?? "", "moves": data["moves"] ?? []]
            case ("GET", "/chess/rating"):
                let snap = try await db.collection("chessRatings").document(uid).getDocument()
                let d = snap.data() ?? [:]
                value = ["rating": d["rating"] as? Int ?? 1000, "games": d["games"] as? Int ?? 0, "wins": d["wins"] as? Int ?? 0, "losses": d["losses"] as? Int ?? 0, "draws": d["draws"] as? Int ?? 0]
            case ("GET", "/chess/leaderboard"):
                let snap = try await db.collection("chessRatings").order(by: "rating", descending: true).limit(to: 50).getDocuments()
                var players: [[String: Any]] = []
                for doc in snap.documents {
                    let user = try await db.collection("publicProfiles").document(doc.documentID).getDocument()
                    players.append(["id": doc.documentID, "name": user.data()?["displayName"] as? String ?? "Learny member",
                                    "rating": doc.data()["rating"] as? Int ?? 1000, "games": doc.data()["games"] as? Int ?? 0, "wins": doc.data()["wins"] as? Int ?? 0])
                }
                value = ["players": players]
            default:
                return nil
            }
            let data = try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed])
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            print("Learny Spark backend error: \(error.localizedDescription)")
            return nil
        }
    }

    private static func userSummaries(_ ids: [String]) async -> [[String: Any]] {
        var result: [[String: Any]] = []
        for id in ids {
            let snap = try? await db.collection("publicProfiles").document(id).getDocument()
            result.append(["id": id, "name": snap?.data()?["displayName"] as? String ?? "Learny member",
                           "email": snap?.data()?["email"] as? String ?? ""])
        }
        return result
    }
}
