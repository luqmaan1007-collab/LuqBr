import SwiftUI
import AVFoundation

final class VoiceLessonSpeaker {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String, language: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}

struct VoiceLessonButton: View {
    let text: String
    let language: String
    @State private var speaker = VoiceLessonSpeaker()

    var body: some View {
        HStack(spacing: 10) {
            Button {
                speaker.speak(text, language: language)
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill")
                    .font(.subheadline.bold())
            }
            .buttonStyle(.bordered)
            .tint(.red)
            Button {
                speaker.stop()
            } label: {
                Image(systemName: "stop.fill")
            }
            .buttonStyle(.bordered)
            .tint(.secondary)
            .accessibilityLabel("Stop speaking")
        }
    }
}

struct LanguagePracticeScreen: View {
    private let languageIDs = ["swedish", "spanish", "french", "german", "japanese", "arabic"]
    private var languageCourses: [Course] {
        AdditionalCourses.courses.filter { languageIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("LANGUAGE STUDIO")
                            .font(.caption.bold())
                            .tracking(1.7)
                            .foregroundStyle(.red)
                        Text("Speak a new language.")
                            .font(.largeTitle.bold())
                        Text("Learn useful phrases, listen to native-language pronunciation and practise everyday conversations.")
                            .foregroundStyle(.secondary)
                        ForEach(languageCourses) { course in
                            VStack(alignment:.leading,spacing:10) {
                                NavigationLink {
                                    ExpandedCourseScreen(course:course)
                                } label: {
                                    HStack(spacing:12) {
                                        StickmanCourseArt(courseID:course.id,tint:course.tint,compact:true)
                                        VStack(alignment:.leading,spacing:4) {
                                            Text(course.title).font(.headline)
                                            Text(course.summary).font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName:"chevron.right").foregroundStyle(.tertiary)
                                    }.padding(14).background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:16))
                                }.buttonStyle(.plain)
                                HStack {
                                    if let first=TrainingCurriculum.sections(for:course.id).first?.lessons.first {
                                        VoiceLessonButton(text:first.title+". "+first.description,language:Self.voiceCode(for:course.id))
                                    }
                                    NavigationLink { LanguageFlashcardsScreen(course:course) } label: {
                                        Label("Flashcards",systemImage:"rectangle.stack.fill").font(.subheadline.bold()).padding(.horizontal,13).padding(.vertical,9).background(.red.opacity(0.10),in:Capsule())
                                    }.buttonStyle(.plain).foregroundStyle(.red)
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Guided conversation practice", systemImage: "bubble.left.and.bubble.right.fill")
                                .font(.headline)
                            Text("Work through greetings, introductions, travel, ordering food and asking for directions. Each lesson includes phrases to listen to and practise aloud.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text("Live generative-AI conversation is not connected yet; it needs a secure AI service endpoint.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(15)
                        .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
                    }
                    .padding()
                }
            }
            .navigationTitle("Languages")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    static func voiceCode(for courseID: String) -> String {
        switch courseID {
        case "swedish": return "sv-SE"
        case "spanish": return "es-ES"
        case "french": return "fr-FR"
        case "german": return "de-DE"
        case "japanese": return "ja-JP"
        case "arabic": return "ar-SA"
        default: return "en-US"
        }
    }
}

struct LanguageFlashcardsScreen:View {
    let course:Course
    @State private var index=0
    @State private var reveal=false
    private var cards:[TrainingLesson] { TrainingCurriculum.sections(for:course.id).flatMap{$0.lessons} }
    private var current:TrainingLesson { cards[min(index,max(cards.count-1,0))] }
    var body:some View {
        ZStack { Backdrop(); VStack(spacing:20) {
            HStack { Text(course.title.uppercased()).font(.caption.bold()).tracking(1.5).foregroundStyle(.red);Spacer();Text("\(min(index+1,cards.count))/\(cards.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
            ProgressView(value:Double(index+1),total:Double(max(cards.count,1))).tint(.red)
            Spacer()
            VStack(spacing:18) {
                Text(reveal ? "MEANING" : "SAY THIS").font(.caption.bold()).tracking(2).foregroundStyle(.red)
                Text(reveal ? current.correctAnswer : current.title.replacingOccurrences(of:"Phrase ",with:""))
                    .font(.system(size:30,weight:.bold,design:.rounded)).multilineTextAlignment(.center)
                if reveal { Text(current.description).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                Button(reveal ? "Show phrase" : "Reveal meaning") { withAnimation(.spring()){reveal.toggle()} }
                    .buttonStyle(.borderedProminent).tint(.red)
                VoiceLessonButton(text:current.title+". "+current.correctAnswer,language:LanguagePracticeScreen.voiceCode(for:course.id))
            }
            .padding(24).frame(maxWidth:.infinity,minHeight:300)
            .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:26))
            .overlay(RoundedRectangle(cornerRadius:26).stroke(.red.opacity(0.18),lineWidth:1))
            Spacer()
            HStack {
                Button("Previous") { index=max(0,index-1);reveal=false }.buttonStyle(.bordered).disabled(index==0)
                Spacer()
                Button("Next") { index=min(cards.count-1,index+1);reveal=false }.buttonStyle(.borderedProminent).tint(.red).disabled(index>=cards.count-1)
            }
        }.padding() }
        .navigationTitle("Flashcards").navigationBarTitleDisplayMode(.inline)
    }
}

struct AdaptiveChessTrainingScreen: View {
    @AppStorage("learny.chess.rating") private var elo = 1000

    private var level: String {
        switch elo {
        case ..<900: return "Beginner"
        case 900..<1300: return "Developing"
        case 1300..<1700: return "Intermediate"
        default: return "Advanced"
        }
    }

    private var focus: [String] {
        switch elo {
        case ..<900:
            return ["Piece movement and legal moves", "Protecting every piece", "Basic checkmate patterns", "Simple forks and hanging pieces"]
        case 900..<1300:
            return ["Two-move tactics", "Pins, forks and discovered attacks", "Opening principles and king safety", "Basic pawn endgames"]
        case 1300..<1700:
            return ["Calculation and candidate moves", "Defensive resources", "Rook and minor-piece endgames", "Pawn structures and plans"]
        default:
            return ["Deep calculation and forcing lines", "Strategic imbalances", "Advanced endgame technique", "Practical decision-making under time pressure"]
        }
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Label("ELO-ADAPTIVE CHESS", systemImage: "brain.head.profile")
                        .font(.caption.bold())
                        .tracking(1.5)
                        .foregroundStyle(.red)
                    Text("Train at your level.")
                        .font(.largeTitle.bold())
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Your training rating").font(.caption).foregroundStyle(.secondary)
                            Text("\(elo) ELO").font(.title.bold().monospacedDigit())
                        }
                        Spacer()
                        Stepper("Rating", value: $elo, in: 400...2600, step: 100)
                            .labelsHidden()
                    }
                    .padding(15)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
                    Text("Recommended level: \(level)")
                        .font(.title2.bold())
                    Text("Lessons change as your rating changes. Update the practice rating if your current online rating is different.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(Array(focus.enumerated()), id: \.offset) { index, item in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(.red, in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item).font(.headline)
                                Text("Adaptive lesson · \(level)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(13)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                    }
                    Text("The rating slider personalizes lesson difficulty. A chess-engine opponent with ELO-calibrated gameplay is a separate feature and is not enabled in this build yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
        }
        .navigationTitle("Chess training")
        .navigationBarTitleDisplayMode(.inline)
    }
}
