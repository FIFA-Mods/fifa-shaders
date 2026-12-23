// motionblur.fx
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
float4x4 mb_curFrame_to_prevFrame : pfx_motionblur;
float mb_velocity_factor : pfx_motionblur;

texture mb_low_res_texture : textures < string scope = "material"; >;
sampler2D mb_low_res_sampler : textures < string Texture = "mb_low_res_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <mb_low_res_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture mb_d24fs8_texture : textures < string scope = "material"; >;
sampler2D mb_d24fs8_sampler : textures < string Texture = "mb_d24fs8_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <mb_d24fs8_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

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

// samples nearer to the camera than the pixel do not count
void add_sample(inout float4 sum, inout float total, float2 uv, float depth, float weight)
{
    float d = tex2D(depthmap_pointsampler, uv).x;
    weight = depth - d <= 0.00005f ? weight : 0.0f;
    sum += tex2D(frame_buffer_pointsampler, uv) * weight;
    total += weight;
}

float4 ps_combine(VS_OUTPUT IN) : COLOR
{
    float4 color = tex2D(frame_buffer_pointsampler, IN.uv);
    float depth = tex2D(depthmap_pointsampler, IN.uv).x;

    // where this point was in the previous frame
    float4 prev = mul(float4((IN.uv - 0.5f) * float2(2.0f, -2.0f), depth, 1.0f), mb_curFrame_to_prevFrame);
    prev /= prev.w;
    float2 prevUV = float2(prev.x * 0.5f + 0.5f, 0.5f - prev.y * 0.5f);
    float2 velocity = prevUV - IN.uv;
    float2 step = velocity * mb_velocity_factor;

    // nine samples along the way
    float total = 0.25f * depth;
    float4 sum = color * total;
    float2 uv = IN.uv + step;
    add_sample(sum, total, uv, depth, 0.2f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.2f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.1f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.1f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.05f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.05f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.03f * depth);
    uv += step;
    add_sample(sum, total, uv, depth, 0.02f * depth);
    return sum / total;
}

float4 ps_stencil_mask(VS_OUTPUT IN) : COLOR
{
    return float4(saturate(tex2D(mb_d24fs8_sampler, IN.uv).zzz * 10.0f), 1.0f);
}

#define PASS_STATES \
    ColorWriteEnable = 15; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique MB_COMBINE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_combine();
    }
}
technique MB_STENCIL_MASK
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_stencil_mask();
    }
}
