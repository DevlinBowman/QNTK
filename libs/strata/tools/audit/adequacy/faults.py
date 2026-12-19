"""Specify one executable change per fault and the existing examples expected to notice it."""

from typing import NamedTuple


class Fault(NamedTuple):
    module: str
    original: str
    replacement: str
    examples: tuple
    witness: str
    contract: str = ""


schedule = "time.scheduling.schedule"
payment = "payment.consent.resolution"
movement = "membership.operations"

FAULTS = {
    "open-population": Fault("targets.pool", "valid=a.contains(self.items(selector,ctx),item)",
        "valid=true", (), "probe", "target_admission"),
    "lost-exclusion": Fault("targets.pool", "a.distinct_options(a.list(ctx.exclude),items)",
        "a.unique(items)", (), "viable starts", "target_exclusion"),
    "lost-completion": Fault("targets.pool", "valid=a.and_then(valid,options(plan,child,context,path,narrow,true))",
        "valid=true", (), "complete prefixes", "target_joint"),
    "lost-callback-error": Fault("lua.checkpoints", "if failed then error(failure,3) end",
        "if failure then error(failure,3) end", (), "callback error retained", "checkpoint_callbacks"),
    "stopped-as-lapsed": Fault("timing.reactions.capture", "claim(receipt,a.opening(),true)",
        "claim(receipt,a.opening(),false)", (), "stopped siblings", "drain_cutoff"),
    "premature-settlement": Fault("obligation.evidence", 'or "settling"',
        'or "settled"', (), "payment stage", "settling_debit"),
    "bind-disabled-method": Fault("payment.consent.periods", "if item.available==nil then return true end",
        "if not item.available then return true end", (), "command preview Free", "allowance_consent"),
    "duplicate-grant": Fault("modifiers", "a.negate(a.contains(current,value))", "true",
        (), "direct result", "modifier_lists"),
    "terrain-ignored": Fault("space.occupancy", "if blocked then empty=", "if false then empty=",
        (), "obstructed", "terrain"),
    "wrong-axis": Fault("takeback", "match and a.both(match,test)", "match and a.either(match,test)",
        (), "partial reversal", "compound_inverse"),
    "leaked-grant": Fault("prevention", "a.eq(scope,work)", "true",
        (), "unscoped reduction", "scoped_prevention"),
    "lost-source": Fault("timing.execution.resolution", "reject(spec.source,status.source)",
        "reject(spec.source,status.invalid)", (), "resolution gate", "declaration_gates"),
    "reaction-owner": Fault("timing.reactions.dispatch", 'a.nth(a.var("owners"),index)',
        'a.nth(a.var("owners"),1)', ("dispatch",), "captured controller", "grouped"),
    "reaction-order": Fault("timing.reactions.dispatch", 'a.append(a.var("members"),selected)',
        'a.append(a.var("members"),a.nth(pool,1))', ("dispatch",), "chosen order", "grouped"),
    "maintained-active": Fault("timing", 'spec.active,contributors,a.empty()',
        'true,contributors,a.empty()', ("ability_timing",), "active sources", "grouped"),
    "modifier-claims": Fault("modifiers", 'return value,contributors,claims',
        'return value,contributors,contributors', ("distinct_modifiers",), "claims", "grouped"),
    "signed-offset": Fault("space.coordinates", 'axis("y",dy)', 'axis("y",dx)',
        ("grants",), "signed offset", "exchange"),
    "radius-edge": Fault("space.coordinates", 'a.negate(a.lt(radius,grid.distance(origin,a.var(key))))',
        'a.lt(grid.distance(origin,a.var(key)),radius)', ("grants",), "inclusive radius", "exchange"),
    "factory-vocabulary": Fault("content", 'unpublished=missing',
        'unpublished={missing[1]}', ("verification",), "missing public names", "authoring"),
    "attachment-charge": Fault("membership.attachment.container",
        'decision.include(checks,zone.add:build().requirements,"container",link.key,to,c.member)',
        'checks[#checks+1]={"container",zone.add:build().allowed(to,c.member),parameter=link.key}',
        ("container_permission",), 'missing key charge'),
    "consent-option": Fault(payment,
        'a.eq(a.var("consent.option"),plan.choice)', 'true', ("payment_consent",), 'consent switched methods'),
    "eligibility-owner": Fault("definition",
        'call.programOwner=definition.declaration', 'call.programOwner=nil', ("action_authority",), 'not pcall(engine.open,arg[1],preview)'),
    "signal-name": Fault(schedule,
        'signal=s.clock.name', 'signal=s.clock.signal', ("schedule",), 'signal=="Move"'),
    "queue-order": Fault(schedule,
        'a.history_by(s.enqueued,"subject",id,a.get(id,s.count))',
        'a.history_by(s.enqueued,"subject",id,1)', ("handbook_loop",), 'origin()==first'),
    "capacity": Fault(movement, 'a.lt(count,zone.capacity)', 'a.negate(a.lt(zone.capacity,count))',
        ("ordered_zones",), 'result.reason=="Load.check."'),
    "transfer-owner": Fault(movement,
        'a.emit(source.left,from,member)', 'a.emit(source.left,to,member)',
        ("ordered_zones", "distribution", "membership"), "departure owner", "membership"),
    "shuffle": Fault("membership.zone", 'a.shuffle(items)', 'items',
        ("ordered_zones", "sampled_distribution"), "shuffle diversity", "shuffle"),
    "cancel-origin": Fault(schedule,
        'a.emit(s.cancelled,a.id(subject),a.var("previous"))',
        'a.emit(s.cancelled,a.id(subject),a.opening())', ("schedule", "handbook_loop"),
        "cancel origin", "scheduling"),
    "consent-source": Fault(payment, 'a.eq(a.id(plan.source),a.var("sourceId"))', 'true',
        ("payment_consent", "resolution_payment", "quantities", "allowances"),
        "Replace consent", "consent"),
    "consent-payer": Fault(payment, 'a.eq(a.id(plan.payer),a.var("payerId"))', 'true',
        ("payment_consent", "resolution_payment", "quantities", "allowances"),
        "Reassign consent", "consent"),
    # Additional challenges chosen after the first contract runs.
    "pass-author": Fault("priority.cycle", "a.emit(p.fact,actor,nextSeat,",
        "a.emit(p.fact,nextSeat,nextSeat,", (), "pass author", "priority"),
    "fixed-quorum": Fault("priority.cycle", "a.eq(count,a.count(roster))", "a.eq(count,2)",
        (), "premature resolution", "priority"),
    "inverted-index": Fault("pending", 'if r.order=="newest" then', 'if r.order=="oldest" then',
        (), "indexed position", "priority"),
    "arrival-item": Fault(movement, "a.emit(destination.entered,to,member)",
        "a.emit(destination.entered,to,to)", (), "arrival item", "membership"),
    "departure-item": Fault(movement, "a.emit(source.left,from,member)",
        "a.emit(source.left,from,from)", (), "departure item", "membership"),
    "final-use": Fault(schedule, 'a.let("timer.final",a.eq(left,1))',
        'a.let("timer.final",a.eq(left,0))', (), "final use", "scheduling"),
}

