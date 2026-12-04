local Engine=assert(loadstring(SOURCE))()
local e=Engine.new()
local id={}
local p={id=id,key="E",cycle=1,visible=true,ratio=0.9,lower=0.95,upper=1.05}
assert(e:qte(p,0)==nil,"Pressed outside the known QTE window")
p.ratio=1
assert(e:qte(p,0.1)=="E","Valid timing window did not press")
assert(e:qte(p,0.2)==nil,"The same QTE pressed twice")
p.cycle=2
assert(e:qte(p,0.3)=="E","Reused button did not reset for the next QTE")
p.cycle=3 p.visible=false
assert(e:qte(p,0.4)==nil,"Hidden prompt pressed")
p.visible=true p.lower=nil
assert(e:qte(p,0.5)==nil,"Guessed an unknown QTE window")
assert(e:breathe(true,20,0)=="Q")
assert(e:breathe(true,20,1)==nil,"Breathing ignored the game's cooldown")
assert(e:breathe(true,20,2.13)=="Q")
assert(e:breathe(false,100,5)==nil,"Breathed outside active Dalgona")
local positive,negative={},{}
assert(e:resist(positive,2,0)=="A")
assert(e:resist(positive,2,0.05)==nil)
assert(e:resist(positive,-1,0.2)==nil,"Kept resisting after crossing balance centre")
assert(e:resist(negative,-2,0)=="D")
assert(Engine.brake(true,"RedLightGreenLight",true,true))
assert(not Engine.brake(true,"Dalgona",true,true))
assert(not Engine.brake(true,"RedLightGreenLight",false,true))
assert(not Engine.brake(true,"RedLightGreenLight",true,false))
local a,b=Engine.glassPair(true,nil)
assert(a==false and b==true)
a,b=Engine.glassPair(nil,nil)
assert(a==nil and b==nil,"Declared unclassified glass safe")
print("PASS: QTE window/debounce/cycle/visibility, breathing cooldown, directional balance, round brakes and known glass flags.")
