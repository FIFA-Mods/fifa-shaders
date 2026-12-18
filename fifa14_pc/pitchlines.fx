// pitchlines.fx - renders the pitch markings into the pitch lines map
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

float4 vparams : global;       // x = line width, yz = output smoothstep range
float4 vboxes[4] : global;     // xy = centre, zw = half size (outer edge of the line)
float4 vcircles[5] : global;   // xy = centre, z = outer radius; 0-2 = outlines, 3-4 = filled spots
float4 vclipboxes[3] : global; // clip boxes for circles 0-2, same layout as vboxes
float4 pitchSize : global = { 5250.0f, 3400.0f, 1024.0f, 512.0f };

struct VS_INPUT
{
    float4 position : POSITION;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv       : TEXCOORD0;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    OUT.uv = IN.position.zw;
    return OUT;
}

// rectangle outline
float box_line(float2 pos, float4 box)
{
    float2 inner = box.zw - abs(pos - box.xy);
    float2 outer = vparams.x - inner;
    float a = sign(min(inner.x, inner.y));
    float b = sign(max(outer.x, outer.y));
    float2 d = clamp(outer, 0.0f, vparams.x);
    float c = smoothstep(0.0f, 0.4f, max(d.x, d.y) / vparams.x);
    return min(min(a, b), c);
}

// circle outline, visible only inside the clip box
float circle_line(float2 pos, float4 circle, float4 clipbox)
{
    float2 c = clipbox.zw - abs(pos - clipbox.xy);
    float inner = circle.z - length(pos - circle.xy);
    float outer = vparams.x - inner;
    float2 m = min(float2(inner, outer), c);
    float a = 1.0f - abs((clamp(outer, 0.0f, vparams.x) / vparams.x - 0.5f) * 2.0f);
    return a * sign(min(m.x, m.y));
}

// filled circle
float spot(float2 pos, float4 circle)
{
    float d = circle.z - length(pos - circle.xy);
    return smoothstep(0.0f, 0.8f, clamp(d, 0.0f, circle.z)) * sign(d);
}

float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float2 pos = IN.uv * pitchSize.xy;
    float l = max(box_line(pos, vboxes[2]), box_line(pos, vboxes[3]));
    l = max(box_line(pos, vboxes[1]), l);
    l = max(box_line(pos, vboxes[0]), l);
    l = max(circle_line(pos, vcircles[2], vclipboxes[2]), l);
    l = max(circle_line(pos, vcircles[1], vclipboxes[1]), l);
    l = max(circle_line(pos, vcircles[0], vclipboxes[0]), l);
    l = max(spot(pos, vcircles[4]), l);
    l = max(spot(pos, vcircles[3]), l);
    clip(l - 0.00001f);
    return smoothstep(vparams.y, vparams.z, l);
}

technique pitchlines_texture
{
    pass p0
    {
        AlphaTestEnable = false;
        AlphaBlendEnable = false;
        CullMode = None;
        ZEnable = false;
        ColorWriteEnable = 15;
        ZWriteEnable = false;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
