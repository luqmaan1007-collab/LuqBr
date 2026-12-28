import SwiftUI

enum AdditionalCourses {
    static let courses:[Course] = [
        .init(id:"football",title:"Football Academy",icon:"soccerball",summary:"Ball control, passing, shooting, defending and team play.",chapters:["Ball Mastery","Passing & Receiving","Dribbling","Shooting","Defending & Team Play"],tint:.red),
        .init(id:"chess",title:"Chess Academy",icon:"crown.fill",summary:"Learn the rules, tactics, strategy and endgames.",chapters:["Chess foundations"],tint:.red),
        .init(id:"spanish",title:"Spanish",icon:"character.bubble",summary:"Build practical Spanish vocabulary and phrases.",chapters:["Everyday Spanish"],tint:.red),
        .init(id:"french",title:"French",icon:"character.bubble",summary:"Learn useful French words and everyday expressions.",chapters:["Everyday French"],tint:.red),
        .init(id:"german",title:"German",icon:"character.bubble",summary:"Practise German vocabulary for real situations.",chapters:["Everyday German"],tint:.red),
        .init(id:"japanese",title:"Japanese",icon:"character.bubble",summary:"Start with useful Japanese words and phrases.",chapters:["Everyday Japanese"],tint:.red),
        .init(id:"arabic",title:"Arabic",icon:"character.bubble",summary:"Learn essential Arabic greetings and expressions.",chapters:["Everyday Arabic"],tint:.red),
        .init(id:"swedish",title:"Swedish",icon:"character.bubble",summary:"Learn practical Swedish vocabulary and phrases.",chapters:["Everyday Swedish"],tint:.red)
    ]

    private static func makeLesson(_ course:String,_ title:String,_ prompt:String,_ answer:String,_ wrong:[String],_ explanation:String)->TrainingLesson {
        TrainingLesson(id:"extra.\(course).\(title.lowercased().replacingOccurrences(of:" ",with:"-"))",title:title,description:explanation,question:prompt,options:[answer]+wrong,correctAnswer:answer,videoQuery:"")
    }

