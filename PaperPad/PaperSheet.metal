#include <metal_stdlib>
using namespace metal;

// Invert the same bend used for the simulation's hanging mesh. A sample
// per point keeps the shape of the two free ends identical in both views.
[[ stitchable ]] float2 paperDrape(float2 position, device const float *bend, int count,
                                   float top, float depth) {
    float x = clamp(position.x, 0.f, float(count - 1));
    int i = min(int(x), count - 2);
    float offset = mix(bend[i], bend[i+1], x-i);
    position.y -= max(0.f, depth + top - position.y) * offset / (depth - offset);
    return position;
}

// The same fold highlight runs on the resting SwiftUI print and the live
// mesh. Its four stops are in material space, so they follow the torn edge.
static half4 curlLight(float2 p, float2 torn, float2 page) {
    float t = (p.y - page.y - 3.) / 68.;
    if (t < 0. || t >= 1.) return half4(0);
    float2 reach = saturate(1. - float2(p.x, page.x-p.x) / max(torn, float2(.001)));
    float amount = max(reach.x, reach.y);
    // Each pair is premultiplied white and total opacity.
    float2 paint = t < .12 ? mix(float2(0,.10), float2(.09), t/.12)
                 : t < .34 ? mix(float2(.09), float2(0,.045), (t-.12)/.22)
                           : float2(0,.045) * ((1.-t)/.66);
    return half4(paint.xxxy * amount);
}

[[ stitchable ]] half4 paperCurlLight(float2 p, float2 torn, float2 page) {
    return curlLight(p, torn, page);
}

struct Frame {
    float4 viewport;    // width, height, page origin in window points
    float4 page;        // width, height, scale, seam y
    uint4 grid;         // simulation columns, rows, render subdivisions x, y
    float4 light;       // shadow map origin, extent in points, eye distance
    float4 stock;       // unprinted paper, alpha
    float4 header;      // fixed strip bounds in pad coordinates
    float2 torn;        // free length at the left and right ends
    float4 contact;     // offset, blur radius, opacity
    float4 ambient;
};

// Catmull-Rom patch and analytic tangents. The physics mesh needn't be as
// dense as the silhouette. Extrapolate at the edges to keep the tangent.
static float4 cubic(float t) {
    return float4(0,1,0,0) + .5*t*(float4(-1,0,1,0) + t*(float4(2,-5,4,-1) + t*float4(-1,3,-3,1)));
}
static float4 derivative(float t) {
    return .5*float4(-1,0,1,0) + t*(float4(2,-5,4,-1) + 1.5*t*float4(-1,3,-3,1));
}
static float3 point(device const float3 *pos, int2 ij, int2 hi) {
    int2 p = clamp(ij, int2(0), hi);
    int w = hi.x+1;
    float3 r = pos[p.y*w+p.x];
    int2 d = p - ij;
    if (any(d != 0)) r += r - pos[(p.y+d.y)*w+p.x+d.x];
    return r;
}

struct Surface {
    float4 clip [[position]];
    float3 p;
    float3 normal;
    float2 uv;
    float seam;
};
constant float2 ray = float2(.32, .44);
static float2 lightUV(float3 p, constant Frame &f) {
    return (p.xy + ray*p.z - f.light.xy) / f.light.z;
}

