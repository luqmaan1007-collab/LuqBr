
import SwiftUI
import WebKit
struct TrainingLesson: Codable, Identifiable {
 let id:String; let title:String; let description:String; let question:String
 let options:[String]; let correctAnswer:String; let videoQuery:String
}
struct TrainingSection: Codable, Identifiable {
 let id:String; let courseId:String; let courseTitle:String; let level:String; let title:String; let lessons:[TrainingLesson]
}
private struct CurriculumDocument:Codable { let version:Int; let sectionCount:Int; let lessonCount:Int; let sections:[TrainingSection] }
enum TrainingCurriculum {
 static let sections:[TrainingSection] = {
  guard let u=Bundle.main.url(forResource:"Curriculum",withExtension:"json"),
   let d=try? Data(contentsOf:u), let doc=try? JSONDecoder().decode(CurriculumDocument.self,from:d),
   doc.sections.count==500,doc.sections.allSatisfy({$0.lessons.count==5}),doc.lessonCount==2500 else {
    assertionFailure("Curriculum resource missing or invalid"); return []
   }
   return doc.sections + AdditionalCourses.sections
 }()
 static func sections(for id:String)->[TrainingSection] { sections.filter{$0.courseId==id} }
}
struct ExpandedCourseScreen:View {
 @EnvironmentObject private var store:AcademyStore
 let course:Course
 private var sections:[TrainingSection]{TrainingCurriculum.sections(for:course.id)}
 private var total:Int{sections.reduce(0){$0+$1.lessons.count}}
 private var done:Int{sections.reduce(0){n,s in n+s.lessons.filter{store.completed.contains($0.id)}.count}}
 var body:some View {
  ZStack { Backdrop(); ScrollView {
   VStack(alignment:.leading,spacing:16) {
    StickmanCourseArt(courseID:course.id,tint:course.tint).frame(maxWidth:.infinity).padding(24).background(course.tint.opacity(0.06),in:RoundedRectangle(cornerRadius:22))
    Text(course.title).font(.largeTitle.bold()); Text(course.summary).foregroundStyle(.secondary)
    HStack{Label("\(sections.count) sections",systemImage:"square.stack.3d.up");Spacer();Label("\(done)/\(total) lessons",systemImage:"checkmark.circle")}.font(.caption).foregroundStyle(.secondary)
    ProgressView(value:Double(done),total:Double(max(total,1))).tint(course.tint)
    ForEach(sections){section in
     VStack(alignment:.leading,spacing:10){
      HStack{VStack(alignment:.leading,spacing:3){Text(section.title).font(.headline);Text("\(section.level) · \(section.lessons.count) lessons").font(.caption).foregroundStyle(.secondary)};Spacer();Text("\(section.lessons.filter{store.completed.contains($0.id)}.count)/\(section.lessons.count)").font(.caption.bold()).foregroundStyle(course.tint)}
      ForEach(section.lessons){lesson in
       NavigationLink{ExpandedLessonScreen(course:course,section:section,lesson:lesson)}label:{
        HStack{Image(systemName:store.completed.contains(lesson.id) ? "checkmark.circle.fill":"play.circle").foregroundStyle(store.completed.contains(lesson.id) ? .green:course.tint);Text(lesson.title).font(.subheadline);Spacer();Image(systemName:"chevron.right").font(.caption).foregroundStyle(.tertiary)}.padding(10).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:11))
       }.buttonStyle(.plain)
      }
     }.padding(14).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:17))
    }
    Text("Contact techniques, sparring and grappling require qualified in-person supervision and suitable protective equipment.").font(.footnote).foregroundStyle(.secondary)
   }.padding()
  }}.navigationTitle(course.title).navigationBarTitleDisplayMode(.inline)
 }
}
struct ExpandedLessonScreen:View {
 @EnvironmentObject private var store:AcademyStore
 @Environment(\.dismiss) private var dismiss
 let course:Course; let section:TrainingSection; let lesson:TrainingLesson
 @StateObject private var lessonVideos=OpenLicensedVideoLibrary()
 @State private var selected=""; @State private var hearts=3; @State private var completed=false; @State private var feedback=""
 private var nextLesson:TrainingLesson? { guard let index=section.lessons.firstIndex(where:{$0.id==lesson.id}),index+1<section.lessons.count else{return nil};return section.lessons[index+1] }
 var body:some View {
  ZStack{Backdrop();ScrollView{
   VStack(alignment:.leading,spacing:18){
    HStack{Label(section.level,systemImage:"figure.martial.arts").foregroundStyle(course.tint);Spacer();Label("\(hearts)",systemImage:"heart.fill").foregroundStyle(.pink);Text("+25 XP").bold().foregroundStyle(.red)}.font(.caption)
    ProgressView(value:Double(section.lessons.firstIndex(where:{$0.id==lesson.id}) ?? 0)+1,total:Double(section.lessons.count)).tint(course.tint)
    Text(section.title).font(.caption).foregroundStyle(.secondary);Text(lesson.title).font(.largeTitle.bold());Text(lesson.description).lineSpacing(5)
    VoiceLessonButton(text:lesson.title+". "+lesson.description+". "+lesson.question,language:LanguagePracticeScreen.voiceCode(for:course.id))
    VStack(alignment:.leading,spacing:10) {
     Button { Task { await lessonVideos.search(topic:lesson.videoQuery.isEmpty ? course.title+" training tutorial" : lesson.videoQuery) } } label: {
      Label(lessonVideos.isLoading ? "Finding in-app videos…" : "Watch videos in app",systemImage:"play.rectangle.fill").font(.headline).frame(maxWidth:.infinity).padding(15).background(.red.opacity(0.16),in:RoundedRectangle(cornerRadius:14))
     }.buttonStyle(.plain).foregroundStyle(.red).disabled(lessonVideos.isLoading)
     if lessonVideos.isLoading { ProgressView("Searching Wikimedia Commons…").tint(.red) }
     if let error=lessonVideos.errorMessage { Text(error).font(.caption).foregroundStyle(.secondary) }
     ForEach(lessonVideos.videos.prefix(3)) { video in
      NavigationLink { CommonsVideoPlayer(video:video) } label: {
       HStack(spacing:10) { Image(systemName:"play.circle.fill").font(.title2).foregroundStyle(.red); VStack(alignment:.leading,spacing:3){Text(video.title).font(.subheadline.bold()).foregroundStyle(.primary).lineLimit(2);Text(video.licenseName).font(.caption).foregroundStyle(.secondary)};Spacer();Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary) }
        .padding(11).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:12))
      }.buttonStyle(.plain)
     }
    }
    VStack(alignment:.leading,spacing:12){Text("Knowledge check").font(.title2.bold());Text(lesson.question).font(.headline)
     ForEach(lesson.options,id:\.self){option in Button{selected=option;feedback=""}label:{HStack{Text(option).multilineTextAlignment(.leading);Spacer();if selected==option{Image(systemName:"checkmark.circle.fill")}}.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(selected==option ? course.tint.opacity(0.18):Color.white.opacity(0.78),in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(selected==option ? course.tint:Color.red.opacity(0.22),lineWidth:selected==option ? 2:1))}.buttonStyle(.plain).disabled(completed || store.completed.contains(lesson.id))}
    }.padding(15).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:17))
    if !feedback.isEmpty{Text(feedback).font(.subheadline).foregroundStyle(feedback.hasPrefix("Correct") ? .green:.pink)}
    if completed || store.completed.contains(lesson.id){Label("Lesson completed · 25 XP",systemImage:"checkmark.seal.fill").font(.headline).foregroundStyle(.green);if let next=nextLesson{NavigationLink{ExpandedLessonScreen(course:course,section:section,lesson:next)}label:{Label("Next lesson",systemImage:"arrow.right").font(.headline).frame(maxWidth:.infinity).padding(14)}.buttonStyle(.borderedProminent).tint(.red)}else{Button("Back to section"){dismiss()}.buttonStyle(.borderedProminent).tint(.red)}}
    else if !feedback.isEmpty {
        HStack(spacing:12) {
            Button("Try again"){feedback=""}.buttonStyle(.bordered).tint(.red)
            if let next=nextLesson { NavigationLink{ExpandedLessonScreen(course:course,section:section,lesson:next)}label:{Label("Next lesson",systemImage:"arrow.right").font(.headline).frame(maxWidth:.infinity).padding(12)}.buttonStyle(.borderedProminent).tint(.red) }
            else { Button("Back to section"){dismiss()}.buttonStyle(.borderedProminent).tint(.red) }
        }
    }
    else{Button("Check answer"){guard !selected.isEmpty else{return};if selected==lesson.correctAnswer{store.complete(lesson.id);withAnimation(.spring()){completed=true};feedback="Correct! Great work."}else{hearts-=1;selected="";feedback=hearts==0 ? "No hearts left. You can retry later or continue.":"Not quite. Choose another answer or continue to the next lesson."}}.buttonStyle(.borderedProminent).tint(.red).disabled(selected.isEmpty || hearts==0)}
    Button("Back to section"){dismiss()}.foregroundStyle(.secondary)
   }.padding()
  }}.navigationBarTitleDisplayMode(.inline)
 }
}

