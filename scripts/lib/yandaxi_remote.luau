-- Palmline never sends keys. A command names a transition of one version
-- of the ride. The game tick is the sole authority for executing it.
local Remote = {}
local actions = {
    home = {[1]="accept"},
    checking = {[6]="skip"},
    offer = {[2]="accept",[3]="skip"},
    pickup = {[4]="right"},
    board = {[4]="right"},
    drive = {[4]="right"},
    receipt = {[5]="accept"},
}
function Remote.new(events)
    local self = {}
    local revision, nextTime, accepted = 0,0,0
    local previous, pending, validUntil
    events.on("Yandaxi.control.v1",function(s)
        if type(s)=="string" and #s<=32 then
            local rev, action = s:match("^(%d+):([1-9])$")
            if rev and tonumber(rev)==revision then pending=tonumber(action) end
        end
    end)
    local function signature(r)
        return table.concat({r.phase,tostring(r.id),r.tab or "-",tostring(r.confirm),tostring(r.last),tostring(r.receipt~=nil)},":")
    end
    function self.due(now)
        return pending~=nil or now>=nextTime
    end
    function self.take(r,now,allowed)
        local id=pending
        pending=nil
        if not (allowed and id and validUntil and now<=validUntil and previous==signature(r)) then return nil end
        local cmd=actions[r.phase] and actions[r.phase][id]
        if cmd then
            accepted=revision
            previous=nil
            validUntil=nil
        end
        return cmd
    end
    function self.publish(r,now,allowed,open)
        local state=if allowed then signature(r) else "blocked"
        pending=nil
        if previous~=state then
            revision=math.max(math.floor(now),revision+1)
            previous=state
        elseif now<nextTime then return end
        nextTime=now+200
        validUntil=if allowed then now+1200 else nil
        local receipt=if r.phase=="receipt" or r.phase=="checking" then r.receipt else nil
        local route=r.phase=="offer" or r.phase=="pickup" or r.phase=="board" or r.phase=="drive" or r.phase=="exit"
        events.emit("Yandaxi.state.v1",{
            revision=revision,accepted=accepted,phase=r.phase,enabled=allowed,open=open,
            income=r.income,count=r.count,last=r.last==true,reason=r.reason,
            origin=if route then r.from else receipt and receipt.from,
            destination=if route then r.to else receipt and receipt.to,
            amount=if route then r.amount else receipt and receipt.amount,
            meters=if r.phase=="offer" then r.meters elseif route then r.distance else nil,
            seconds=if r.phase=="offer" then math.ceil(r.remaining) else nil,
            receipt=receipt~=nil,tip=receipt and receipt.tip,
        })
    end
    return self
end
return Remote
