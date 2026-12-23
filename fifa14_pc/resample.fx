// resample.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 screen_info : pfx_common;
float4 camera_info : pfx_common;

texture depthmap_texture : textures < string scope = "material"; >;
sampler2D depthmap_sampler : textures < string Texture = "depthmap_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <depthmap_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture depthmap_point_texture : textures < string scope = "material"; >;
sampler2D depthmap_pointsampler : textures < string Texture = "depthmap_point_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <depthmap_point_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

texture frame_buffer_texture : textures < string scope = "material"; >;
sampler2D frame_buffer_sampler : textures < string Texture = "frame_buffer_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <frame_buffer_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture frame_buffer_pointtexture : textures < string scope = "material"; >;
sampler2D frame_buffer_pointsampler : textures < string Texture = "frame_buffer_pointtexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <frame_buffer_pointtexture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

float postfx_blendfactor : pfx_common;
float4 LUMINANCE_VECTOR : pfx_common = { 0.2125f, 0.7154f, 0.0721f, 0.0f };

texture resample_texture : textures < string scope = "material"; >;
sampler2D resample_sampler : textures < string Texture = "resample_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <resample_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = Linear;
    MinFilter = Linear;
    MagFilter = Linear;
};

float4 sample_offset0 : pfx_resample;
float4 sample_offset1 : pfx_resample;
float4 sample_weight0 : pfx_resample;
float4 sample_weight1 : pfx_resample;
float2 uv_scale : pfx_resample = { 1.0f, 1.0f };
float4 uv_scale_offset : pfx_resample = { 1.0f, 1.0f, 0.0f, 0.0f };

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
};

// full screen quad: xy = position, zw = uv
VS_OUTPUT vs_main(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = quad.zw;
    return OUT;
}

VS_OUTPUT vs_scale(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = uv_scale * quad.zw;
    return OUT;
}

VS_OUTPUT vs_scale_offset(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = quad.zw * uv_scale_offset.xy + uv_scale_offset.zw;
    return OUT;
}

float4 ps_blit(VS_OUTPUT IN) : COLOR
{
    return tex2D(resample_sampler, IN.uv);
}

float4 ps_blit_rgb(VS_OUTPUT IN) : COLOR
{
    return float4(tex2D(resample_sampler, IN.uv).xyz, 1.0f);
}

// one mip level sharper
float4 ps_blit_bias(VS_OUTPUT IN) : COLOR
{
    return tex2Dbias(resample_sampler, float4(IN.uv, 0.0f, -1.0f));
}

// ---- 2 x 2 and 4 x 4 samples with equal weights, two uv per interpolator
struct VS_OUTPUT_2x2
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
};

struct VS_OUTPUT_4x4
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float4 uv3 : TEXCOORD3;
    float4 uv4 : TEXCOORD4;
    float4 uv5 : TEXCOORD5;
    float4 uv6 : TEXCOORD6;
    float4 uv7 : TEXCOORD7;
};

VS_OUTPUT_2x2 vs_2x2(float4 quad : POSITION)
{
    VS_OUTPUT_2x2 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 a = quad.zw - sample_offset0.xy;
    float2 b = quad.zw + sample_offset0.xy;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    return OUT;
}

VS_OUTPUT_4x4 vs_4x4(float4 quad : POSITION)
{
    VS_OUTPUT_4x4 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float4 a = quad.zwzw - sample_offset0.zwxy;
    float4 b = quad.zwzw + sample_offset0.xyzw;
    OUT.uv0 = float4(a.x, a.y, a.z, a.y);
    OUT.uv1 = float4(a.x, a.w, a.z, a.w);
    OUT.uv2 = float4(b.x, a.y, b.z, a.y);
    OUT.uv3 = float4(b.x, a.w, b.z, a.w);
    OUT.uv4 = float4(a.x, b.y, a.z, b.y);
    OUT.uv5 = float4(a.x, b.w, a.z, b.w);
    OUT.uv6 = float4(b.x, b.y, b.z, b.y);
    OUT.uv7 = float4(b.x, b.w, b.z, b.w);
    return OUT;
}

float4 downsample_2x2(VS_OUTPUT_2x2 IN)
{
    float4 sum = tex2D(resample_sampler, IN.uv0.xy);
    sum += tex2D(resample_sampler, IN.uv0.zw);
    sum += tex2D(resample_sampler, IN.uv1.xy);
    sum += tex2D(resample_sampler, IN.uv1.zw);
    return sum * (1.0f / 4.0f);
}

