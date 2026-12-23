// lightmapgen_dir.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 PixelOutputConstants : global;
float4x4 World : World;
float4 lightHighlightColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lightDir : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lightParams : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float lightFalloff : global = 2e+04f;
float lightNoShadowReceiveAmbient : global = 0.5f;
float isNoShadowReceive : global;
float4 worldBounds : global;
float4x4 LightViewProj1 : LightViewProj1;

texture shadowMap : textures < string scope = "material"; >;
sampler2D shadowMapSampler : textures < string Texture = "shadowMap"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <shadowMap>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

int selfShadowEnable : global = 1;
float4 offsetsize : global = { 0.0f, 0.0f, 1.0f, 1.0f };
float4 shadow_param_0 : global = { 1.0f, 0.017f, 0.0f, 0.0f };

texture shadowAlphaTexture : textures < string scope = "material"; >;
sampler2D shadowAlphaSampler : textures < string Texture = "shadowAlphaTexture"; > = sampler_state
{
    BorderColor = 0;
    MinFilter = Linear;
    MipMapLodBias = 0.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    Texture = <shadowAlphaTexture>;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

texture shadowAlphaDepthTexture : textures < string scope = "material"; >;
sampler2D shadowAlphaDepthSampler : textures < string Texture = "shadowAlphaDepthTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <shadowAlphaDepthTexture>;
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float shadowAlphaStrength : global;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 normal : NORMAL;
    float4 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float3 normal : TEXCOORD0;
    float3 worldPos : TEXCOORD1;
    float4 shadowPos : TEXCOORD2;
};

// draws into the light map: the position is the light map uv
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    float4 worldPos = mul(IN.position, World);
    OUT.shadowPos.z = mul(worldPos, LightViewProj1).z;
    OUT.worldPos = worldPos.xyz;
    OUT.shadowPos.xy = (mul(worldPos, LightViewProj1).xy * float2(0.5f, -0.5f) + 0.5f) * offsetsize.zw + offsetsize.xy;
    OUT.shadowPos.w = 1.0f;
    OUT.position = float4(IN.uvLightmap.xy * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.5f, 1.0f);
    return OUT;
}

static const float texel = 1.0f / 1024.0f;

// 1 where the shadow map is nearer than depth, four neighbours in a row
float4 shadow_row(float2 uv, float depth, float y)
{
    float4 d;
    d.x = tex2D(shadowMapSampler, uv + float2(-1.5f, y) * texel).x;
    d.y = tex2D(shadowMapSampler, uv + float2(-0.5f, y) * texel).x;
    d.z = tex2D(shadowMapSampler, uv + float2(0.5f, y) * texel).x;
    d.w = tex2D(shadowMapSampler, uv + float2(1.5f, y) * texel).x;
    return ceil(depth - d);
}

// the same for half transparent objects: their opacity counts (1 - alpha of shadowAlphaMap)
float4 shadow_row_alpha(float2 uv, float depth, float y)
{
    float4 a, d;
    a.x = tex2D(shadowAlphaSampler, uv + float2(-1.5f, y) * texel).w;
    a.y = tex2D(shadowAlphaSampler, uv + float2(-0.5f, y) * texel).w;
    a.z = tex2D(shadowAlphaSampler, uv + float2(0.5f, y) * texel).w;
    a.w = tex2D(shadowAlphaSampler, uv + float2(1.5f, y) * texel).w;
    d.x = tex2D(shadowAlphaDepthSampler, uv + float2(-1.5f, y) * texel).x;
    d.y = tex2D(shadowAlphaDepthSampler, uv + float2(-0.5f, y) * texel).x;
    d.z = tex2D(shadowAlphaDepthSampler, uv + float2(0.5f, y) * texel).x;
    d.w = tex2D(shadowAlphaDepthSampler, uv + float2(1.5f, y) * texel).x;
    return saturate((1.0f - a) * ceil(depth - d) * shadowAlphaStrength);
}

