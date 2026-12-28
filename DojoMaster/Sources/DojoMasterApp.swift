import SwiftUI
import Security
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseMessaging
import UserNotifications
import UIKit

private struct LearnyProfileSync: Decodable { let id: String }
private struct PushTokenResponse:Decodable { let registered:Bool }
private struct LearnyProfileData: Decodable { let avatar_url: String? }
struct WalletSpendResponse:Decodable { let balance:Int;let purpose:String;let cost:Int }

final class LearnyNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = LearnyNotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner,.sound,.badge])
    }
}

final class LearnyAppDelegate:NSObject,UIApplicationDelegate,MessagingDelegate {
    func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]? = nil)->Bool {
        Messaging.messaging().delegate=self
        UNUserNotificationCenter.current().delegate=LearnyNotificationDelegate.shared
        return true
    }
    func application(_ application:UIApplication,didRegisterForRemoteNotificationsWithDeviceToken deviceToken:Data) {
        Messaging.messaging().apnsToken=deviceToken
    }
    func messaging(_ messaging:Messaging,didReceiveRegistrationToken fcmToken:String?) {
        guard let token=fcmToken,!token.isEmpty else{return}
        UserDefaults.standard.set(token,forKey:"learny.fcmToken")
        Task { let _:PushTokenResponse? = await DojoAPI.request("/devices/fcm",method:"POST",body:["token":token]) }
    }
}

@main
struct LearnyApp: App {
    @UIApplicationDelegateAdaptor(LearnyAppDelegate.self) private var appDelegate
    @StateObject private var academy = AcademyStore()
    @AppStorage("learny.darkMode") private var darkMode = false
    init() {
        UNUserNotificationCenter.current().delegate = LearnyNotificationDelegate.shared
        if FirebaseApp.app() == nil, Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil {
            FirebaseApp.configure()
        }
    }
    var body: some Scene {
        WindowGroup { AcademyTabs().environmentObject(academy).environment(\.locale, Locale(identifier: academy.appLanguage)).preferredColorScheme(darkMode ? .dark : .light) }
    }
}

