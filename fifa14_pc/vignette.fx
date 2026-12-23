// vignette.fx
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
float4 vignettecolor : pfx_vignette;
float4 vignetteparams1 : pfx_vignette;
float4 vignetteparams2 : pfx_vignette;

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

// fades to vignettecolor towards the border
// vignetteparams1: x = shape exponent, y = start, z = end; vignetteparams2: strength at the top (x) and bottom (y), z = exponent
float3 vignette(float3 color, float2 uv)
{
    float2 d = pow(abs((uv - 0.5f) * 2.0f), vignetteparams1.x);
    float amount = (d.x + d.y) * pow(lerp(vignetteparams2.x, vignetteparams2.y, uv.y), vignetteparams2.z);
    float3 bright = float3(1.0f, 1.0f, 1.0f) - smoothstep(vignetteparams1.y, vignetteparams1.z, amount);
    return lerp(lerp(color, vignettecolor.xyz, vignettecolor.w), color, bright);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(frame_buffer_sampler, IN.uv).xyz;
    return float4(vignette(color, IN.uv), 1.0f);
}

technique VIGNETTE_COMBINE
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
        PixelShader = compile ps_3_0 ps_main();
    }
}
