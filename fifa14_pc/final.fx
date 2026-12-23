// final.fx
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

texture crossfade_map_pointtexture : textures < string scope = "material"; >;
sampler2D crossfade_map_pointsampler : textures < string Texture = "crossfade_map_pointtexture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <crossfade_map_pointtexture>;
    AddressU = Clamp;
    AddressV = Clamp;
    MipFilter = None;
    MinFilter = Point;
    MagFilter = Point;
};

float4 blit_params : pfx_final = { 0.0f, 1.0f, 1.0f, 0.0f };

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

// blit_params: x = brightness (added), y = contrast (factor), z = fade
float4 ps_blit(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(frame_buffer_pointsampler, IN.uv).xyz;
    return float4(blit_params.y * color + blit_params.x, 1.0f);
}

float4 ps_fade(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(frame_buffer_pointsampler, IN.uv).xyz;
    float2 bc = blit_params.xy * blit_params.z;
    return float4(bc.y * color + bc.x, 1.0f);
}

float4 ps_crossfade(VS_OUTPUT IN) : COLOR
{
    float3 color = tex2D(frame_buffer_pointsampler, IN.uv).xyz;
    color = lerp(tex2D(crossfade_map_pointsampler, IN.uv).xyz, color, blit_params.z);
    return float4(blit_params.y * color + blit_params.x, 1.0f);
}

float4 vs_clear(float4 position : POSITION) : POSITION
{
    return float4(position.xy, 1.0f, 1.0f);
}

void ps_clear(out float4 color : COLOR, out float depth : DEPTH)
{
    color = 0.0f;
    depth = 1.0f;
}

#define PASS_STATES \
    ColorWriteEnable = 7; \
    CullMode = None; \
    AlphaTestEnable = false; \
    AlphaBlendEnable = false; \
    ZEnable = false; \
    ZWriteEnable = false; \
    ZFunc = LessEqual;

technique BLIT_WITH_BC
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_blit();
    }
}
technique FADE_WITH_BC
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_fade();
    }
}
technique CROSSFADE_WITH_BC
{
    pass P0
    {
        PASS_STATES
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_crossfade();
    }
}
technique CLEAR_SCREEN
{
    pass P0
    {
        ColorWriteEnable = 15;
        CullMode = None;
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        VertexShader = compile vs_3_0 vs_clear();
        PixelShader = compile ps_3_0 ps_clear();
    }
}
