-- Reserve preselected objects first. A private choice is offered only when
-- the other slots can still be filled with distinct remaining subjects.
local a=require("lua.author")
local Symbol=require("lua.symbol")
local products=require("lua.standard.payment.selection.products")
local M={}
local reserved=a.var("payment.reserved")

-- A field or single-account symbolic query identifies the same balance
-- across spending methods. More complex expressions can name a pool.
function M.claim(spec,term)
    local balance=spec.balance
    local field=type(balance)=="table" and balance.op=="get"
    local pool=field and "field."..Symbol.name(balance.name,"Field") or "method."..Symbol.name(term.operation,"Operation")
    local account=field and balance.inputs[1] or term.supplier
    if type(balance)=="table" and balance.op=="call" and Symbol.is(balance.name,"Query")
        and #balance.inputs==1 and type(balance.name.params)=="string" and balance.name.params:match(":ref%s*$") then
        pool="query."..balance.name.name
        account=balance.inputs[1]
    end
    if spec.pool~=nil then
        assert(type(spec.pool)=="string" and #spec.pool>0,"invalid resource pool")
        pool="named."..spec.pool
    end
    return {pool=pool,account=spec.account or account,amount=term.amount,limit=balance}
end

local function reserve(self,claim)
    local group=self.byPool[claim.pool]
    if not group then
        group={}
        self.byPool[claim.pool]=group
        self.groups[#self.groups+1]=group
    end
    group[#group+1]=claim
end

function M.new()
    return setmetatable({slots={},keys={},groups={},byPool={},inputs={},bindings={}},{__index=M})
end

function M:add(index,term,checks)
    if term.claim then reserve(self,term.claim) end
    if term.kind=="selection" then
        local key="payment."..index
        self.slots[#self.slots+1]={key=key,term=term,prompt=Symbol.name(term.operation,"Operation")..".select"}
    end
    local check=term.check
    if self.keys[check[1]] then
        check={"payment."..index..".available",check[2],parameter=check.parameter,reason=check.reason}
    end
    if term.product then products.register(self,term,check) end
    self.keys[check[1]]=true
    checks[#checks+1]=check
end

-- Before admission, check all preselected objects and the still-open demands
-- together. At commitment, read only the frozen counts and reserved objects.
local function demand(slots,start,frozen,open)
    local pools={}
    for i=start,#slots do
        local slot=slots[i]
        local term=slot.term
        local n=frozen and a.var(slot.key..".amount") or term.amount
        if frozen then n=a.sub(n,a.count(a.var(slot.key..".selected")))
        elseif term~=open and (term.selected or term.product) then n=a.max(0,a.sub(n,1)) end
        local pool={items=term.candidates,count=n}
        if term==open then table.insert(pools,1,pool) else pools[#pools+1]=pool end
    end
    return pools
end

local function fixed(slots,frozen,open)
    local taken,n=a.empty(),0
    for _,slot in ipairs(slots) do
        local term=slot.term
        if term~=open and (term.selected or term.product) then
            if not frozen then n=a.add(n,a.min(1,term.amount)) end
            local items=frozen and a.var(slot.key..".selected")
                or products.first(term,term.amount)
            taken=a.union(taken,items)
        end
    end
    return taken,n
end

-- Every earlier product is bound by the last prompt. Ask the native
-- reservation solver once for all feasible completions of that prompt.
local function finalPool(plan)
    local input=plan.inputs[#plan.inputs]
    if not input then return end
    for _,slot in ipairs(plan.slots) do
        local term=slot.term
        if term.product==input then
            local taken,n=fixed(plan.slots,false,term)
            local binding=plan.bindings[input.name]
            binding.available=a.eq(n,a.count(taken))
            if term.base then binding.available=a.both(binding.available,a.negate(a.lt(term.base,0))) end
            binding.pool=a.selection_options(taken,demand(plan.slots,1,false,term))
            return
        end
    end
end

local function distinct(slots,checks)
    if #slots<2 then return end
    local taken,n=fixed(slots,false)
    checks[#checks+1]={"payment.fixed",a.eq(n,a.count(taken)),afterInputs=true,reason="payment subject already reserved"}
    checks[#checks+1]={"payment.distinct",a.selection_options(taken,demand(slots,1,false),true),
        afterInputs=true,reason="insufficient distinct payment subjects"}
end

local function choose(slots,index,payer)
    local slot=slots[index]
    local key=slot.key..".selected"
    local remaining=a.sub(a.var(slot.key..".amount"),a.count(a.var(key)))
    local pool,pick=a.var("payment.pool"),a.var("payment.pick")
    return a.times(remaining,{
        a.let("payment.pool",a.selection_options(reserved,demand(slots,index,true))),
        a.let("payment.pick",a.nth(pool,1)),
        a.when(a.lt(1,a.count(pool)),{
            a.exclusive({a.assign("payment.pick",a.choose(slot.prompt,payer,pool))}),
        }),
        a.assign(key,a.append(a.var(key),pick)),
        a.assign("payment.reserved",a.append(reserved,pick)),
    })
end

function M:prepare(payer,checks,steps)
    for index,group in ipairs(self.groups) do
        if #group>1 then
            checks[#checks+1]={"payment.capacity."..index,a.within_limits(group),reason="insufficient combined balance"}
        end
    end
    if #self.slots==0 then return end
    finalPool(self)
    distinct(self.slots,checks)
    steps[#steps+1]=a.let("payment.reserved",(fixed(self.slots,true)))
    for index in ipairs(self.slots) do steps[#steps+1]=choose(self.slots,index,payer) end
end
return M