private struct VideoGroup: Identifiable {
 let title:String
 let icon:String
 let topics:[String]
 var id:String { title }
}
extension AcademyStore {
 func lessonCount(for courseID:String)->Int {
  TrainingCurriculum.sections(for:courseID).reduce(0){$0+$1.lessons.count}
 }
 func completedLessonCount(for courseID:String)->Int {
  TrainingCurriculum.sections(for:courseID).reduce(0){n,s in n+s.lessons.filter{completed.contains($0.id)}.count}
 }
 func progress(for courseID:String)->Double {
  let total=lessonCount(for:courseID)
  return total == 0 ? 0 : Double(completedLessonCount(for:courseID))/Double(total)
 }
}
struct ExpandedVideoScreen:View {
    @EnvironmentObject private var store:AcademyStore
    @StateObject private var library=OpenLicensedVideoLibrary()
    @State private var searchText="boxing"
    private let suggestions=["Football","Kickboxing","Boxing","Brazilian Jiu-Jitsu","Muay Thai","Taekwondo","Karate","Warm-up"]
    
    var body:some View {
        NavigationStack {
            ZStack {
                Backdrop()
                ScrollView {
                    VStack(alignment:.leading,spacing:18) {
                        intro
                        searchPanel
                        resultPanel
                        safetyNote
                    }.padding()
                }
            }
        }
        .navigationTitle("Learny videos")
        .task { if library.videos.isEmpty { await library.search(topic:"boxing") } }
    }
    