float4 downsample_4x4(VS_OUTPUT_4x4 IN)
{
    float4 sum = tex2D(resample_sampler, IN.uv0.xy);
    sum += tex2D(resample_sampler, IN.uv0.zw);
    sum += tex2D(resample_sampler, IN.uv1.xy);
    sum += tex2D(resample_sampler, IN.uv1.zw);
    sum += tex2D(resample_sampler, IN.uv2.xy);
    sum += tex2D(resample_sampler, IN.uv2.zw);
    sum += tex2D(resample_sampler, IN.uv3.xy);
    sum += tex2D(resample_sampler, IN.uv3.zw);
    sum += tex2D(resample_sampler, IN.uv4.xy);
    sum += tex2D(resample_sampler, IN.uv4.zw);
    sum += tex2D(resample_sampler, IN.uv5.xy);
    sum += tex2D(resample_sampler, IN.uv5.zw);
    sum += tex2D(resample_sampler, IN.uv6.xy);
    sum += tex2D(resample_sampler, IN.uv6.zw);
    sum += tex2D(resample_sampler, IN.uv7.xy);
    sum += tex2D(resample_sampler, IN.uv7.zw);
    return sum * (1.0f / 16.0f);
}

float4 ps_2x2(VS_OUTPUT_2x2 IN) : COLOR
{
    return downsample_2x2(IN);
}

float4 ps_2x2_rgb(VS_OUTPUT_2x2 IN) : COLOR
{
    return float4(downsample_2x2(IN).xyz, 1.0f);
}

float4 ps_4x4(VS_OUTPUT_4x4 IN) : COLOR
{
    return downsample_4x4(IN);
}

float4 ps_4x4_rgb(VS_OUTPUT_4x4 IN) : COLOR
{
    return float4(downsample_4x4(IN).xyz, 1.0f);
}

// ---- weighted filters with 7, 9 and 15 samples, horizontal (h) and vertical (v)
struct VS_OUTPUT_7
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float2 uv3 : TEXCOORD3;
};

struct VS_OUTPUT_9
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float4 uv3 : TEXCOORD3;
    float2 uv4 : TEXCOORD4;
};

struct VS_OUTPUT_15
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float4 uv3 : TEXCOORD3;
    float4 uv4 : TEXCOORD4;
    float4 uv5 : TEXCOORD5;
    float4 uv6 : TEXCOORD6;
    float2 uv7 : TEXCOORD7;
};

VS_OUTPUT_7 vs_h7(float4 quad : POSITION)
{
    VS_OUTPUT_7 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x - sample_offset0.w, uv.y, uv.x - sample_offset0.z, uv.y);
    OUT.uv1 = float4(uv.x - sample_offset0.y, uv.y, uv.x + sample_offset0.x, uv.y);
    OUT.uv2 = float4(uv.x + sample_offset0.y, uv.y, uv.x + sample_offset0.z, uv.y);
    OUT.uv3 = float2(uv.x + sample_offset0.w, uv.y);
    return OUT;
}

VS_OUTPUT_7 vs_v7(float4 quad : POSITION)
{
    VS_OUTPUT_7 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_offset0.w, uv.x, uv.y - sample_offset0.z);
    OUT.uv1 = float4(uv.x, uv.y - sample_offset0.y, uv.x, uv.y + sample_offset0.x);
    OUT.uv2 = float4(uv.x, uv.y + sample_offset0.y, uv.x, uv.y + sample_offset0.z);
    OUT.uv3 = float2(uv.x, uv.y + sample_offset0.w);
    return OUT;
}

VS_OUTPUT_9 vs_h9(float4 quad : POSITION)
{
    VS_OUTPUT_9 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x - sample_offset1.x, uv.y, uv.x - sample_offset0.w, uv.y);
    OUT.uv1 = float4(uv.x - sample_offset0.z, uv.y, uv.x - sample_offset0.y, uv.y);
    OUT.uv2 = float4(uv.x + sample_offset0.x, uv.y, uv.x + sample_offset0.y, uv.y);
    OUT.uv3 = float4(uv.x + sample_offset0.z, uv.y, uv.x + sample_offset0.w, uv.y);
    OUT.uv4 = float2(uv.x + sample_offset1.x, uv.y);
    return OUT;
}

