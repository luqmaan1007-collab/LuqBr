import Foundation

enum AdditionalCourses {
    static let courses:[Course] = [
        .init(id:"chess",title:"Chess Academy",icon:"chess.knight.fill",summary:"Learn the rules, tactics, strategy and endgames.",chapters:["Chess foundations"],tint:.red),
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