deals = ("distribution", "sampled_distribution")
payments = ("payment_capacity", "payment", "payment_choices", "obligation_accounts", "quantities")
completion = "a.emit(record.completed,origin,roster,supply,quota)"
FAULTS.update({
    "completion-roster": Fault("collections.distribution", completion,
        "a.emit(record.completed,origin,supply,supply,quota)", deals, "completion roster", "distribution"),
    "completion-quota": Fault("collections.distribution", completion,
        "a.emit(record.completed,origin,roster,supply,a.count(roster))", deals, "quota", "distribution"),
    "assignment-index": Fault("collections.distribution", "spec.canAssign(recipient,item,index)",
        "spec.canAssign(recipient,item,1)", deals, "assignment preview", "distribution"),
    "field-holder": Fault("payment.costs.account", "spec.account or subject or assert(spec.subject",
        "spec.account or assert(spec.subject", payments, "field capacity", "accounts"),
    "explicit-account": Fault("payment.costs.account", "spec.account or subject or assert(spec.subject",
        "subject or assert(spec.subject", payments, "computed capacity", "accounts"),
    "split-storage": Fault("payment.costs.account", 'kind=="Query" and source.balanceField',
        "false", (), "Named shared reserve", "shared_storage"),
    # Challenge the private prompt independently of the admission query.
    "forget-preselection": Fault("payment.selection.reservations", "fixed(self.slots,true)", "a.empty()",
        (), "viable choices", "checkout"),
    "forget-earlier-picks": Fault("payment.selection.reservations", "a.append(reserved,pick)",
        "a.append(a.empty(),pick)", (), "viable choices", "checkout"),
    "spending-obligation": Fault("state.allocation", 'name..".source"),obligation)',
        'name..".source"),a.opening())', ("obligation_accounts", "payment_reversal"),
        "spending obligation", "obligations"),
})

