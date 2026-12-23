// lumbloom.fx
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
const float4 LUMINANCE_VECTOR : pfx_common = { 0.2125f, 0.7154f, 0.0721f, 0.0f };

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

float4 bright_pass : pfx_lumbloom = { 0.8f, 2.0f, 0.25f, 1.0f };

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv0 : TEXCOORD0;
    float4 uv1 : TEXCOORD1;
};

// four samples around the pixel, two uv per interpolator
VS_OUTPUT vs_main(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    float2 a = quad.zw - screen_info.xy * 0.5f;
    float2 b = quad.zw + screen_info.xy * 0.5f;
    OUT.uv0 = float4(a.x, a.y, b.x, a.y);
    OUT.uv1 = float4(a.x, b.y, b.x, b.y);
    return OUT;
}

// bright_pass: x = threshold, y = scale, z = offset of the alpha weight
float3 expose(float4 color, float exposure)
{
    return color.xyz * ((color.w + bright_pass.z) * exposure);
}

// average luminance of four samples
float4 ps_luminance(VS_OUTPUT IN) : COLOR
{
    float exposure = tex2D(exposure_sampler, 0.0f).x * bright_pass.y;
    float3 c = expose(tex2D(frame_buffer_sampler, IN.uv0.xy), exposure);
    float lum = dot(c, LUMINANCE_VECTOR.xyz);
    c = expose(tex2D(frame_buffer_sampler, IN.uv0.zw), exposure);
    lum += dot(c, LUMINANCE_VECTOR.xyz);
    c = expose(tex2D(frame_buffer_sampler, IN.uv1.xy), exposure);
    lum += dot(c, LUMINANCE_VECTOR.xyz);
    c = expose(tex2D(frame_buffer_sampler, IN.uv1.zw), exposure);
    lum += dot(c, LUMINANCE_VECTOR.xyz);
    return lum * 0.25f;
}

// xyz = colour above the threshold, w = luminance
float4 ps_luminance_bloom(VS_OUTPUT IN) : COLOR
{
    float exposure = tex2D(exposure_sampler, 0.0f).x * bright_pass.y;
    float3 c = expose(tex2D(frame_buffer_pointsampler, IN.uv0.xy), exposure);
    float lum = dot(c, LUMINANCE_VECTOR.xyz);
    float3 bloom = max(c - bright_pass.x, 0.0f);
    c = expose(tex2D(frame_buffer_pointsampler, IN.uv0.zw), exposure);
    lum += dot(c, LUMINANCE_VECTOR.xyz);
    bloom += max(c - bright_pass.x, 0.0f);
    c = expose(tex2D(frame_buffer_pointsampler, IN.uv1.xy), exposure);
    lum += dot(c, LUMINANCE_VECTOR.xyz);
    bloom += max(c - bright_pass.x, 0.0f);
    c = expose(tex2D(frame_buffer_pointsampler, IN.uv1.zw), exposure);
    lum += dot(c, LUMINANCE_VECTOR.xyz);
    bloom += max(c - bright_pass.x, 0.0f);
    return float4(bloom, lum) * 0.25f;
}

#define PASS_STATES \
    ColorWriteEnable = 15; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique LUM_COMPUTE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_luminance();
    }
}
technique LUM_BLOOM_COMPUTE
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_luminance_bloom();
    }
}
