import AppKit
import QuartzCore
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
guard let screen=NSScreen.screens.first(where:{$0.localizedName=="TabView USB"}) else{exit(1)}
let win=NSWindow(contentRect:screen.visibleFrame,styleMask:.borderless,backing:.buffered,defer:false)
win.setFrame(screen.visibleFrame,display:true)
let view=win.contentView!
view.wantsLayer=true
let w=view.bounds.width, h=view.bounds.height
view.layer!.backgroundColor=NSColor(calibratedRed:0.05,green:0.10,blue:0.15,alpha:1).cgColor
let grid=CALayer()
grid.frame=CGRect(x:0,y:0,width:w,height:h)
for j in 0...25 {
 let bar=CALayer()
 bar.frame=CGRect(x:CGFloat(j)*60-120,y:0,width:2,height:h)
 bar.backgroundColor=NSColor.white.withAlphaComponent(0.13).cgColor
 grid.addSublayer(bar)
}
view.layer!.addSublayer(grid)
let shift=CABasicAnimation(keyPath:"transform.translation.x")
shift.fromValue=0;shift.toValue=120;shift.duration=0.25;shift.repeatCount = .infinity
grid.add(shift,forKey:"scroll")
for j in 0...3 {
 let dot=CALayer()
 dot.frame=CGRect(x:0,y:h*(0.15+CGFloat(j)*0.21),width:56,height:56)
 dot.cornerRadius=28
 dot.backgroundColor=[NSColor.systemMint,.white,.systemOrange,.systemTeal][j].cgColor
 view.layer!.addSublayer(dot)
 let move=CABasicAnimation(keyPath:"transform.translation.x")
 move.fromValue=0;move.toValue=w-56;move.duration=1+Double(j)*0.25
 move.autoreverses=true;move.repeatCount = .infinity
 dot.add(move,forKey:"slide")
}
win.orderFrontRegardless()
DispatchQueue.main.asyncAfter(deadline:.now()+20){exit(0)}
app.run()
