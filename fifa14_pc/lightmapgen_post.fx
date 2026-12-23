// lightmapgen_post.fx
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
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

float4 sample_offset0 : pfx_resample;
float4 sample_offset1 : pfx_resample;
float4 sample_weight0 : pfx_resample;
float4 sample_weight1 : pfx_resample;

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

// RGBM: colour / largest channel, alpha = largest channel
float4 encode_rgbm(float3 color)
{
    float m = max(color.x, max(color.y, color.z));
    return float4(m > 0.0f ? color / m : 0.0f, m);
}

// fills empty texels (alpha below 0.01) with the maximum of the eight neighbours
float4 ps_dilate(VS_OUTPUT IN) : COLOR
{
    float2 uv = IN.uv;
    float4 color = tex2D(resample_sampler, uv);
    if (color.w < 0.01f)
    {
        float2 o = sample_offset0.xy;
        float4 a = max(tex2D(resample_sampler, uv + o), tex2D(resample_sampler, uv + o * float2(-1.0f, 1.0f)));
        float4 b = max(tex2D(resample_sampler, uv + o * float2(1.0f, -1.0f)), tex2D(resample_sampler, uv - o));
        float4 corners = max(a, b);
        a = max(tex2D(resample_sampler, uv + o * float2(0.0f, 1.0f)), tex2D(resample_sampler, uv + o * float2(-1.0f, 0.0f)));
        b = max(tex2D(resample_sampler, uv + o * float2(0.0f, -1.0f)), tex2D(resample_sampler, uv + o * float2(1.0f, 0.0f)));
        float4 sides = max(a, b);
        color = max(corners, sides);
    }
    return color;
}

float4 ps_convert_rgbm(VS_OUTPUT IN) : COLOR
{
    return encode_rgbm(tex2D(resample_sampler, IN.uv).xyz);
}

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
    float4 uv7 : TEXCOORD7;
};

VS_OUTPUT_15 vs_h15(float4 quad : POSITION)
{
    VS_OUTPUT_15 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x - sample_offset1.z, uv.y, uv.x - sample_offset1.y, uv.y);
    OUT.uv1 = float4(uv.x - sample_offset1.x, uv.y, uv.x - sample_offset0.w, uv.y);
    OUT.uv2 = float4(uv.x - sample_offset0.z, uv.y, uv.x - sample_offset0.y, uv.y);
    OUT.uv3 = float4(uv.x - sample_offset0.x, uv.y, uv.x, uv.y);
    OUT.uv4 = float4(uv.x + sample_offset0.x, uv.y, uv.x + sample_offset0.y, uv.y);
    OUT.uv5 = float4(uv.x + sample_offset0.z, uv.y, uv.x + sample_offset0.w, uv.y);
    OUT.uv6 = float4(uv.x + sample_offset1.x, uv.y, uv.x + sample_offset1.y, uv.y);
    OUT.uv7 = float4(uv.x + sample_offset1.z, uv.y, 0.0f, 0.0f);
    return OUT;
}

VS_OUTPUT_15 vs_v15(float4 quad : POSITION)
{
    VS_OUTPUT_15 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_offset1.z, uv.x, uv.y - sample_offset1.y);
    OUT.uv1 = float4(uv.x, uv.y - sample_offset1.x, uv.x, uv.y - sample_offset0.w);
    OUT.uv2 = float4(uv.x, uv.y - sample_offset0.z, uv.x, uv.y - sample_offset0.y);
    OUT.uv3 = float4(uv.x, uv.y - sample_offset0.x, uv.x, uv.y);
    OUT.uv4 = float4(uv.x, uv.y + sample_offset0.x, uv.x, uv.y + sample_offset0.y);
    OUT.uv5 = float4(uv.x, uv.y + sample_offset0.z, uv.x, uv.y + sample_offset0.w);
    OUT.uv6 = float4(uv.x, uv.y + sample_offset1.x, uv.x, uv.y + sample_offset1.y);
    OUT.uv7 = float4(uv.x, uv.y + sample_offset1.z, 0.0f, 0.0f);
    return OUT;
}

// 15 samples; alpha = mask, samples behind a hole in the mask do not count
float4 masked(float2 uv, out float valid)
{
    float4 color = tex2D(resample_sampler, uv);
    valid = color.w - 0.01f >= 0.0f ? 1.0f : 0.0f;
    return float4(color.xyz, 1.0f);
}

float4 ps_15tap_mask(VS_OUTPUT_15 IN) : COLOR
{
    float4 c[15];
    float valid[15];
    c[0] = masked(IN.uv0.xy, valid[0]);
    c[1] = masked(IN.uv0.zw, valid[1]);
    c[2] = masked(IN.uv1.xy, valid[2]);
    c[3] = masked(IN.uv1.zw, valid[3]);
    c[4] = masked(IN.uv2.xy, valid[4]);
    c[5] = masked(IN.uv2.zw, valid[5]);
    c[6] = masked(IN.uv3.xy, valid[6]);
    c[7] = masked(IN.uv3.zw, valid[7]);
    c[8] = masked(IN.uv4.xy, valid[8]);
    c[9] = masked(IN.uv4.zw, valid[9]);
    c[10] = masked(IN.uv5.xy, valid[10]);
    c[11] = masked(IN.uv5.zw, valid[11]);
    c[12] = masked(IN.uv6.xy, valid[12]);
    c[13] = masked(IN.uv6.zw, valid[13]);
    c[14] = masked(IN.uv7.xy, valid[14]);

    // from the centre to both sides
    int i;
    for (i = 6; i >= 0; i--)
        valid[i] *= valid[i + 1];
    for (i = 8; i < 15; i++)
        valid[i] *= valid[i - 1];

    float4 sum = c[1] * (valid[1] * sample_weight1.z) + c[0] * (valid[0] * sample_weight1.w);
    sum += c[2] * (valid[2] * sample_weight1.y);
    sum += c[3] * (valid[3] * sample_weight1.x);
    sum += c[4] * (valid[4] * sample_weight0.w);
    sum += c[5] * (valid[5] * sample_weight0.z);
    sum += c[6] * (valid[6] * sample_weight0.y);
    sum += c[7] * (valid[7] * sample_weight0.x);
    sum += c[8] * (valid[8] * sample_weight0.y);
    sum += c[9] * (valid[9] * sample_weight0.z);
    sum += c[10] * (valid[10] * sample_weight0.w);
    sum += c[11] * (valid[11] * sample_weight1.x);
    sum += c[12] * (valid[12] * sample_weight1.y);
    sum += c[13] * (valid[13] * sample_weight1.z);
    sum += c[14] * (valid[14] * sample_weight1.w);

    float4 result = 0.0f;
    if (sum.w >= 0.01f)
    {
        result.xyz = sum.xyz / sum.w;
        result.w = 1.0f;
    }
    return result;
}

#define PASS_STATES \
    ColorWriteEnable = 15; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique BLIT_DILATE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_dilate();
    }
}
technique BLIT_CONVERT_RGBM
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_convert_rgbm();
    }
}
technique RESAMPLE_H15_RGBA_MASK
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_h15();
        PixelShader = compile ps_3_0 ps_15tap_mask();
    }
}
technique RESAMPLE_V15_RGBA_MASK
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_v15();
        PixelShader = compile ps_3_0 ps_15tap_mask();
    }
}