results = ("match_results", "conditions", "loop_outcomes")
waves = ("conditions", "settlement_batch", "observation")
FAULTS.update({
    "winning-check": Fault("match.result", "r.decided,outcome,index,players",
        "r.decided,outcome,1,players", results, "winning checkpoint", "termination"),
    "result-event": Fault("match.result", "a.emit(r.event,outcome)",
        "a.emit(r.event,index)", results, "public outcome", "termination"),
    "terminal-disposition": Fault("settlement.waves", "a.terminate_pending()", "a.cancel()",
        results, "terminal disposition", "termination"),
    "decision-preview": Fault("match.result", 'return checks[1].name',
        'return checks[#checks].name', results, "default preview", "termination"),
    "observation-time": Fault("state.condition", "a.emit(signal,item,before,after,since)",
        "a.emit(signal,item,before,after,a.opening())", waves, "observation boundary", "waves"),
    "settlement-boundary": Fault("settlement.loop", 'a.var("settlement.last"),a.var("settlement.boundary")',
        'a.var("settlement.last"),a.opening()', waves, "wave boundary", "waves"),
    "wave-predecessor": Fault("settlement.consequence", 'index,pool,a.var("settlement.last")',
        'index,pool,a.opening()', (), "treatment predecessor", "waves"),
})

spatial = ("pattern", "pattern_catalog", "spatial_membership")
rounds = ("priority", "priority_visits", "handbook_loop")
FAULTS.update({
    "inline-active": Fault("space.patterns.projection", 'guarded("pattern.origin",spec.active,result)',
        'result', (), "Local inline", "pattern_forms"),
    "inline-grid": Fault("space.patterns.projection", "a.and_then(valid,inside)", "valid",
        (), "Clipped inline", "pattern_forms"),
    "stale-capture": Fault("selection.retarget", 'capture.name,capture.value)',
        'capture.name,read(capture.name))', (), "capture renewal", "retarget_captures"),
    "set-order": Fault("selection.work", 'spec.order or "newest")', 'spec.order or "oldest")',
        (), "job offer", "work_sets"),
    "side-rotation": Fault("space.patterns.projection", "a.add(a.mul(u,forward),a.mul(v,right))",
        "a.add(a.mul(u,forward),right)", spatial, "footprint order", "space"),
    "identity-order": Fault("space.patterns.projection", 'spec.order=="identity" and a.merge_ids or a.union',
        'a.union', spatial, "identity order", "space"),
    "cell-clipping": Fault("space.patterns.projection", 'a.when(inside,apply(x,y))', 'a.when(true,apply(x,y))',
        spatial, "footprint order", "space"),
    "coordinate-overflow": Fault("space.patterns.projection", "a.when(valid,{a.when(inside,apply(x,y))})",
        "a.when(inside,apply(x,y))", (), "extreme clipping", "space"),
    "traversal-budget": Fault("space.traversal", "a.times(budget,", "a.times(a.add(budget,1),",
        ("spatial_membership",), "reachable cells", "space"),
    "pass-roster": Fault("priority.cycle", 'a.eq(prior("roster"),roster)', 'true',
        rounds, "fresh quorum", "roster"),
    "pass-top": Fault("priority.cycle", 'a.emit(p.fact,actor,nextSeat,roster,count,a.var("top"),',
        'a.emit(p.fact,actor,nextSeat,roster,count,a.opening(),', rounds, "passed work", "roster"),
    "pass-reaction": Fault("priority.cycle", "a.when(a.eq(roster,p.roster),onComplete)",
        "a.when(true,onComplete)", rounds, "reopened decision", "roster"),
})

grants = ("container_permission", "passage", "relationships")
FAULTS.update({
    "grant-provider": Fault("rulebook.permission", 'row.provider=session:at(selection,item,"source")',
        'row.provider=session:at(selection,item,"holder")', grants, "grant provider", "grants"),
    "grant-limit": Fault("rulebook.permission", "a.lt(a.count(used),uses)",
        "a.eq(a.count(used),0)", grants, "multi-use admission", "grants"),
    "grant-order": Fault("rulebook.permission", 'return a.when(a.eq(a.var("choice"),a.opening()),steps)',
        'return a.when(true,steps)', grants, "grant priority", "grants"),
    "release-cutoff": Fault("membership.attachment.lifetime", 'dated and a.arg("at") or a.anchor()',
        'a.anchor()', ("relationships", "attachment"), "new binding", "grants"),
})

