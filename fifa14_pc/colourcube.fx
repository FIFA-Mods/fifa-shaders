// colourcube.fx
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

texture colourcube_texture_from_file : textures < string scope = "material"; >;
sampler3D colourcube_sampler_from_file : textures < string Texture = "colourcube_texture_from_file"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_from_file>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture colourcube_texture_from_file2 : textures < string scope = "material"; >;
sampler3D colourcube_sampler_from_file2 : textures < string Texture = "colourcube_texture_from_file2"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_from_file2>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture colourcube_texture_dynamic : textures < string scope = "material"; >;
sampler3D colourcube_sampler_dynamic : textures < string Texture = "colourcube_texture_dynamic"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_dynamic>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
    MipFilter = None;
    MinFilter = Linear;
    MagFilter = Linear;
};

texture colourcube_texture_dynamic2 : textures < string scope = "material"; >;
sampler3D colourcube_sampler_dynamic2 : textures < string Texture = "colourcube_texture_dynamic2"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <colourcube_texture_dynamic2>;
    AddressU = Clamp;
    AddressV = Clamp;
    AddressW = Clamp;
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

// colour grading: blends between two pairs of colour cubes, the second pair is only used with postfx_blendfactor > 0
float3 colour_cube(float3 color)
{
    float3 a = postfx_blendfactor < 1.0f ? tex3D(colourcube_sampler_dynamic, color).xyz : 0.0f;
    float3 b = postfx_blendfactor > 0.0f ? tex3D(colourcube_sampler_dynamic2, color).xyz : 0.0f;
    color = lerp(a, b, postfx_blendfactor);

    float3 uvw = float3(color.y, 1.0f - color.x, color.z);
    a = postfx_blendfactor < 1.0f ? tex3D(colourcube_sampler_from_file, uvw).xyz : 0.0f;
    b = postfx_blendfactor > 0.0f ? tex3D(colourcube_sampler_from_file2, uvw).xyz : 0.0f;
    return lerp(a, b, postfx_blendfactor);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(frame_buffer_sampler, IN.uv).xyz;
    return float4(colour_cube(color), 1.0f);
}

technique COLOURCUBE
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
