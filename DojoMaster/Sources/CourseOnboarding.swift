import SwiftUI

struct CourseOnboardingScreen:View {
    @EnvironmentObject private var store:AcademyStore
    @State private var selected=Set<String>()
    private let columns=[GridItem(.flexible()),GridItem(.flexible())]
    var body:some View {
        ZStack { Backdrop(); ScrollView {
            VStack(alignment:.leading,spacing:22) {
                HStack { Spacer(); Text("DOJOMASTER").font(.caption.bold()).tracking(2).foregroundStyle(.red); Spacer() }.padding(.top,24)
                VStack(alignment:.leading,spacing:8) {
                    Text("Build your dojo").font(.system(size:36,weight:.bold,design:.rounded))
                    Text("Which martial arts do you want to learn?").font(.title3.bold())
                    Text("Choose as many as you like. You can change your courses anytime.").foregroundStyle(.secondary)
                }
                LazyVGrid(columns:columns,spacing:12) {
                    ForEach(Curriculum.courses){course in
                        CourseChoiceCard(course:course,isSelected:selected.contains(course.id)){
                            if selected.contains(course.id){selected.remove(course.id)}else{selected.insert(course.id)}
                        }
                    }
                }
                HStack { Text("\(selected.count) selected").font(.subheadline.bold()).foregroundStyle(.secondary); Spacer(); Button("Select all"){selected=Set(Curriculum.courses.map{$0.id})}.font(.subheadline).foregroundStyle(.red) }
                Button { store.saveCourses(selected) } label: {
                    HStack { Text("Start training"); Spacer(); Image(systemName:"arrow.right") }
                    .font(.headline).padding(17).frame(maxWidth:.infinity)
                    .background(selected.isEmpty ? Color.gray.opacity(0.25):Color.red,in:RoundedRectangle(cornerRadius:16))
                    .foregroundStyle(Color.primary)
                }.disabled(selected.isEmpty)
                Text("Select at least one course. Your progress is kept when you change selections.").font(.caption).foregroundStyle(.secondary)
            }.padding(20)
        } }.onAppear { if !store.selectedCourseIDs.isEmpty {selected=store.selectedCourseIDs} }
    }
}
struct CourseChoiceCard:View {
    let course:Course
    let isSelected:Bool
    let action:()->Void
    var body:some View {
        Button(action:action){
            VStack(alignment:.leading,spacing:10) {
                HStack { Image(systemName:course.icon).font(.system(size:27,weight:.semibold)).foregroundStyle(course.tint); Spacer(); Image(systemName:isSelected ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(isSelected ? .orange:.secondary) }
                Text(course.title).font(.headline).multilineTextAlignment(.leading).foregroundStyle(Color.primary)
                Text(course.summary).font(.caption).multilineTextAlignment(.leading).foregroundStyle(.secondary).lineLimit(3)
            }.padding(14).frame(maxWidth:.infinity,minHeight:140,alignment:.leading)
                .background(isSelected ? course.tint.opacity(0.18):Color.white.opacity(0.78),in:RoundedRectangle(cornerRadius:17))
                .overlay(RoundedRectangle(cornerRadius:17).stroke(isSelected ? course.tint:Color.red.opacity(0.12),lineWidth:isSelected ? 1.5:1))
        }.buttonStyle(.plain)
    }
}
struct CourseSelectionSheet:View {
    @EnvironmentObject private var store:AcademyStore
    @Environment(\.dismiss) private var dismiss
    @State private var selected=Set<String>()
    var body:some View {
        NavigationStack {
            ZStack { Backdrop(); ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Text("Manage courses").font(.largeTitle.bold())
                    Text("Select multiple courses. Removing a course hides it from your academy but never deletes completed lessons or XP.").foregroundStyle(.secondary)
                    ForEach(Curriculum.courses){course in
                        Button {
                            if selected.contains(course.id){selected.remove(course.id)}else{selected.insert(course.id)}
                        } label:{
                            HStack(spacing:13) {
                                Image(systemName:course.icon).font(.title2).foregroundStyle(course.tint).frame(width:38)
                                VStack(alignment:.leading,spacing:3){Text(course.title).font(.headline).foregroundStyle(.white);Text(course.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)}
                                Spacer()
                                Image(systemName:selected.contains(course.id) ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(selected.contains(course.id) ? .orange:.secondary)
                            }.padding(13).background(Color.white.opacity(0.78),in:RoundedRectangle(cornerRadius:14))
                        }.buttonStyle(.plain)
                    }
                    Button("Save courses"){store.saveCourses(selected);dismiss()}
                        .buttonStyle(.borderedProminent).tint(.orange).disabled(selected.isEmpty)
                        .frame(maxWidth:.infinity).padding(.top,8)
                }.padding()
            } }
            .toolbar { ToolbarItem(placement:.topBarTrailing){Button("Cancel"){dismiss()}} }
            .onAppear {selected=store.selectedCourseIDs}
        }.presentationDetents([.large])
    }
}
