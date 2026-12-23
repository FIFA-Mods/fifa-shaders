// resample_new.fx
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

Texture2D resample_texture;

SamplerState resample_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer ResampleData
{
    float4 sample_hoffset0;
    float4 sample_hoffset1;
    float4 sample_voffset0;
    float4 sample_voffset1;
    float4 sample_weight0;
    float4 sample_weight1;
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

float4 ps_blit(VS_OUTPUT IN) : SV_Target
{
    return resample_texture.Sample(resample_sampler, IN.uv);
}

float4 ps_blit_rgb(VS_OUTPUT IN) : SV_Target
{
    return float4(resample_texture.Sample(resample_sampler, IN.uv).xyz, 1.0f);
}

// ---- 2 x 2 and 4 x 4 samples with equal weights, two uv per interpolator
struct VS_OUTPUT_2x2
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_4x4
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float4 uv3 : TEXCOORD3;
    float4 uv4 : TEXCOORD4;
    float4 uv5 : TEXCOORD5;
    float4 uv6 : TEXCOORD6;
    float4 uv7 : TEXCOORD7;
    float4 position : SV_POSITION;
};

VS_OUTPUT_2x2 vs_2x2(VS_INPUT IN)
{
    VS_OUTPUT_2x2 OUT;
    float2 offset = float2(sample_hoffset0.x, sample_voffset0.x);
    float2 a = IN.position.zw - offset;
    float2 b = IN.position.zw + offset;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_4x4 vs_4x4(VS_INPUT IN)
{
    VS_OUTPUT_4x4 OUT;
    float2 near = float2(sample_hoffset0.x, sample_voffset0.x);
    float2 far = float2(sample_hoffset0.y, sample_voffset0.y);
    float2 a = IN.position.zw - far;
    float2 b = IN.position.zw - near;
    float2 c = IN.position.zw + near;
    float2 d = IN.position.zw + far;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    OUT.uv2 = float4(c.x, a.y, d.x, a.y);
    OUT.uv3 = float4(c.x, b.y, d.x, b.y);
    OUT.uv4 = float4(a.x, c.y, b.x, c.y);
    OUT.uv5 = float4(a.x, d.y, b.x, d.y);
    OUT.uv6 = float4(c.x, c.y, d.x, c.y);
    OUT.uv7 = float4(c.x, d.y, d.x, d.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 downsample_2x2(VS_OUTPUT_2x2 IN)
{
    float4 sum = resample_texture.Sample(resample_sampler, IN.uv0.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv0.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv1.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv1.zw);
    return sum * (1.0f / 4.0f);
}

float4 downsample_4x4(VS_OUTPUT_4x4 IN)
{
    float4 sum = resample_texture.Sample(resample_sampler, IN.uv0.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv0.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv1.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv1.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv2.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv2.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv3.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv3.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv4.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv4.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv5.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv5.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv6.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv6.zw);
    sum += resample_texture.Sample(resample_sampler, IN.uv7.xy);
    sum += resample_texture.Sample(resample_sampler, IN.uv7.zw);
    return sum * (1.0f / 16.0f);
}

float4 ps_2x2(VS_OUTPUT_2x2 IN) : SV_Target
{
    return downsample_2x2(IN);
}

float4 ps_2x2_rgb(VS_OUTPUT_2x2 IN) : SV_Target
{
    return float4(downsample_2x2(IN).xyz, 1.0f);
}

float4 ps_4x4(VS_OUTPUT_4x4 IN) : SV_Target
{
    return downsample_4x4(IN);
}

float4 ps_4x4_rgb(VS_OUTPUT_4x4 IN) : SV_Target
{
    return float4(downsample_4x4(IN).xyz, 1.0f);
}

// ---- weighted filters with 7, 9 and 15 samples, horizontal (h) and vertical (v)
struct VS_OUTPUT_7
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float2 uv3 : TEXCOORD3;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_9
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float4 uv3 : TEXCOORD3;
    float2 uv4 : TEXCOORD4;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_15
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float4 uv3 : TEXCOORD3;
    float4 uv4 : TEXCOORD4;
    float4 uv5 : TEXCOORD5;
    float4 uv6 : TEXCOORD6;
    float2 uv7 : TEXCOORD7;
    float4 position : SV_POSITION;
};

VS_OUTPUT_7 vs_h7(VS_INPUT IN)
{
    VS_OUTPUT_7 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x - sample_hoffset0.w, uv.y, uv.x - sample_hoffset0.z, uv.y);
    OUT.uv1 = float4(uv.x - sample_hoffset0.y, uv.y, uv.x + sample_hoffset0.x, uv.y);
    OUT.uv2 = float4(uv.x + sample_hoffset0.y, uv.y, uv.x + sample_hoffset0.z, uv.y);
    OUT.uv3 = float2(uv.x + sample_hoffset0.w, uv.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_7 vs_v7(VS_INPUT IN)
{
    VS_OUTPUT_7 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_voffset0.w, uv.x, uv.y - sample_voffset0.z);
    OUT.uv1 = float4(uv.x, uv.y - sample_voffset0.y, uv.x, uv.y + sample_voffset0.x);
    OUT.uv2 = float4(uv.x, uv.y + sample_voffset0.y, uv.x, uv.y + sample_voffset0.z);
    OUT.uv3 = float2(uv.x, uv.y + sample_voffset0.w);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_9 vs_h9(VS_INPUT IN)
{
    VS_OUTPUT_9 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x - sample_hoffset1.x, uv.y, uv.x - sample_hoffset0.w, uv.y);
    OUT.uv1 = float4(uv.x - sample_hoffset0.z, uv.y, uv.x - sample_hoffset0.y, uv.y);
    OUT.uv2 = float4(uv.x + sample_hoffset0.x, uv.y, uv.x + sample_hoffset0.y, uv.y);
    OUT.uv3 = float4(uv.x + sample_hoffset0.z, uv.y, uv.x + sample_hoffset0.w, uv.y);
    OUT.uv4 = float2(uv.x + sample_hoffset1.x, uv.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_9 vs_v9(VS_INPUT IN)
{
    VS_OUTPUT_9 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_voffset1.x, uv.x, uv.y - sample_voffset0.w);
    OUT.uv1 = float4(uv.x, uv.y - sample_voffset0.z, uv.x, uv.y - sample_voffset0.y);
    OUT.uv2 = float4(uv.x, uv.y + sample_voffset0.x, uv.x, uv.y + sample_voffset0.y);
    OUT.uv3 = float4(uv.x, uv.y + sample_voffset0.z, uv.x, uv.y + sample_voffset0.w);
    OUT.uv4 = float2(uv.x, uv.y + sample_voffset1.x);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_15 vs_h15(VS_INPUT IN)
{
    VS_OUTPUT_15 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x - sample_hoffset1.w, uv.y, uv.x - sample_hoffset1.z, uv.y);
    OUT.uv1 = float4(uv.x - sample_hoffset1.y, uv.y, uv.x - sample_hoffset1.x, uv.y);
    OUT.uv2 = float4(uv.x - sample_hoffset0.w, uv.y, uv.x - sample_hoffset0.z, uv.y);
    OUT.uv3 = float4(uv.x - sample_hoffset0.y, uv.y, uv.x + sample_hoffset0.x, uv.y);
    OUT.uv4 = float4(uv.x + sample_hoffset0.y, uv.y, uv.x + sample_hoffset0.z, uv.y);
    OUT.uv5 = float4(uv.x + sample_hoffset0.w, uv.y, uv.x + sample_hoffset1.x, uv.y);
    OUT.uv6 = float4(uv.x + sample_hoffset1.y, uv.y, uv.x + sample_hoffset1.z, uv.y);
    OUT.uv7 = float2(uv.x + sample_hoffset1.w, uv.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_15 vs_v15(VS_INPUT IN)
{
    VS_OUTPUT_15 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_voffset1.w, uv.x, uv.y - sample_voffset1.z);
    OUT.uv1 = float4(uv.x, uv.y - sample_voffset1.y, uv.x, uv.y - sample_voffset1.x);
    OUT.uv2 = float4(uv.x, uv.y - sample_voffset0.w, uv.x, uv.y - sample_voffset0.z);
    OUT.uv3 = float4(uv.x, uv.y - sample_voffset0.y, uv.x, uv.y + sample_voffset0.x);
    OUT.uv4 = float4(uv.x, uv.y + sample_voffset0.y, uv.x, uv.y + sample_voffset0.z);
    OUT.uv5 = float4(uv.x, uv.y + sample_voffset0.w, uv.x, uv.y + sample_voffset1.x);
    OUT.uv6 = float4(uv.x, uv.y + sample_voffset1.y, uv.x, uv.y + sample_voffset1.z);
    OUT.uv7 = float2(uv.x, uv.y + sample_voffset1.w);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 resample_7(VS_OUTPUT_7 IN)
{
    float4 sum = sample_weight0.w * resample_texture.Sample(resample_sampler, IN.uv0.xy);
    sum += sample_weight0.z * resample_texture.Sample(resample_sampler, IN.uv0.zw);
    sum += sample_weight0.y * resample_texture.Sample(resample_sampler, IN.uv1.xy);
    sum += sample_weight0.x * resample_texture.Sample(resample_sampler, IN.uv1.zw);
    sum += sample_weight0.y * resample_texture.Sample(resample_sampler, IN.uv2.xy);
    sum += sample_weight0.z * resample_texture.Sample(resample_sampler, IN.uv2.zw);
    sum += sample_weight0.w * resample_texture.Sample(resample_sampler, IN.uv3);
    return sum;
}

float4 ps_7tap(VS_OUTPUT_7 IN) : SV_Target
{
    return resample_7(IN);
}

float4 ps_7tap_rgb(VS_OUTPUT_7 IN) : SV_Target
{
    return float4(resample_7(IN).xyz, 1.0f);
}

float4 resample_9(VS_OUTPUT_9 IN)
{
    float4 sum = sample_weight1.x * resample_texture.Sample(resample_sampler, IN.uv0.xy);
    sum += sample_weight0.w * resample_texture.Sample(resample_sampler, IN.uv0.zw);
    sum += sample_weight0.z * resample_texture.Sample(resample_sampler, IN.uv1.xy);
    sum += sample_weight0.y * resample_texture.Sample(resample_sampler, IN.uv1.zw);
    sum += sample_weight0.x * resample_texture.Sample(resample_sampler, IN.uv2.xy);
    sum += sample_weight0.y * resample_texture.Sample(resample_sampler, IN.uv2.zw);
    sum += sample_weight0.z * resample_texture.Sample(resample_sampler, IN.uv3.xy);
    sum += sample_weight0.w * resample_texture.Sample(resample_sampler, IN.uv3.zw);
    sum += sample_weight1.x * resample_texture.Sample(resample_sampler, IN.uv4);
    return sum;
}

float4 ps_9tap(VS_OUTPUT_9 IN) : SV_Target
{
    return resample_9(IN);
}

float4 ps_9tap_rgb(VS_OUTPUT_9 IN) : SV_Target
{
    return float4(resample_9(IN).xyz, 1.0f);
}

float4 resample_15(VS_OUTPUT_15 IN)
{
    float4 sum = sample_weight1.w * resample_texture.Sample(resample_sampler, IN.uv0.xy);
    sum += sample_weight1.z * resample_texture.Sample(resample_sampler, IN.uv0.zw);
    sum += sample_weight1.y * resample_texture.Sample(resample_sampler, IN.uv1.xy);
    sum += sample_weight1.x * resample_texture.Sample(resample_sampler, IN.uv1.zw);
    sum += sample_weight0.w * resample_texture.Sample(resample_sampler, IN.uv2.xy);
    sum += sample_weight0.z * resample_texture.Sample(resample_sampler, IN.uv2.zw);
    sum += sample_weight0.y * resample_texture.Sample(resample_sampler, IN.uv3.xy);
    sum += sample_weight0.x * resample_texture.Sample(resample_sampler, IN.uv3.zw);
    sum += sample_weight0.y * resample_texture.Sample(resample_sampler, IN.uv4.xy);
    sum += sample_weight0.z * resample_texture.Sample(resample_sampler, IN.uv4.zw);
    sum += sample_weight0.w * resample_texture.Sample(resample_sampler, IN.uv5.xy);
    sum += sample_weight1.x * resample_texture.Sample(resample_sampler, IN.uv5.zw);
    sum += sample_weight1.y * resample_texture.Sample(resample_sampler, IN.uv6.xy);
    sum += sample_weight1.z * resample_texture.Sample(resample_sampler, IN.uv6.zw);
    sum += sample_weight1.w * resample_texture.Sample(resample_sampler, IN.uv7);
    return sum;
}

float4 ps_15tap(VS_OUTPUT_15 IN) : SV_Target
{
    return resample_15(IN);
}

float4 ps_15tap_rgb(VS_OUTPUT_15 IN) : SV_Target
{
    return float4(resample_15(IN).xyz, 1.0f);
}

technique BLIT_COLOR_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blit();
    }
}

technique DOWNSAMPLE_2x2_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_2x2();
        PixelShader = compile ps_5_0 ps_2x2();
    }
}

technique DOWNSAMPLE_4x4_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_4x4();
        PixelShader = compile ps_5_0 ps_4x4();
    }
}