    private var intro:some View {
        VStack(alignment:.leading,spacing:7) {
            Text("TRAIN WITH OPEN MEDIA").font(.caption.bold()).tracking(1.5).foregroundStyle(.red)
            Text("Watch. Learn. Repeat.").font(.largeTitle.bold())
            Text("Search Commons for relevant, playable open-licensed demonstrations. Results are filtered by topic and licence.")
                .foregroundStyle(.secondary)
        }
    }
    
    private var searchPanel:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:9) {
                Image(systemName:"magnifyingglass").foregroundStyle(.red)
                TextField("Search a technique",text:$searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { Task { await library.search(topic:searchText) } }
            }
            .padding(13)
            .background(.white.opacity(0.78),in:RoundedRectangle(cornerRadius:14))
            Button { Task { await library.search(topic:searchText) } } label: {
                HStack { if library.isLoading { ProgressView().tint(.white) }; Text(library.isLoading ? "Searching…":"Find free-to-use videos"); Spacer(); Image(systemName:"arrow.right") }
                    .font(.headline).foregroundStyle(.white).padding(14).frame(maxWidth:.infinity)
                    .background(.red,in:RoundedRectangle(cornerRadius:14))
            }.disabled(library.isLoading || searchText.trimmingCharacters(in:.whitespaces).isEmpty)
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:8) {
                    ForEach(suggestions,id:\.self) { item in
                        Button(item) { searchText=item;Task { await library.search(topic:item) } }
                            .font(.caption.bold()).foregroundStyle(.red)
                            .padding(.horizontal,12).padding(.vertical,8)
                            .background(.red.opacity(0.08),in:Capsule())
                    }
                }
            }
        }
        .padding(15)
        .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:20))
        .overlay(RoundedRectangle(cornerRadius:20).stroke(.red.opacity(0.12),lineWidth:1))
    }
    
    @ViewBuilder private var resultPanel:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Licensed video results").font(.title2.bold())
                Spacer()
                Text("\(library.videos.count)").font(.caption.bold()).foregroundStyle(.secondary)
            }
            if library.isLoading && library.videos.isEmpty {
                ProgressView("Searching Wikimedia Commons…").tint(.red).padding()
            } else if let message=library.errorMessage,library.videos.isEmpty {
                Text(message).font(.subheadline).foregroundStyle(.secondary).padding(14)
                    .frame(maxWidth:.infinity,alignment:.leading)
                    .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:14))
            } else {
                ForEach(library.videos) { video in
                    LicensedVideoCard(video:video,isSaved:store.favorites.contains(video.id),toggleSave:{store.favorite(video.id)})
                }
            }
        }
    }
    
    private var safetyNote:some View {
        Label("Check the creator and licence on the source page. Practise contact techniques only with qualified supervision and protective equipment.",systemImage:"info.circle")
            .font(.footnote).foregroundStyle(.secondary).padding(.vertical,8)
    }
}

