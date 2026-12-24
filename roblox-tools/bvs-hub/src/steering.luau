local Steering = {}

function Steering.resolve(scriptObject, capabilities)
    if type(capabilities.getsenv) ~= "function" or type(capabilities.getupvalues) ~= "function" then
        return nil, "Native steering access unavailable"
    end
    local ok, env = pcall(capabilities.getsenv, scriptObject)
    if not ok or type(env) ~= "table" or type(env.Steering) ~= "function" or type(env.Engine) ~= "function" then
        return nil, "Waiting for the car controller"
    end
    local readOK, values = pcall(capabilities.getupvalues, env.Steering)
    if not readOK or type(values) ~= "table" then return nil, "Steering inspection unavailable" end
    local found
    for _, value in pairs(values) do
        if Core.isTune(value) then
            if found and found ~= value then return nil, "Ambiguous steering controller" end
            found = value
        end
    end
    if not found then return nil, "Unsupported steering controller" end
    return {env = env, native = env.Steering, tune = found}
end

function Steering.attach(binding, getProfile, isDriver, now)
    local env, native, tune = binding.env, binding.native, binding.tune
    local keys = {"SteerSpeed", "ReturnSpeed", "MinSteer", "SteerDecay"}
    local patch = Scope.patch(tune, keys)
    local adapter = {calls = 0, conflict = false, alive = true, binding = binding}
    local previous = now()
    local wrapper
    wrapper = function(...)
        local current = now()
        local dt = current - previous
        previous = current
        local ok = pcall(function()
            if adapter.alive and isDriver() and getProfile().steering and not adapter.conflict then
                for k, value in pairs(Core.steering(patch.originals, getProfile(), dt)) do
                    if not patch:set(k, value) then adapter.conflict = true end
                end
                adapter.calls += 1
                if adapter.conflict then patch:restore() end
            else
                patch:restore()
            end
        end)
        if not ok then adapter.conflict = true; pcall(function() patch:restore() end) end
        return native(...)
    end
    env.Steering = wrapper
    function adapter:restore()
        self.alive = false
        if env.Steering == wrapper then env.Steering = native end
        patch:restore()
    end
    function adapter:refresh()
        if not getProfile().steering then patch:restore() end
        if env.Steering ~= wrapper then self.conflict = true; patch:restore() end
    end
    return adapter
end

return Steering
