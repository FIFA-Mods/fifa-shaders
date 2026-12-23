// combiner.fx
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

cbuffer BloomData
{
    float4 bloom_merge_weight = { 1.0f, 1.0f, 1.0f, 1.0f };
    float bloom_weight = 1.0f;
};

Texture2D bloom_map_texture;

SamplerState bloom_map_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D raindrop_texture;

SamplerState raindrop_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float raindrops_intensity : pfx_raindrops = 0.33f;
float rectdist_distort : pfx_rectdist;
float rectdist_inv_zoom : pfx_rectdist;
float4 vignettecolor : pfx_vignette;
float4 vignetteparams1 : pfx_vignette;
float4 vignetteparams2 : pfx_vignette;

Texture3D colourcube_texture_from_file;

SamplerState colourcube_sampler_from_file = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_from_file2;

SamplerState colourcube_sampler_from_file2 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_dynamic;

SamplerState colourcube_sampler_dynamic = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_dynamic2;

SamplerState colourcube_sampler_dynamic2 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float postfx_blendfactor : pfx_common;

Texture2D FilmLut;

float exposureAdjustment = 16.0f;
int tonemapMethod = 0;
float richardMidgray = 0.15f;

cbuffer u2params
{
    float shoulderStrength;
    float linearStrength;
    float linearAngle;
    float toeStrength;
    float toeNumerator;
    float toeDenominator;
    float linearWhite;
    float curveDenominator;
};

SamplerState LinearClampSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer GrainData
{
    float4 grain_params1 = { 1.0f, 0.2f, 0.0f, 0.3f };
    float4 grain_params2 = { 2.0f, 1.5f, 1.0f, 1.0f };
};

float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

cbuffer CombinerFlags
{
    uint CombinerFlags0 = 0;
    uint CombinerFlags1 = 0;
};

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

// radial distortion: the scale depends on the distance from the centre
float2 distort(float2 uv)
{
    float2 p = uv * 2.0f - 1.0f;
    float2 square = p * p;
    float radius = sqrt(square.x + square.y);
    p = p * ((1.0f - rectdist_distort) * rectdist_inv_zoom) + p * radius * rectdist_distort;
    return p * 0.5f + 0.5f;
}

float3 to_srgb(float3 x)
{
    float3 low = x * 12.92f;
    float3 high = 1.055f * pow(abs(x), 1.0f / 2.4f) - 0.055f;
    return x <= 0.0031308f ? low : high;
}

float3 tonemap(float3 color)
{
    float3 x = color * exposureAdjustment;
    if (tonemapMethod == 0)
        return to_srgb(x);
    if (tonemapMethod == 1)
        return pow(exp(-1.0f / (x + richardMidgray)), 1.0f / 2.2f);
    if (tonemapMethod == 2)
    {
        // film curve in a texture, position = logarithm as in the Cineon format
        float3 position = saturate((log10(x * 0.4f / 0.18f) / 0.002f * 0.45f + 444.0f) / 1023.0f);
        position = lerp(0.5f / 256.0f, 1.0f - 0.5f / 256.0f, position);
        float3 result;
        result.x = FilmLut.Sample(LinearClampSampler, float2(position.x, 0.5f)).x;
        result.y = FilmLut.Sample(LinearClampSampler, float2(position.y, 0.5f)).x;
        result.z = FilmLut.Sample(LinearClampSampler, float2(position.z, 0.5f)).x;
        return result;
    }
    if (tonemapMethod == 3)
        return to_srgb(x * 0.985521f * (x * 0.985521f + 0.058662f) / ((x * 0.774597f + 0.0482815f) * (x * 0.774597f + 1.24271f)));
    if (tonemapMethod == 4)
    {
        // curve of Uncharted 2 (Hable)
        float3 y = (color * (shoulderStrength * color + linearAngle * linearStrength) + toeStrength * toeNumerator)
                 / (color * (shoulderStrength * color + linearStrength) + toeStrength * toeDenominator) - toeNumerator / toeDenominator;
        return 1.0f / rsqrt(y / curveDenominator);
    }
    return to_srgb(x);
}