listeners = ("grants", "lifetimes", "watch_snapshot")
FAULTS.update({
    "listener-origin": Fault("watch", 'a.let("captured",field("source"))',
        'a.let("captured",field("holder"))', listeners, "listener sponsor", "reactions"),
    "listener-age": Fault("watch", 'a.earlier(field("boundAt"),a.anchor())',
        'true', listeners, "listener order", "reactions"),
    "listener-strength": Fault("watch", 'a.let("strength",field("strength"))',
        'a.let("strength",field("uses"))', listeners, "listener strength", "reactions"),
})

# Independent challenges tried after the scenario checks were green.
FAULTS.update({
    "reported-class": Fault("settlement.waves", 'treatment=spec.treatments[treatment.index]',
        'treatment=spec.treatments[1]', (), "inspected class", "waves"),
    "pass-revision": Fault("priority.cycle", 'a.var("top"),a.var("frame"),a.var("revision"),a.var("passBoundary")',
        'a.var("top"),a.var("frame"),a.opening(),a.var("passBoundary")', (), "queue revision", "roster"),
    "grant-history": Fault("rulebook.permission", 'row[key]=session:at(selection,item,key)',
        'row[key]=key=="uses" and 0 or session:at(selection,item,key)', (), "historical uses", "grants"),
    "qualification-roster": Fault("match.result", 'a.emit(r.decided,outcome,index,players,qualified)',
        'a.emit(r.decided,outcome,index,players,players)', (), "qualifiers", "termination"),
    "delegated-listener": Fault("watch", 'a.let("holder",field("holder"))',
        'a.let("holder",field("source"))', (), "listener holder", "reactions"),
    "ignored-filter": Fault("space.patterns.projection", 'if spec.where then visit=a.when(spec.where(target),{visit}) end',
        'if false then visit=a.when(spec.where(target),{visit}) end', (), "footprint membership", "space"),
})

FAULTS.update({
    "live-destination": Fault("space.movement", "session:at(event,unit,zone.field.name)",
        "session:at(nil,unit,zone.field.name)", (), "historical swap", "movement"),
    "unanchored": Fault("targets.pool", "self.viewpoint(anchor or ctx.origin,ctx.source)",
        "self.viewpoint(ctx.origin,ctx.source)", (), "anchored viewpoint", "target_plan"),
    "sticky-event": Fault("targets.plan", 'a.retarget_at(work,proc,slot.name,a.opening())',
        'a.retarget_at(work,proc,slot.name,a.pending_at(work,proc,slot.name))',
        (), "pending event slot", "target_copy"),
    "all-holds": Fault("match", "any=a.either(any,tests[key])", "any=a.both(any,tests[key])",
        (), "clock state", "holds"),
    "every-boundary": Fault("match", "record.hasAutomatic and record.checkpoints[d.name]",
        "record.hasAutomatic", (), "clock state", "holds"),
    "stale-visibility": Fault("lua.viewer", "if ctx.references.exposed~=first then",
        "if false then", (), "expanded preview identity", "visibility"),
    "decline-as-zero": Fault("lua.viewer_input", "if candidate.decline then",
        "if candidate.decline or candidate.answer==0 then", (), "independent forecast", "messages"),
    "forecast-eviction": Fault("lua.viewer", "table.remove(ctx.previews,1)",
        "table.remove(ctx.previews)", (), "evicted preview", "messages"),
    "delivery-origin": Fault("history", "function row:work() return a.work_of(position) end",
        "function row:work() return position end", (), "work attribution", "lineage"),
    "roster-viewpoint": Fault("selection.filter", "spec.relativeTo and a.get(origin,spec.relativeTo) or origin",
        "origin", (), "owner viewpoint", "filters"),
    "target-price": Fault("payment.costs.declaration", 'return a.get(assert(context.target,"payment requires a target"),term.targetField)',
        "return a.get(context.payer,term.targetField)", (), "target quote", "quotes"),
    "integer-range": Fault("lua.prose.grammar", "tonumber(word)<=2147483647",
        "tonumber(word)<=2147483648", (), "no executable reading", "language"),
})
