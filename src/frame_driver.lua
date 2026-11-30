-- GENESIS: trusted run-scoped frame gate. No game hooks are installed here.
-- Call frame only from the observed native update boundary, never a scoring hook.
return function(workspace, active_game, get_context, settled)
    assert(type(workspace)=='table' and type(workspace.tick)=='function' and type(workspace.debug_step)=='function' and type(workspace.close)=='function','workspace required')
    assert(type(active_game)=='function' and type(get_context)=='function' and type(settled)=='function','trusted lifecycle providers required')
    local bound=assert(active_game(),'active run required')
    local last,step,closed,busy,fault=0,nil,false,false,nil
    local api={}
    local function close(reason)
        closed=true;step=nil;fault=reason
        local ok,result=pcall(workspace.close)
        if not ok or result~=true then fault='workspace close failed; reconcile before opening another session' end
        return ok and result==true,fault
    end
    function api.close()
        if busy then return false,'frame driver busy' end
        if closed then return fault==nil,fault end
        return close(nil)
    end
    function api.request_step(id)
        if busy or closed then return false,'frame driver unavailable' end
        if type(id)~='string' or #id>48 or not id:match('^[A-Za-z_][A-Za-z_0-9]*$') then return false,'invalid program id' end
        if step then return false,'debug step already pending' end
        step=id;return true
    end
    function api.clear_step()
        if busy or closed then return false,'frame driver unavailable' end
        step=nil;return true
    end
    function api.status()return {closed=closed,busy=busy,last_frame=last,pending_step=step,fault=fault}end
    local function advance()
        if active_game()~=bound then close('run changed; pending work discarded');return 0,nil,fault end
        local c=get_context()
        if type(c)~='table' or c.GAME~=bound then close('run context changed; pending work discarded');return 0,nil,fault end
        if c.OVERLAY_MENU or c.action or c.F_NO_SAVING or (c.CONTROLLER and c.CONTROLLER.locked) then return 0,nil,'native game busy' end
        if settled(c,bound)~=true then return 0,nil,'native frame not settled' end
        if active_game()~=bound or c.GAME~=bound then close('run changed during frame gate');return 0,nil,fault end
        if step then local target=step;step=nil;return workspace.debug_step(target) end
        return workspace.tick()
    end
    function api.frame(id)
        if busy or closed then return 0,nil,fault or 'frame driver unavailable' end
        if type(id)~='number' or id~=id or id%1~=0 or id<=last or id>1e12 then return 0,nil,'invalid or duplicate frame receipt' end
        -- Consume the receipt even when the game is busy. A second call must not run.
        last=id;busy=true
        local ok,n,key,reason=pcall(advance);busy=false
        if not ok then close('frame gate exception; review before restarting');return 0,nil,fault end
        return n,key,reason
    end
    return api
end
