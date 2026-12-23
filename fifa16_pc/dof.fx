// dof.fx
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

Texture2D dof_blur0_texture;

SamplerState dof_blur0_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur1_texture;

SamplerState dof_blur1_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur2_texture;

SamplerState dof_blur2_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D dof_blur3_texture;

SamplerState dof_blur3_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 dof_coeff_phy : pfx_dof = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 dof_coeff : pfx_dof = { 0.0f, 1.0f, 0.0f, 0.0f };
float dof_cutoff : pfx_dof = 0.0f;
float2 dof_coc : pfx_dof = { 0.3f, 0.3f };
float4 dof_kernel : pfx_dof = { 0.8f, 0.4f, 0.2f, 0.1f };
float dof_edgepower : pfx_dof = 0.5f;
int dof_debugswitch : pfx_dof = 0;

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT_BLUR
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float2 uv3 : TEXCOORD3;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_4
{
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_quad(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// seven samples, horizontal (h) and vertical (v)
VS_OUTPUT_BLUR vs_blur_h(VS_INPUT IN)
{
    VS_OUTPUT_BLUR OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x - screen_info.x * 3.0f, uv.y, uv.x - screen_info.x * 2.0f, uv.y);
    OUT.uv1 = float4(uv.x - screen_info.x, uv.y, uv.x, uv.y);
    OUT.uv2 = float4(uv.x + screen_info.x, uv.y, uv.x + screen_info.x * 2.0f, uv.y);
    OUT.uv3 = float2(uv.x + screen_info.x * 3.0f, uv.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

VS_OUTPUT_BLUR vs_blur_v(VS_INPUT IN)
{
    VS_OUTPUT_BLUR OUT;
    float2 uv = IN.position.zw;
    OUT.uv0 = float4(uv.x, uv.y - screen_info.y * 3.0f, uv.x, uv.y - screen_info.y * 2.0f);
    OUT.uv1 = float4(uv.x, uv.y - screen_info.y, uv.x, uv.y);
    OUT.uv2 = float4(uv.x, uv.y + screen_info.y, uv.x, uv.y + screen_info.y * 2.0f);
    OUT.uv3 = float2(uv.x, uv.y + screen_info.y * 3.0f);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// uv of four samples around the pixel, two per interpolator
VS_OUTPUT_4 vs_2x2(VS_INPUT IN)
{
    VS_OUTPUT_4 OUT;
    float2 a = IN.position.zw - screen_info.xy * 0.5f;
    float2 b = IN.position.zw + screen_info.xy * 0.5f;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// only samples with a blur amount (alpha) above dof_cutoff count
void add_sample(inout float4 sum, inout float total, float4 color, float weight)
{
    weight = color.w > dof_cutoff ? weight : 0.0f;
    sum += color * weight;
    total += weight;
}

float4 ps_blur(VS_OUTPUT_BLUR IN) : SV_Target
{
    float4 sum = 0.0f;
    float total = 0.0f;
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv0.xy), dof_kernel.w);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv0.zw), dof_kernel.z);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv1.xy), dof_kernel.y);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv1.zw), dof_kernel.x);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv2.xy), dof_kernel.y);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv2.zw), dof_kernel.z);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv3), dof_kernel.w);
    return total > 0.0f ? sum / total : 0.0f;
}

float4 ps_downsample(VS_OUTPUT_4 IN) : SV_Target
{
    float4 sum = 0.0f;
    float total = 0.0f;
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv0.xy), 1.0f);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv0.zw), 1.0f);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv1.xy), 1.0f);
    add_sample(sum, total, frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv1.zw), 1.0f);
    return total > 0.0f ? sum / total : 0.0f;
}

float4 ps_compute(VS_OUTPUT_4 IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy * 2;
    int2 pixel1 = pixel + int2(1, 0);
    int2 pixel2 = pixel + int2(0, 1);
    int2 pixel3 = pixel + int2(1, 1);
    float4 depth;
    depth.x = depthmap_point_texture.Load(int3(pixel, 0)).x;
    depth.y = depthmap_point_texture.Load(int3(pixel1, 0)).x;
    depth.z = depthmap_point_texture.Load(int3(pixel2, 0)).x;
    depth.w = depthmap_point_texture.Load(int3(pixel3, 0)).x;

    // dof_coeff: xz = scale and offset of one side, yw = of the other side
    float4 dist = camera_info.x / (depth - camera_info.y);
    float4 coc = saturate(dist * dof_coeff.x + dof_coeff.z) * dof_coc.x + saturate(dist * dof_coeff.y + dof_coeff.w) * dof_coc.y;

    // alpha = blur amount
    float4 s0 = float4(frame_buffer_pointtexture.Load(int3(pixel, 0)).xyz, coc.x);
    float4 s1 = float4(frame_buffer_pointtexture.Load(int3(pixel1, 0)).xyz, coc.y);
    float4 s2 = float4(frame_buffer_pointtexture.Load(int3(pixel2, 0)).xyz, coc.z);
    float4 s3 = float4(frame_buffer_pointtexture.Load(int3(pixel3, 0)).xyz, coc.w);
    float4 w = coc <= dof_cutoff ? 0.0f : 1.0f;
    float4 sum = w.x * s0 + w.y * s1 + w.z * s2 + w.w * s3;
    float total = w.x + w.y + w.z + w.w;
    return total > 0.0f ? sum / total : 0.0f;
}