vertex Surface paperVertex(uint i [[vertex_id]], device const float3 *pos [[buffer(0)]],
                           device const float *edge [[buffer(1)]], constant Frame &f [[buffer(2)]],
                           constant uint &shadow [[buffer(3)]]) {
    int2 hi = int2(f.grid.xy)-1;
    uint width = hi.x*f.grid.z+1;
    uint column = i % width;
    float2 uv = float2(column, i / width) / (float2(hi)*float2(f.grid.zw));
    float top = edge[column];
    // The loose texture includes individual wisps above the nominal edge.
    // Keep those pixels on the colour pass, and cast from the stock itself.
    float y = mix(shadow ? top : f.page.w - 2., f.page.y, uv.y);
    float2 grid = float2(uv.x, (y-f.page.w)/(f.page.y-f.page.w))*float2(hi);
    int2 cell = clamp(int2(floor(grid)), int2(0), hi-1);
    float2 t = grid - float2(cell);
    float4 u = cubic(t.x), v = cubic(t.y), du = derivative(t.x), dv = derivative(t.y);
    float3 p=0, a=0, b=0;
    for (int j=0; j<4; ++j) {
        float3 row=0, slope=0;
        for (int k=0; k<4; ++k) {
            float3 q = point(pos, cell + int2(k-1,j-1), hi);
            row += u[k]*q;
            slope += du[k]*q;
        }
        p += v[j]*row;
        a += v[j]*slope;
        b += dv[j]*row;
    }
    p.z = max(p.z, 0.);
    float3 normal = normalize(cross(a,b));
    float4 clip;
    if (shadow) {
        clip = float4(lightUV(p,f)*float2(2,-2)+float2(-1,1), .999-p.z/900., 1);
    } else {
        float w = clamp(1.-p.z/f.light.w, .55, 1.);
        float2 projected = (p.xy - f.page.xy*.5)/w + f.page.xy*.5;
        float2 screen = f.viewport.zw + projected*f.page.z;
        clip = float4(screen/f.viewport.xy*float2(2,-2)+float2(-1,1), .999-p.z/900., 1)*w;
    }
    return {clip, p, normal, float2(uv.x,y/f.page.y), y-top};
}

// Visibility from an area light. The blocker/receiver gap controls penumbra,
// so the contact shadow stays sharp at the binding and softens under a curl.
constexpr sampler lightSampler(coord::normalized, address::clamp_to_edge, filter::nearest);
static float blockerGap(depth2d<float> depths, float2 uv, float receiverZ) {
    // The depth clear value is empty space. Decoding it as paper at z = -0.9
    // would shadow the entire receiver plane, which sits at z = -2.
    float depth = depths.sample(lightSampler, uv);
    return depth < 1. ? (.999 - depth)*900. - receiverZ : 0.;
}

// Filter the projected contour with the two soft shadows used by the resting
// paper. Comparison sampling keeps the silhouette smooth at sub-texel offsets.
static float contactShadow(float2 p, depth2d<float> depths, constant Frame &f) {
    constexpr sampler visibility(coord::normalized, address::clamp_to_edge,
                                 filter::linear, compare_func::greater);
    float2 sum = 0.;
    float angle = 6.283185 * fract(dot(floor(p*3.),float2(.75488,.56984)));
    float2 direction = float2(cos(angle),sin(angle));
    for (int i = 0; i < 16; ++i) {
        float2 delta = direction * sqrt(-2.*log((float(i)+.5)/16.));
        float2 a = p - f.contact.xy + delta*f.contact.z;
        float2 b = p - f.ambient.xy + delta*f.ambient.z;
        sum.x += depths.sample_compare(visibility, (a-f.light.xy)/f.light.z, 1.);
        sum.y += depths.sample_compare(visibility, (b-f.light.xy)/f.light.z, 1.);
        direction = float2(-.73737*direction.x-.67549*direction.y,.67549*direction.x-.73737*direction.y);
    }
    sum *= float2(f.contact.w, f.ambient.w)/16.;
    return sum.x + (1.-sum.x)*sum.y;
}

static float shade(float3 p, float bias, depth2d<float> depths, constant Frame &f) {
    float2 uv = lightUV(p,f);
    float z = blockerGap(depths, uv, p.z);
    // Search beyond the center sample. Otherwise a raised edge would
    // still cast a razor-sharp outline just outside its projection.
    for (int k=0; k<8; ++k) {
        float angle = k*.78539816;
        float2 probe = uv + float2(cos(angle),sin(angle))*(12./f.light.z);
        z = max(z, blockerGap(depths, probe, p.z));
    }
    // Near contact, use the actual edge instead of a directional projection.
    // Transition to the area light by height, independent of gesture state.
    bool receiver = p.z < 0.;
    if (receiver && z == 0.) return 0.;
    float lift = smoothstep(2., 14., z);
    if (receiver && lift == 0.) return contactShadow(p.xy, depths, f);
    float radius = clamp(1.5 + max(z, 0.)*.18, 1.5, 15.);
    float total=0.;
    float rotation = 6.283185 * fract(dot(floor(p.xy*2.),float2(.75488,.56984)));
    float2 offset = float2(cos(rotation),sin(rotation));
    for (int i=0; i<16; ++i) {
        float2 q = uv + offset * (sqrt((i+.5)/16.)*radius/f.light.z);
        float gap = blockerGap(depths, q, p.z);
        total += smoothstep(bias,bias+3.,gap) * (1.-.52*smoothstep(10.,190.,gap));
        offset = float2(-.73737*offset.x-.67549*offset.y,.67549*offset.x-.73737*offset.y);
    }
    if (!receiver) return total/16.;
    bool onPad = all(p.xy>=0.) && all(p.xy<=f.page.xy);
    float cast = total/16. * (onPad ? .31 : .145);
    return lift >= 1. ? cast : mix(contactShadow(p.xy, depths, f), cast, lift);
}