    static let sections:[TrainingSection] = {
        var result:[TrainingSection]=[]
        let chess=[
            makeLesson("chess","The board","How many squares are on a standard chessboard?","64",["32","48","100"],"A standard chessboard has eight rows and eight files: 8 × 8 = 64 squares."),
            makeLesson("chess","The knight","How does a knight move?","In an L-shape",["Only diagonally","Any number of squares straight","One square in any direction"],"A knight moves two squares in one direction and one perpendicular square. It can jump over pieces."),
            makeLesson("chess","The rook","How does a rook move?","Horizontally or vertically",["Diagonally","In an L-shape","One square only"],"A rook moves any number of unobstructed squares along a rank or file."),
            makeLesson("chess","The bishop","Which lines can a bishop travel along?","Diagonals",["Only horizontal lines","Only vertical lines","In an L-shape"],"A bishop moves diagonally and stays on the same colour squares."),
            makeLesson("chess","The queen","Which movement combines the rook and bishop?","The queen",["The king","The knight","The pawn"],"The queen moves any unobstructed distance horizontally, vertically or diagonally."),
            makeLesson("chess","The king","What happens if your king is under attack?","You are in check",["You win immediately","Your queen is removed","It is stalemate"],"Check means the king is attacked and must be made safe immediately."),
            makeLesson("chess","Castling","What is castling designed to help with?","King safety and rook development",["Promoting a pawn","Capturing two pieces","Moving a knight"],"Castling is a special king-and-rook move that usually improves king safety."),
            makeLesson("chess","Pawn promotion","What can a pawn become when it reaches the last rank?","A queen, rook, bishop or knight",["Only a king","Only a queen","Any captured piece including a king"],"A pawn promotes to a queen, rook, bishop or knight."),
            makeLesson("chess","The fork","What is a fork?","One piece attacks two or more targets",["A move that protects the king","A draw offer","A pawn move"],"A fork creates multiple threats at once, often winning material."),
            makeLesson("chess","The pin","What does a pin restrict?","Moving a piece because a more valuable piece is behind it",["Castling forever","Moving a pawn two squares","Promoting a pawn"],"A pinned piece cannot safely move if doing so exposes a more valuable target or the king."),
            makeLesson("chess","Develop pieces","What is a good opening habit?","Develop minor pieces toward useful squares",["Move the same piece repeatedly without reason","Bring the queen out immediately every game","Ignore the centre"],"Develop knights and bishops, contest the centre and prepare king safety."),
            makeLesson("chess","King safety","What is usually a priority in the opening?","Keep the king safe",["Move every edge pawn","Trade the king","Avoid developing pieces"],"King safety is a core opening principle; castling often helps."),
            makeLesson("chess","The centre","Why contest the centre?","Central squares give pieces influence and mobility",["The centre is worth extra points","It prevents all checks","It forces a draw"],"Control of central squares helps pieces reach both sides of the board."),
            makeLesson("chess","Open files","Which piece often benefits from an open file?","A rook",["A pawn only","A king only","A bishop only"],"Rooks become powerful on open files where no pawns block them."),
            makeLesson("chess","Count attackers","Before capturing, what should you check?","Whether the target is defended and what can recapture",["Only the clock colour","Your opponent's rating","Whether the move looks fast"],"Count attackers and defenders before making exchanges."),
            makeLesson("chess","Passed pawn","What is a passed pawn?","A pawn with no opposing pawn able to stop it on its way to promotion",["A pawn that has moved twice","A pawn on its starting square","A pawn that is pinned"],"Passed pawns can become major endgame threats."),
            makeLesson("chess","King activity","In many king-and-pawn endgames, what should the king do?","Become active and support pawns",["Hide in the corner","Stay on the back rank","Give itself away"],"The king is a strong piece in the endgame and should often become active."),
            makeLesson("chess","Stalemate","What is stalemate?","The player to move has no legal move and is not in check",["A checkmate","A win for the player to move","A repeated opening"],"Stalemate is a draw, even when the player has no legal moves."),
            makeLesson("chess","Checkmate","What is checkmate?","The king is in check and has no legal escape",["A king is merely attacked","A player runs out of time","Both players agree to draw"],"Checkmate ends the game because the checked king cannot escape."),
            makeLesson("chess","Review the position","What is a useful habit before every move?","Look for checks, captures and threats for both sides",["Move instantly","Ignore the opponent's last move","Always capture something"],"A short blunder-check helps spot tactical replies before committing.")
        ];
        result.append(TrainingSection(id:"extra.chess.foundations",courseId:"chess",courseTitle:"Chess Academy",level:"Beginner",title:"Chess foundations",lessons:chess))
        let footballTopics:[(String,String,String,[String],String)] = [
            ("First touch","How should you receive a rolling pass?","Cushion the ball into a playable space",["Let it bounce away","Stand still and close your eyes","Kick it as hard as possible"],"Relax the receiving foot and guide the ball into space. A good first touch prepares the next action."),
            ("Inside-foot pass","Which part of the foot gives a controlled short pass?","The inside of the foot",["The heel","The toe only","The outside edge of the knee"],"Plant beside the ball, turn the passing foot outward and strike through the middle with the inside surface."),
            ("Dribbling","What should you do when a defender is close?","Use small touches and keep the ball protected",["Push the ball far ahead","Look only at your feet","Stop moving completely"],"Use close touches, change pace and keep your body between the defender and the ball."),
            ("Change of direction","How can you create space from a defender?","Change direction and accelerate into space",["Run in a straight line every time","Stop and wait","Always turn toward the defender"],"A controlled feint followed by a sharp change of direction can create room to move."),
            ("Shooting technique","Where should your non-kicking foot point?","Toward the target",["Away from the ball","Behind your body","Straight upward"],"Plant your support foot beside the ball and point it toward the target while keeping balance."),
            ("Instep shot","Which part of the foot is commonly used for a powerful instep shot?","The laces area",["The heel","The inside ankle","The sole"],"Strike with the laces area, ankle firm, and follow through toward the target."),
            ("Defensive stance","What is a useful defensive body position?","Balanced, knees slightly bent and ready to move",["Standing upright with locked knees","Turning your back to the ball","Leaning far backward"],"Stay balanced, watch the ball and adjust your distance without diving into challenges."),
            ("Pressing","When should a team press together?","When teammates can support and cover each other",["When one player runs alone","Only after the opponent scores","With no regard to team shape"],"Coordinated pressing closes passing lanes while teammates cover nearby options."),
            ("Passing lanes","What should you scan before receiving?","Teammates, opponents and open space",["Only the ball","The crowd","The referee only"],"Scan before the pass arrives so you can choose a safe next action quickly."),
            ("Team communication","What is a helpful call from a teammate?","A clear, early call such as man on or turn",["Shouting after the ball is gone","Staying silent in every situation","Giving confusing instructions"],"Short, early information helps teammates make decisions and avoid pressure."),
            ("Warm-up","What should a football warm-up include?","Gradual movement, mobility and progressive running",["Maximum sprinting immediately","Static rest only","Hard tackling drills first"],"Warm up progressively before high-intensity running, shooting or contact."),
            ("Fair play","What should you do after an accidental foul?","Stop, check on the player and follow the referee",["Hide the incident","Argue and continue","Make the next challenge harder"],"Respect teammates, opponents and officials. Safety and fair play come first.")
        ]
        let footballLessons=footballTopics.map { item in
            TrainingLesson(id:"extra.football."+item.0.lowercased().replacingOccurrences(of:" ",with:"-"),title:item.0,description:item.4,question:item.1,options:[item.2]+item.3,correctAnswer:item.2,videoQuery:"Football soccer "+item.0+" coaching tutorial")
        }
        result.append(TrainingSection(id:"extra.football.foundations",courseId:"football",courseTitle:"Football Academy",level:"Beginner",title:"Football foundations",lessons:footballLessons))
        let languages:[(String,String,[(String,String,String)])] = [
            ("spanish","Spanish",[
                ("Hola","Hello","Goodbye"),("Gracias","Thank you","Please"),("Por favor","Please","Good night"),("Buenos días","Good morning","Goodbye"),("¿Cómo estás?","How are you?","Where is it?"),("Adiós","Goodbye","Hello"),("Sí","Yes","No"),("No","No","Yes"),("Agua","Water","Bread"),("Comida","Food","House"),("¿Cuánto cuesta?","How much does it cost?","What time is it?"),("¿Dónde está el baño?","Where is the bathroom?","Where is the station?"),("Me llamo…","My name is…","I am hungry"),("Perdón","Excuse me / Sorry","Thank you"),("Hasta luego","See you later","Good morning")
            ]),
            ("french","French",[
                ("Bonjour","Hello / Good morning","Goodbye"),("Merci","Thank you","Please"),("S'il vous plaît","Please","Good night"),("Bonsoir","Good evening","Good morning"),("Comment ça va ?","How are you?","Where is it?"),("Au revoir","Goodbye","Hello"),("Oui","Yes","No"),("Non","No","Yes"),("Eau","Water","Bread"),("Pain","Bread","Water"),("Combien ça coûte ?","How much does it cost?","What time is it?"),("Où sont les toilettes ?","Where are the toilets?","Where is the station?"),("Je m'appelle…","My name is…","I am hungry"),("Excusez-moi","Excuse me","Thank you"),("À bientôt","See you soon","Good morning")
            ]),
            ("german","German",[
                ("Hallo","Hello","Goodbye"),("Danke","Thank you","Please"),("Bitte","Please / You're welcome","Good night"),("Guten Morgen","Good morning","Good evening"),("Wie geht es dir?","How are you?","Where is it?"),("Auf Wiedersehen","Goodbye","Hello"),("Ja","Yes","No"),("Nein","No","Yes"),("Wasser","Water","Bread"),("Brot","Bread","Water"),("Wie viel kostet das?","How much does it cost?","What time is it?"),("Wo ist die Toilette?","Where is the toilet?","Where is the station?"),("Ich heiße…","My name is…","I am hungry"),("Entschuldigung","Excuse me / Sorry","Thank you"),("Bis später","See you later","Good morning")
            ]),
            ("japanese","Japanese",[
                ("こんにちは (Konnichiwa)","Hello","Goodbye"),("ありがとう (Arigatou)","Thank you","Please"),("お願いします (Onegaishimasu)","Please","Good night"),("おはよう (Ohayou)","Good morning","Good evening"),("元気ですか (Genki desu ka)","How are you?","Where is it?"),("さようなら (Sayounara)","Goodbye","Hello"),("はい (Hai)","Yes","No"),("いいえ (Iie)","No","Yes"),("水 (Mizu)","Water","Bread"),("ご飯 (Gohan)","Rice / Meal","Water"),("いくらですか (Ikura desu ka)","How much is it?","What time is it?"),("トイレはどこですか (Toire wa doko desu ka)","Where is the toilet?","Where is the station?"),("私の名前は… (Watashi no namae wa…)","My name is…","I am hungry"),("すみません (Sumimasen)","Excuse me / Sorry","Thank you"),("またね (Mata ne)","See you","Good morning")
            ]),
            ("arabic","Arabic",[
                ("مرحبا (Marhaban)","Hello","Goodbye"),("شكرا (Shukran)","Thank you","Please"),("من فضلك (Min fadlak)","Please","Good night"),("صباح الخير (Sabah al-khayr)","Good morning","Good evening"),("كيف حالك؟ (Kayfa haluk?)","How are you?","Where is it?"),("مع السلامة (Ma'a as-salama)","Goodbye","Hello"),("نعم (Na'am)","Yes","No"),("لا (La)","No","Yes"),("ماء (Ma')","Water","Bread"),("خبز (Khubz)","Bread","Water"),("بكم هذا؟ (Bikam hadha?)","How much is this?","What time is it?"),("أين الحمام؟ (Ayna al-hammam?)","Where is the bathroom?","Where is the station?"),("اسمي… (Ismi…)","My name is…","I am hungry"),("عفوا (Afwan)","Excuse me","Thank you"),("إلى اللقاء (Ila al-liqa')","See you later","Good morning")
            ]),
            ("swedish","Swedish",[
                ("Hej","Hello","Goodbye"),("Tack","Thank you","Please"),("Snälla","Please","Good night"),("God morgon","Good morning","Good evening"),("Hur mår du?","How are you?","Where is it?"),("Hej då","Goodbye","Hello"),("Ja","Yes","No"),("Nej","No","Yes"),("Vatten","Water","Bread"),("Bröd","Bread","Water"),("Vad kostar det?","How much does it cost?","What time is it?"),("Var är toaletten?","Where is the toilet?","Where is the station?"),("Jag heter…","My name is…","I am hungry"),("Ursäkta","Excuse me / Sorry","Thank you"),("Vi ses","See you","Good morning")
            ])
        ]
        for (id,name,phrases) in languages {
            let lessons=phrases.enumerated().map { index,item in
                TrainingLesson(id:"extra.\(id).phrase-\(index+1)",title:"Phrase \(index+1): \(item.0)",description:"Learn the phrase and say it aloud. \(item.0)",question:"What does “\(item.0)” mean?",options:[item.1,item.2,"Good afternoon"].uniqued(),correctAnswer:item.1,videoQuery:"")
            }
            result.append(TrainingSection(id:"extra.\(id).everyday",courseId:id,courseTitle:name,level:"Beginner",title:"Everyday \(name)",lessons:lessons))
        }
        return result
    }()
}

private extension Array where Element:Hashable {
    func uniqued()->[Element] { var seen=Set<Element>();return filter{seen.insert($0).inserted} }
}
