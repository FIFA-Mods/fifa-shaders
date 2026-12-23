// bloom.fx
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

Texture2D bloom_mergemap0_texture;

SamplerState bloom_mergemap0_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D bloom_mergemap1_texture;

SamplerState bloom_mergemap1_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D bloom_mergemap2_texture;

SamplerState bloom_mergemap2_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D bloom_mergemap3_texture;

SamplerState bloom_mergemap3_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D resample_texture;

SamplerState resample_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

struct VS_INPUT
{
    float4 position : POSITION0;    // xy = clip space position, zw = texture coordinate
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

float4 ps_combine(VS_OUTPUT IN) : SV_Target
{
    float3 color = frame_buffer_texture.Sample(frame_buffer_sampler, IN.uv).xyz;
    float3 bloom = bloom_map_texture.Sample(bloom_map_sampler, IN.uv).xyz;
    return float4(color + bloom * bloom_weight, 1.0f);
}

// weighted sum of four blur sizes
float4 ps_merge(VS_OUTPUT IN) : SV_Target
{
    float3 color = bloom_mergemap0_texture.Sample(bloom_mergemap0_sampler, IN.uv).xyz * bloom_merge_weight.x;
    color += bloom_mergemap1_texture.Sample(bloom_mergemap1_sampler, IN.uv).xyz * bloom_merge_weight.y;
    color += bloom_mergemap2_texture.Sample(bloom_mergemap2_sampler, IN.uv).xyz * bloom_merge_weight.z;
    color += bloom_mergemap3_texture.Sample(bloom_mergemap3_sampler, IN.uv).xyz * bloom_merge_weight.w;
    return float4(color, 1.0f);
}

// gaussian, sigma = 2 pixels
static const float BLUR_WEIGHTS[15] =
{
    0.00043640743f, 0.0022162597f, 0.0087654777f, 0.02699957f, 0.064768605f, 0.12100368f, 0.17605931f,
    0.19950135f,
    0.17605931f, 0.12100368f, 0.064768605f, 0.02699957f, 0.0087654777f, 0.0022162597f, 0.00043640743f
};

float4 ps_blur(VS_OUTPUT IN, uniform bool horizontal) : SV_Target
{
    float3 color = 0.0f;
    [unroll] for (int i = 0; i < 15; i++)
    {
        float2 offset = horizontal ? float2(i - 7, 0) : float2(0, i - 7);
        color += resample_texture.Load(int3(IN.position.xy + offset, 0)).xyz * BLUR_WEIGHTS[i];
    }
    return float4(color, 1.0f);
}

// average of 2 x 2 pixels
float4 ps_downsample(VS_OUTPUT IN) : SV_Target
{
    float2 pos = IN.position.xy * 2.0f;
    float3 color = resample_texture.Load(int3(pos, 0)).xyz;
    color += resample_texture.Load(int3(pos + float2(1.0f, 0.0f), 0)).xyz;
    color += resample_texture.Load(int3(pos + float2(0.0f, 1.0f), 0)).xyz;
    color += resample_texture.Load(int3(pos + float2(1.0f, 1.0f), 0)).xyz;
    return float4(color * 0.25f, 1.0f);
}

technique BLOOM_COMBINE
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

technique BLOOM_MERGE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_merge();
    }
}

technique H15_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blur(true);
    }
}

technique V15_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blur(false);
    }
}

technique DOWNSAMPLE_2x2
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_downsample();
    }
}
