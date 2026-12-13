-- ---------- combat compatibility ----------
-- v4.1.8: network silent aim is retired. Keep a harmless compatibility stub
-- so older external calls cannot install a __namecall/Shoot hook.
function hub.installSilentAimHook()
    cfg.combat.silentAim=false
    return false
end

