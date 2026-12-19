-- One account per search. Ride alone decides when to attempt a credit.
local BANK, WALLET, LIMIT = 0x545AA73A, 0x96F2DE61, 999999999

return function(world, native)
    local call, bucket = native.call, nil
    local function balance(key)
        return call("VISE::_ADD_CASH", "u32,i64->i64", key, 0)
    end

    local function fits(funds, amount)
        return type(funds)=="number" and funds>=0 and type(amount)=="number"
            and amount>=0 and amount%1==0 and funds+amount<=LIMIT
    end

    -- Check the final quote (including room for the tip) against the
    -- channel selected by prepare. A zero delta only reads the balance.
    function world.capacity(amount)
        if not bucket then return false end
        local ok, funds = pcall(balance,bucket)
        return ok and fits(funds,amount)
    end

    function world.credit(amount)
        local before = balance(bucket)
        if not fits(before,amount) then return "unknown" end
        local after = call("VISE::_ADD_CASH", "u32,i64->i64", bucket, amount)
        if after == before + amount and balance(bucket) == after then
            return if bucket == BANK then "bank" else "wallet"
        end
        return "unknown"
    end

    local function prepare(amount)
        if not native.resolve("VISE::_ADD_CASH") then return "money" end
        bucket = BANK
        local funds = balance(bucket)
        if funds == -1 then
            bucket = WALLET
            funds = balance(bucket)
        end
        if not fits(funds,amount) then return "money" end
        return nil
    end

    return {prepare=prepare, release=function() bucket=nil end}
end
