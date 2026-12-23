// lightmapgen_spot.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer GenericCB_SHARED : register(b0)
{
    float4x4 ViewProjection;
    float4x4 ViewInverse;
    float4 EyePt;
    float4 Time : Time = { 0.0f, 0.0f, 0.0f, 0.0f };
};

cbuffer GenericPerDrawCallCB_SHARED : register(b1)
{
    float4x4 WorldViewProjection : WorldViewProjection;
    float4x4 World : World;
};

cbuffer PerStadium < string UNMANAGED = "true"; >
{
    int bakingLightprobe = 0;
    int hwLevelOfDetails = 3;
    int pitchSprayEnabled = 1;
};

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lightHighlightColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lightDir : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lightPos : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lightParams : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float lightFalloff : global = 20000.0f;

Texture2D shadowMap;

SamplerComparisonState SHADOWMAP_SAMPLER_CMP = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    ComparisonFunc = LessEqual;
};

SamplerComparisonState SHADOWMAP_SAMPLER_GATHERCMP = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
    ComparisonFunc = Greater;
};

cbuffer ShadowMapParams
{
    float4x4 LightViewProj1;
    float4 offsetsize = { 0.0f, 0.0f, 1.0f, 1.0f };
    int selfShadowEnable = 1;
};

float4 shadow_param_0 = { 1.0f, 0.017f, 0.0f, 0.0f };

Texture2D shadowAlphaTexture;

SamplerState shadowAlphaSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D shadowAlphaDepthTexture;

SamplerState shadowAlphaDepthSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float shadowAlphaStrength : global;

struct VS_INPUT
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float2 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT
{
    float3 normal : NORMAL0;
    float3 worldPos : TEXCOORD1;
    float4 shadowPos : TEXCOORD2;
    float4 position : SV_POSITION;
};

struct VS_INPUT_NORMALMAP
{
    float4 position : POSITION0;
    float4 normal : NORMAL0;
    float4 tangent : TANGENT0;
    float2 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT_NORMALMAP
{
    float3 normal : NORMAL0;
    float3 tangent : TANGENT0;
    float3 binormal : BINORMAL0;
    float3 worldPos : TEXCOORD1;
    float4 shadowPos : TEXCOORD2;
    float4 position : SV_POSITION;
};

struct PS_OUTPUT
{
    float4 light : SV_TARGET;
    float4 direction : SV_TARGET1;
};

// position in the shadow map: xy = uv, z = depth
float4 shadow_position(float4 worldPos)
{
    float3 pos = mul(worldPos, LightViewProj1).xyz;
    pos.xy = pos.xy * float2(0.5f, -0.5f) + 0.5f;
    return float4(pos.xy * offsetsize.zw + offsetsize.xy, pos.z, 1.0f);
}

// draws into the light map: the position is the light map uv
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    float4 worldPos = mul(IN.position, World);
    OUT.worldPos = worldPos.xyz;
    OUT.shadowPos = shadow_position(worldPos);
    OUT.position = float4(IN.uvLightmap * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.5f, 1.0f);
    return OUT;
}

VS_OUTPUT_NORMALMAP vs_normalmap(VS_INPUT_NORMALMAP IN)
{
    VS_OUTPUT_NORMALMAP OUT;
    OUT.normal = normalize(mul(IN.normal.xyz, (float3x3)World));
    OUT.tangent = normalize(mul(IN.tangent.xyz, (float3x3)World));
    float3 binormal = normalize(cross(IN.tangent.xyz, IN.normal.xyz));
    OUT.binormal = normalize(mul(binormal, (float3x3)World));
    float4 worldPos = mul(IN.position, World);
    OUT.worldPos = worldPos.xyz;
    OUT.shadowPos = shadow_position(worldPos);
    OUT.position = float4(IN.uvLightmap * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.5f, 1.0f);
    return OUT;
}

static const float texel = 1.0f / 2048.0f;