VS_OUTPUT_9 vs_v9(float4 quad : POSITION)
{
    VS_OUTPUT_9 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_offset1.x, uv.x, uv.y - sample_offset0.w);
    OUT.uv1 = float4(uv.x, uv.y - sample_offset0.z, uv.x, uv.y - sample_offset0.y);
    OUT.uv2 = float4(uv.x, uv.y + sample_offset0.x, uv.x, uv.y + sample_offset0.y);
    OUT.uv3 = float4(uv.x, uv.y + sample_offset0.z, uv.x, uv.y + sample_offset0.w);
    OUT.uv4 = float2(uv.x, uv.y + sample_offset1.x);
    return OUT;
}

VS_OUTPUT_15 vs_h15(float4 quad : POSITION)
{
    VS_OUTPUT_15 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x - sample_offset1.w, uv.y, uv.x - sample_offset1.z, uv.y);
    OUT.uv1 = float4(uv.x - sample_offset1.y, uv.y, uv.x - sample_offset1.x, uv.y);
    OUT.uv2 = float4(uv.x - sample_offset0.w, uv.y, uv.x - sample_offset0.z, uv.y);
    OUT.uv3 = float4(uv.x - sample_offset0.y, uv.y, uv.x + sample_offset0.x, uv.y);
    OUT.uv4 = float4(uv.x + sample_offset0.y, uv.y, uv.x + sample_offset0.z, uv.y);
    OUT.uv5 = float4(uv.x + sample_offset0.w, uv.y, uv.x + sample_offset1.x, uv.y);
    OUT.uv6 = float4(uv.x + sample_offset1.y, uv.y, uv.x + sample_offset1.z, uv.y);
    OUT.uv7 = float2(uv.x + sample_offset1.w, uv.y);
    return OUT;
}

VS_OUTPUT_15 vs_v15(float4 quad : POSITION)
{
    VS_OUTPUT_15 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_offset1.w, uv.x, uv.y - sample_offset1.z);
    OUT.uv1 = float4(uv.x, uv.y - sample_offset1.y, uv.x, uv.y - sample_offset1.x);
    OUT.uv2 = float4(uv.x, uv.y - sample_offset0.w, uv.x, uv.y - sample_offset0.z);
    OUT.uv3 = float4(uv.x, uv.y - sample_offset0.y, uv.x, uv.y + sample_offset0.x);
    OUT.uv4 = float4(uv.x, uv.y + sample_offset0.y, uv.x, uv.y + sample_offset0.z);
    OUT.uv5 = float4(uv.x, uv.y + sample_offset0.w, uv.x, uv.y + sample_offset1.x);
    OUT.uv6 = float4(uv.x, uv.y + sample_offset1.y, uv.x, uv.y + sample_offset1.z);
    OUT.uv7 = float2(uv.x, uv.y + sample_offset1.w);
    return OUT;
}

float4 resample_7(VS_OUTPUT_7 IN)
{
    float4 sum = sample_weight0.w * tex2D(resample_sampler, IN.uv0.xy);
    sum += sample_weight0.z * tex2D(resample_sampler, IN.uv0.zw);
    sum += sample_weight0.y * tex2D(resample_sampler, IN.uv1.xy);
    sum += sample_weight0.x * tex2D(resample_sampler, IN.uv1.zw);
    sum += sample_weight0.y * tex2D(resample_sampler, IN.uv2.xy);
    sum += sample_weight0.z * tex2D(resample_sampler, IN.uv2.zw);
    sum += sample_weight0.w * tex2D(resample_sampler, IN.uv3);
    return sum;
}

float4 ps_7tap(VS_OUTPUT_7 IN) : COLOR
{
    return resample_7(IN);
}

float4 ps_7tap_rgb(VS_OUTPUT_7 IN) : COLOR
{
    return float4(resample_7(IN).xyz, 1.0f);
}

float4 resample_9(VS_OUTPUT_9 IN)
{
    float4 sum = sample_weight1.x * tex2D(resample_sampler, IN.uv0.xy);
    sum += sample_weight0.w * tex2D(resample_sampler, IN.uv0.zw);
    sum += sample_weight0.z * tex2D(resample_sampler, IN.uv1.xy);
    sum += sample_weight0.y * tex2D(resample_sampler, IN.uv1.zw);
    sum += sample_weight0.x * tex2D(resample_sampler, IN.uv2.xy);
    sum += sample_weight0.y * tex2D(resample_sampler, IN.uv2.zw);
    sum += sample_weight0.z * tex2D(resample_sampler, IN.uv3.xy);
    sum += sample_weight0.w * tex2D(resample_sampler, IN.uv3.zw);
    sum += sample_weight1.x * tex2D(resample_sampler, IN.uv4);
    return sum;
}

float4 ps_9tap(VS_OUTPUT_9 IN) : COLOR
{
    return resample_9(IN);
}