struct Course: Identifiable {
    let id, title, icon, summary: String
    let chapters: [String]
    let tint: Color
}
enum Curriculum {
    static let courses: [Course] = [
        .init(id:"kickboxing",title:"Kickboxing",icon:"figure.kickboxing",summary:"Punches, kicks, combinations and ring movement.",chapters:["Stance & Guard","Footwork","Straight Punches","Roundhouse Kicks","Combinations"],tint:.red),
        .init(id:"boxing",title:"Boxing",icon:"figure.boxing",summary:"Sharp hands, defense and movement.",chapters:["Boxing Stance","Jab & Cross","Hooks & Uppercuts","Slips & Blocks","Ring Footwork"],tint:.red),
        .init(id:"bjj",title:"Brazilian Jiu-Jitsu",icon:"figure.grappling",summary:"Positions, escapes, control and submission safety.",chapters:["Positions","Guard Basics","Escapes","Sweeps","Submission Safety"],tint:.red),
        .init(id:"muaythai",title:"Muay Thai",icon:"figure.martial.arts",summary:"Hands, feet, knees, elbows and clinch fundamentals.",chapters:["Stance & Guard","Teep","Round Kicks","Knees","Clinch Basics"],tint:.red),
        .init(id:"taekwondo",title:"Taekwondo",icon:"figure.taekwondo",summary:"Dynamic kicking, balance and discipline.",chapters:["Ready Stance","Front Kick","Roundhouse Kick","Side Kick","Forms & Balance"],tint:.red),
        .init(id:"karate",title:"Karate",icon:"figure.karate",summary:"Stances, blocks, strikes and kata.",chapters:["Karate Etiquette","Stances","Blocks","Strikes","Kata Basics"],tint:.red),
        .init(id:"fundamentals",title:"Martial Arts Fundamentals",icon:"figure.mixed.cardio",summary:"Safety, conditioning, mobility and training habits.",chapters:["Training Safety","Warm-up","Balance","Distance & Timing","Recovery"],tint:.red)
    ] + AdditionalCourses.courses
}
@MainActor final class AcademyStore: ObservableObject {
    @Published var xp = UserDefaults.standard.integer(forKey:"dojo.xp")
    @Published var energy = UserDefaults.standard.object(forKey:"learny.energy") as? Int ?? 25
    @Published var jewels = UserDefaults.standard.integer(forKey:"learny.jewels")
    @Published var doubleXPUntil = UserDefaults.standard.double(forKey:"learny.doubleXPUntil")
    @Published var lastStudyDate = UserDefaults.standard.string(forKey:"learny.lastStudyDate") ?? ""
    @Published var savedStreakBeforeMiss = UserDefaults.standard.integer(forKey:"learny.savedStreakBeforeMiss")
    @Published var todayLessonCount = UserDefaults.standard.integer(forKey:"learny.todayLessonCount")
    @Published var completed = Set(UserDefaults.standard.stringArray(forKey:"dojo.completed") ?? [])
    @Published var favorites = Set(UserDefaults.standard.stringArray(forKey:"dojo.favorites") ?? [])
    @Published var watchedVideos = Set(UserDefaults.standard.stringArray(forKey:"learny.watchedVideos") ?? [])
    @Published var skippedVideos = Set(UserDefaults.standard.stringArray(forKey:"learny.skippedVideos") ?? [])
    @Published var streak = UserDefaults.standard.integer(forKey:"dojo.streak")
    @Published var learner = UserDefaults.standard.string(forKey:"dojo.name") ?? "Athlete"
    @Published var email = UserDefaults.standard.string(forKey:"dojo.email") ?? ""
    @Published var accountStatus = "Guest mode"
    @Published var appLanguage = UserDefaults.standard.string(forKey: "learny.appLanguage") ?? (Locale.preferredLanguages.first?.hasPrefix("sv") == true ? "sv" : "en")
    @Published var selectedCourseIDs = Set(UserDefaults.standard.stringArray(forKey:"dojo.selectedCourses") ?? [])
    @Published var hasCompletedOnboarding = UserDefaults.standard.bool(forKey:"dojo.onboardingComplete")
    @Published var hasEnteredApp = UserDefaults.standard.bool(forKey:"dojo.enteredApp")
    func setAppLanguage(_ code:String) { appLanguage=code; UserDefaults.standard.set(code,forKey:"learny.appLanguage") }
    func continueAsGuest() { hasEnteredApp=true; accountStatus="Guest mode"; UserDefaults.standard.set(true,forKey:"dojo.enteredApp") }
    func saveCourses(_ ids:Set<String>) {
        selectedCourseIDs = ids
        UserDefaults.standard.set(Array(ids),forKey:"dojo.selectedCourses")
        hasCompletedOnboarding = true
        UserDefaults.standard.set(true,forKey:"dojo.onboardingComplete")
        UserDefaults.standard.set(true,forKey:"dojo.authOnboardingComplete")
        Task { let _:LearnyProfileSync? = await DojoAPI.request("/profile",method:"PUT",body:["courseIds":Array(ids)]) }
    }
    func scheduleStreakReminder() {
        UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge]) { granted,_ in
            guard granted else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
            let center=UNUserNotificationCenter.current()
            center.removePendingNotificationRequests(withIdentifiers:["learny.streak.reminder"])
            let today=Calendar.current.startOfDay(for:Date())
            let todayKey=ISO8601DateFormatter().string(from:today)
            let alreadyStudied=UserDefaults.standard.string(forKey:"learny.lastStudyDate")==todayKey
            let baseDay=alreadyStudied ? (Calendar.current.date(byAdding:.day,value:1,to:today) ?? today) : today
            var components=Calendar.current.dateComponents([.year,.month,.day],from:baseDay)
            components.hour=21;components.minute=0
            var target=Calendar.current.date(from:components) ?? Date().addingTimeInterval(3600)
            if target <= Date() { target=Calendar.current.date(byAdding:.day,value:1,to:target) ?? target.addingTimeInterval(86400) }
            let content=UNMutableNotificationContent()
            content.title="3 hours left to protect your streak"
            content.body="Complete a Learny lesson before midnight to keep your streak alive."
            content.sound = .default
            let parts=Calendar.current.dateComponents([.year,.month,.day,.hour,.minute],from:target)
            let trigger=UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)
            center.add(UNNotificationRequest(identifier:"learny.streak.reminder",content:content,trigger:trigger))
        }
    }
    func loseEnergy() {
        guard energy > 0 else { return }
        energy -= 1
        UserDefaults.standard.set(energy,forKey:"learny.energy")
    }
    func refillEnergy() {
        guard energy < 25 else { return }
        Task {
            guard let result:WalletSpendResponse=await DojoAPI.request("/wallet/spend",method:"POST",body:["purpose":"energy_refill"]) else{return}
            await MainActor.run { jewels=result.balance;energy=min(25,energy+5);UserDefaults.standard.set(jewels,forKey:"learny.jewels");UserDefaults.standard.set(energy,forKey:"learny.energy") }
        }
    }
    func checkStreakStatus() {
        guard !lastStudyDate.isEmpty,let last=ISO8601DateFormatter().date(from:lastStudyDate) else{return}
        let today=Calendar.current.startOfDay(for:Date())
        let lastDay=Calendar.current.startOfDay(for:last)
        let gap=Calendar.current.dateComponents([.day],from:lastDay,to:today).day ?? 0
        if gap>1 && savedStreakBeforeMiss==0 && streak>0 {
            savedStreakBeforeMiss=streak
            UserDefaults.standard.set(savedStreakBeforeMiss,forKey:"learny.savedStreakBeforeMiss")
        }
    }
    func restoreStreakWithJewels() {
        guard savedStreakBeforeMiss>0 else { return }
        Task {
            guard let result:WalletSpendResponse=await DojoAPI.request("/wallet/spend",method:"POST",body:["purpose":"streak_restore"]) else{return}
            await MainActor.run {
                jewels=result.balance;streak=savedStreakBeforeMiss;savedStreakBeforeMiss=0
                let todayKey=ISO8601DateFormatter().string(from:Calendar.current.startOfDay(for:Date()))
                lastStudyDate=todayKey
                UserDefaults.standard.set(jewels,forKey:"learny.jewels");UserDefaults.standard.set(streak,forKey:"dojo.streak");UserDefaults.standard.set(savedStreakBeforeMiss,forKey:"learny.savedStreakBeforeMiss");UserDefaults.standard.set(lastStudyDate,forKey:"learny.lastStudyDate")
            }
        }
    }
    func restoreStreakWithLessons() {
        guard todayLessonCount>=3,savedStreakBeforeMiss>0 else { return }
        streak=savedStreakBeforeMiss;savedStreakBeforeMiss=0
        UserDefaults.standard.set(streak,forKey:"dojo.streak")
        UserDefaults.standard.set(savedStreakBeforeMiss,forKey:"learny.savedStreakBeforeMiss")
    }
    func activateDoubleXP() {
        Task {
            guard let result:WalletSpendResponse=await DojoAPI.request("/wallet/spend",method:"POST",body:["purpose":"double_xp"]) else{return}
            await MainActor.run {
                jewels=result.balance
                doubleXPUntil=Date().addingTimeInterval(1800).timeIntervalSince1970
                UserDefaults.standard.set(jewels,forKey:"learny.jewels");UserDefaults.standard.set(doubleXPUntil,forKey:"learny.doubleXPUntil")
            }
        }
    }
    func complete(_ id:String) {
        guard completed.insert(id).inserted else { return }
        let today=Calendar.current.startOfDay(for:Date())
        let todayKey=ISO8601DateFormatter().string(from:today)
        let yesterday=Calendar.current.date(byAdding:.day,value:-1,to:today)!
        let yesterdayKey=ISO8601DateFormatter().string(from:yesterday)
        if lastStudyDate == yesterdayKey { streak += 1 } else if lastStudyDate != todayKey { streak = 1 }
        if lastStudyDate != todayKey { todayLessonCount=0 }
        todayLessonCount += 1
        lastStudyDate=todayKey
        let multiplier = Date().timeIntervalSince1970 < doubleXPUntil ? 2 : 1
        xp += 25*multiplier
        jewels += 10
        energy = min(25,energy+1)
        UserDefaults.standard.set(lastStudyDate,forKey:"learny.lastStudyDate")
        UserDefaults.standard.set(jewels,forKey:"learny.jewels")
        UserDefaults.standard.set(energy,forKey:"learny.energy")
        Task {
            let result:ProgressSyncResult? = await DojoAPI.request("/progress/complete",method:"POST",body:["lessonId":id])
            if let balance=result?.walletBalance { await MainActor.run { jewels=balance;UserDefaults.standard.set(balance,forKey:"learny.jewels") } }
        }
        UserDefaults.standard.set(xp,forKey:"dojo.xp")
        UserDefaults.standard.set(jewels,forKey:"learny.jewels")
        UserDefaults.standard.set(Array(completed),forKey:"dojo.completed")
        UserDefaults.standard.set(streak,forKey:"dojo.streak")
        scheduleStreakReminder()
        if let user = Auth.auth().currentUser {
            let payload:[String:Any] = ["lessonId":id,"completedAt":FieldValue.serverTimestamp()]
            Firestore.firestore().collection("users").document(user.uid).collection("completedLessons").document(id).setData(payload) { _ in }
        }
    }
    func syncPushToken() {
        guard let token=UserDefaults.standard.string(forKey:"learny.fcmToken") else{return}
        Task { let _:PushTokenResponse? = await DojoAPI.request("/devices/fcm",method:"POST",body:["token":token]) }
    }
    func syncWallet() {
        Task {
            struct WalletResponse:Decodable { let balance:Int }
            if let wallet:WalletResponse=await DojoAPI.request("/wallet") {
                await MainActor.run { jewels=wallet.balance;UserDefaults.standard.set(wallet.balance,forKey:"learny.jewels") }
            }
        }
    }
    func markVideoStarted(_ id:String) { skippedVideos.remove(id);UserDefaults.standard.set(Array(skippedVideos),forKey:"learny.skippedVideos") }
    func markVideoSkipped(_ id:String) { guard !watchedVideos.contains(id) else{return};skippedVideos.insert(id);UserDefaults.standard.set(Array(skippedVideos),forKey:"learny.skippedVideos") }
    func markVideoWatched(_ id:String) { watchedVideos.insert(id);skippedVideos.remove(id);UserDefaults.standard.set(Array(watchedVideos),forKey:"learny.watchedVideos");UserDefaults.standard.set(Array(skippedVideos),forKey:"learny.skippedVideos") }
    func favorite(_ id:String) {
        if favorites.contains(id) { favorites.remove(id) } else { favorites.insert(id) }
        UserDefaults.standard.set(Array(favorites),forKey:"dojo.favorites")
    }
    func setAccount(name:String,email:String) {
        hasEnteredApp=true
        UserDefaults.standard.set(true,forKey:"dojo.enteredApp")
        learner = name.isEmpty ? email.components(separatedBy:"@").first ?? "Athlete" : name
        self.email = email
        UserDefaults.standard.set(learner,forKey:"dojo.name")
        UserDefaults.standard.set(email,forKey:"dojo.email")
    }
}
struct Backdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Group {
            if colorScheme == .dark {
                LinearGradient(colors:[Color(red:0.08,green:0.035,blue:0.05),Color(red:0.16,green:0.045,blue:0.07),Color(red:0.035,green:0.035,blue:0.045)],startPoint:.topLeading,endPoint:.bottomTrailing)
            } else {
                LinearGradient(colors:[Color(red:1.0,green:0.99,blue:0.99),Color(red:1.0,green:0.92,blue:0.94)],startPoint:.topLeading,endPoint:.bottomTrailing)
            }
        }.ignoresSafeArea()
    }
}
struct AcademyTabs: View {
    @EnvironmentObject private var store:AcademyStore
    var body: some View {
        Group {
            if Auth.auth().currentUser == nil {
                WelcomeAuthScreen()
            } else if !store.hasCompletedOnboarding {
                CourseOnboardingScreen()
            } else {
                TabView {
                    HomeScreen().tabItem { Label("Home",systemImage:"house.fill") }
                    LearnScreen().tabItem { Label("Learn",systemImage:"figure.martial.arts") }
                    LanguagePracticeScreen().tabItem { Label("Languages",systemImage:"character.bubble") }
                    ExpandedVideoScreen().tabItem { Label("Videos",systemImage:"play.rectangle.fill") }
                    NavigationStack { TechniqueCoachScreen() }.tabItem { Label("Coach",systemImage:"camera.viewfinder") }
                    ChessSocialScreen().tabItem { Label("Chess & Friends",systemImage:"chess.pawn.fill") }
                    StatsScreen().tabItem { Label("Progress",systemImage:"chart.bar.fill") }
                    ProfileScreen().tabItem { Label("Profile",systemImage:"person.crop.circle.fill") }
                }.tint(.red)
            }
        }
        .onAppear {
            store.checkStreakStatus()
            store.syncWallet()
            store.syncPushToken()
            store.scheduleStreakReminder()
            if Auth.auth().currentUser != nil && !UserDefaults.standard.bool(forKey:"dojo.authOnboardingComplete") {
                store.hasCompletedOnboarding=false
                UserDefaults.standard.set(false,forKey:"dojo.onboardingComplete")
            }
        }
    }
}
struct WelcomeAuthScreen:View {
    @EnvironmentObject private var store:AcademyStore
    @State private var showAuthentication=false
    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing:20) {
                Spacer()
                Image(systemName:"figure.martial.arts").font(.system(size:76,weight:.bold)).foregroundStyle(.red).frame(width:142,height:142).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:34)).overlay(RoundedRectangle(cornerRadius:34).stroke(Color.red.opacity(0.25),lineWidth:2))
                Text("LEARNY").font(.largeTitle.bold()).tracking(2)
                Text("Train your body. Sharpen your mind.").font(.headline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Spacer()
                Button { showAuthentication=true } label: { Label("Login or create account",systemImage:"person.crop.circle.fill").font(.headline).frame(maxWidth:.infinity).padding(16) }.buttonStyle(.borderedProminent).tint(.red)
                Text("Sign in or create an account to save your courses and progress.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.bottom,24)
            }.padding(24)
        }.sheet(isPresented:$showAuthentication){AuthenticationSheet()}
    }
}
struct CourseTile: View {
    let course:Course
    let progress:Double
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack { StickmanCourseArt(courseID:course.id,tint:course.tint,compact:true); Spacer(); Text("\(Int(progress*100))%").font(.caption.bold()).foregroundStyle(.secondary) }
            Text(course.title).font(.headline)
            Text(course.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            ProgressView(value:progress).tint(course.tint)
            Text("Beginner · Intermediate · Advanced").font(.caption2).foregroundStyle(.secondary)
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20)).overlay(RoundedRectangle(cornerRadius:20).stroke(Color.red.opacity(0.10),lineWidth:1)).shadow(color:.red.opacity(0.06),radius:14,y:7)
    }
}
struct HomeScreen: View {
    @EnvironmentObject var store:AcademyStore
    var body: some View {
        NavigationStack { ZStack { Backdrop(); ScrollView {
            VStack(alignment:.leading,spacing:20) {
                Text("LEARNY").font(.caption.bold()).tracking(2).foregroundStyle(.red)
                Text("Ready to train, \(store.learner)?").font(.largeTitle.bold())
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) { metric("⚡","\(store.xp)","XP"); metric("🔥","\(store.streak)","Streak"); metric("⚡","\(store.energy)/25","Energy"); metric("💎","\(store.jewels)","Jewels"); metric("🥋","\(store.completed.count)","Lessons") }
                VStack(alignment:.leading,spacing:8) { Text("Your academy").font(.title2.bold()); ProgressView(value:Double(store.completed.count),total:Double(max(TrainingCurriculum.sections.reduce(0){$0+$1.lessons.count},1))).tint(.red); Text("Keep learning a little every day.").font(.caption).foregroundStyle(.secondary) }.padding(16).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:18)).overlay(RoundedRectangle(cornerRadius:18).stroke(Color.red.opacity(0.10),lineWidth:1))
                Text("Continue learning").font(.title2.bold())
                ForEach(Curriculum.courses.filter { store.selectedCourseIDs.contains($0.id) }.prefix(3)) { c in NavigationLink { ExpandedCourseScreen(course:c) } label: { CourseTile(course:c,progress:progress(c)) }.buttonStyle(.plain) }
                NavigationLink("Explore all courses") { LearnScreen() }.buttonStyle(.borderedProminent).tint(.red)
            }.padding()
        } } }.toolbar(.hidden,for:.navigationBar) }
    private func metric(_ icon:String,_ value:String,_ title:String)->some View { VStack { Text(icon); Text(value).font(.title2.bold()); Text(title).font(.caption).foregroundStyle(.secondary) }.frame(maxWidth:.infinity).padding(12).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:15)).overlay(RoundedRectangle(cornerRadius:15).stroke(Color.red.opacity(0.10),lineWidth:1)) }
    private func progress(_ c:Course)->Double { store.progress(for:c.id) }
}
struct LearnScreen: View {
    @EnvironmentObject var store:AcademyStore
    @State private var editingCourses=false
    private var visibleCourses:[Course] { Curriculum.courses.filter { store.selectedCourseIDs.contains($0.id) } }
    var body: some View {
        NavigationStack {
            ZStack { Backdrop(); ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    HStack { Text("Your courses").font(.largeTitle.bold()); Spacer(); Button("Edit"){editingCourses=true}.font(.subheadline.bold()).foregroundStyle(.red) }
                    Text("Your selected courses. Add or remove courses whenever you want.").foregroundStyle(.secondary)
                    if visibleCourses.isEmpty {
                        ContentUnavailableView("No courses selected",systemImage:"figure.martial.arts")
                        Button("Choose courses"){editingCourses=true}.buttonStyle(.borderedProminent).tint(.red)
                    } else {
                        ForEach(visibleCourses) { c in NavigationLink { ExpandedCourseScreen(course:c) } label: { CourseTile(course:c,progress:store.progress(for:c.id)) }.buttonStyle(.plain) }
                    }
                    NavigationLink("Browse all courses"){AllCoursesScreen()}.font(.footnote).foregroundStyle(.secondary).padding(.top,8)
                }.padding()
            } }
        }.toolbar(.hidden,for:.navigationBar).sheet(isPresented:$editingCourses){CourseSelectionSheet()}
    }
}
struct AllCoursesScreen:View {
    @EnvironmentObject private var store:AcademyStore
    var body:some View {
        ZStack { Backdrop(); ScrollView { VStack(alignment:.leading,spacing:14) {
            Text("All courses").font(.largeTitle.bold())
            ForEach(Curriculum.courses){c in NavigationLink{ExpandedCourseScreen(course:c)}label:{CourseTile(course:c,progress:store.progress(for:c.id))}.buttonStyle(.plain)}
        }.padding() } }.navigationTitle("Explore")
    }
}
struct LegacyCourseScreen: View {
    @EnvironmentObject var store:AcademyStore
    let course:Course
    var body: some View { ZStack { Backdrop(); ScrollView { VStack(alignment:.leading,spacing:14) {
        StickmanCourseArt(courseID:course.id,tint:course.tint).frame(maxWidth:.infinity).padding(24).background(course.tint.opacity(0.06),in:RoundedRectangle(cornerRadius:22))
        Text(course.title).font(.largeTitle.bold()); Text(course.summary).foregroundStyle(.secondary)
        ForEach(Array(course.chapters.enumerated()),id:\.offset) { index,chapter in
            let key=course.id+"."+chapter
            NavigationLink { LessonScreen(course:course,chapter:chapter,level:index < 2 ? "Beginner" : (index < 4 ? "Intermediate" : "Advanced")) } label: {
                HStack { Image(systemName:store.completed.contains(key) ? "checkmark.circle.fill":"circle.dashed").foregroundStyle(course.tint); VStack(alignment:.leading){Text("Chapter \(index+1): \(chapter)").font(.headline);Text(index < 2 ? "Beginner" : (index < 4 ? "Intermediate" : "Advanced")).font(.caption).foregroundStyle(.secondary)}; Spacer(); Image(systemName:"chevron.right").foregroundStyle(.secondary) }.padding(15).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:15))
            }.buttonStyle(.plain)
        }
        Text("Practise contact techniques only under qualified supervision and with appropriate protective equipment.").font(.footnote).foregroundStyle(.secondary).padding()
    }.padding() } }.navigationTitle(course.title).navigationBarTitleDisplayMode(.inline) }
}
struct LessonScreen: View {
    @EnvironmentObject var store:AcademyStore
    @Environment(\.dismiss) var dismiss
    let course:Course
    let chapter:String
    let level:String
    @State private var step=0
    @State private var answer=""
    @State private var hearts=3
    @State private var done=false
    private let prompts=["What should you establish before a technique?","Which habit supports safe improvement?","What should you do if a partner signals discomfort?"]
    private let options=[["A stable stance and guard","Maximum power","Close your eyes"],["Practise slowly with control","Skip warm-ups","Ignore feedback"],["Stop immediately and check in","Continue the drill","Increase intensity"]]
    private let correct=["A stable stance and guard","Practise slowly with control","Stop immediately and check in"]
    var body: some View { ZStack { Backdrop(); VStack(alignment:.leading,spacing:18) {
        HStack { Button { dismiss() } label:{Image(systemName:"xmark.circle.fill").font(.title2)}; Spacer(); Label("\(hearts)",systemImage:"heart.fill").foregroundStyle(.pink); Text("+25 XP").foregroundStyle(.red).bold() }
        ProgressView(value:Double(step),total:3).tint(.red)
        Text(level.uppercased()).font(.caption.bold()).tracking(2).foregroundStyle(.red)
        Text(chapter).font(.largeTitle.bold())
        if done { Spacer(); Image(systemName:"trophy.fill").font(.system(size:70)).foregroundStyle(.yellow).frame(maxWidth:.infinity); Text("Lesson complete!").font(.largeTitle.bold()).frame(maxWidth:.infinity); Text("You earned 25 XP.").foregroundStyle(.secondary).frame(maxWidth:.infinity); Button("Continue"){dismiss()}.buttonStyle(.borderedProminent).tint(.red); Spacer() }
        else {
            Text("STEP \(step+1) OF 3").font(.caption.bold()).foregroundStyle(.secondary)
            Text(prompts[step]).font(.title2.bold())
            ForEach(options[step],id:\.self) { item in Button { answer=item } label:{ HStack { Text(item); Spacer(); if answer==item { Image(systemName:"checkmark.circle.fill") } }.padding(15).frame(maxWidth:.infinity,alignment:.leading).background(answer==item ? Color.red.opacity(0.2):Color.white.opacity(0.78),in:RoundedRectangle(cornerRadius:14)) }.buttonStyle(.plain) }
            Spacer()
            Button(step==2 ? "Finish lesson":"Check answer") {
                guard !answer.isEmpty else { return }
                if answer==correct[step] { if step==2 { store.complete(course.id+"."+chapter); withAnimation(.spring()){done=true} } else { step += 1; answer="" } }
                else { hearts -= 1; answer="" }
            }.buttonStyle(.borderedProminent).tint(.red).disabled(answer.isEmpty || hearts==0)
            if hearts==0 { Text("Out of hearts. Review and try again.").foregroundStyle(.pink) }
        }
    }.padding() }.navigationBarBackButtonHidden() }
}
struct VideoScreen: View {
    @EnvironmentObject var store:AcademyStore
    private let topics = [
        "Boxing stance and guard",
        "Jab and cross fundamentals",
        "Kickboxing footwork drills",
        "Muay Thai round kick",
        "Taekwondo front kick",
        "Karate basic blocks",
        "Brazilian Jiu-Jitsu positional safety",
        "Beginner mobility warm-up"
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Open licensed technique videos are available in the Videos tab. Check instructor credentials and safety before practising.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Technique library") {
                    ForEach(topics, id: \.self) { topic in
                        VideoTopicRow(topic: topic)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Backdrop())
            .navigationTitle("Learny videos")
        }
    }
}

