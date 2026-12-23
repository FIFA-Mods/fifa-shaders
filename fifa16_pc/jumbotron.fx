// jumbotron.fx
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
Texture2D diffuseTexture;

float saturation : global = 0.8f;
float mipmapbias : global = 0.5f;

Texture2D incandescenceMap;

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float2 uvLightmap : TEXCOORD1;
    float2 uvLed : TEXCOORD2;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.uvLightmap = IN.uvLightmap;
    // LED pattern, 256 repeats over the screen
    OUT.uvLed = IN.uv * 256.0f;
    OUT.position = mul(float4(IN.position, 1.0f), ViewProjection);
    return OUT;
}

// light maps: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
float3 sample_lightmap(Texture2D map, float2 uv)
{
    float4 light = map.Sample(Sampler_AnisoWrap, uv);
    light.xyz *= lgtMap_useDynamicEncoding > 0.0f ? light.w * 2.0f : 1.0f / light.w;
    return light.xyz * light.xyz;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    float3 led = incandescenceMap.SampleBias(Sampler_LinearWrap, IN.uvLed, mipmapbias).xyz;
    led *= led;
    float brightness = max(led.x, max(led.y, led.z));

    float3 picture = diffuseTexture.Sample(Sampler_LinearClamp, IN.uv).xyz;
    float amount = brightness - brightness / 0.7f;
    float3 squared = picture * picture;
    float3 color = squared * amount + (1.0f - amount) * picture;
    color = led * color * 10.0f;
    color = lerp(dot(float3(0.3f, 0.59f, 0.11f), color), color, saturation);

    float3 light = sample_lightmap(lmKeyLgtMap, IN.uvLightmap) + sample_lightmap(lmAmbientMap, IN.uvLightmap);
    return float4(color * light * PixelOutputConstants.x, 0.0f);
}

technique JumbotronLED
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
