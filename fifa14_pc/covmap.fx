// covmap.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

#define DEFAULT_SAMPLER_STATES BorderColor = 0; MipMapLodBias = 0; MaxMipLevel = 0; MaxAnisotropy = 1;

float4 lgtmap_param_1 : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_shadowColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_highlightColour : global = { 1.0f, 1.0f, 1.0f, 1.0f };
float4 lgtMap_blendParams : global = { 0.2f, 1.0f, 1.0f, 1.0f };
float2 lgtMap_colourParams : global = { 0.5f, 0.0f };
float lgtMap_useDynamicEncoding : global = 1.0f;

texture ambientTexture : textures < string scope = "material"; >;
sampler2D ambientTextureSampler : textures < string Texture = "ambientTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ambientTexture>;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture ambientDynamicTexture : textures < string scope = "material"; >;
sampler2D ambientDynamicTextureSampler : textures < string Texture = "ambientDynamicTexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <ambientDynamicTexture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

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
float3 covmap_levels : covmap;
float4x4 World : covmap;
float4x4 ViewProjection : covmap;

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uvLightmap : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(mul(IN.position, World), ViewProjection);
    OUT.uv = IN.uvLightmap.xy;
    return OUT;
}

// light map: RGB * (A * 2) with the dynamic encoding, RGB / A otherwise; gamma 2.0
half3 sample_lightmap(float2 uv)
{
    float4 lightmap = tex2D(ambientDynamicTextureSampler, uv);
    float3 light = lightmap.xyz * (lgtMap_useDynamicEncoding > 0.0f ? lightmap.w + lightmap.w : 1.0f / lightmap.w);
    half3 color = sqrt(light * light);
    return color * 0.5f;
}

// covmap_levels: x = black, y = grey (becomes 0.5), z = white
half3 levels(float3 color)
{
    float x = saturate((dot(color, LUMINANCE_VECTOR.xyz) - covmap_levels.x) / (covmap_levels.z - covmap_levels.x));
    return pow(x, log(clamp(covmap_levels.y, 0.01f, 0.99f)) / log(0.5f));
}

half4 ps_main(VS_OUTPUT IN) : COLOR
{
    return half4(levels(sample_lightmap(IN.uv)), 1.0f);
}

technique lightmap
{
    pass P0
    {
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