private struct VideoTopicRow: View {
    @EnvironmentObject var store: AcademyStore
    let topic: String

    private var searchURL: URL? {
        var components = URLComponents(string: "https://commons.wikimedia.org/w/index.php")
        components?.queryItems = [
            URLQueryItem(name: "title", value: "Special:MediaSearch"),
            URLQueryItem(name: "type", value: "video"),
            URLQueryItem(name: "search", value: topic)
        ]
        return components?.url
    }

    var body: some View {
        HStack {
            Image(systemName: "play.circle.fill")
                .font(.title2)
                .foregroundStyle(.red)
            Text(topic)
            Spacer()
            Button {
                store.favorite(topic)
            } label: {
                Image(systemName: store.favorites.contains(topic) ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(.red)
            }
            if let searchURL {
                Link(destination: searchURL) {
                    Image(systemName: "arrow.up.right.square")
                }
            }
        }
    }
}

struct StatsScreen: View {
    @EnvironmentObject var store: AcademyStore

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Your progress")
                            .font(.largeTitle.bold())
                        HStack(spacing: 10) {
                            StatsMetricCard(title: "XP", value: "\(store.xp)", icon: "bolt.fill")
                            StatsMetricCard(title: "Lessons", value: "\(store.completed.count)", icon: "checkmark.seal.fill")
                            StatsMetricCard(title: "Streak", value: "\(store.streak)", icon: "flame.fill")
                        }
                        Text("Course mastery")
                            .font(.title2.bold())
                        VStack(spacing: 10) {
                            ForEach(Curriculum.courses) { course in
                                CourseMasteryRow(course: course)
                            }
                        }
                        Text("Achievements")
                            .font(.title2.bold())
                        AchievementRow(
                            title: "First steps — complete a lesson",
                            unlocked: !store.completed.isEmpty
                        )
                        AchievementRow(
                            title: "Century — earn 100 XP",
                            unlocked: store.xp >= 100
                        )
                    }
                    .padding()
                }
            }
            .navigationTitle("Progress")
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct StatsMetricCard: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Image(systemName: icon).foregroundStyle(.red)
            Text(value).font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.10), lineWidth: 1))
    }
}

