-- Bind by declaration identity inside one program. Names are assigned to native
-- arguments only after the owner, order and expected type have been checked.
local a=require("lua.author")
local fields=require("lua.standard.symbols.fields")
local applications=require("lua.standard.symbols.applications")
local source=require("lua.symbol.application")
local diagnostic=require("lua.authoring.diagnostic")
local Scope={arguments=fields.arguments,application=applications.apply}

function Scope:bind(binding,reader)
    assert(self.graph.api.bound(binding),"expected a local binding")
    local name=binding.name
    assert(not self.locals[name],self.owner.id.." duplicate binding "..name)
    assert(not reader or type(reader)=="function","invalid binding reader")
    self.readers[name]=reader
    self.locals[name]=binding
    self.graph:use(self.owner,"bindings."..name,binding.result)
    self.node.bindings[name]={type=binding.result.id,reads={}}
    return binding
end

function Scope:check(binding,expected,site)
    local path=self.owner.id.."."..site
    assert(self.graph.api.bound(binding),path.." requires a binding")
    assert(self.locals[binding.name]==binding,path.." unbound or foreign binding "..binding.name)
    local actual=binding.result
    while expected and actual and actual~=expected do actual=actual.extends end
    if not actual then
        error(path.." expected "..expected.id.." but "..binding.name.." supplies "..binding.result.id)
    end
end

function Scope:expect(binding,expected,site)
    self:check(binding,expected,site)
    local reads=self.node.bindings[binding.name].reads
    reads[#reads+1]=site
    return binding.name
end

function Scope:read(binding,site,expected)
    local name=self:expect(binding,expected,site)
    local reader=self.readers[name]
    if reader then return reader(a.arg(name)) end
    return a.arg(name)
end

-- Preserve intermediate outputs before an optional parent assembly.
function Scope:outputs(site,value)
    local binding=applications.binding(self.graph,self.owner,site)
    assert(binding and binding.fields and binding.application==site,"expected checked application "..site)
    local app=source.at(self.node,site)
    return diagnostic.run("build",app,fields.capture,self,binding,value,"output")
end

local function lower(self,value,site,binding)
    if binding and binding.fields then
        value=fields.capture(self,binding,value,"result")
    end
    local result=self.graph:lower(self.owner,value,site,self)
    fields.check(self,site)
    return result
end

function Scope:lower(value,site)
    local binding=applications.binding(self.graph,self.owner,site)
    local app=binding and source.at(self.node,binding.application)
    return diagnostic.run("lower",app,lower,self,value,site,binding)
end

require("lua.authoring.arguments").exports("scope:",Scope,true)
return function(graph,owner,node)
    assert(not node.bindings,"duplicate binding scope "..owner.id)
    node.bindings={}
    return setmetatable({graph=graph,owner=owner,node=node,locals={},readers={}},{__index=Scope})
end
