// covmap_lmgfinal.fx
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

texture resample_texture : textures < string scope = "material"; >;
sampler2D ambientDynamicTextureSampler : textures < string Texture = "resample_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <resample_texture>;
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

float4 uvViewport : global = { 0.0f, 0.0f, 1.0f, 1.0f };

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

// combines the static and the dynamic light map; the result is half of the light
half3 combine_lightmaps(float2 uv)
{
    // dynamic light map: half of the light, lgtMap_blendParams: x, y = offset for dark and bright light, z = strength
    float4 light = tex2D(ambientDynamicTextureSampler, uv * uvViewport.zw + uvViewport.xy) * float4(2.0f, 2.0f, 2.0f, 1.0f);
    float offset = lerp(lgtMap_blendParams.x, lgtMap_blendParams.y, dot(light, LUMINANCE_VECTOR));
    light.xyz += offset;

    // static light map: RGB / A, contrast around lgtmap_param_1.x
    float4 ambient = tex2D(ambientTextureSampler, uv);
    ambient.xyz = lerp(lgtmap_param_1.x, ambient.xyz / ambient.w, lgtmap_param_1.y);
    ambient.xyz = lerp(ambient.xyz, ambient.xyz * light.xyz, lgtMap_blendParams.z);

    // tint from shadow to highlight, lgtMap_colourParams: x = brightness shift, y = strength
    float3 tint = lerp(lgtMap_shadowColour.xyz, lgtMap_highlightColour.xyz, saturate(dot(ambient, LUMINANCE_VECTOR) + lgtMap_colourParams.x - 0.5f));
    half3 color = lerp(ambient.xyz, ambient.xyz * tint, lgtMap_colourParams.y);
    return color * 0.5f;
}

// defined below: it uses covmap_levels, which is declared after the technique
float4 ps_main(VS_OUTPUT IN) : COLOR;

technique FINAL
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
        PixelShader = compile ps_3_0 ps_main();
    }
}

float3 covmap_levels : covmap;

// covmap_levels: x = black, y = grey (becomes 0.5), z = white
half3 levels(float3 color)
{
    float x = saturate((dot(color, LUMINANCE_VECTOR.xyz) - covmap_levels.x) / (covmap_levels.z - covmap_levels.x));
    return pow(x, log(clamp(covmap_levels.y, 0.01f, 0.99f)) / log(0.5f));
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    return float4(levels(combine_lightmaps(IN.uv)), 1.0f);
}
