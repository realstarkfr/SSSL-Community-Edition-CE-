-- Trusted adapter factory, designed for SSS RC8 internal transfer service.
-- Inject live dependencies from main.lua. No global hook, direct ledger write,
-- card construction, or bypass of native transfer gates.
local partitions={TAROT='Tarot',PLANET='Planet',SPECTRAL='Spectral',BROADCAST='Broadcast',MODDED='Modded',JOKER='Joker'}
local valid={};for _,p in pairs(partitions) do valid[p]=true end
return function(transfer,active_game,get_context)
    assert(type(transfer)=='table' and type(transfer.status)=='function' and type(transfer.bulk)=='function' and type(transfer.request_save)=='function','RC8 transfer service required')
    assert(type(active_game)=='function' and type(get_context)=='function','run and context providers required')
    local bound=assert(active_game(),'active run required')
    local function context()
        if active_game()~=bound then return nil,'stale run' end
        local c=get_context();if type(c)~='table' or c.GAME~=bound then return nil,'stale context' end
        return c
    end
    local function state()
        local c,why=context();if not c then return nil,why end
        local s=transfer.status(bound,false,false)
        if type(s)~='table' then return nil,'invalid server status' end
        if s.locked or s.integrity_locked then return nil,'server journal/integrity locked',true end
        if not s.ready then return nil,s.reason or 'server not ready' end
        return s,nil,false,c
    end
    local function free(a)
        if type(a)~='table' or type(a.cards)~='table' or type(a.config)~='table' or type(a.config.card_limit)~='number' then return nil,'inventory unavailable' end
        return math.max(0,a.config.card_limit-#a.cards)
    end
    local host={}
    function host.read(path)
        local s,why,_,c=state();if not s then return nil,why end
        if path=='MONEY' then return bound.dollars
        elseif path=='INVENTORY.FREE' then return free(c.consumeables)
        elseif path=='INVENTORY.JOKER_FREE' then return free(c.jokers)
        elseif path=='STORAGE.TOTAL' then return s.used end
        local p=partitions[path:match('^STORAGE%.([A-Z]+)$') or ''];local part=p and s.partitions and s.partitions[p]
        if part then return part.used end;return nil,'unknown query'
    end
    function host.transfer(direction,partition)
        if (direction~='upload' and direction~='download') or not valid[partition] then return 'blocked','invalid operation' end
        local s,why,locked,c=state();if not s then return locked and 'uncertain' or 'blocked',why end
        if c.OVERLAY_MENU or c.action or c.F_NO_SAVING or c.CONTROLLER and c.CONTROLLER.locked then return 'blocked','game busy / menu open / saving disabled' end
        if s.transfer_blocked then return 'blocked',s.transfer_blocked end
        local n,msg=transfer.bulk(bound,direction,s.revision,partition,nil,1)
        local after,err,uncertain=state()
        if not after then return 'uncertain',err end
        if n==0 and after.revision==s.revision then return 'blocked',msg end
        if n~=1 or after.revision~=s.revision+1 then return 'uncertain','unexpected transfer receipt' end
        local saved,reason=transfer.request_save(bound)
        if not saved then return 'uncertain','one card committed; save request failed: '..tostring(reason) end
        return 'ok',msg
    end
    return host
end
