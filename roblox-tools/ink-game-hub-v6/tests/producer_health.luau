for _,mode in ipairs({"console_slow","console_failed","encode_failed","packet_bound"}) do
 local k=fixture() local calls=0 local writes=0 local pulseEncodes=0 local saved
 local encode=k.services.HttpService.JSONEncode
 function k.services.HttpService:JSONEncode(p)
  if p.kind=="pulse" then
   pulseEncodes+=1
   if mode=="encode_failed" then error("synthetic encoder failure") end
   if mode=="packet_bound" then return string.rep("x",4097) end
  elseif p.schema=="VEXED_INK_PRODUCER_V1" then saved=table.clone(p) return "journal_bytes" end
  return encode(self,p)
 end
 k.env.print=function(message)
  if tostring(message):find("[VEXED INK FLIGHT]",1,true) then
   assert(k.phase~="heartbeat" and k.phase~="render") calls+=1
   if mode=="console_slow" then k.clock+=.1 end
   if mode=="console_failed" then error("synthetic console rejection") end
  end
 end
 local write=k.env.writefile
 k.env.writefile=function(path,value)
  if path=="VEXED_INK_V6_PRODUCER.json" then
   assert(k.phase~="heartbeat" and k.phase~="render") writes+=1
  end
  return write(path,value)
 end
 local h=k:load(AUTOEXEC)
 for _=1,12 do k:frame(1.1) end
 assert(h.alive and h.incidentProducer.status=="stopped" and h.incidentProducer.reason==mode)
 assert(pulseEncodes==1 and writes==1 and saved.reason==mode and saved.moduleCommit==COMPONENTS_PIN)
 assert(saved.coverage=="producer_stop_only_not_freeze_cause" and h.incidentProducer.journal=="Bytes verified")
 assert(calls<=1,"Stopped producer retried console I/O")
 assert(h.diagnostics().auto.producer.reason==mode,"Producer health was absent from Diagnostics")
 h.shutdown()
end
-- A journal backend error cannot schedule retries or affect gameplay startup.
do
 local k=fixture() local writes=0
 function k.game:HttpGet(url) return assert(SOURCES[url:match("/(%w+)%.lua$")]) end
 k.env.print=function() error("console failed") end
 k.env.writefile=function(path)
  if path=="VEXED_INK_V6_PRODUCER.json" then writes+=1 end
  error("storage failed")
 end
 local h=k:load(AUTOEXEC)
 for _=1,52 do k:frame(.35) end
 assert(writes==1 and h.incidentProducer.journal=="Not verified" and h.ready)
 h.setMenu(false) h.settings.redlight=true
 k.round.Value="RedLightGreenLight" k.services.Workspace.Values.GameStarted.Value=true
 for _=1,20 do k:frame(.08) end
 assert(h.engine and h.engine.running,"Diagnostic failure disabled gameplay")
 h.shutdown()
end
print("PASS: console/encoder failures have explicit bounded producer evidence, one fault journal, no retry or gameplay dependency")
