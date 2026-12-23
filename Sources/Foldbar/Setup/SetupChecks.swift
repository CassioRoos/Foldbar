import Foundation

struct SetupChecks {
    static func keyIssue(_ first:BindingKey,_ second:BindingKey,warning:String)->String? {
        if first != .off && first == second {return "Both actions use "+first.rawValue+". Choose two different shortcuts."}
        return warning.isEmpty ? nil:warning
    }
    // The recognizer compares paths in drawing order. Two actions can intentionally
    // open the same app. Only report overlap between the trigger shapes themselves.
    static func overlaps(_ shapes:[SymbolModel])->[String] {
        var result=[String]()
        var templates=[(String,[CGPoint])]()
        for item in shapes {
            let pts=item.base == nil && item.points.count == 49
                ? item.points.map{CGPoint(x:$0.x/100,y:$0.y/100)} : Strokes.sample(item.points)
            if pts.count != 49 {result.append(item.name+" needs a clearer drawing.");continue}
            templates.append((item.name,pts))
        }
        for (index,a) in templates.enumerated() {
            for b in templates.dropFirst(index+1) {
                var distance:CGFloat=0
                for (x,y) in zip(a.1,b.1) {
                    distance += Strokes.distance(x,y)
                    if distance >= 49*0.102 {break}
                }
                if distance < 49*0.102 {result.append(a.0+" and "+b.0+" have similar paths.")}
                if result.count>=10 {return result}
            }
        }
        return result
    }
    static func missing(_ layout:Layout,available:(Destination)->Bool)->[String] {
        let keys=layout.buttons.enumerated().map{(Layout.name($0.offset),$0.element)}
        let symbols=layout.symbols.map{($0.name,$0.target)}
        return (keys+symbols).compactMap {name,target in
            guard target.app != nil || target.action.path != nil,!available(target) else {return nil}
            return name+" · "+target.title
        }
    }
}
