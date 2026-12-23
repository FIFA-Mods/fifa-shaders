// dof.fx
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

texture dof_blur0_texture : textures < string scope = "material"; >;
sampler2D dof_blur0_sampler : textures < string Texture = "dof_blur0_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <dof_blur0_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture dof_blur1_texture : textures < string scope = "material"; >;
sampler2D dof_blur1_sampler : textures < string Texture = "dof_blur1_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <dof_blur1_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture dof_blur2_texture : textures < string scope = "material"; >;
sampler2D dof_blur2_sampler : textures < string Texture = "dof_blur2_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <dof_blur2_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture dof_blur3_texture : textures < string scope = "material"; >;
sampler2D dof_blur3_sampler : textures < string Texture = "dof_blur3_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <dof_blur3_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

float4 dof_coeff_phy : pfx_dof = { 0.0f, 0.0f, 0.0f, 1.0f };
float4 dof_coeff : pfx_dof = { 0.0f, 1.0f, 0.0f, 0.0f };
float dof_cutoff : pfx_dof;
float2 dof_coc : pfx_dof = { 0.3f, 0.3f };
float4 dof_kernel : pfx_dof = { 0.8f, 0.4f, 0.2f, 0.1f };
float dof_edgepower : pfx_dof = 0.5f;
int dof_debugswitch : pfx_dof;

struct VS_OUTPUT_BLUR
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
    float4 uv2 : TEXCOORD2;
    float2 uv3 : TEXCOORD3;
};

struct VS_OUTPUT_4
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
};

// full screen quad: xy = position, zw = uv
VS_OUTPUT vs_quad(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = quad.zw;
    return OUT;
}

// seven samples, horizontal (h) and vertical (v)
VS_OUTPUT_BLUR vs_blur_h(float4 quad : POSITION)
{
    VS_OUTPUT_BLUR OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x - screen_info.x * 3.0f, uv.y, uv.x - screen_info.x * 2.0f, uv.y);
    OUT.uv1 = float4(uv.x - screen_info.x, uv.y, uv.x, uv.y);
    OUT.uv2 = float4(uv.x + screen_info.x, uv.y, uv.x + screen_info.x * 2.0f, uv.y);
    OUT.uv3 = float2(uv.x + screen_info.x * 3.0f, uv.y);
    return OUT;
}

VS_OUTPUT_BLUR vs_blur_v(float4 quad : POSITION)
{
    VS_OUTPUT_BLUR OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 uv = quad.zw;
    OUT.uv0 = float4(uv.x, uv.y - screen_info.y * 3.0f, uv.x, uv.y - screen_info.y * 2.0f);
    OUT.uv1 = float4(uv.x, uv.y - screen_info.y, uv.x, uv.y);
    OUT.uv2 = float4(uv.x, uv.y + screen_info.y, uv.x, uv.y + screen_info.y * 2.0f);
    OUT.uv3 = float2(uv.x, uv.y + screen_info.y * 3.0f);
    return OUT;
}

// four samples around the pixel, two uv per interpolator
VS_OUTPUT_4 vs_2x2(float4 quad : POSITION)
{
    VS_OUTPUT_4 OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 a = quad.zw - screen_info.xy * 0.5f;
    float2 b = quad.zw + screen_info.xy * 0.5f;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    return OUT;
}

// only samples with a blur amount (alpha) above dof_cutoff count
void add_sample(inout float4 sum, inout float total, float4 color, float weight)
{
    weight = color.w > dof_cutoff ? weight : 0.0f;
    sum += color * weight;
    total += weight;
}

float4 ps_blur(VS_OUTPUT_BLUR IN) : COLOR
{
    float4 sum = 0.0f;
    float total = 0.0f;
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv0.xy), dof_kernel.w);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv0.zw), dof_kernel.z);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv1.xy), dof_kernel.y);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv1.zw), dof_kernel.x);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv2.xy), dof_kernel.y);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv2.zw), dof_kernel.z);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv3), dof_kernel.w);
    return total > 0.0f ? sum / total : 0.0f;
}

float4 ps_downsample(VS_OUTPUT_4 IN) : COLOR
{
    float4 sum = 0.0f;
    float total = 0.0f;
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv0.xy), 1.0f);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv0.zw), 1.0f);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv1.xy), 1.0f);
    add_sample(sum, total, tex2D(frame_buffer_pointsampler, IN.uv1.zw), 1.0f);
    return total > 0.0f ? sum / total : 0.0f;
}

float4 ps_compute(VS_OUTPUT_4 IN) : COLOR
{
    float4 depth;
    depth.x = tex2D(depthmap_pointsampler, IN.uv0.xy).x;
    depth.y = tex2D(depthmap_pointsampler, IN.uv0.zw).x;
    depth.z = tex2D(depthmap_pointsampler, IN.uv1.xy).x;
    depth.w = tex2D(depthmap_pointsampler, IN.uv1.zw).x;

    // dof_coeff: xz = scale and offset of one side, yw = of the other side
    float4 dist = camera_info.x / (depth - camera_info.y);
    float4 coc = saturate(dist * dof_coeff.x + dof_coeff.z) * dof_coc.x + saturate(dist * dof_coeff.y + dof_coeff.w) * dof_coc.y;

    // alpha = blur amount
    float4 s0 = float4(tex2D(frame_buffer_pointsampler, IN.uv0.xy).xyz, coc.x);
    float4 s1 = float4(tex2D(frame_buffer_pointsampler, IN.uv0.zw).xyz, coc.y);
    float4 s2 = float4(tex2D(frame_buffer_pointsampler, IN.uv1.xy).xyz, coc.z);
    float4 s3 = float4(tex2D(frame_buffer_pointsampler, IN.uv1.zw).xyz, coc.w);
    float4 w = coc > dof_cutoff ? 1.0f : 0.0f;
    float4 sum = w.x * s0 + w.y * s1 + w.z * s2 + w.w * s3;
    float total = w.x + w.y + w.z + w.w;
    return total > 0.0f ? sum / total : 0.0f;
}