// The Metal overlay lives above the fixed hardware. Composite its original
// premultiplied stock and shadows only where the live leaf would obscure it.
static float4 boundEdge(float2 p, texture2d<float> header, constant Frame &f) {
    float2 uv = (p-f.header.xy)/f.header.zw;
    if (any(uv<0.) || any(uv>1.)) return 0.;
    constexpr sampler fixedSampler(coord::normalized, filter::linear);
    return header.sample(fixedSampler, uv, level(0));
}

struct Receiver { float4 clip [[position]]; float2 world; };
vertex Receiver receiverVertex(uint i [[vertex_id]], constant Frame &f [[buffer(2)]]) {
    float2 uv = float2(i&1,i>>1);
    float2 p = f.light.xy + uv*f.light.z;
    float2 xy = (f.viewport.zw+p*f.page.z)/f.viewport.xy;
    return {float4(xy*float2(2,-2)+float2(-1,1),1,1), p};
}
fragment half4 receiverFragment(Receiver s [[stage_in]], depth2d<float> depths [[texture(1)]],
                                texture2d<float> header [[texture(2)]], constant Frame &f [[buffer(0)]]) {
    float a = shade(float3(s.world,-2.),0.,depths,f);
    return half4(0,0,0,half(a * (1.-boundEdge(s.world,header,f).a)));
}

fragment half4 paperFragment(Surface s [[stage_in]], bool front [[front_facing]],
                             texture2d<float> ink [[texture(0)]], depth2d<float> depths [[texture(1)]],
                             texture2d<float> header [[texture(2)]], constant Frame &f [[buffer(0)]]) {
    constexpr sampler printSampler(coord::normalized, address::clamp_to_edge, filter::linear,
                                   mip_filter::linear, max_anisotropy(4));
    float4 texel = ink.sample(printSampler,s.uv);
    if (texel.a < .32) discard_fragment();
    texel.rgb /= texel.a;
    float3 n = normalize(front ? s.normal : -s.normal);
    float3 l = normalize(float3(-ray,1));
    float diffuse = dot(l,n);
    float occlusion = shade(s.p, 3.+5.*(1.-abs(diffuse)), depths, f);
    float light = (.565+.495*max(0.,diffuse)) * (1.-.31*occlusion);
    float3 stock = f.stock.rgb;
    float4 curl = float4(curlLight(s.uv*f.page.xy, f.torn, f.page.xw));
    float3 albedo = front ? curl.rgb + texel.rgb*(1.-curl.a) : mix(stock,texel.rgb,.095);
    // Micrograin travels with the sheet. Torn fibers and the grazing edge
    // catch light even when the reverse side is in shade.
    float2 cell = floor(s.uv*f.page.xy*float2(1.7,3.7));
    float grain = fract(52.982*fract(dot(cell,float2(.06711056,.00583715))))-.5;
    float rim = powr(saturate(1.-abs(n.z)),3.);
    float fray = 1.-smoothstep(.18,1.2+grain,s.seam);
    float gleam = .045 * powr(saturate(dot(n,normalize(l+float3(0,0,1)))),28.);
    float3 paper = albedo*light + (.021*grain + .1*rim + gleam*saturate(1.-n.z*n.z)*4.);
    paper = mix(paper,stock+.04,.22*fray);
    float4 edge = boundEdge(s.p.xy, header, f) * (1.-smoothstep(1.,12.,s.p.z));
    return half4(half3(edge.rgb + (1.-edge.a)*paper),1);
}
