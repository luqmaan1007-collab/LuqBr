
import SwiftUI
import WebKit
struct TrainingLesson: Codable, Identifiable {
 let id:String; let title:String; let description:String; let question:String
 let options:[String]; let correctAnswer:String; let videoQuery:String
 var quizQuestions:[TrainingQuizQuestion] { TrainingQuizQuestion.build(for:self) }
}
struct TrainingQuizQuestion: Identifiable {
 let id:Int;let prompt:String;let options:[String];let answer:String
 static func build(for lesson:TrainingLesson)->[TrainingQuizQuestion] {
  let first=TrainingQuizQuestion(id:0,prompt:lesson.question,options:lesson.options,answer:lesson.correctAnswer)
  let prompts:[(String,String,[String])]=[
   ("Which evidence best shows that you understood \(lesson.title.lowercased())?","You can explain the key idea and apply it in a new situation",["You only remember the heading","You can repeat the video title","You guessed once"]),
   ("A demonstration looks different from your current attempt. What is the best next step?","Pause, compare the key steps and ask a qualified instructor when needed",["Copy it at full speed immediately","Ignore the difference","Practise through pain"]),
   ("Which practice method best builds reliable recall?","Retrieve the idea from memory, check it and practise again later",["Re-read passively once","Skip review","Only practise when tested"]),
   ("You make the same mistake twice. What should you do?","Identify the cause, correct one detail and retry carefully",["Increase speed without a plan","Hide the mistake","Repeat unchanged forever"]),
   ("Which feedback is most useful?","Specific feedback tied to an observable action",["You are just bad at it","No feedback at all","Only a score without explanation"]),
   ("How should difficulty increase?","After the basics are consistent, add one challenge at a time",["Start at maximum difficulty","Change every variable at once","Ignore the fundamentals"]),
   ("What is the best way to check a source or instruction?","Compare it with trusted, qualified references",["Trust the first random clip","Assume every post is correct","Ignore safety guidance"]),
   ("When should you stop a physical drill?","If you feel pain, dizziness or unsafe pressure",["Only after finishing every repetition","Never stop","When someone records you"]),
   ("What makes a useful practice goal?","A clear, measurable action you can review",["Something vague and unmeasurable","Only a high score","Doing everything at once"]),
   ("How can you tell whether progress is real?","Repeat the skill later without relying on hints",["Only count time spent watching","Count guesses as mastery","Skip the review"]),
   ("What should you do before trying a more advanced variation?","Show consistent control of the prerequisite skill",["Skip prerequisites","Add speed and force first","Ignore technique"]),
   ("Which review strategy helps long-term learning?","Space short reviews across several days",["Cram once and never revisit","Avoid recall","Only watch passively"]),
   ("You are unsure why an answer is wrong. What should you do?","Read the explanation, compare choices and retry after understanding",["Tap randomly until correct","Close the lesson","Memorise the letter only"]),
   ("What is the safest way to use video instruction?","Watch the full demonstration, check context and practise within your level",["Assume a clip replaces coaching","Copy dangerous moves alone","Skip the setup"]),
   ("Which habit helps transfer learning to a new situation?","Explain the principle and adapt it to a different example",["Memorise one exact screen","Avoid variation","Guess without reasoning"]),
   ("What should you prioritise when speed conflicts with accuracy?","Keep control and accuracy, then build speed gradually",["Speed at any cost","Force over form","Ignore mistakes"])
  ]
  return [first]+prompts.enumerated().map { index,item in TrainingQuizQuestion(id:index+1,prompt:item.0,options:[item.1]+item.2,answer:item.1) }
 }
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
 @State private var selected=""; @State private var questionIndex=0; @State private var completed=false; @State private var feedback=""
 private var questions:[TrainingQuizQuestion]{lesson.quizQuestions}
 private var current:TrainingQuizQuestion{questions[min(questionIndex,questions.count-1)]}
 private var nextLesson:TrainingLesson? { guard let index=section.lessons.firstIndex(where:{$0.id==lesson.id}),index+1<section.lessons.count else{return nil};return section.lessons[index+1] }
 var body:some View {
  ZStack{Backdrop();ScrollView{
   VStack(alignment:.leading,spacing:18){
    HStack{Label(section.level,systemImage:"figure.martial.arts").foregroundStyle(course.tint);Spacer();Label("\(store.energy)/25",systemImage:"bolt.fill").foregroundStyle(.orange);Text("+25 XP · +10 💎").bold().foregroundStyle(.red)}.font(.caption)
    ProgressView(value:Double(questionIndex),total:Double(questions.count)).tint(course.tint)
    Text("QUESTION \(min(questionIndex+1,17)) OF 17").font(.caption.bold()).tracking(1).foregroundStyle(.secondary)
    Text(section.title).font(.caption).foregroundStyle(.secondary);Text(lesson.title).font(.largeTitle.bold());Text(lesson.description).lineSpacing(5)
    VoiceLessonButton(text:lesson.title+". "+lesson.description+". "+current.prompt,language:LanguagePracticeScreen.voiceCode(for:course.id))
    VStack(alignment:.leading,spacing:10) {
     Button { Task { await lessonVideos.search(topic:lesson.videoQuery.isEmpty ? course.title+" training tutorial" : lesson.videoQuery) } } label: {
      Label(lessonVideos.isLoading ? "Finding in-app videos…" : "Watch videos in app",systemImage:"play.rectangle.fill").font(.headline).frame(maxWidth:.infinity).padding(15).background(.red.opacity(0.16),in:RoundedRectangle(cornerRadius:14))
     }.buttonStyle(.plain).foregroundStyle(.red).disabled(lessonVideos.isLoading)
     if lessonVideos.isLoading { ProgressView("Searching Wikimedia Commons…").tint(.red) }
     if let error=lessonVideos.errorMessage { Text(error).font(.caption).foregroundStyle(.secondary) }
     ForEach(lessonVideos.videos.prefix(3)) { video in
      NavigationLink { CommonsVideoPlayer(video:video,onStarted:{store.markVideoStarted(video.id)},onWatched:{store.markVideoWatched(video.id)},onSkipped:{store.markVideoSkipped(video.id)}) } label: {
       HStack(spacing:10) { Image(systemName:store.watchedVideos.contains(video.id) ? "checkmark.circle.fill":"play.circle.fill").font(.title2).foregroundStyle(.red); VStack(alignment:.leading,spacing:3){Text(video.title).font(.subheadline.bold()).foregroundStyle(.primary).lineLimit(2);Text(store.watchedVideos.contains(video.id) ? "Watched to 90% · "+video.licenseName : (store.skippedVideos.contains(video.id) ? "Skipped before 90% · "+video.licenseName : "Not watched yet · "+video.licenseName)).font(.caption).foregroundStyle(.secondary)};Spacer();Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary) }
        .padding(11).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:12))
      }.buttonStyle(.plain)
     }
    }
    VStack(alignment:.leading,spacing:12){Text("Knowledge check").font(.title2.bold());Text(current.prompt).font(.headline)
     ForEach(current.options,id:\.self){option in Button{selected=option;feedback=""}label:{HStack{Text(option).multilineTextAlignment(.leading);Spacer();if selected==option{Image(systemName:"checkmark.circle.fill")}}.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(selected==option ? course.tint.opacity(0.18):Color.white.opacity(0.78),in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(selected==option ? course.tint:Color.red.opacity(0.22),lineWidth:selected==option ? 2:1))}.buttonStyle(.plain).disabled(completed || store.completed.contains(lesson.id) || store.energy==0)}
    }.padding(15).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:17))
    if !feedback.isEmpty{Text(feedback).font(.subheadline).foregroundStyle(feedback.hasPrefix("Correct") ? .green:.pink)}
    if completed || store.completed.contains(lesson.id){Label("Lesson completed · 25 XP · 10 jewels",systemImage:"checkmark.seal.fill").font(.headline).foregroundStyle(.green);if let next=nextLesson{NavigationLink{ExpandedLessonScreen(course:course,section:section,lesson:next)}label:{Label("Next lesson",systemImage:"arrow.right").font(.headline).frame(maxWidth:.infinity).padding(14)}.buttonStyle(.borderedProminent).tint(.red)}else{Button("Back to section"){dismiss()}.buttonStyle(.borderedProminent).tint(.red)}}
    else if store.energy==0 {
      Text("You are out of energy. Restore 5 energy for 20 jewels, or come back later.").foregroundStyle(.secondary)
      Button("Restore 5 energy · 20 jewels"){store.refillEnergy()}.buttonStyle(.borderedProminent).tint(.red).disabled(store.jewels<20)
    }
    else if feedback.hasPrefix("Correct") {
      Button("Continue to next question"){questionIndex += 1;selected="";feedback=""}.buttonStyle(.borderedProminent).tint(.red)
    } else if !feedback.isEmpty {
      Button("Try this question again"){feedback=""}.buttonStyle(.bordered).tint(.red)
    }
    else{Button(questionIndex==16 ? "Finish lesson":"Check answer"){guard !selected.isEmpty else{return};if selected==current.answer{if questionIndex==16{store.complete(lesson.id);withAnimation(.spring()){completed=true};feedback="Correct! Lesson complete."}else{selected="";feedback="Correct! Keep going."}}else{store.loseEnergy();selected="";feedback="Not quite. Energy −1. Review the explanation and try again."}}.buttonStyle(.borderedProminent).tint(.red).disabled(selected.isEmpty)}
    Text("Video is optional. If you skip it, Learny keeps it marked as not watched.").font(.caption).foregroundStyle(.secondary)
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
    @State private var searchText="football soccer training"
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
        .task { if library.videos.isEmpty { await library.search(topic:"football soccer training") } }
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
                    LicensedVideoCard(video:video,isSaved:store.favorites.contains(video.id),isWatched:store.watchedVideos.contains(video.id),wasSkipped:store.skippedVideos.contains(video.id),toggleSave:{store.favorite(video.id)},onStarted:{store.markVideoStarted(video.id)},onWatched:{store.markVideoWatched(video.id)},onSkipped:{store.markVideoSkipped(video.id)})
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
    let isWatched:Bool
    let wasSkipped:Bool
    let toggleSave:()->Void
    let onStarted:()->Void
    let onWatched:()->Void
    let onSkipped:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(alignment:.top,spacing:10) {
                Image(systemName:isWatched ? "checkmark.circle.fill":"play.rectangle.fill").font(.title).foregroundStyle(.red)
                VStack(alignment:.leading,spacing:4) {
                    Text(video.title).font(.headline).foregroundStyle(.primary)
                    Text(video.licenseName).font(.caption.bold()).foregroundStyle(.red)
                    Text("By: "+video.creator).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    Text(isWatched ? "Watched to 90%" : (wasSkipped ? "Skipped before 90%" : "Not watched yet")).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength:0)
                Button(action:toggleSave){Image(systemName:isSaved ? "bookmark.fill":"bookmark").foregroundStyle(.red)}
                    .buttonStyle(.plain)
            }
            HStack {
                NavigationLink { CommonsVideoPlayer(video:video,onStarted:onStarted,onWatched:onWatched,onSkipped:onSkipped) } label: {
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
    var onStarted:(()->Void)? = nil
    var onWatched:(()->Void)? = nil
    var onSkipped:(()->Void)? = nil
    @State private var didWatch=false
    var body:some View {
        ZStack { Backdrop(); VStack(alignment:.leading,spacing:14) {
            Text(video.title).font(.title2.bold())
            CommonsIframeView(url:video.videoURL,onWatched:{didWatch=true;onWatched?()}).aspectRatio(16/9,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:16)).overlay(RoundedRectangle(cornerRadius:16).stroke(Color.red.opacity(0.25),lineWidth:1))
            Text("Creator: "+video.creator).font(.footnote).foregroundStyle(.secondary)
            Text("Licence: "+video.licenseName).font(.footnote.bold()).foregroundStyle(.red)
            Text("Learny marks this as watched after 90% playback. Skipping remains optional.").font(.caption).foregroundStyle(.secondary)
            Link("Open original Commons file page",destination:video.pageURL).font(.footnote)
            Spacer()
        }.padding() }
        .navigationTitle("Video lesson").navigationBarTitleDisplayMode(.inline)
        .onAppear { onStarted?() }
        .onDisappear { if !didWatch { onSkipped?() } }
    }
}
private struct CommonsIframeView:UIViewRepresentable {
    let url:URL
    var onWatched:(()->Void)? = nil
    func makeCoordinator()->Coordinator { Coordinator(onWatched:onWatched) }
    final class Coordinator:NSObject,WKScriptMessageHandler {
        let onWatched:(()->Void)?
        var sent=false
        init(onWatched:(()->Void)?){self.onWatched=onWatched}
        func userContentController(_ userContentController:WKUserContentController,didReceive message:WKScriptMessage) {
            guard message.name=="videoProgress",!sent,let ratio=message.body as? Double,ratio>=0.9 else{return}
            sent=true
            DispatchQueue.main.async { self.onWatched?() }
        }
    }
    func makeUIView(context:Context)->WKWebView {
        let config=WKWebViewConfiguration()
        config.userContentController.add(context.coordinator,name:"videoProgress")
        config.allowsInlineMediaPlayback=true
        let view=WKWebView(frame:.zero,configuration:config)
        view.scrollView.isScrollEnabled=false
        view.isOpaque=false
        view.backgroundColor = .black
        let source=url.absoluteString.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"'",with:"%27")
        let embeddedVideo="<video id='lessonVideo' controls playsinline webkit-playsinline preload='metadata' style='width:100%;height:100%;object-fit:contain;background:#000'><source src='"+source+"'></video><script>const v=document.getElementById('lessonVideo');let sent=false;v.addEventListener('timeupdate',()=>{if(!sent&&v.duration>0&&v.currentTime/v.duration>=0.9){sent=true;try{window.webkit.messageHandlers.videoProgress.postMessage(v.currentTime/v.duration)}catch(e){}}});</script>"
        let quote = "\""
        let iframe = "<iframe title='Wikimedia video player' allow='autoplay; fullscreen; picture-in-picture' style='width:100%;height:100%;border:0;background:#000' srcdoc="+quote+embeddedVideo+quote+"></iframe>"
        let html="<html><head><meta name='viewport' content='width=device-width,initial-scale=1,maximum-scale=1'><style>html,body{margin:0;padding:0;width:100%;height:100%;background:#000}</style></head><body>"+iframe+"</body></html>"
        view.loadHTMLString(html,baseURL:URL(string:"https://commons.wikimedia.org"))
        return view
    }
    func updateUIView(_ uiView:WKWebView,context:Context) {}
    static func dismantleUIView(_ uiView:WKWebView,coordinator:Coordinator) { uiView.configuration.userContentController.removeScriptMessageHandler(forName:"videoProgress") }
}
