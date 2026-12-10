local Scope=fixture():load(SOURCES.Scope)({})
local order={}
local scope=Scope.new("fixture",7)
local first={Disconnect=function() order[#order+1]="first" end}
local second={Destroy=function() order[#order+1]="second" end}
scope:add(first,function(value) value:Disconnect() end)
scope:add(second)
local called=0
local guarded=scope:guard(function() called+=1 end)
guarded()
assert(called==1)
scope:Destroy()
guarded()
scope:Destroy()
assert(called==1,"Destroyed scope accepted late work")
assert(order[1]=="second" and order[2]=="first" and #order==2,"Scope cleanup was not reverse and idempotent")
print("PASS: scope rejects late callbacks and destroys owned resources exactly once in reverse order")
