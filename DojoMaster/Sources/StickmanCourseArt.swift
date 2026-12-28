import SwiftUI

struct StickmanCourseArt: View {
    let courseID: String
    var tint: Color = .red
    var compact = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: compact ? 13 : 20)
                .fill(tint.opacity(0.13))
            Canvas { context, size in
                let w=size.width, h=size.height
                let stroke=StrokeStyle(lineWidth:max(3,min(w,h)*0.065),lineCap:.round,lineJoin:.round)
                let head=CGRect(x:w*0.40,y:h*0.09,width:w*0.20,height:h*0.20)
                context.stroke(Path(ellipseIn:head),with:.color(tint),lineWidth:stroke.lineWidth)
                var bodyPath=Path()
                bodyPath.move(to:CGPoint(x:w*0.50,y:h*0.31))
                bodyPath.addLine(to:CGPoint(x:w*0.50,y:h*0.64))
                context.stroke(bodyPath,with:.color(tint),style:stroke)

                let football=courseID=="football"
                let grappling=["bjj"].contains(courseID)
                let kicking=["kickboxing","muaythai","taekwondo","karate"].contains(courseID)
                let boxing=courseID=="boxing"
                var limbs=Path()
                limbs.move(to:CGPoint(x:w*0.50,y:h*0.39))
                limbs.addLine(to:CGPoint(x:boxing ? w*0.26:w*0.20,y:boxing ? h*0.32:h*0.48))
                limbs.move(to:CGPoint(x:w*0.50,y:h*0.39))
                limbs.addLine(to:CGPoint(x:boxing ? w*0.74:w*0.80,y:boxing ? h*0.32:h*0.48))
                limbs.move(to:CGPoint(x:w*0.50,y:h*0.64))
                if football {
                    limbs.addLine(to:CGPoint(x:w*0.25,y:h*0.80))
                    limbs.move(to:CGPoint(x:w*0.50,y:h*0.64))
                    limbs.addLine(to:CGPoint(x:w*0.79,y:h*0.70))
                } else if grappling {
                    limbs.addLine(to:CGPoint(x:w*0.27,y:h*0.82))
                    limbs.move(to:CGPoint(x:w*0.50,y:h*0.64))
                    limbs.addLine(to:CGPoint(x:w*0.76,y:h*0.82))
                } else if kicking {
                    limbs.addLine(to:CGPoint(x:w*0.35,y:h*0.86))
                    limbs.move(to:CGPoint(x:w*0.50,y:h*0.64))
                    limbs.addLine(to:CGPoint(x:w*0.82,y:h*0.47))
                } else {
                    limbs.addLine(to:CGPoint(x:w*0.32,y:h*0.88))
                    limbs.move(to:CGPoint(x:w*0.50,y:h*0.64))
                    limbs.addLine(to:CGPoint(x:w*0.68,y:h*0.88))
                }
                context.stroke(limbs,with:.color(tint),style:stroke)
                if football {
                    let ball=CGRect(x:w*0.76,y:h*0.77,width:w*0.15,height:w*0.15)
                    context.stroke(Path(ellipseIn:ball),with:.color(tint),lineWidth:stroke.lineWidth*0.75)
                }
            }
            Image(systemName: accessory)
                .font(.system(size:compact ? 11:15,weight:.bold))
                .foregroundStyle(tint)
                .padding(compact ? 5:7)
                .background(.regularMaterial,in:Circle())
                .offset(x:compact ? 3:5,y:compact ? 3:5)
        }
        .frame(width:compact ? 52:104,height:compact ? 52:104)
        .accessibilityLabel("\(courseID) stick figure illustration")
    }

    private var accessory:String {
        switch courseID {
        case "football": return "soccerball"
        case "chess": return "chess.queen.fill"
        case "spanish","french","german","japanese","arabic","swedish": return "character.bubble"
        case "bjj": return "figure.grappling"
        case "boxing": return "figure.boxing"
        default: return "figure.martial.arts"
        }
    }
}
