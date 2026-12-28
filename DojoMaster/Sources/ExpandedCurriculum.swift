
import SwiftUI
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
   return doc.sections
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
    Image(systemName:course.icon).font(.system(size:48)).foregroundStyle(course.tint).frame(maxWidth:.infinity).padding(24).background(course.tint.opacity(0.13),in:RoundedRectangle(cornerRadius:22))
    Text(course.title).font(.largeTitle.bold()); Text(course.summary).foregroundStyle(.secondary)
    HStack{Label("\(sections.count) sections",systemImage:"square.stack.3d.up");Spacer();Label("\(done)/\(total) lessons",systemImage:"checkmark.circle")}.font(.caption).foregroundStyle(.secondary)
    ProgressView(value:Double(done),total:Double(max(total,1))).tint(course.tint)
    ForEach(sections){section in
     VStack(alignment:.leading,spacing:10){
      HStack{VStack(alignment:.leading,spacing:3){Text(section.title).font(.headline);Text("\(section.level) · 5 lessons").font(.caption).foregroundStyle(.secondary)};Spacer();Text("\(section.lessons.filter{store.completed.contains($0.id)}.count)/5").font(.caption.bold()).foregroundStyle(course.tint)}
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
 @Environment(\.openURL) private var openURL
 let course:Course; let section:TrainingSection; let lesson:TrainingLesson
 @State private var selected=""; @State private var hearts=3; @State private var completed=false; @State private var feedback=""
 var body:some View {
  ZStack{Backdrop();ScrollView{
   VStack(alignment:.leading,spacing:18){
    HStack{Label(section.level,systemImage:"figure.martial.arts").foregroundStyle(course.tint);Spacer();Label("\(hearts)",systemImage:"heart.fill").foregroundStyle(.pink);Text("+25 XP").bold().foregroundStyle(.orange)}.font(.caption)
    ProgressView(value:Double(section.lessons.firstIndex(where:{$0.id==lesson.id}) ?? 0)+1,total:5).tint(course.tint)
    Text(section.title).font(.caption).foregroundStyle(.secondary);Text(lesson.title).font(.largeTitle.bold());Text(lesson.description).lineSpacing(5)
    Button{let q=lesson.videoQuery.addingPercentEncoding(withAllowedCharacters:.urlQueryAllowed) ?? "";if let u=URL(string:"https://www.youtube.com/results?search_query="+q){openURL(u)}}label:{Label("Watch technique training",systemImage:"play.rectangle.fill").font(.headline).frame(maxWidth:.infinity).padding(15).background(.orange.opacity(0.16),in:RoundedRectangle(cornerRadius:14))}.buttonStyle(.plain).foregroundStyle(.orange)
    VStack(alignment:.leading,spacing:12){Text("Knowledge check").font(.title2.bold());Text(lesson.question).font(.headline)
     ForEach(lesson.options,id:\.self){option in Button{selected=option;feedback=""}label:{HStack{Text(option).multilineTextAlignment(.leading);Spacer();if selected==option{Image(systemName:"checkmark.circle.fill")}}.padding(13).frame(maxWidth:.infinity,alignment:.leading).background(selected==option ? course.tint.opacity(0.18):.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12)).overlay(RoundedRectangle(cornerRadius:12).stroke(selected==option ? course.tint:.clear,lineWidth:1))}.buttonStyle(.plain).disabled(completed || store.completed.contains(lesson.id))}
    }.padding(15).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:17))
    if !feedback.isEmpty{Text(feedback).font(.subheadline).foregroundStyle(feedback.hasPrefix("Correct") ? .green:.pink)}
    if completed || store.completed.contains(lesson.id){Label("Lesson completed · 25 XP",systemImage:"checkmark.seal.fill").font(.headline).foregroundStyle(.green)}
    else{Button("Check answer"){guard !selected.isEmpty else{return};if selected==lesson.correctAnswer{store.complete(lesson.id);withAnimation(.spring()){completed=true};feedback="Correct! Great work."}else{hearts-=1;selected="";feedback=hearts==0 ? "No hearts left. Review before trying again.":"Not quite. Review and try again."}}.buttonStyle(.borderedProminent).tint(.orange).disabled(selected.isEmpty || hearts==0)}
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
 @Environment(\.openURL) private var openURL
 private let groups:[VideoGroup]=[
  VideoGroup(title:"Kickboxing",icon:"figure.kickboxing",topics:["Stance and guard","Footwork and angles","Jab cross combinations","Roundhouse kick","Defensive cover","Pad-work session"]),
  VideoGroup(title:"Boxing",icon:"figure.boxing",topics:["Stance and guard","Jab and cross","Hooks and uppercuts","Slips and rolls","Footwork drills","Beginner bag workout"]),
  VideoGroup(title:"Brazilian Jiu-Jitsu",icon:"figure.grappling",topics:["Positional hierarchy","Guard fundamentals","Safe escapes","Technical stand-up","Tap etiquette and safety","Beginner movement drills"]),
  VideoGroup(title:"Muay Thai",icon:"figure.martial.arts",topics:["Thai stance","Teep fundamentals","Round kick mechanics","Knee technique","Clinch posture","Beginner pad session"]),
  VideoGroup(title:"Taekwondo",icon:"figure.martial.arts",topics:["Ready stance","Front kick","Roundhouse kick","Side kick","Balance drills","Poomsae fundamentals"]),
  VideoGroup(title:"Karate",icon:"figure.martial.arts",topics:["Dojo etiquette","Basic stances","Blocks","Straight punch","Front kick","Kata fundamentals"]),
  VideoGroup(title:"General fundamentals",icon:"figure.mixed.cardio",topics:["Warm-up and mobility","Balance and posture","Distance awareness","Conditioning basics","Partner communication","Recovery routine"])
 ]
 var body:some View {
  NavigationStack {
   ZStack {
    Backdrop()
    List {
     Section { Text("Open current YouTube search results for each topic. Video IDs are not fabricated. Check instructor qualifications and practise safely.")
       .font(.footnote).foregroundStyle(.secondary).listRowBackground(Color.clear) }
     ForEach(groups) { group in
      Section {
       ForEach(group.topics,id:\.self) { topic in
        let key=group.title+" · "+topic
        HStack {
         Image(systemName:"play.rectangle.fill").foregroundStyle(.orange)
         Text(topic).font(.subheadline)
         Spacer()
         Button { store.favorite(key) } label: {
          Image(systemName:store.favorites.contains(key) ? "bookmark.fill":"bookmark").foregroundStyle(.orange)
         }.buttonStyle(.plain)
         Button {
          let query=(group.title+" "+topic+" martial arts tutorial").addingPercentEncoding(withAllowedCharacters:.urlQueryAllowed) ?? ""
          if let url=URL(string:"https://www.youtube.com/results?search_query="+query) { openURL(url) }
         } label: { Image(systemName:"arrow.up.right.square").foregroundStyle(.secondary) }.buttonStyle(.plain)
        }.listRowBackground(.white.opacity(0.045))
       }
      } header: { Label(group.title,systemImage:group.icon).foregroundStyle(.orange) }
     }
    }.scrollContentBackground(.hidden)
   }
  }.navigationTitle("Video training")
 }
}
