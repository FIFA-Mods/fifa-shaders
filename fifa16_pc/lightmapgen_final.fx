// lightmapgen_final.fx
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

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2D resample_texture_0;
Texture2D resample_texture_1;

SamplerState resample_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

float4 lgtMap_shadowColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_highlightColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_blendParams : global = { 0.2f, 1.0f, 1.0f, 1.0f };
float4 lgtmap_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float2 lgtMap_colourParams : global = { 0.5f, 0.0f };
float4 uvViewport : global = { 0.0f, 0.0f, 1.0f, 1.0f };

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    // the light map is stored as square root
    float4 light = resample_texture_0.Sample(resample_sampler, IN.uv * uvViewport.zw + uvViewport.xy);
    light *= light;
    light.xyz *= lgtMap_blendParams.z;

    // alpha 1 / 255 becomes 0, everything below 4 / 255 too
    light.w = min(max(light.w * lgtMap_blendParams.z - 1.0f / 255.0f, 0.0f) * (255.0f / 254.0f), 1.0f);
    light.w = light.w < 4.0f / 255.0f ? 0.0f : light.w;
    return sqrt(light);
}

technique FINAL
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
