// ssao.fx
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

Texture2D ssao_texture;

SamplerState ssao_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D ssao_scenenormal;

SamplerState ssao_scenenormal_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D ssao_randnormal;

SamplerState ssao_randnormal_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D ssao_blur_texture;

SamplerState ssao_blur_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer SsaoData
{
    float4x4 Projection;
    float4x4 InvProjection;
    float4x4 View;
    float4 EyePt = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 CameraInfo = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 ScreenInfo = { 0.00078125f, 0.0013888889f, 0.0f, 0.0f };
    float4 NearFarClip;
    float4 Params1 = { 100.0f, 0.005f, 0.05f, 1.0f };
    float4 Params2 = { 3.0f, -0.3f, 20.0f, 10.0f };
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

struct VS_OUTPUT_GENERATE
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
    float3 ray : TEXCOORD1;              // not used by the pixel shader
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_GENERATE vs_generate(VS_INPUT IN)
{
    VS_OUTPUT_GENERATE OUT;
    float4 pos = float4(IN.position.xy, 1.0f, 1.0f);
    OUT.position = pos;
    OUT.uv = IN.position.zw;
    OUT.ray = mul(pos, InvProjection).xyz;
    return OUT;
}

// points in a circle: xy = position, z = distance from the centre; z and w are not used
static const float4 samples[64] = {
    { -0.967399f, 0.213938f, 0.990772f, 0.056410067f }, { 0.0519907f, 0.898654f, 0.900157f, 0.08927908f },
    { 0.780465f, 0.326454f, 0.845989f, 0.11654348f }, { -0.0845965f, -0.959954f, 0.963674f, 0.06476336f },
    { -0.431413f, 0.441905f, 0.617574f, 0.31285065f }, { -0.542064f, -0.339326f, 0.639511f, 0.2878448f },
    { 0.572004f, -0.437881f, 0.720367f, 0.20704962f }, { 0.313127f, 0.465309f, 0.560857f, 0.3831967f },
    { 0.0648819f, -0.485469f, 0.489786f, 0.48127896f }, { 0.917274f, -0.127006f, 0.926025f, 0.07839846f },
    { 0.529743f, 0.837861f, 0.991281f, 0.05626398f }, { -0.965087f, -0.186467f, 0.982936f, 0.058708206f },
    { 0.281533f, -0.851479f, 0.896815f, 0.090780966f }, { -0.561728f, 0.073485f, 0.566514f, 0.37583262f },
    { 0.560448f, -0.083922f, 0.566696f, 0.3755969f }, { -0.336308f, 0.92701f, 0.986129f, 0.057760548f },
    { -0.0483887f, 0.495276f, 0.497634f, 0.47000334f }, { -0.746662f, -0.647522f, 0.988326f, 0.05711748f },
    { -0.450207f, -0.797039f, 0.9154f, 0.0827109f }, { -0.236225f, -0.251598f, 0.345114f, 0.6973946f },
    { 0.343682f, 0.157625f, 0.378104f, 0.648007f }, { 0.295044f, -0.242579f, 0.381963f, 0.6421858f },
    { -0.774071f, 0.550115f, 0.949638f, 0.0695576f }, { 0.758025f, 0.61871f, 0.97847f, 0.060059957f },
    { 0.568978f, -0.819741f, 0.997853f, 0.054412093f }, { -0.148212f, -0.660504f, 0.676928f, 0.24820556f },
    { 0.797764f, -0.588023f, 0.991059f, 0.05632765f }, { -0.244807f, 0.674908f, 0.717935f, 0.2092154f },
    { -0.296886f, 0.054449f, 0.301837f, 0.76024705f }, { 0.940835f, 0.128812f, 0.949612f, 0.069566794f },
    { -0.557508f, 0.798873f, 0.974173f, 0.061389904f }, { -0.897585f, -0.428231f, 0.994505f, 0.055347584f },
    { -0.706718f, 0.285042f, 0.762036f, 0.17245865f }, { -0.109934f, 0.234773f, 0.259237f, 0.81843114f },
    { 0.385085f, -0.626035f, 0.73499f, 0.19437104f }, { 0.282002f, 0.704207f, 0.758573f, 0.17515416f },
    { 0.148815f, 0.277026f, 0.314467f, 0.74221766f }, { -0.42421f, -0.538621f, 0.685614f, 0.23955657f },
    { -0.73106f, -0.188889f, 0.755068f, 0.1779151f }, { 0.504161f, 0.339667f, 0.607908f, 0.32427144f },
    { 0.883053f, -0.365696f, 0.95578f, 0.067418806f }, { 0.269445f, 0.953381f, 0.990726f, 0.056423288f },
    { 0.659159f, 0.138052f, 0.67346f, 0.2517173f }, { 0.00207017f, -0.266424f, 0.266432f, 0.8089323f },
    { -0.869151f, 0.0038073f, 0.86916f, 0.10410021f }, { 0.0410604f, -0.776237f, 0.777323f, 0.16094047f },
    { 0.231364f, -0.0160525f, 0.23192f, 0.8530476f }, { -0.366209f, 0.24654f, 0.441465f, 0.55243707f },
    { 0.546606f, 0.570895f, 0.790379f, 0.15158825f }, { -0.527695f, -0.137823f, 0.545397f, 0.40368518f },
    { 0.675264f, -0.258049f, 0.722891f, 0.20481919f }, { 0.270175f, -0.435409f, 0.512422f, 0.44902506f },
    { -0.145246f, 0.913585f, 0.925059f, 0.07878174f }, { 0.0186448f, 0.690323f, 0.690574f, 0.23471177f },
    { 0.197f, -0.647649f, 0.676948f, 0.2481854f }, { -0.23013f, 0.422821f, 0.481392f, 0.49343914f },
    { -0.891795f, 0.384441f, 0.97113f, 0.062349394f }, { 0.115376f, -0.96168f, 0.968577f, 0.06316581f },
    { -0.448801f, 0.629667f, 0.773242f, 0.16395494f }, { -0.306714f, -0.940261f, 0.989022f, 0.056915276f },
    { -0.131851f, -0.438121f, 0.457531f, 0.52849835f }, { 0.765444f, -0.0206126f, 0.765721f, 0.1696255f },
    { -0.709572f, -0.41933f, 0.824215f, 0.12936668f }, { 0.133949f, 0.460625f, 0.479706f, 0.4958934f }
};

float3 view_position(float2 uv)
{
    float depth = depthmap_point_texture.Sample(depthmap_pointsampler, uv).x;
    float4 pos = mul(float4(uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), depth, 1.0f), InvProjection);
    return pos.xyz / pos.w;
}

