// lightmapgen_post.fx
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

Texture2D resample_texture_0;
Texture2D resample_texture_1;

SamplerState resample_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D idmap_texture;

SamplerState idmap_sampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 sample_offset0 : pfx_resample = { 0.0f, 0.0f, 0.0f, 0.0f };
float4 sample_offset1 : pfx_resample = { 0.0f, 0.0f, 0.0f, 0.0f };
float4 sample_weight0 : pfx_resample = { 0.0f, 0.0f, 0.0f, 0.0f };
float4 sample_weight1 : pfx_resample = { 0.0f, 0.0f, 0.0f, 0.0f };

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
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
    float4 uv7 : TEXCOORD7;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_15 vs_h15(VS_INPUT IN)
{
    VS_OUTPUT_15 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x - sample_offset1.z, uv.y, uv.x - sample_offset1.y, uv.y);
    OUT.uv1 = float4(uv.x - sample_offset1.x, uv.y, uv.x - sample_offset0.w, uv.y);
    OUT.uv2 = float4(uv.x - sample_offset0.z, uv.y, uv.x - sample_offset0.y, uv.y);
    OUT.uv3 = float4(uv.x - sample_offset0.x, uv.y, uv.x, uv.y);
    OUT.uv4 = float4(uv.x + sample_offset0.x, uv.y, uv.x + sample_offset0.y, uv.y);
    OUT.uv5 = float4(uv.x + sample_offset0.z, uv.y, uv.x + sample_offset0.w, uv.y);
    OUT.uv6 = float4(uv.x + sample_offset1.x, uv.y, uv.x + sample_offset1.y, uv.y);
    OUT.uv7 = float4(uv.x + sample_offset1.z, uv.y, 0.0f, 0.0f);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_15 vs_v15(VS_INPUT IN)
{
    VS_OUTPUT_15 OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x, uv.y - sample_offset1.z, uv.x, uv.y - sample_offset1.y);
    OUT.uv1 = float4(uv.x, uv.y - sample_offset1.x, uv.x, uv.y - sample_offset0.w);
    OUT.uv2 = float4(uv.x, uv.y - sample_offset0.z, uv.x, uv.y - sample_offset0.y);
    OUT.uv3 = float4(uv.x, uv.y - sample_offset0.x, uv.x, uv.y);
    OUT.uv4 = float4(uv.x, uv.y + sample_offset0.x, uv.x, uv.y + sample_offset0.y);
    OUT.uv5 = float4(uv.x, uv.y + sample_offset0.z, uv.x, uv.y + sample_offset0.w);
    OUT.uv6 = float4(uv.x, uv.y + sample_offset1.x, uv.x, uv.y + sample_offset1.y);
    OUT.uv7 = float4(uv.x, uv.y + sample_offset1.z, 0.0f, 0.0f);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// fills empty texels with the maximum of the eight neighbours, only from the same object (idmap_texture)
float4 ps_dilate(VS_OUTPUT IN) : SV_TARGET
{
    float4 color = resample_texture_0.Sample(resample_sampler, IN.uv);
    bool empty = color.w == 0.0f;
    float2 o = sample_offset0.xy;
    float4 c0 = resample_texture_0.Sample(resample_sampler, IN.uv + o);
    float4 c1 = resample_texture_0.Sample(resample_sampler, IN.uv + o * float2(-1.0f, 1.0f));
    float4 c2 = resample_texture_0.Sample(resample_sampler, IN.uv + o * float2(1.0f, -1.0f));
    float4 c3 = resample_texture_0.Sample(resample_sampler, IN.uv - o);
    float id0 = idmap_texture.Sample(idmap_sampler, IN.uv + o).x;
    float id1 = idmap_texture.Sample(idmap_sampler, IN.uv + o * float2(-1.0f, 1.0f)).x;
    float id2 = idmap_texture.Sample(idmap_sampler, IN.uv + o * float2(1.0f, -1.0f)).x;
    float id3 = idmap_texture.Sample(idmap_sampler, IN.uv - o).x;
    float4 c4 = resample_texture_0.Sample(resample_sampler, IN.uv + o * float2(0.0f, 1.0f));
    float4 c5 = resample_texture_0.Sample(resample_sampler, IN.uv + o * float2(-1.0f, 0.0f));
    float4 c6 = resample_texture_0.Sample(resample_sampler, IN.uv + o * float2(0.0f, -1.0f));
    float4 c7 = resample_texture_0.Sample(resample_sampler, IN.uv + o * float2(1.0f, 0.0f));
    float id4 = idmap_texture.Sample(idmap_sampler, IN.uv + o * float2(0.0f, 1.0f)).x;
    float id5 = idmap_texture.Sample(idmap_sampler, IN.uv + o * float2(-1.0f, 0.0f)).x;
    float id6 = idmap_texture.Sample(idmap_sampler, IN.uv + o * float2(0.0f, -1.0f)).x;
    float id7 = idmap_texture.Sample(idmap_sampler, IN.uv + o * float2(1.0f, 0.0f)).x;

    [branch] if (empty)
    {
        float id = idmap_texture.Sample(idmap_sampler, IN.uv).x;
        float same0 = id0 == id;
        float same1 = id1 == id;
        float same2 = id2 == id;
        float same3 = id3 == id;
        float4 corners = max(max(c0 * same0, c1 * same1), max(c2 * same2, c3 * same3));
        same0 = id4 == id;
        same1 = id5 == id;
        same2 = id6 == id;
        same3 = id7 == id;
        float4 sides = max(max(c4 * same0, c5 * same1), max(c6 * same2, c7 * same3));
        color = max(corners, sides);
    }
    return color;
}

