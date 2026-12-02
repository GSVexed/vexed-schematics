-- Pure match lifecycle. Terminal flags must persist in an observed live match.
local Lifecycle = {}
function Lifecycle.new()
    return {armed = false, candidate = nil, candidateAt = nil, token = nil}
end
function Lifecycle.step(state, snapshot, now)
    if not state.armed then
        if snapshot.ranked and snapshot.phase == "Live" and snapshot.character
            and not snapshot.dead and not snapshot.escaped then
            state.armed, state.token = true, snapshot.token
            state.candidate, state.candidateAt = nil, nil
            return "active"
        end
        return "waiting_for_live_match"
    end
    local reason
    if snapshot.escaped then reason = "escaped"
    elseif snapshot.dead then reason = "eliminated"
    elseif snapshot.phase == "Completed" then reason = "round_completed"
    elseif snapshot.phase == "Cancelled" then reason = "round_cancelled"
    elseif state.token and snapshot.token and state.token ~= snapshot.token then reason = "match_changed" end
    if not reason then
        state.candidate, state.candidateAt = nil, nil
        return "active"
    end
    if reason ~= state.candidate then state.candidate, state.candidateAt = reason, now end
    if now - state.candidateAt >= 6 then return "finish", reason end
    return "settling", reason
end
return Lifecycle
