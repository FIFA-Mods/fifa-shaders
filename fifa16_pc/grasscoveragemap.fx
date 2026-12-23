// grasscoveragemap.fx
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

float4x4 World : weathermap;
float4x4 ViewProjection : weathermap;

Texture2D alphaMap;

SamplerState alphaMapSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv0 : TEXCOORD0;
    float2 uv : TEXCOORD1;
};

struct VS_INPUT_SCREEN
{
    float4 position : POSITION0;         // xy = position, zw = texture coordinates
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float4 worldPos : TEXCOORD0;
    float2 uv : TEXCOORD1;
};

struct VS_OUTPUT_SCREEN
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

// objects on the pitch, seen from above: 0 = no room for grass, 1 = 5 units or more above the ground
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 worldPos = mul(float4(IN.position, 1.0f), World);
    OUT.position = mul(worldPos, ViewProjection);
    OUT.worldPos = worldPos;
    OUT.uv = IN.uv;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_TARGET
{
    if (IN.worldPos.y > 5.0f || IN.worldPos.y < 0.0f)
        discard;
    float hole = 1.0f - alphaMap.Sample(alphaMapSampler, IN.uv).w;
    float height = saturate(IN.worldPos.y / 5.0f);
    float room = height * hole;
    return float4(room, 0.0f, 0.0f, room);
}

float4 ps_pitch(VS_OUTPUT IN) : SV_TARGET
{
    return (1.0f - saturate(-IN.worldPos.y / 5.0f)) * float4(1.0f, 0.0f, 0.0f, 0.0f);
}

technique basic
{
    pass Pass0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        BlendOp = Min;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}

technique pitch
{
    pass Pass0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_pitch();
    }
}

Texture2D frame_buffer_pointtexture;

SamplerState frame_buffer_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

VS_OUTPUT_SCREEN vs_screen(VS_INPUT_SCREEN IN)
{
    VS_OUTPUT_SCREEN OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

static const float PIXEL = 1.0f / 512.0f;

float sample_map(float2 uv)
{
    return frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, uv).x;
}

// average of 3 x 3 pixels, but not more than before
float4 ps_blur(VS_OUTPUT_SCREEN IN) : SV_Target
{
    float center = sample_map(IN.uv);
    float sum = center;
    sum += sample_map(IN.uv + float2(PIXEL, 0.0f));
    sum += sample_map(IN.uv - float2(PIXEL, 0.0f));
    sum += sample_map(IN.uv + float2(0.0f, PIXEL));
    sum += sample_map(IN.uv - float2(0.0f, PIXEL));
    sum += sample_map(IN.uv + float2(PIXEL, PIXEL));
    sum += sample_map(IN.uv + float2(-PIXEL, PIXEL));
    sum += sample_map(IN.uv + float2(PIXEL, -PIXEL));
    sum += sample_map(IN.uv + float2(-PIXEL, -PIXEL));
    return float4(min(sum / 9.0f, center).xxx, 1.0f);
}

// removes pixels with more than one empty neighbour
float4 ps_shrink(VS_OUTPUT_SCREEN IN) : SV_Target
{
    float center = sample_map(IN.uv);
    float count = step(0.1f, center);
    count += step(0.1f, sample_map(IN.uv + float2(PIXEL, 0.0f)));
    count += step(0.1f, sample_map(IN.uv - float2(PIXEL, 0.0f)));
    count += step(0.1f, sample_map(IN.uv + float2(0.0f, PIXEL)));
    count += step(0.1f, sample_map(IN.uv - float2(0.0f, PIXEL)));
    count += step(0.1f, sample_map(IN.uv + float2(PIXEL, PIXEL)));
    count += step(0.1f, sample_map(IN.uv + float2(-PIXEL, PIXEL)));
    count += step(0.1f, sample_map(IN.uv + float2(PIXEL, -PIXEL)));
    count += step(0.1f, sample_map(IN.uv + float2(-PIXEL, -PIXEL)));
    return float4((step(8.0f, count) * center).xxx, 1.0f);
}

// smallest of 2 x 2 pixels
float4 ps_downsample(VS_OUTPUT_SCREEN IN) : SV_Target
{
    float smallest = sample_map(IN.uv + float2(-0.5f, -0.5f) / 1024.0f);
    smallest = min(smallest, sample_map(IN.uv + float2(0.5f, -0.5f) / 1024.0f));
    smallest = min(smallest, sample_map(IN.uv + float2(-0.5f, 0.5f) / 1024.0f));
    smallest = min(smallest, sample_map(IN.uv + float2(0.5f, 0.5f) / 1024.0f));
    return float4(smallest.xxx, 1.0f);
}

technique blur
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_screen();
        PixelShader = compile ps_5_0 ps_blur();
    }
}

technique shrink
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_screen();
        PixelShader = compile ps_5_0 ps_shrink();
    }
}

technique downsample
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_screen();
        PixelShader = compile ps_5_0 ps_downsample();
    }
}
