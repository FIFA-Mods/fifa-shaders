// depthcolourcube.fx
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
float4 depthcolorcube_params : pfx_depthcolorcube = { -1.0f, -1.0f, -1.0f, -1.0f };
float depthcolorcube_weight : pfx_depthcolorcube = 1.0f;
float4x4 ProjectionInverse : xform;
float4 depthcolorcube_invview1 : pfx_depthcolorcube;
float4 depthcolorcube_heightparms : pfx_depthcolorcube;

texture depth_colourcube_texture : textures < string scope = "material"; >;
sampler3D depth_colourcube_sampler : textures < string Texture = "depth_colourcube_texture"; > = sampler_state
{
    DEFAULT_SAMPLER_STATES
    Texture = <depth_colourcube_texture>;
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

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float depth = tex2D(depthmap_pointsampler, IN.uv).x;
    float dist = camera_info.x / (depth - camera_info.y) - camera_info.z;

    // position in view space
    float4 pos = mul(float4(IN.uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), depth, 1.0f), ProjectionInverse);
    pos /= pos.w;

    // fades out with the height
    float height = dot(depthcolorcube_invview1, pos) - depthcolorcube_heightparms.x;
    height = height >= 0.0f ? height * depthcolorcube_heightparms.z : 0.0f;
    height = height >= 1.0f ? 0.0f : 1.0f - height;

    // full effect nearer than x and farther than w, none between y and z
    float amount = 0.0f;
    if (dist < depthcolorcube_params.y)
        amount = saturate((depthcolorcube_params.y - dist) / (depthcolorcube_params.y - depthcolorcube_params.x));
    else if (dist > depthcolorcube_params.z)
        amount = saturate((dist - depthcolorcube_params.z) / (depthcolorcube_params.w - depthcolorcube_params.z));
    amount = height * amount * depthcolorcube_weight;

    float4 color = tex2D(frame_buffer_pointsampler, IN.uv);
    color.xyz = lerp(color.xyz, tex3D(depth_colourcube_sampler, color.xyz).xyz, amount);
    return color;
}

technique DEPTHCOLOURCUBE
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
