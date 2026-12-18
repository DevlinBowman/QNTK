-- Reserve one pixel around the pose for a silhouette without reading
-- another atlas cell. Recolor only the blue body inks, preserving crowns.
return require("forma.standard.pixels.motion").shader .. [[
extern vec4 deform;
extern bool mobile;
extern bool danger;
extern bool projection;
extern vec3 outlineInk;
extern int outlineRadius;
const vec2 grid = vec2(4.0,2.0);

// Sample one exact atlas texel for each destination pixel, including
// outline neighbors. Offset the destination before rounding the source.
vec4 posePixel(Image sheet, vec2 cell, vec2 uv, vec2 offset) {
    // Invert anchored stretch before selecting a single source texel.
    // Every outline probe still advances in destination-grid units.
    vec2 p;
    if (pixelMotion.x>0.0 && (deform.x!=1.0 || deform.y!=1.0)) {
        vec2 span = pixelMotion.xy;
        vec2 q = floor(uv*span)+offset+0.5-0.5*span;
        vec2 sourcePoint = vec2(dot(q,pixelMotion.zw),dot(q,vec2(-pixelMotion.w,pixelMotion.z)));
        p = floor((sourcePoint-deform.zw)/deform.xy+deform.zw+8.0);
    } else {
        p = sourcePixel(uv,vec2(18.0),offset)-1.0;
    }
    if (min(p.x,p.y)<0.0 || max(p.x,p.y)>=16.0) return vec4(0.0);
    return Texel(sheet,(cell+(p+0.5)/16.0)/grid);
}

vec3 dangerInk(vec3 ink) {
    if (ink.b<=ink.r || ink.b<=ink.g) return ink;
    if (ink.b>0.85) return vec3(1.0,0.85,0.73);
    if (ink.b>0.75) return vec3(1.0,0.47,0.36);
    if (ink.b>0.65) return vec3(1.0,0.36,0.30);
    if (ink.b>0.45) return vec3(0.75,0.10,0.19);
    return vec3(0.40,0.04,0.13);
}

// One artwork pixel spans more samples on finer grids. Test the full
// neighborhood of the transformed silhouette so thin details stay outlined.
bool boundary(Image sheet, vec2 cell, vec2 uv) {
    if (pixelMotion.x==0.0) {
        vec2 dx = vec2(1,0);
        vec2 dy = vec2(0,1);
        return posePixel(sheet,cell,uv,dx).a>0.0 || posePixel(sheet,cell,uv,-dx).a>0.0 ||
               posePixel(sheet,cell,uv,dy).a>0.0 || posePixel(sheet,cell,uv,-dy).a>0.0;
    }
    for (int y=-outlineRadius; y<=outlineRadius; ++y) {
        for (int x=-outlineRadius; x<=outlineRadius; ++x) {
            if (posePixel(sheet,cell,uv,vec2(x,y)).a>0.0) return true;
        }
    }
    return false;
}

vec4 effect(vec4 color, Image sheet, vec2 uv, vec2 screen) {
    vec2 cell = floor(uv*grid);
    vec2 localUV = fract(uv*grid);
    vec4 ink = posePixel(sheet,cell,localUV,vec2(0.0));
    if (ink.a>0.0) {
        if (projection) return vec4(outlineInk,0.60)*color;
        if (danger) ink.rgb = dangerInk(ink.rgb);
        return ink*color;
    }
    if ((mobile || projection) && boundary(sheet,cell,localUV)) {
        if (projection) return vec4(0.02,0.20,0.17,0.85);
        return vec4(outlineInk,1.0)*color;
    }
    return vec4(0.0);
}
]]
