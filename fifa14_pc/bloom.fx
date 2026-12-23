// bloom.fx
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

texture exposure_texture : textures < string scope = "material"; >;
sampler2D exposure_sampler : textures < string Texture = "exposure_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <exposure_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

float bloom_weight : pfx_bloom = 1.0f;
float4 bloom_merge_weight : pfx_bloom = { 1.0f, 1.0f, 1.0f, 1.0f };

texture bloom_map_texture : textures < string scope = "material"; >;
sampler2D bloom_map_sampler : textures < string Texture = "bloom_map_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <bloom_map_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture bloom_mergemap0_texture : textures < string scope = "material"; >;
sampler2D bloom_mergemap0_sampler : textures < string Texture = "bloom_mergemap0_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <bloom_mergemap0_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture bloom_mergemap1_texture : textures < string scope = "material"; >;
sampler2D bloom_mergemap1_sampler : textures < string Texture = "bloom_mergemap1_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <bloom_mergemap1_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture bloom_mergemap2_texture : textures < string scope = "material"; >;
sampler2D bloom_mergemap2_sampler : textures < string Texture = "bloom_mergemap2_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <bloom_mergemap2_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture bloom_mergemap3_texture : textures < string scope = "material"; >;
sampler2D bloom_mergemap3_sampler : textures < string Texture = "bloom_mergemap3_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <bloom_mergemap3_texture>;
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

float4 ps_combine(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(frame_buffer_sampler, IN.uv).xyz;
    color += tex2D(bloom_map_sampler, IN.uv).xyz * bloom_weight;
    return float4(color, 1.0f);
}

float4 ps_merge(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(bloom_mergemap0_sampler, IN.uv).xyz * bloom_merge_weight.x;
    color += tex2D(bloom_mergemap1_sampler, IN.uv).xyz * bloom_merge_weight.y;
    color += tex2D(bloom_mergemap2_sampler, IN.uv).xyz * bloom_merge_weight.z;
    color += tex2D(bloom_mergemap3_sampler, IN.uv).xyz * bloom_merge_weight.w;
    return float4(color, 1.0f);
}

#define PASS_STATES \
    ColorWriteEnable = 7; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique BLOOM_COMBINE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_combine();
    }
}
technique BLOOM_MERGE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_merge();
    }
}