// RGBM: colour / largest channel, alpha = largest channel
float4 ps_convert_rgbm(VS_OUTPUT IN) : SV_TARGET
{
    float3 color = resample_texture_0.Sample(resample_sampler, IN.uv).xyz;
    float m = max(color.x, max(color.y, color.z));
    return float4(color * (m > 0.0f ? 1.0f / m : 0.0f), m);
}

// the light map is stored as square root
float4 sample_light(float2 uv)
{
    float4 color = resample_texture_0.Sample(resample_sampler, uv);
    return color * color;
}

// 15 samples, samples behind an empty texel (alpha 0) do not count
float4 ps_15tap_mask(VS_OUTPUT_15 IN) : SV_TARGET
{
    float4 c[15];
    c[0] = sample_light(IN.uv0.xy);
    c[1] = sample_light(IN.uv0.zw);
    c[2] = sample_light(IN.uv1.xy);
    c[3] = sample_light(IN.uv1.zw);
    c[4] = sample_light(IN.uv2.xy);
    c[5] = sample_light(IN.uv2.zw);
    c[6] = sample_light(IN.uv3.xy);
    c[7] = sample_light(IN.uv3.zw);
    c[8] = sample_light(IN.uv4.xy);
    c[9] = sample_light(IN.uv4.zw);
    c[10] = sample_light(IN.uv5.xy);
    c[11] = sample_light(IN.uv5.zw);
    c[12] = sample_light(IN.uv6.xy);
    c[13] = sample_light(IN.uv6.zw);
    c[14] = sample_light(IN.uv7.xy);

    float valid[15];
    int i;
    for (i = 0; i < 15; i++)
        valid[i] = c[i].w == 0.0f ? 0.0f : 1.0f;

    // from the centre to both sides; the compiler groups the products differently if the first two are multiplied too
    valid[6] = c[6].w == 0.0f ? 0.0f : valid[7];
    valid[5] = c[5].w == 0.0f ? 0.0f : valid[6];
    for (i = 4; i >= 0; i--)
        valid[i] *= valid[i + 1];
    valid[8] = c[8].w == 0.0f ? 0.0f : valid[7];
    valid[9] = c[9].w == 0.0f ? 0.0f : valid[8];
    for (i = 10; i < 15; i++)
        valid[i] *= valid[i - 1];

    float weight[15] = {
        sample_weight1.w, sample_weight1.z, sample_weight1.y, sample_weight1.x, sample_weight0.w, sample_weight0.z, sample_weight0.y, sample_weight0.x,
        sample_weight0.y, sample_weight0.z, sample_weight0.w, sample_weight1.x, sample_weight1.y, sample_weight1.z, sample_weight1.w
    };
    for (i = 7; i >= 0; i--)
        weight[i] *= valid[i];
    for (i = 8; i < 15; i++)
        weight[i] *= valid[i];

    float4 sum = 0.0f;
    float total = 0.0f;
    for (i = 0; i < 15; i++)
    {
        sum += c[i] * weight[i];
        total += weight[i];
    }
    return total == 0.0f ? 0.0f : sqrt(sum / total);
}

technique BLIT_DILATE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_dilate();
    }
}

technique BLIT_CONVERT_RGBM
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_convert_rgbm();
    }
}

technique RESAMPLE_H15_RGBA_MASK
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_h15();
        PixelShader = compile ps_5_0 ps_15tap_mask();
    }
}

technique RESAMPLE_V15_RGBA_MASK
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_v15();
        PixelShader = compile ps_5_0 ps_15tap_mask();
    }
}