private struct CourseMasteryRow: View {
    @EnvironmentObject var store: AcademyStore
    let course: Course

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                StickmanCourseArt(courseID:course.id,tint:course.tint,compact:true)
                Text(course.title).font(.headline)
                Spacer()
                Text("\(store.completedLessonCount(for: course.id))/\(store.lessonCount(for: course.id))")
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: store.progress(for: course.id))
                .tint(.red)
        }
        .padding(13)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.red.opacity(0.10), lineWidth: 1))
    }
}

private struct AchievementRow: View {
    let title: String
    let unlocked: Bool

    var body: some View {
        Label(title, systemImage: unlocked ? "rosette" : "lock.fill")
            .foregroundStyle(unlocked ? Color.yellow : Color.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
struct ProfileScreen: View {
    @EnvironmentObject var store:AcademyStore
    @State private var avatarURL=""
    @AppStorage("learny.darkMode") private var darkMode=false
    @State private var showingAuth=false
    @State private var editingCourses=false
    var body: some View { NavigationStack { ZStack { Backdrop(); Form {
        Section { Label(store.learner,systemImage:"person.crop.circle.fill").font(.title2); Text(store.email.isEmpty ? "Local learner profile":store.email).font(.caption).foregroundStyle(.secondary) }
        Section("Account") { Text("Status: \(store.accountStatus)"); Button("Sign in / Register"){showingAuth=true}.foregroundStyle(.red) }
        Section("Profile avatar") {
            TextField("Avatar image URL",text:$avatarURL).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
            Button("Save avatar") { Task { let _:LearnyProfileSync? = await DojoAPI.request("/profile",method:"PUT",body:["avatarUrl":avatarURL]) } }.foregroundStyle(.red)
            Text("Use a public HTTPS image URL. It appears on your searchable learner profile.").font(.caption).foregroundStyle(.secondary)
        }
        Section("App language") {
            Picker("Language",selection:Binding(get:{store.appLanguage},set:{store.setAppLanguage($0)})) {
                Text("English").tag("en")
                Text("Svenska").tag("sv")
            }
        }
        Section("My courses") {
            ForEach(Curriculum.courses.filter{store.selectedCourseIDs.contains($0.id)}){course in HStack(spacing:10){StickmanCourseArt(courseID:course.id,tint:course.tint,compact:true);Text(course.title).font(.subheadline)}}
            Button("Change my courses"){editingCourses=true}.foregroundStyle(.red)
        }
        Section("Training rewards") {
            LabeledContent("Experience",value:"\(store.xp) XP")
            LabeledContent("Energy",value:"\(store.energy)/25")
            LabeledContent("Jewels",value:"💎 \(store.jewels)")
            LabeledContent("Completed lessons",value:"\(store.completed.count)")
            Button("Restore 5 energy · 20 jewels"){store.refillEnergy()}.disabled(store.jewels<20 || store.energy>=25)
            Button("Activate 2× XP · 30 minutes · 50 jewels"){store.activateDoubleXP()}.disabled(store.jewels<50)
            Button("Restore missed streak · 100 jewels"){store.restoreStreakWithJewels()}.disabled(store.jewels<100 || store.savedStreakBeforeMiss==0)
            Button("Restore streak by completing 3 lessons"){store.restoreStreakWithLessons()}.disabled(store.todayLessonCount<3 || store.savedStreakBeforeMiss==0)
        }
        Section("Appearance") {
            Toggle("Dark mode",isOn:$darkMode)
        }
        Section("Safety") { Text("Educational material is not a substitute for in-person coaching. Practise contact techniques only under qualified supervision.") }
    }.scrollContentBackground(.hidden) } }.navigationTitle("Profile").task { if let profile:LearnyProfileData = await DojoAPI.request("/profile") { avatarURL = profile.avatar_url ?? "" } }.sheet(isPresented:$showingAuth){AuthenticationSheet()}.sheet(isPresented:$editingCourses){CourseSelectionSheet()} }
}
struct AuthenticationSheet: View {
    @EnvironmentObject var store:AcademyStore
    @Environment(\.dismiss) var dismiss
    @State private var name=""
    @State private var email=""
    @State private var password=""
    @State private var message="Sign in to sync your learning and friends across devices."
    @State private var registering=false
    var body: some View { NavigationStack { Form {
        Picker("Account",selection:$registering){Text("Login").tag(false);Text("Register").tag(true)}.pickerStyle(.segmented)
        if registering { TextField("Display name",text:$name) }
        TextField("Email",text:$email).textInputAutocapitalization(.never).keyboardType(.emailAddress).autocorrectionDisabled()
        SecureField("Password",text:$password)
        Text(message).font(.footnote).foregroundStyle(.secondary)
        Button(registering ? "Create account":"Sign in"){Task{await submit()}}.disabled(email.isEmpty || password.count < 8)
    }.navigationTitle("Learny account").toolbar{ToolbarItem(placement:.topBarTrailing){Button("Close"){dismiss()}}} } }
    private func submit() async {
        guard FirebaseApp.app() != nil else { message="Firebase setup is missing from this build. You can continue as a guest."; return }
        do {
            let result:AuthDataResult
            if registering {
                result = try await Auth.auth().createUser(withEmail:email.trimmingCharacters(in:.whitespacesAndNewlines),password:password)
                let change = result.user.createProfileChangeRequest()
                change.displayName = name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? email.components(separatedBy:"@").first : name
                try await change.commitChanges()
            } else {
                result = try await Auth.auth().signIn(withEmail:email.trimmingCharacters(in:.whitespacesAndNewlines),password:password)
            }
            let displayName = result.user.displayName ?? name
            var legacySessionReady = false
            if let base = DojoAPI.base {
                let actions = registering ? ["register"] : ["login", "register"]
                for action in actions {
                    guard let legacyURL = URL(string: "/auth/" + action, relativeTo: base) else { continue }
                    var legacyRequest = URLRequest(url: legacyURL)
                    legacyRequest.httpMethod = "POST"
                    legacyRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    legacyRequest.httpBody = try? JSONSerialization.data(withJSONObject: ["email":email,"password":password,"name":displayName])
                    if let (legacyData, legacyResponse) = try? await URLSession.shared.data(for: legacyRequest),
                       let http = legacyResponse as? HTTPURLResponse,
                       (200..<300).contains(http.statusCode),
                       let payload = try? JSONSerialization.jsonObject(with: legacyData) as? [String:Any],
                       let access = payload["accessToken"] as? String,
                       let refresh = payload["refreshToken"] as? String {
                        Keychain.store(accessToken: access, refreshToken: refresh)
                        legacySessionReady = true
                        break
                    }
                }
            }
            try? await Firestore.firestore().collection("users").document(result.user.uid).setData([
                "displayName":displayName,
                "email":result.user.email ?? email,
                "updatedAt":FieldValue.serverTimestamp()
            ],merge:true)
            if legacySessionReady {
                var profileBody:[String:Any] = ["name":displayName,"courseIds":Array(store.selectedCourseIDs)]
                if let avatar = result.user.photoURL?.absoluteString { profileBody["avatarUrl"] = avatar }
                let _:LearnyProfileSync? = await DojoAPI.request("/profile",method:"PUT",body:profileBody)
            }
            await MainActor.run {
                store.setAccount(name:displayName,email:result.user.email ?? email)
                store.syncPushToken()
                store.syncWallet()
                store.accountStatus=legacySessionReady ? "Firebase account · online chess ready" : "Firebase account · online chess not connected"
                dismiss()
            }
        } catch {
            await MainActor.run { message="We couldn't sign you in. Check your details and make sure Email/Password sign-in is enabled in Firebase." }
        }
    }
}
enum Keychain {
    private static func save(_ value:String,account:String) {
        let data=Data(value.utf8)
        let query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"com.luqbr.learny",kSecAttrAccount as String:account]
        SecItemDelete(query as CFDictionary)
        var item=query;item[kSecValueData as String]=data
        SecItemAdd(item as CFDictionary,nil)
    }
    static func store(accessToken:String,refreshToken:String) {
        save(accessToken,account:"access")
        save(refreshToken,account:"refresh")
    }
    static func read(_ account:String)->String? {
        let query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"com.luqbr.learny",kSecAttrAccount as String:account,kSecReturnData as String:true,kSecMatchLimit as String:kSecMatchLimitOne]
        var result:CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary,&result)==errSecSuccess,let data=result as? Data else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func clear() {
        for account in ["access","refresh"] {
            let query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"com.luqbr.learny",kSecAttrAccount as String:account]
            SecItemDelete(query as CFDictionary)
        }
    }
}
