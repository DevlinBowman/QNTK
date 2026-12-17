-- Define pending work by its indexed binding receipt. Both targeting
-- phases use the same live controller, receipt filters and source identity.
local S=require("lua.standard.symbols")
local a=require("lua.author")
local D=require("lua.standard.definition")
local M={}
local target,player=a.arg("target"),a.arg("player")
local filters=require("lua.standard.selection.pending_filters")

local function binding(domain,work)
    return a.history_by(domain.binding,"work",work)
end

-- Compare the current controller, including after a handoff. No restriction
-- reads the initial owner captured by the binding.
local relation={any=0,other=1,self=2}
function M.controller(options)
    options=options or {}
    assert(options.enemy==nil or type(options.enemy)=="boolean","invalid controller filter")
    assert(options.enemy==nil or options.controller==nil,"ambiguous controller filter")
    local key=options.controller or (options.enemy and "other" or "any")
    assert(options.controller~=false and relation[key],"invalid controller filter")
    return key
end

local function eligibility(self,domain)
    local valid,receipt=a.var("valid"),a.var("receipt")
    local body={
        a.let("valid",a.has_work(target)),a.let("receipt",a.opening()),
        a.when(a.both(valid,a.eq(a.arg("relation"),relation.other)),{
            a.assign("valid",a.negate(a.eq(player,a.owner_at(target)))),
        }),
        a.when(a.both(valid,a.eq(a.arg("relation"),relation.self)),{
            a.assign("valid",a.eq(player,a.owner_at(target))),
        }),
        a.when(valid,{
            a.assign("receipt",binding(domain,target)),
            a.assign("valid",a.is_event(domain.binding,receipt)),
        }),
    }
    filters.checks(domain,body,valid,receipt)
    body[#body+1]=a.finish(valid)
    return {kind="query",name=self.name,declaration=self,params="target:event "..domain.filters.native,result="bool",body=body}
end

-- Discover eligible sources by examining pending work once. Preserve the
-- original source order. An exact pair uses the indexed binding directly.
local function sources(domain)
    local work,pool,origin=a.var("pending"),a.arg("options"),a.var("origin")
    local valid=domain.query(work,player,a.arg("relation"),filters.arguments(domain))
    local unit=a.recover(origin)
    local items=a.var("sources")
    return {kind="query",name=domain.sources.name,declaration=domain.sources,
        params="options:list "..domain.filters.native,result="list",body={
            a.let("sources",a.empty()),
            a.when(a.lt(0,a.count(pool)),{
                a.each(a.work_items(),"pending",{
                    a.when(valid,{
                        a.let("origin",a.event_arg(domain.binding,binding(domain,work),domain.source)),
                        a.when(a.exists(origin),{a.assign("sources",a.append(items,unit))}),
                    }),
                }),
            }),
            a.finish(a.filter(pool,"candidate",a.contains(items,a.var("candidate")))),
        }}
end

-- A particular occurrence gains authority only after confirmation. Looking
-- through its own receipts avoids scanning the journal or another work item.
local function selected(domain)
    local work,index=a.arg("work"),a.var("ordinal")
    local receipt=a.history_by(domain.receipt,"work",work,index)
    return {kind="query",name=domain.selected.name,declaration=domain.selected,
        params="work:event target:event",result="bool",body={
            a.let("ordinal",1),a.let("found",false),
            a.times(a.count_by(domain.receipt,"work",work),{
                a.when(a.negate(a.var("found")),{
                    a.assign("found",a.eq(a.event_arg(domain.receipt,receipt,"target"),target)),
                }),
                a.assign("ordinal",a.add(index,1)),
            }),
            a.finish(a.var("found")),
        }}
end

local function library(domain)
    local defs={domain.query:build(),selected(domain),D.fact(domain.receipt,"work:event target:event")}
    if domain.params then defs[#defs+1]=D.fact(domain.binding,"work:event "..domain.params) end
    local link=binding(domain,target)
    defs[#defs+1]=D.query(domain.bound,"target:event","event",link)
    local function number(query,field)
        if not field then return end
        defs[#defs+1]=D.guarded_query(query,"target:event","int",a.is_event(domain.binding,link),
            a.event_arg(domain.binding,link,field),0)
    end
    number(domain.keyOf,domain.key)
    number(domain.groupOf,domain.group)
    if domain.source then
        local row=binding(domain,target)
        defs[#defs+1]=D.guarded_query(domain.same,"target:event value:id","bool",a.is_event(domain.binding,row),
            a.eq(a.event_arg(domain.binding,row,domain.source),a.arg("value")),false)
        defs[#defs+1]=sources(domain)
    end
    return {definitions=defs}
end

local function bindingFields(spec)
    local params=spec.params
    if not spec.binding and not params then params="" end
    local fields=D.parameters(params)
    local reserved={work=true}
    for _,key in ipairs(fields) do
        assert(not reserved[key],"reserved or duplicate binding field "..key)
        reserved[key]=true
    end
    return params,fields
end

function M.domain(concept,spec)
    spec=spec or {}
    assert(S.is(concept,"Concept") and concept.identity=="event","expected an occurrence concept")
    local name=concept.name
    local params,fields=bindingFields(spec)
    local domain
    local query=S.executable("Query","Pending"..name,{
        result=concept,build=function(self) return eligibility(self,domain) end,
    })
    local selected=S.define("Query","Selected"..name)
    domain=S.executable("Pending",name,{
        binding=spec.binding or S.define("Fact",name.."Bound"),params=params,
        source=spec.source,group=spec.group,query=query,selected=selected,
        filters=filters.compile(spec,params),
        groupOf=spec.group and (spec.groupOf or S.define("Query",name.."Group")),
        call=function(self,work,values)
            assert(params,"external binding has no declared parameters")
            local args=require("lua.inputs").pack(fields,values or {},"binding field",{work})
            return a.emit(self.binding,unpack(args))
        end,
        bound=S.define("Query",name.."Binding"),key=spec.key,
        keyOf=spec.key and S.define("Query",name.."Key"),
        receipt=S.define("Fact",name.."Target"),
        same=spec.source and S.define("Query",name.."Matches."..spec.source),
        sources=spec.source and S.define("Query",name.."Sources"),
        build=library,
    })
    local api={query=query,selected=selected,contract=domain}
    function api:selector(key,options)
        for field in pairs(options or {}) do
            assert(field=="enemy" or field=="controller","unexpected controller filter "..field)
        end
        local by=M.controller(options)
        return S.define("Selector",key,{pending=domain,work=true,result=concept,query=query,
            enemy=by=="other",controller=by,params=domain.filters.params})
    end
    return api
end

function M.configure(selector,input,target,groups)
    local domain=selector.pending
    assert(not input.source or domain.source,"selector has no source")
    filters.configure(domain,input,target,groups)
end

function M.matches(selector,item,controller,args,source)
    local domain=selector.pending
    local valid=domain.query(item,controller,relation[selector.controller],filters.arguments(domain,args))
    if source then valid=a.both(valid,domain.same(item,a.id(source))) end
    return valid
end

function M.narrow(items,selector,input,player)
    local domain=selector.pending
    return domain.sources(items,player,relation[selector.controller],filters.arguments(domain,input))
end

function M.publish(selector,work,item)
    return a.emit(selector.pending.receipt,work,item)
end

function M.library(selectors)
    local names,domains,parts={},{},{}
    for _,selector in pairs(selectors) do
        local domain=selector.pending
        if domain and domains[domain.id] then
            assert(domains[domain.id]==domain,"conflicting pending domain "..domain.name)
        elseif domain then
            domains[domain.id]=domain
            names[#names+1]=domain.id
        end
    end
    table.sort(names)
    for _,id in ipairs(names) do parts[#parts+1]=domains[id]:build() end
    return D.compose({},unpack(parts))
end

return M