// 1 where the shadow map is nearer than depth, two rows with four neighbours each
void shadow_rows(Texture2D map, SamplerState mapSampler, float3 pos, int y, out float4 upper, out float4 lower)
{
    float4 left = map.Gather(mapSampler, pos.xy, int2(-1, y));
    float4 right = map.Gather(mapSampler, pos.xy, int2(1, y));
    upper = float4(left.wz, right.wz);
    lower = float4(left.xy, right.xy);
    lower = ceil(pos.z - lower);
    upper = ceil(pos.z - upper);
}

// opacity of the half transparent objects (1 - alpha of the texture), four neighbours in a row
float4 opacity_row(float2 uv, int y)
{
    float4 a;
    a.x = shadowAlphaTexture.Sample(shadowAlphaSampler, uv + texel, int2(-2, y)).w;
    a.y = shadowAlphaTexture.Sample(shadowAlphaSampler, uv + texel, int2(-1, y)).w;
    a.z = shadowAlphaTexture.Sample(shadowAlphaSampler, uv + texel, int2(0, y)).w;
    a.w = shadowAlphaTexture.Sample(shadowAlphaSampler, uv + texel, int2(1, y)).w;
    return 1.0f - a;
}

// 3 x 3 filter with bilinear edges on the 4 x 4 samples; 1 = lit
float filter_rows(float2 uv, float4 row0, float4 row1, float4 row2, float4 row3)
{
    // weights of the four corners and sums along the sides
    float2 f = frac(uv / texel + 0.5f);
    float2 g = 1.0f - f;
    float4 corner = float4(g.x * g.y, f.x * g.y, g.x * f.y, f.x * f.y);
    float4 side = corner.xyxw + corner.ywzz;      // top, right, left, bottom
    float4 inner = 1.0f - corner;
    float4 rows;
    rows.x = dot(row0, float4(corner.x, side.x, side.x, corner.y));
    rows.y = dot(row1, float4(side.z, inner.x, inner.y, side.y));
    rows.z = dot(row2, float4(side.z, inner.z, inner.w, side.y));
    rows.w = dot(row3, float4(corner.z, side.w, side.w, corner.w));
    return saturate(1.0f - dot(rows, shadow_param_0.w * 0.125f));
}

float filter_solid(float3 pos)
{
    float4 row[4];
    shadow_rows(shadowMap, Sampler_PointClamp, pos, -1, row[0], row[1]);
    shadow_rows(shadowMap, Sampler_PointClamp, pos, 1, row[2], row[3]);
    return filter_rows(pos.xy, row[0], row[1], row[2], row[3]);
}

float filter_alpha(float3 pos)
{
    float4 row[4];
    float4 row_[4];
    shadow_rows(shadowMap, Sampler_PointClamp, pos, -1, row[0], row[1]);
    shadow_rows(shadowMap, Sampler_PointClamp, pos, 1, row[2], row[3]);
    shadow_rows(shadowAlphaDepthTexture, shadowAlphaDepthSampler, pos, -1, row_[0], row_[1]);
    shadow_rows(shadowAlphaDepthTexture, shadowAlphaDepthSampler, pos, 1, row_[2], row_[3]);
    [unroll] for (int i = 0; i < 4; i++)
        row[i] = max(row[i], saturate(row_[i] * opacity_row(pos.xy, i - 2) * shadowAlphaStrength));
    return filter_rows(pos.xy, row[0], row[1], row[2], row[3]);
}

static const float3 directions[3] = {
    float3(-1.0f / sqrt(6.0f), -1.0f / sqrt(2.0f), 1.0f / sqrt(3.0f)),
    float3(-1.0f / sqrt(2.0f), 1.0f / sqrt(2.0f), 1.0f / sqrt(3.0f)),
    float3(sqrt(2.0f / 3.0f), 0.0f, 1.0f / sqrt(3.0f))
};

// position in the shadow map: xy = uv, z = depth
float3 projected_position(float3 worldPos)
{
    float4 pos = mul(float4(worldPos, 1.0f), LightViewProj1);
    pos.xyz /= pos.w;
    pos.xy = pos.xy * float2(0.5f, -0.5f) + 0.5f;
    return float3(pos.xy * offsetsize.zw + offsetsize.xy, pos.z);
}