// 3 x 3 filter with bilinear edges on the 4 x 4 samples; 1 = lit
float filter_solid(float2 uv, float depth)
{
    // weights of the four corners and sums along the sides
    float2 f = frac(uv * 1024.0f + 0.5f);
    float2 g = 1.0f - f;
    float4 corner = float4(g.x * g.y, f.x * g.y, g.x * f.y, f.x * f.y);
    float4 side = corner.xxwy + corner.zyzw;
    float4 inner = 1.0f - corner;

    float4 rows;
    rows.x = dot(shadow_row(uv, depth, -1.5f), float4(corner.x, side.y, side.y, corner.y));
    rows.y = dot(shadow_row(uv, depth, -0.5f), float4(side.x, inner.x, inner.y, side.w));
    rows.z = dot(shadow_row(uv, depth, 0.5f), float4(side.x, inner.z, inner.w, side.w));
    rows.w = dot(shadow_row(uv, depth, 1.5f), float4(corner.z, side.z, side.z, corner.w));
    return saturate(1.0f - dot(rows, shadow_param_0.w * (1.0f / 8.0f)));
}

// 3 x 3 filter with bilinear edges on the 4 x 4 samples; 1 = lit
float filter_alpha(float2 uv, float depth)
{
    // weights of the four corners and sums along the sides
    float2 f = frac(uv * 1024.0f + 0.5f);
    float2 g = 1.0f - f;
    float4 corner = float4(g.x * g.y, f.x * g.y, g.x * f.y, f.x * f.y);
    float4 side = corner.xxwy + corner.zyzw;
    float4 inner = 1.0f - corner;

    float4 rows;
    rows.x = dot(max(shadow_row(uv, depth, -1.5f), shadow_row_alpha(uv, depth, -1.5f)), float4(corner.x, side.y, side.y, corner.y));
    rows.y = dot(max(shadow_row(uv, depth, -0.5f), shadow_row_alpha(uv, depth, -0.5f)), float4(side.x, inner.x, inner.y, side.w));
    rows.z = dot(max(shadow_row(uv, depth, 0.5f), shadow_row_alpha(uv, depth, 0.5f)), float4(side.x, inner.z, inner.w, side.w));
    rows.w = dot(max(shadow_row(uv, depth, 1.5f), shadow_row_alpha(uv, depth, 1.5f)), float4(corner.z, side.z, side.z, corner.w));
    return saturate(1.0f - dot(rows, shadow_param_0.w * (1.0f / 8.0f)));
}

// worldBounds: xyz = size of the box, w > 0: only positions inside of it, w < 0: only outside; and only inside of the shadow map
void clip_bounds(float3 worldPos, float2 uv)
{
    bool inside = abs(worldPos.x) < worldBounds.x && worldPos.y >= 0.0f && worldPos.y < worldBounds.y && abs(worldPos.z) < worldBounds.z;
    clip(inside ? worldBounds.w : -worldBounds.w);
    clip(0.5f - abs(uv.xyxy - 0.5f));
}

// the light map stores half of the light
half4 sun_light(VS_OUTPUT IN, float shadow)
{
    // surfaces without shadow get a constant light
    float light = shadow * saturate(dot(-lightDir.xyz, IN.normal));
    light = lerp(light, lightNoShadowReceiveAmbient, isNoShadowReceive);
    return half4(light * lightHighlightColour.xyz * lightParams.w * 0.5f, 1.0f);
}

half4 ps_no_shadow(VS_OUTPUT IN) : COLOR
{
    clip_bounds(IN.worldPos, IN.shadowPos.xy);
    return sun_light(IN, 1.0f);
}

half4 ps_solid(VS_OUTPUT IN) : COLOR
{
    clip_bounds(IN.worldPos, IN.shadowPos.xy);
    return sun_light(IN, filter_solid(IN.shadowPos.xy, IN.shadowPos.z));
}

half4 ps_alpha(VS_OUTPUT IN) : COLOR
{
    clip_bounds(IN.worldPos, IN.shadowPos.xy);
    return sun_light(IN, filter_alpha(IN.shadowPos.xy, IN.shadowPos.z));
}

technique shadow_none
{
    pass P0
    {
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_no_shadow();
    }
}
technique shadow_solid
{
    pass P0
    {
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_solid();
    }
}
technique shadow_alpha
{
    pass P0
    {
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        ColorWriteEnable = 15;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_alpha();
    }
}
