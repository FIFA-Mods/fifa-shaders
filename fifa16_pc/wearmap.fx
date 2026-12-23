// wearmap.fx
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

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };
float lgtMap_useDynamicEncoding : global = 1.0f;

cbuffer LightmapEnvironment
{
    float4 lgtmap_param_1 = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_shadowColour = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_highlightColour = { 1.0f, 1.0f, 1.0f, 1.0f };
    float4 lgtMap_blendParams = { 0.2f, 1.0f, 1.0f, 1.0f };
    float2 lgtMap_colourParams = { 0.5f, 0.0f };
    float lgtMap_minDirect = 0.0f;
};

Texture2D lmAmbientMap;
Texture2D lmKeyLgtMap;
Texture2D lmBasisMap;

int useRadiosity = 0;

Texture2D irradianceTexture;

cbuffer GenericLightingCB_SHARED : register(b3)
{
    float4x4 shadowMapLightViewProj;
    float4 sun_direction;
    float4 sun_color;
    float4 back_light_color;
    float benchplayerShadowAO;
    int hasRadiosity;
    int debug;
};

cbuffer XTransform
{
    float4x4 viewprojection;
    float4 EyePt : EyePt = { 0.0f, 0.0f, 0.0f, 0.0f };
};

cbuffer PerObject
{
    float4x4 world;
    float4 color;
    float4 StadiumUVDimensions;
};

cbuffer Lighting
{
    float4 SunColor;
    float4 ShadowColor;
    float4 DirtColor;
};

float WetAmount;

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D alphaMask;

SamplerState alphaMaskSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dirtNormal;

SamplerState dirtNormalSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D tmow;

SamplerState tmowSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2DArray tlightmap;

SamplerState tlightmapSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float3 position : POSITION0;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
};

struct VS_INPUT_QUAD
{
    float2 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_INPUT_STEP
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_INPUT_DECAL
{
    float4 position : POSITION0;
    float4 uv : TEXCOORD0;
    float4 rotation : TEXCOORD1;
};

struct VS_OUTPUT_DECAL
{
    float4 position : SV_POSITION;
    float4 uv : TEXCOORD0;          // xy = texture0, zw = alphaMask and dirtNormal
    float4 rotation : TEXCOORD1;
    float2 pitchPos : TEXCOORD2;
};

// the axes of the world are swapped: x = z, y = -x, z = y
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 pos = mul(float4(IN.position, 1.0f), world);
    OUT.position = mul(pos.zxyw * float4(1.0f, -1.0f, 1.0f, 1.0f), viewprojection);
    OUT.uv = 0.0f;
    return OUT;
}

float4 ps_color(VS_OUTPUT IN) : SV_Target
{
    return color;
}

VS_OUTPUT vs_copy(VS_INPUT_QUAD IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position, 0.0f, 1.0f), viewprojection);
    OUT.uv = IN.uv;
    return OUT;
}

float4 ps_copy(VS_OUTPUT IN) : SV_Target
{
    float wear = texture0.Sample(sampler0, IN.uv).z;
    return float4(0.0f, 0.0f, color.zw * (1.0f - wear) + wear);
}

VS_OUTPUT vs_step(VS_INPUT_STEP IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position, 1.0f), viewprojection);
    OUT.uv = IN.uv;
    return OUT;
}

float4 ps_step(VS_OUTPUT IN) : SV_Target
{
    return texture0.Sample(sampler0, IN.uv) * color;
}

VS_OUTPUT_DECAL vs_decal(VS_INPUT_DECAL IN)
{
    VS_OUTPUT_DECAL OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), viewprojection);
    OUT.uv = IN.uv;
    OUT.rotation = IN.rotation;
    OUT.pitchPos = IN.position.xz;
    return OUT;
}

// light map of the pitch, 14000 x 14000 units around the centre
// layers: 0 = light from all sides, 1 = light from one direction, 2 = that direction
float4 sample_lightmap(float2 pitchPos, float layer)
{
    return tlightmap.Sample(tlightmapSampler, float3(pitchPos.yx / 14000.0f + 0.5f, layer));
}

float3 light_on_decal(float2 pitchPos, float wrap)
{
    float4 key = sample_lightmap(pitchPos, 1.0f);
    key.xyz *= lgtMap_useDynamicEncoding > 0.0f ? key.w * 2.0f : 1.0f / key.w;
    key.xyz *= key.xyz;
    float3 light = wrap * key.xyz;

    float4 ambient = sample_lightmap(pitchPos, 0.0f);
    ambient.xyz *= 1.0f / max(ambient.w, 0.0001f);
    ambient.xyz *= ambient.xyz;
    float3 irradiance = irradianceTexture.Sample(Sampler_AnisoWrap, (pitchPos.yx + 7000.0f) / 14000.0f).xyz;
    light = irradiance * ambient.xyz + light;
    if (hasRadiosity)
        return light;

    // tint: ShadowColor in dark areas, SunColor in bright ones
    float bright = saturate(dot(light, float3(0.299f, 0.587f, 0.114f)) + SunColor.w - 0.5f);
    float3 tint = lerp(ShadowColor.xyz, SunColor.xyz, bright);
    return max(lerp(light, light * tint, ShadowColor.w), 0.0f);
}

float4 ps_decal(VS_OUTPUT_DECAL IN) : SV_TARGET
{
    // light direction in the space of the decal
    float3 mapDir = normalize(sample_lightmap(IN.pitchPos, 2.0f).xyz * 2.0f - 1.0f);
    float3 l = normalize(float3(dot(mapDir.xz, IN.rotation.xy), mapDir.y, dot(mapDir.xz, IN.rotation.zw)));
    float3 n;
    n.xz = dirtNormal.Sample(dirtNormalSampler, IN.uv.zw).xy * 2.0f - 1.0f;
    n.y = 1.0f;
    n = normalize(n);
    n.xz = -n.xz;
    float wrap = min(dot(l, n), 1.0f) * 0.5f + 0.5f;

    // the relief and the decal fade out between 200 and 700 units from the camera
    float far = saturate((length(float3(IN.pitchPos.x, 0.0f, IN.pitchPos.y) - EyePt.xyz) - 200.0f) * 0.002f);
    wrap = lerp(wrap, 1.0f, far);
    float visible = 1.0f - far;

    float3 light = light_on_decal(IN.pitchPos, wrap);
    float3 dirt = texture0.Sample(sampler0, IN.uv.xy).x * (DirtColor.xyz * DirtColor.xyz);
    return float4(light * dirt, alphaMask.Sample(alphaMaskSampler, IN.uv.zw).x * visible);
}

float4 ps_wetness(VS_OUTPUT IN) : SV_Target
{
    return WetAmount;
}

technique wearmap
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 12;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_color();
    }
}

technique wearmap_snow
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 8;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_color();
    }
}

technique wearmapcopy
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 12;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_copy();
        PixelShader = compile ps_5_0 ps_copy();
    }
}

technique mowpatternstep
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_step();
        PixelShader = compile ps_5_0 ps_color();
    }
}

technique wearmapstep
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 8;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_step();
        PixelShader = compile ps_5_0 ps_step();
    }
}

technique dirtdecal
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_decal();
        PixelShader = compile ps_5_0 ps_decal();
    }
}

technique wetness
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 1;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_step();
        PixelShader = compile ps_5_0 ps_wetness();
    }
}