float4 ps_compute_phy(VS_OUTPUT_4 IN) : SV_Target
{
    int2 pixel = (int2)IN.position.xy * 2;
    int2 pixel1 = pixel + int2(1, 0);
    int2 pixel2 = pixel + int2(0, 1);
    int2 pixel3 = pixel + int2(1, 1);
    float4 depth;
    depth.x = depthmap_point_texture.Load(int3(pixel, 0)).x;
    depth.y = depthmap_point_texture.Load(int3(pixel1, 0)).x;
    depth.z = depthmap_point_texture.Load(int3(pixel2, 0)).x;
    depth.w = depthmap_point_texture.Load(int3(pixel3, 0)).x;

    float4 coc = clamp(abs(dof_coeff_phy.x - dof_coeff_phy.y * depth) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);

    // alpha = blur amount
    float4 s0 = float4(frame_buffer_pointtexture.Load(int3(pixel, 0)).xyz, coc.x);
    float4 s1 = float4(frame_buffer_pointtexture.Load(int3(pixel1, 0)).xyz, coc.y);
    float4 s2 = float4(frame_buffer_pointtexture.Load(int3(pixel2, 0)).xyz, coc.z);
    float4 s3 = float4(frame_buffer_pointtexture.Load(int3(pixel3, 0)).xyz, coc.w);
    float4 w = coc <= dof_cutoff ? 0.0f : 1.0f;
    float4 sum = w.x * s0 + w.y * s1 + w.z * s2 + w.w * s3;
    float total = w.x + w.y + w.z + w.w;
    return total > 0.0f ? sum / total : 0.0f;
}

// blends from one blur level to the next
float4 blur_weights(float amount)
{
    return saturate((amount - float4(0.75f, 0.5f, 0.25f, 0.0f)) * 4.0f);
}

float4 ps_combine(VS_OUTPUT IN) : SV_Target
{
    float depth = depthmap_point_texture.Load(int3(IN.position.xy, 0)).x;
    float dist = camera_info.x / (depth - camera_info.y);
    float2 coc = saturate(dist * dof_coeff.xy + dof_coeff.zw) * dof_coc;
    float4 t = blur_weights(saturate(coc.x + coc.y));

    float4 result = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv);
    float3 blur = lerp(dof_blur2_texture.Sample(dof_blur2_sampler, IN.uv).xyz, dof_blur3_texture.Sample(dof_blur3_sampler, IN.uv).xyz, t.x);
    blur = lerp(dof_blur1_texture.Sample(dof_blur1_sampler, IN.uv).xyz, blur, t.y);
    blur = lerp(dof_blur0_texture.Sample(dof_blur0_sampler, IN.uv).xyz, blur, t.z);
    result.xyz = lerp(result.xyz, blur, t.w);
    return result;
}

// centre of the highest blur level in use
float blur_level(float4 t)
{
    float4 level = t <= 0.0f ? 0.0f : float4(0.875f, 0.625f, 0.375f, 0.125f);
    return max(max(level.x, level.y), max(level.z, level.w));
}

float4 ps_combine_phy(VS_OUTPUT IN) : SV_Target
{
    float depth = depthmap_point_texture.Load(int3(IN.position.xy, 0)).x;
    float signedCoc = dof_coeff_phy.x - dof_coeff_phy.y * depth;
    float side = signedCoc >= 0.0f ? 1.0f : -1.0f;
    float coc = clamp(abs(signedCoc) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);
    coc *= 0.9f + 0.1f * side;

    float4 blur0 = dof_blur0_texture.Sample(dof_blur0_sampler, IN.uv);
    float4 blur1 = dof_blur1_texture.Sample(dof_blur1_sampler, IN.uv);
    float4 blur2 = dof_blur2_texture.Sample(dof_blur2_sampler, IN.uv);
    float4 blur3 = dof_blur3_texture.Sample(dof_blur3_sampler, IN.uv);
    float4 color = frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv);

    // blurred with the blur amount of this pixel
    float4 t = blur_weights(coc);
    float4 blurred = lerp(blur2, blur3, t.x);
    blurred = lerp(blur1, blurred, t.y);
    blurred = lerp(blur0, blurred, t.z);
    blurred = lerp(float4(color.xyz, coc), blurred, t.w);

    // blurred again with the amount corrected by that of the neighbourhood
    float coc2 = saturate(coc - side * dof_edgepower * (coc - blurred.w));
    float4 t2 = blur_weights(coc2);
    float3 blurred2 = lerp(blur2.xyz, blur3.xyz, t2.x);
    blurred2 = lerp(blur1.xyz, blurred2, t2.y);
    blurred2 = lerp(blur0.xyz, blurred2, t2.z);
    blurred2 = lerp(color.xyz, blurred2, t2.w);

    float mix = saturate(side / (abs(blur_level(t) - blur_level(t2)) + 0.25f) * (coc - coc2));
    return float4(lerp(blurred2, blurred.xyz, mix), color.w);
}

float4 ps_combine_phy_debug(VS_OUTPUT IN) : SV_Target
{
    return frame_buffer_pointtexture.Sample(frame_buffer_pointsampler, IN.uv);
}

technique DOF_BLURH
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_blur_h();
        PixelShader = compile ps_5_0 ps_blur();
    }
}

technique DOF_BLURV
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_blur_v();
        PixelShader = compile ps_5_0 ps_blur();
    }
}

technique DOF_DOWNSAMPLE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_2x2();
        PixelShader = compile ps_5_0 ps_downsample();
    }
}

technique DOF_COMPUTE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_2x2();
        PixelShader = compile ps_5_0 ps_compute();
    }
}

technique DOF_COMPUTE_PHY
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_2x2();
        PixelShader = compile ps_5_0 ps_compute_phy();
    }
}

technique DOF_COMBINE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_quad();
        PixelShader = compile ps_5_0 ps_combine();
    }
}

technique DOF_COMBINE_PHY
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_quad();
        PixelShader = compile ps_5_0 ps_combine_phy();
    }
}

technique DOF_COMBINE_PHY_DEBUG
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_quad();
        PixelShader = compile ps_5_0 ps_combine_phy_debug();
    }
}