// Params1: x = scale of the radius, yz = limits of the radius
// Params2: x = strength, y = bias, zw = other radius and strength where the alpha of the normals is 0
float4 ps_generate(VS_OUTPUT_GENERATE IN) : SV_Target
{
    float4 normalMap = ssao_scenenormal.Sample(ssao_scenenormal_sampler, IN.uv);
    float3 normal = normalize(mul(normalMap.xyz * 2.0f - 1.0f, (float3x3)View));
    float2 size = ScreenInfo.xy * Params1.x;
    float2 scale = normalMap.w == 0.0f ? Params2.zw : 1.0f;
    size *= scale.x;
    float2 strength = float2(scale.y, 1.0f) * Params2.xy;
    float3 pos = view_position(IN.uv);
    float2 radius = clamp(1.0f / size / abs(pos.z), Params1.y, Params1.z);

    // light is blocked by points in front of the plane through this point
    float4 plane = float4(normal, -dot(normal, pos));
    float2 sum = 0.0f;
    for (int i = 0; i < 64; i++)
    {
        float3 p = view_position(samples[i].xy * radius + IN.uv);
        float occlusion = saturate(dot(plane, float4(p, 1.0f)) * strength.x + strength.y);
        float3 dist = p - pos;
        float weight = max(dot(dist, dist) * -0.001f + 0.1f, 0.0f);
        sum += float2(occlusion, 1.0f) * weight;
    }
    return float4((1.0f - sum.x / sum.y).xxx, 1.0f);
}

// five samples in a row
float4 ps_blur_x(VS_OUTPUT IN) : SV_Target
{
    float2 uv = IN.uv;
    uv.x -= ScreenInfo.x * 2.0f;
    float4 sum = 0.0f;
    [loop] for (int i = 0; i < 5; i++)
    {
        uv.x += ScreenInfo.x;
        sum += ssao_blur_texture.Sample(ssao_blur_sampler, uv);
    }
    return sum / 5.0f;
}

float4 ps_blur_y(VS_OUTPUT IN) : SV_Target
{
    float2 uv = IN.uv;
    uv.y -= ScreenInfo.y * 2.0f;
    float4 sum = 0.0f;
    [loop] for (int i = 0; i < 5; i++)
    {
        uv.y += ScreenInfo.y;
        sum += ssao_blur_texture.Sample(ssao_blur_sampler, uv);
    }
    return sum / 5.0f;
}

float4 ps_combine(VS_OUTPUT IN) : SV_Target
{
    return frame_buffer_texture.Sample(frame_buffer_sampler, IN.uv) * ssao_texture.Sample(ssao_sampler, IN.uv).x;
}

float4 ps_debug(VS_OUTPUT IN) : SV_Target
{
    return float4(1.0f, 0.0f, 0.0f, 0.0f);
}

technique SSAO_GENERATE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_generate();
        PixelShader = compile ps_5_0 ps_generate();
    }
}

technique SSAO_BLUR_X
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blur_x();
    }
}

technique SSAO_BLUR_Y
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blur_y();
    }
}

technique SSAO_COMBINE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_combine();
    }
}

technique SSAO_DEBUG
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_debug();
    }
}
