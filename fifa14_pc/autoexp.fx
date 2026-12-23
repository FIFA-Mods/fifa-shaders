// autoexp.fx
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

float3 autoexp_luminance_target : pfx_autoexp = { 0.5f, 1.0f, 0.0f };
float4 autoexp_range : pfx_autoexp = { 0.5f, 2.5f, 0.05f, 0.005f };

texture luminance_texture : textures < string scope = "material"; >;
sampler2D luminance_sampler : textures < string Texture = "luminance_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <luminance_texture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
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
    color *= tex2D(exposure_sampler, 0.0f).x;
    return float4(color, 1.0f);
}

// new exposure from the old one; the textures are always sampled at uv 0
float4 ps_compute() : COLOR
{
    // move towards the target luminance, limited step
    float change = (autoexp_luminance_target.x - tex2D(luminance_sampler, 0.0f).w) * autoexp_range.z;
    change = clamp(change, -autoexp_range.w, autoexp_range.w);
    float exposure = clamp(change + tex2D(exposure_sampler, 0.0f).x, autoexp_range.x, autoexp_range.y);
    return float4(lerp(exposure, autoexp_luminance_target.y, autoexp_luminance_target.z), 0.0f, 0.0f, 1.0f);
}

technique AUTOEXP_COMBINE
{
    pass P0
    {
        ColorWriteEnable = 7;
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_combine();
    }
}
technique AUTOEXP_COMPUTE
{
    pass P0
    {
        ColorWriteEnable = 15;
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_compute();
    }
}