// colour grading: blends between two pairs of colour cubes, the second pair is only used with postfx_blendfactor > 0
float3 colour_cube(float3 color)
{
    float3 a, b;
    [branch] if (postfx_blendfactor < 1.0f)
        a = colourcube_texture_dynamic.Sample(colourcube_sampler_dynamic, color).xyz;
    else
        a = 0.0f;
    [branch] if (postfx_blendfactor > 0.0f)
        b = colourcube_texture_dynamic2.Sample(colourcube_sampler_dynamic2, color).xyz;
    else
        b = 0.0f;
    color = lerp(a, b, postfx_blendfactor);
    [branch] if (postfx_blendfactor < 1.0f)
        a = colourcube_texture_from_file.Sample(colourcube_sampler_from_file, float3(color.y, 1.0f - color.x, color.z)).xyz;
    else
        a = 0.0f;
    [branch] if (postfx_blendfactor > 0.0f)
        b = colourcube_texture_from_file2.Sample(colourcube_sampler_from_file2, float3(color.y, 1.0f - color.x, color.z)).xyz;
    else
        b = 0.0f;
    return lerp(a, b, postfx_blendfactor);
}

// grain_params1: x = seed, y = strength, zw = number and strength of the lines; grain_params2: x = power for bright colours, y = size
float3 film_grain(float3 color, float2 uv)
{
    int2 p = (int2)((uv * 1000.0f + 1.0f) / grain_params2.y);
    float x = p.x * 0.001f * p.y * grain_params1.x * 0.1f + grain_params1.x;
    float noise = fmod(fmod(x, 13.0f) * fmod(x, 123.0f) * 100.0f, 1.0f);
    float dark = max(0.0f, 1.01f - (color.x + color.y + color.z) / 3.0f);
    float3 grain = color * (saturate(noise) - 0.5f);
    float3 result = color + grain * pow(dark, grain_params2.x);
    result += color * sin(uv.y * grain_params1.z) * grain_params1.w;
    return lerp(color, result, saturate(grain_params1.y));
}

// distance from the centre, the exponent makes the shape more or less square
float3 vignette(float3 color, float2 uv)
{
    float2 d = pow(abs((uv - 0.5f) * 2.0f), vignetteparams1.x);
    float dist = d.x + d.y;
    dist *= pow(abs(lerp(vignetteparams2.x, vignetteparams2.y, uv.y)), vignetteparams2.z);
    float outside = smoothstep(vignetteparams1.y, vignetteparams1.z, dist);
    float3 dark = lerp(color, vignettecolor.xyz, vignettecolor.w);
    return lerp(dark, color, 1.0f - outside);
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float2 uv = CombinerFlags0 & 32 ? distort(IN.uv) : IN.uv;
    float3 color = frame_buffer_texture.Sample(frame_buffer_sampler, uv).xyz;
    bool exposure = (CombinerFlags0 & 16) != 0;
    bool noExposure = CombinerFlags1 != 0;
    [flatten] if (exposure && noExposure == false)
        color *= auto_exposure;
    [branch] if (CombinerFlags0 & 8)
        color += bloom_map_texture.Sample(bloom_map_sampler, uv).xyz * bloom_weight;
    color = tonemap(color);
    [branch] if (CombinerFlags0 & 4)
        color = colour_cube(color);
    [branch] if (CombinerFlags0 & 2)
        color += raindrop_texture.Sample(raindrop_sampler, uv).xyz * raindrops_intensity;
    [branch] if (CombinerFlags0 & 64)
        color = film_grain(color, uv);
    [flatten] if (CombinerFlags0 & 1)
        color = vignette(color, uv);
    return float4(color, 1.0f);
}

technique COMBINE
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