private struct LicensedVideoCard:View {
    let video:OpenLicensedVideo
    let isSaved:Bool
    let toggleSave:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(alignment:.top,spacing:10) {
                Image(systemName:"play.rectangle.fill").font(.title).foregroundStyle(.red)
                VStack(alignment:.leading,spacing:4) {
                    Text(video.title).font(.headline).foregroundStyle(.primary)
                    Text(video.licenseName).font(.caption.bold()).foregroundStyle(.red)
                    Text("By: "+video.creator).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength:0)
                Button(action:toggleSave){Image(systemName:isSaved ? "bookmark.fill":"bookmark").foregroundStyle(.red)}
                    .buttonStyle(.plain)
            }
            HStack {
                NavigationLink { CommonsVideoPlayer(video:video) } label: {
                    Label("Play in app",systemImage:"play.fill").font(.subheadline.bold()).foregroundStyle(.white).padding(.horizontal,13).padding(.vertical,10).background(.red,in:Capsule())
                }
                Spacer()
                Link("Source & licence",destination:video.pageURL).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:17))
        .overlay(RoundedRectangle(cornerRadius:17).stroke(.red.opacity(0.12),lineWidth:1))
        .shadow(color:.red.opacity(0.05),radius:10,y:5)
    }
}

struct CommonsVideoPlayer:View {
    let video:OpenLicensedVideo
    var body:some View {
        ZStack { Backdrop(); VStack(alignment:.leading,spacing:14) {
            Text(video.title).font(.title2.bold())
            CommonsIframeView(url:video.videoURL).aspectRatio(16/9,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).stroke(Color.red.opacity(0.25),lineWidth:1))
            Text("Creator: "+video.creator).font(.footnote).foregroundStyle(.secondary)
            Text("Licence: "+video.licenseName).font(.footnote.bold()).foregroundStyle(.red)
            Link("Open original Commons file page",destination:video.pageURL).font(.footnote)
            Spacer()
        }.padding() }
        .navigationTitle("Video lesson").navigationBarTitleDisplayMode(.inline)
    }
}
private struct CommonsIframeView:UIViewRepresentable {
    let url:URL
    func makeUIView(context:Context)->WKWebView {
        let config=WKWebViewConfiguration()
        config.allowsInlineMediaPlayback=true
        let view=WKWebView(frame:.zero,configuration:config)
        view.scrollView.isScrollEnabled=false
        view.isOpaque=false
        view.backgroundColor = .black
        let source=url.absoluteString.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"'",with:"%27")
        let embeddedVideo="<video controls playsinline webkit-playsinline preload='metadata' style='width:100%;height:100%;object-fit:contain;background:#000'><source src='"+source+"'></video>"
        let iframeDocument=embeddedVideo.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"\\\"",with:"&quot;")
        let html="<html><head><meta name='viewport' content='width=device-width,initial-scale=1,maximum-scale=1'><style>html,body,iframe{margin:0;padding:0;width:100%;height:100%;border:0;background:#000}</style></head><body><iframe title='Wikimedia video player' allow='autoplay; fullscreen; picture-in-picture' srcdoc=\\\""+iframeDocument+"\\\"></iframe></body></html>"
        view.loadHTMLString(html,baseURL:URL(string:"https://commons.wikimedia.org"))
        return view
    }
    func updateUIView(_ uiView:WKWebView,context:Context) {}
}
