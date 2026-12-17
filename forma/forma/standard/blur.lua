-- Soften an explicitly supplied backdrop layer through Forma's existing
-- material path. Sampling uses only the layer's own retained texture.
local fragment=[[
extern vec2 strideUV;
vec4 effect(vec4 tint, Image source, vec2 uv, vec2 screen) {
    vec2 x = vec2(strideUV.x, 0.0);
    vec2 y = vec2(0.0, strideUV.y);
    vec4 sum = 4.0 * Texel(source, uv);
    sum += 2.0 * (Texel(source,uv+x) + Texel(source,uv-x));
    sum += 2.0 * (Texel(source,uv+y) + Texel(source,uv-y));
    sum += Texel(source,uv+x+y) + Texel(source,uv+x-y);
    sum += Texel(source,uv-x+y) + Texel(source,uv-x-y);
    return sum * tint / 16.0;
}
]]
return function(F,radius)
    assert(radius>=0 and radius<math.huge,"invalid blur radius")
    local shader=F.assets {name="forma.blur"}:shader("filter",{code=fragment})
    return F.material {shader=shader,uniforms=function(_,surface)
        local step=radius*surface.dpi
        return {strideUV={step/surface.size[1],step/surface.size[2]}}
    end}
end
