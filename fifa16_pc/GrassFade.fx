// GrassFade.fx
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

cbuffer Vertex
{
    float4x4 Projection : PROJECTION;
    float4x4 ViewProjection : VIEWPROJECTION;
    float4 Color : fifarna;
};

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

Texture2D texture1;

SamplerState sampler1 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

struct VS_INPUT
{
    float4 position : POSITION0;         // xy = position, zw = texture coordinates
};

struct VS_INPUT_SPRITE
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_SPRITE
{
    float4 position : SV_POSITION;
    float4 uv : TEXCOORD0;               // xy = position on the screen, zw = texture coordinates
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float4 color = texture0.Sample(sampler0, IN.uv);
    color.w *= color.x;
    return color;
}

VS_OUTPUT_SPRITE vs_sprite(VS_INPUT_SPRITE IN)
{
    VS_OUTPUT_SPRITE OUT;
    OUT.position = mul(float4(IN.position, 1.0f), Projection);
    OUT.uv.xy = OUT.position.xy / OUT.position.w;
    OUT.uv.zw = IN.uv;
    return OUT;
}

float4 ps_sprite(VS_OUTPUT_SPRITE IN) : SV_Target
{
    float4 color = texture0.Sample(sampler0, IN.uv.zw);
    color.w *= color.x;
    return color;
}

technique texturedScreenQuad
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

technique texturedSprite
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_sprite();
        PixelShader = compile ps_5_0 ps_sprite();
    }
}
