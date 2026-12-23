// lumbloom_eqaa.fx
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

float4 screen_info : pfx_common;
float4 camera_info : pfx_common;
int msaa_numSamples : pfx_common;

Texture2DMS<float4> color_textureMS;
Texture2D depthmap_texture;

SamplerState depthmap_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depthmap_point_texture;

SamplerState depthmap_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_texture;

SamplerState frame_buffer_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_pointtexture;

SamplerState frame_buffer_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float auto_exposure : pfx_autoexp = 1.0f;

cbuffer CenterWeightParams
{
    uint centerWeighted = 0;
    float centerDist = 0.5f;
    float centerWeight = 1.0f;
    float2 centerTarget = { 0.0f, 0.0f };
};

float4 bright_pass : pfx_lumbloom = { 0.8f, 2.0f, 0.25f, 1.0f };

Texture2D<uint4> TexFMask;

cbuffer cbFMask
{
    uint NumFragments;
    uint NumSamples;
    uint BitsPerSample;
    uint IndexMask;
    uint ValidIndexMask;
    uint InvalidIndexMask;
};

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 position : SV_POSITION;
};

// uv of four samples around the pixel, two per interpolator
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float2 a = IN.position.zw - screen_info.xy * 0.5f;
    float2 b = IN.position.zw + screen_info.xy * 0.5f;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// EQAA: TexFMask tells which stored colour belongs to the first sample
float3 load_color(int2 pixel)
{
    uint index = TexFMask.Load(int3(pixel, 0)).x & IndexMask;
    return color_textureMS.Load(pixel, index).xyz;
}

float luminance(float3 c) { return dot(c, float3(0.299f, 0.587f, 0.114f)); }

// average luminance of 2 x 2 pixels; bright_pass: x = threshold, y = scale
float4 ps_luminance(VS_OUTPUT IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy * 2;
    float3 color = load_color(pixel + int2(0, 0)) * bright_pass.y;
    float lum = luminance(color);
    color = load_color(pixel + int2(1, 0)) * bright_pass.y;
    lum += luminance(color);
    color = load_color(pixel + int2(0, 1)) * bright_pass.y;
    lum += luminance(color);
    color = load_color(pixel + int2(1, 1)) * bright_pass.y;
    lum += luminance(color);
    lum *= 0.25f;
    return min(max(lum, 0.0f), 2e32f);
}

// xyz = colour above the threshold, w = luminance
float4 ps_luminance_bloom(VS_OUTPUT IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy * 2;
    float3 color = load_color(pixel + int2(0, 0)) * bright_pass.y;
    float4 result;
    result.w = luminance(color);
    result.xyz = max(color - bright_pass.x, 0.0f);
    color = load_color(pixel + int2(1, 0)) * bright_pass.y;
    result.w += luminance(color);
    result.xyz += max(color - bright_pass.x, 0.0f);
    color = load_color(pixel + int2(0, 1)) * bright_pass.y;
    result.w += luminance(color);
    result.xyz += max(color - bright_pass.x, 0.0f);
    color = load_color(pixel + int2(1, 1)) * bright_pass.y;
    result.w += luminance(color);
    result.xyz += max(color - bright_pass.x, 0.0f);
    result.w = min(max(result.w, 0.0f), 2e32f);
    result *= 0.25f;
    result.xyz = min(result.xyz, 1.0f);

    // weight around centerTarget, only visible with centerWeighted = 2
    float2 dist = (IN.uv0.xy * 2.0f - 1.0f - centerTarget) * float2(screen_info.z / screen_info.w, 1.0f);
    float weight = saturate(length(dist) / centerDist);
    weight = saturate((cos(weight * 3.1415927f) * 0.5f + 0.5f) * centerWeight);
    return centerWeighted == 2 ? float4(max(weight, 1e-5f).xxx, 1.0f) : result;
}

technique LUM_COMPUTE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_luminance();
    }
}

technique LUM_BLOOM_COMPUTE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_luminance_bloom();
    }
}