float4 ps_9tap_rgb(VS_OUTPUT_9 IN) : COLOR
{
    return float4(resample_9(IN).xyz, 1.0f);
}

float4 resample_15(VS_OUTPUT_15 IN)
{
    float4 sum = sample_weight1.w * tex2D(resample_sampler, IN.uv0.xy);
    sum += sample_weight1.z * tex2D(resample_sampler, IN.uv0.zw);
    sum += sample_weight1.y * tex2D(resample_sampler, IN.uv1.xy);
    sum += sample_weight1.x * tex2D(resample_sampler, IN.uv1.zw);
    sum += sample_weight0.w * tex2D(resample_sampler, IN.uv2.xy);
    sum += sample_weight0.z * tex2D(resample_sampler, IN.uv2.zw);
    sum += sample_weight0.y * tex2D(resample_sampler, IN.uv3.xy);
    sum += sample_weight0.x * tex2D(resample_sampler, IN.uv3.zw);
    sum += sample_weight0.y * tex2D(resample_sampler, IN.uv4.xy);
    sum += sample_weight0.z * tex2D(resample_sampler, IN.uv4.zw);
    sum += sample_weight0.w * tex2D(resample_sampler, IN.uv5.xy);
    sum += sample_weight1.x * tex2D(resample_sampler, IN.uv5.zw);
    sum += sample_weight1.y * tex2D(resample_sampler, IN.uv6.xy);
    sum += sample_weight1.z * tex2D(resample_sampler, IN.uv6.zw);
    sum += sample_weight1.w * tex2D(resample_sampler, IN.uv7);
    return sum;
}

float4 ps_15tap(VS_OUTPUT_15 IN) : COLOR
{
    return resample_15(IN);
}

float4 ps_15tap_rgb(VS_OUTPUT_15 IN) : COLOR
{
    return float4(resample_15(IN).xyz, 1.0f);
}

#define PASS_STATES \
    ColorWriteEnable = 15; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique BLIT_COLOR_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_blit();
    }
}
technique BLIT_COLOR_RGBA_SCALETEXCOORD
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_scale();
        PixelShader = compile ps_3_0 ps_blit();
    }
}
technique BLIT_COLOR_RGBA_SCALEOFFSETTEXCOORD_BIAS
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_scale_offset();
        PixelShader = compile ps_3_0 ps_blit_bias();
    }
}
technique DOWNSAMPLE_2x2_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_2x2();
        PixelShader = compile ps_3_0 ps_2x2();
    }
}
technique DOWNSAMPLE_4x4_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_4x4();
        PixelShader = compile ps_3_0 ps_4x4();
    }
}
technique RESAMPLE_H7_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h7();
        PixelShader = compile ps_3_0 ps_7tap();
    }
}
technique RESAMPLE_V7_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v7();
        PixelShader = compile ps_3_0 ps_7tap();
    }
}
technique RESAMPLE_H9_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h9();
        PixelShader = compile ps_3_0 ps_9tap();
    }
}
technique RESAMPLE_V9_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v9();
        PixelShader = compile ps_3_0 ps_9tap();
    }
}
technique RESAMPLE_H15_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h15();
        PixelShader = compile ps_3_0 ps_15tap();
    }
}
technique RESAMPLE_V15_RGBA
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v15();
        PixelShader = compile ps_3_0 ps_15tap();
    }
}
#define PASS_STATES \
    ColorWriteEnable = 7; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique BLIT_COLOR_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_blit_rgb();
    }
}
technique DOWNSAMPLE_2x2_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_2x2();
        PixelShader = compile ps_3_0 ps_2x2_rgb();
    }
}
technique DOWNSAMPLE_4x4_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_4x4();
        PixelShader = compile ps_3_0 ps_4x4_rgb();
    }
}
technique RESAMPLE_H7_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h7();
        PixelShader = compile ps_3_0 ps_7tap_rgb();
    }
}
technique RESAMPLE_V7_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v7();
        PixelShader = compile ps_3_0 ps_7tap_rgb();
    }
}
technique RESAMPLE_H9_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h9();
        PixelShader = compile ps_3_0 ps_9tap_rgb();
    }
}
technique RESAMPLE_V9_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v9();
        PixelShader = compile ps_3_0 ps_9tap_rgb();
    }
}
technique RESAMPLE_H15_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h15();
        PixelShader = compile ps_3_0 ps_15tap_rgb();
    }
}
technique RESAMPLE_V15_RGB
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v15();
        PixelShader = compile ps_3_0 ps_15tap_rgb();
    }
}