technique RESAMPLE_H7_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h7();
        PixelShader = compile ps_5_0 ps_7tap();
    }
}

technique RESAMPLE_V7_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v7();
        PixelShader = compile ps_5_0 ps_7tap();
    }
}

technique RESAMPLE_H9_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h9();
        PixelShader = compile ps_5_0 ps_9tap();
    }
}

technique RESAMPLE_V9_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v9();
        PixelShader = compile ps_5_0 ps_9tap();
    }
}

technique RESAMPLE_H15_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h15();
        PixelShader = compile ps_5_0 ps_15tap();
    }
}

technique RESAMPLE_V15_RGBA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v15();
        PixelShader = compile ps_5_0 ps_15tap();
    }
}

technique BLIT_COLOR_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_blit_rgb();
    }
}

technique DOWNSAMPLE_2x2_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_2x2();
        PixelShader = compile ps_5_0 ps_2x2_rgb();
    }
}

technique DOWNSAMPLE_4x4_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_4x4();
        PixelShader = compile ps_5_0 ps_4x4_rgb();
    }
}

technique RESAMPLE_H7_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h7();
        PixelShader = compile ps_5_0 ps_7tap_rgb();
    }
}

technique RESAMPLE_V7_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v7();
        PixelShader = compile ps_5_0 ps_7tap_rgb();
    }
}

technique RESAMPLE_H9_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h9();
        PixelShader = compile ps_5_0 ps_9tap_rgb();
    }
}

technique RESAMPLE_V9_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v9();
        PixelShader = compile ps_5_0 ps_9tap_rgb();
    }
}

technique RESAMPLE_H15_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h15();
        PixelShader = compile ps_5_0 ps_15tap_rgb();
    }
}

technique RESAMPLE_V15_RGB
{
    pass P0
    {
        AlphaBlendEnable = false;
        ColorWriteEnable = 7;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v15();
        PixelShader = compile ps_5_0 ps_15tap_rgb();
    }
}
