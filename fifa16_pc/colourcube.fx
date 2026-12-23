// colourcube.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4 screen_info : pfx_common;
float4 camera_info : pfx_common;
int msaa_numSamples : pfx_common;

Texture2D depthmap_texture;

SamplerState depthmap_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D depthmap_point_texture;

SamplerState depthmap_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_texture;

SamplerState frame_buffer_sampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D frame_buffer_pointtexture;

SamplerState frame_buffer_pointsampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_from_file;

SamplerState colourcube_sampler_from_file = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_from_file2;

SamplerState colourcube_sampler_from_file2 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_dynamic;

SamplerState colourcube_sampler_dynamic = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture3D colourcube_texture_dynamic2;

SamplerState colourcube_sampler_dynamic2 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float postfx_blendfactor : pfx_common;
float4 PixelOutputConstants = { 1.0f, 1.0f, 1.0f, 1.0f };

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

// colour grading: blends between two pairs of colour cubes, the second pair is only used with postfx_blendfactor > 0
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float3 color = frame_buffer_texture.Sample(frame_buffer_sampler, IN.uv).xyz;
    float3 a, b;
    [branch] if (postfx_blendfactor < 1.0f)
        a = colourcube_texture_dynamic.Sample(colourcube_sampler_dynamic, color).xyz;
    else
        a = 0.0f;
    [branch] if (postfx_blendfactor > 0.0f)
        b = colourcube_texture_dynamic2.Sample(colourcube_sampler_dynamic2, color).xyz;
    else
        b = 0.0f;
    color = lerp(a, b, postfx_blendfactor);
    [branch] if (postfx_blendfactor < 1.0f)
        a = colourcube_texture_from_file.Sample(colourcube_sampler_from_file, float3(color.y, 1.0f - color.x, color.z)).xyz;
    else
        a = 0.0f;
    [branch] if (postfx_blendfactor > 0.0f)
        b = colourcube_texture_from_file2.Sample(colourcube_sampler_from_file2, float3(color.y, 1.0f - color.x, color.z)).xyz;
    else
        b = 0.0f;
    return float4(lerp(a, b, postfx_blendfactor), 1.0f);
}

technique COLOURCUBE
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