float4 ps_compute_phy(VS_OUTPUT_4 IN) : COLOR
{
    float4 depth;
    depth.x = tex2D(depthmap_pointsampler, IN.uv0.xy).x;
    depth.y = tex2D(depthmap_pointsampler, IN.uv0.zw).x;
    depth.z = tex2D(depthmap_pointsampler, IN.uv1.xy).x;
    depth.w = tex2D(depthmap_pointsampler, IN.uv1.zw).x;

    float4 coc = clamp(abs(dof_coeff_phy.x - dof_coeff_phy.y * depth) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);

    // alpha = blur amount
    float4 s0 = float4(tex2D(frame_buffer_pointsampler, IN.uv0.xy).xyz, coc.x);
    float4 s1 = float4(tex2D(frame_buffer_pointsampler, IN.uv0.zw).xyz, coc.y);
    float4 s2 = float4(tex2D(frame_buffer_pointsampler, IN.uv1.xy).xyz, coc.z);
    float4 s3 = float4(tex2D(frame_buffer_pointsampler, IN.uv1.zw).xyz, coc.w);
    float4 w = coc > dof_cutoff ? 1.0f : 0.0f;
    float4 sum = w.x * s0 + w.y * s1 + w.z * s2 + w.w * s3;
    float total = w.x + w.y + w.z + w.w;
    return total > 0.0f ? sum / total : 0.0f;
}

// blends from one blur level to the next
float4 blur_weights(float amount)
{
    return saturate((amount - float4(0.75f, 0.5f, 0.25f, 0.0f)) * 4.0f);
}

float4 ps_combine(VS_OUTPUT IN) : COLOR
{
    float depth = tex2D(depthmap_pointsampler, IN.uv).x;
    float dist = camera_info.x / (depth - camera_info.y);
    float2 coc = saturate(dist * dof_coeff.xy + dof_coeff.zw) * dof_coc;
    float4 t = blur_weights(saturate(coc.x + coc.y));

    float4 result = tex2D(frame_buffer_pointsampler, IN.uv);
    float3 blur = lerp(tex2D(dof_blur2_sampler, IN.uv).xyz, tex2D(dof_blur3_sampler, IN.uv).xyz, t.x);
    blur = lerp(tex2D(dof_blur1_sampler, IN.uv).xyz, blur, t.y);
    blur = lerp(tex2D(dof_blur0_sampler, IN.uv).xyz, blur, t.z);
    result.xyz = lerp(result.xyz, blur, t.w);
    return result;
}

// centre of the highest blur level in use
float blur_level(float4 t)
{
    float4 level = t > 0.0f ? float4(0.875f, 0.625f, 0.375f, 0.125f) : 0.0f;
    return max(max(level.x, level.y), max(level.z, level.w));
}

float4 ps_combine_phy(VS_OUTPUT IN) : COLOR
{
    float depth = tex2D(depthmap_pointsampler, IN.uv).x;
    float signedCoc = dof_coeff_phy.x - dof_coeff_phy.y * depth;
    float side = signedCoc >= 0.0f ? 1.0f : -1.0f;
    float coc = clamp(abs(signedCoc) + dof_coeff_phy.z, 0.0f, dof_coeff_phy.w);
    coc *= signedCoc >= 0.0f ? 1.0f : 0.8f;

    float4 blur0 = tex2D(dof_blur0_sampler, IN.uv);
    float4 blur1 = tex2D(dof_blur1_sampler, IN.uv);
    float4 blur2 = tex2D(dof_blur2_sampler, IN.uv);
    float4 blur3 = tex2D(dof_blur3_sampler, IN.uv);
    float4 color = tex2D(frame_buffer_pointsampler, IN.uv);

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

float4 ps_combine_phy_debug(VS_OUTPUT IN) : COLOR
{
    return tex2D(frame_buffer_pointsampler, IN.uv);
}

#define PASS_STATES \
    ColorWriteEnable = 15; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique DOF_BLURH
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_blur_h();
        PixelShader = compile ps_3_0 ps_blur();
    }
}
technique DOF_BLURV
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_blur_v();
        PixelShader = compile ps_3_0 ps_blur();
    }
}
technique DOF_DOWNSAMPLE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_2x2();
        PixelShader = compile ps_3_0 ps_downsample();
    }
}
technique DOF_COMPUTE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_2x2();
        PixelShader = compile ps_3_0 ps_compute();
    }
}
technique DOF_COMPUTE_PHY
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_2x2();
        PixelShader = compile ps_3_0 ps_compute_phy();
    }
}
technique DOF_COMBINE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_quad();
        PixelShader = compile ps_3_0 ps_combine();
    }
}
technique DOF_COMBINE_PHY
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_quad();
        PixelShader = compile ps_3_0 ps_combine_phy();
    }
}
technique DOF_COMBINE_PHY_DEBUG
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_quad();
        PixelShader = compile ps_3_0 ps_combine_phy_debug();
    }
}