// lightParams: x, y = cosine of the outer and inner cone, z = exponent, w = strength
float cone_light(float3 dir)
{
    return min(pow(abs(saturate(dot(-lightDir.xyz, dir) - lightParams.x) / (lightParams.y - lightParams.x)), lightParams.z), 1.0f);
}

// the light map stores half of the light
PS_OUTPUT spot_light(VS_OUTPUT IN, float shadow)
{
    PS_OUTPUT OUT;
    float3 dir = lightPos.xyz - IN.worldPos;
    float3 L = normalize(dir);
    float NdotL = shadow * saturate(dot(L, IN.normal));
    float falloff = saturate(1.0f - length(dir) / lightFalloff);
    float light = NdotL * falloff * cone_light(L) * (lightParams.w * lightParams.w);
    OUT.light = float4(lightHighlightColour.xyz * lightHighlightColour.xyz * light * 0.5f, 1.0f / 255.0f);
    return OUT;
}

// direction = how much light arrives from three directions
PS_OUTPUT spot_light_normalmap(VS_OUTPUT_NORMALMAP IN, float shadow)
{
    PS_OUTPUT OUT;
    OUT.light = float4(shadow * (lightHighlightColour.xyz * lightHighlightColour.xyz) * (lightParams.w * lightParams.w) * 0.5f, 1.0f);
    float3 dir = normalize(lightPos.xyz - IN.worldPos);
    float cone = cone_light(dir);
    float3 L = float3(dot(dir, IN.tangent), dot(dir, IN.binormal), dot(dir, IN.normal));
    // the length of the normalized vector is always 1
    float falloff = saturate(1.0f - length(dir) / lightFalloff);
    float3 amount;
    [unroll] for (int i = 0; i < 3; i++)
        amount[i] = dot(L, directions[i]) * falloff * cone;
    OUT.direction = float4(amount * 0.5f + 0.5f, 1.0f);
    return OUT;
}

PS_OUTPUT ps_none(VS_OUTPUT IN)
{
    float3 pos = projected_position(IN.worldPos);
    clip(0.5f - abs(pos.xy - 0.5f));
    return spot_light(IN, 1.0f);
}

PS_OUTPUT ps_solid(VS_OUTPUT IN)
{
    float3 pos = projected_position(IN.worldPos);
    float shadow = filter_solid(pos);
    clip(0.5f - abs(pos.xy - 0.5f));
    return spot_light(IN, shadow);
}

PS_OUTPUT ps_alpha(VS_OUTPUT IN)
{
    float3 pos = projected_position(IN.worldPos);
    float shadow = filter_alpha(pos);
    clip(0.5f - abs(pos.xy - 0.5f));
    return spot_light(IN, shadow);
}

PS_OUTPUT ps_none_normalmap(VS_OUTPUT_NORMALMAP IN)
{
    float3 pos = projected_position(IN.worldPos);
    clip(0.5f - abs(pos.xy - 0.5f));
    return spot_light_normalmap(IN, 1.0f);
}

PS_OUTPUT ps_solid_normalmap(VS_OUTPUT_NORMALMAP IN)
{
    float3 pos = projected_position(IN.worldPos);
    float shadow = filter_solid(pos);
    clip(0.5f - abs(pos.xy - 0.5f));
    return spot_light_normalmap(IN, shadow);
}

PS_OUTPUT ps_alpha_normalmap(VS_OUTPUT_NORMALMAP IN)
{
    float3 pos = projected_position(IN.worldPos);
    float shadow = filter_alpha(pos);
    clip(0.5f - abs(pos.xy - 0.5f));
    return spot_light_normalmap(IN, shadow);
}

technique shadow_none
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_none();
    }
}

technique shadow_solid
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_solid();
    }
}

technique shadow_alpha
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_alpha();
    }
}

technique shadow_none_normalmap
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_normalmap();
        PixelShader = compile ps_5_0 ps_none_normalmap();
    }
}

technique shadow_solid_normalmap
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_normalmap();
        PixelShader = compile ps_5_0 ps_solid_normalmap();
    }
}

technique shadow_alpha_normalmap
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_normalmap();
        PixelShader = compile ps_5_0 ps_alpha_normalmap();
    }
}
