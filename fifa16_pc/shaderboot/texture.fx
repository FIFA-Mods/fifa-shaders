// texture.fx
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
    uint MipLevel : fifarna;
};

Texture2D texture0;

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

Texture2D texture1;

struct VS_INPUT
{
    float3 position : POSITION0;
};

struct VS_INPUT_TEXTURED
{
    float2 position : POSITION0;
    float2 uv : TEXCOORD0;
};

struct VS_INPUT_TEXTURED_COLOR
{
    float3 position : POSITION0;
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
};

struct VS_INPUT_COLOR
{
    float3 position : POSITION0;
    float4 color : COLOR0;
};

struct VS_INPUT_QUAD
{
    float4 position : POSITION0;         // xy = position, zw = uv
};

struct VS_OUTPUT_TEXTURED
{
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_TEXTURED_COLOR
{
    float4 color : TEXCOORD1;
    float2 uv : TEXCOORD0;
    float4 position : SV_POSITION;
};

struct VS_OUTPUT_COLOR
{
    float4 color : TEXCOORD1;
    float4 position : SV_POSITION;
};

struct PS_OUTPUT_DEPTH
{
    float4 color : SV_Target;
    float depth : SV_Depth;
};

// ---- plain colour
float4 vs_position(VS_INPUT IN) : SV_POSITION
{
    return mul(float4(IN.position, 1.0f), Projection);
}

float4 ps_plain() : SV_Target
{
    return Color;
}

VS_OUTPUT_COLOR vs_color(VS_INPUT_COLOR IN)
{
    VS_OUTPUT_COLOR OUT;
    OUT.color = IN.color;
    OUT.position = mul(float4(IN.position, 1.0f), Projection);
    return OUT;
}

VS_OUTPUT_COLOR vs_color_3d(VS_INPUT_COLOR IN)
{
    VS_OUTPUT_COLOR OUT;
    OUT.color = IN.color;
    OUT.position = mul(float4(IN.position, 1.0f), ViewProjection);
    return OUT;
}

float4 ps_color(VS_OUTPUT_COLOR IN) : SV_Target
{
    return IN.color;
}

// ---- one texture
VS_OUTPUT_TEXTURED vs_textured(VS_INPUT_TEXTURED IN)
{
    VS_OUTPUT_TEXTURED OUT;
    OUT.uv = IN.uv;
    OUT.position = mul(float4(IN.position, 0.0f, 1.0f), Projection);
    return OUT;
}

float4 ps_opaque(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    return float4(texture0.Sample(sampler0, IN.uv).xyz, 1.0f);
}

float4 ps_alpha_as_color(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    return float4(texture0.Sample(sampler0, IN.uv).www, 1.0f);
}

float4 ps_alpha_test(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    float4 color = texture0.Sample(sampler0, IN.uv);
    if (color.w <= 1.0f / 16.0f)
        discard;
    return color;
}

float4 ps_textured(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    return texture0.Sample(sampler0, IN.uv);
}

float4 ps_lightmap(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    // RGBM
    float4 lightmap = texture0.Sample(sampler0, IN.uv);
    return float4(lightmap.xyz * lightmap.w * 2.0f, 1.0f);
}

float4 ps_mip(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    return texture0.SampleLevel(sampler0, IN.uv, MipLevel);
}

PS_OUTPUT_DEPTH ps_color_depth(VS_OUTPUT_TEXTURED IN)
{
    PS_OUTPUT_DEPTH OUT;
    OUT.color = texture0.Sample(sampler0, IN.uv);
    OUT.depth = depthmap_point_texture.Sample(depthmap_pointsampler, IN.uv).x;
    return OUT;
}

PS_OUTPUT_DEPTH ps_color_inverted_depth(VS_OUTPUT_TEXTURED IN)
{
    PS_OUTPUT_DEPTH OUT;
    OUT.color = texture0.Sample(sampler0, IN.uv);
    OUT.depth = 1.0f - depthmap_point_texture.Sample(depthmap_pointsampler, IN.uv).x;
    return OUT;
}

// ---- texture and vertex colour
VS_OUTPUT_TEXTURED_COLOR vs_textured_color(VS_INPUT_TEXTURED_COLOR IN)
{
    VS_OUTPUT_TEXTURED_COLOR OUT;
    OUT.color = IN.color;
    OUT.uv = IN.uv;
    OUT.position = mul(float4(IN.position, 1.0f), Projection);
    return OUT;
}

// z < 0: the vertex is moved to the depth -z without changing its place on the screen
VS_OUTPUT_TEXTURED_COLOR vs_textured_color_depth(VS_INPUT_TEXTURED_COLOR IN)
{
    VS_OUTPUT_TEXTURED_COLOR OUT;
    OUT.color = IN.color;
    OUT.uv = IN.uv;
    float4 pos = mul(float4(IN.position, 1.0f), Projection);
    float scale = -IN.position.z / pos.w;
    if (pos.w != 0.0f && IN.position.z < 0.0f)
    {
        pos *= scale;
        pos.z = 0.0f;
    }
    OUT.position = pos;
    return OUT;
}

float4 ps_textured_color(VS_OUTPUT_TEXTURED_COLOR IN) : SV_Target
{
    return texture0.Sample(sampler0, IN.uv) * IN.color;
}

// ---- one texture for the colour, another one for alpha
VS_OUTPUT_TEXTURED vs_quad(VS_INPUT_QUAD IN)
{
    VS_OUTPUT_TEXTURED OUT;
    OUT.uv = IN.position.zw;
    OUT.position = float4(IN.position.xy, 0.0f, 1.0f);
    return OUT;
}

float4 ps_combine(VS_OUTPUT_TEXTURED IN) : SV_Target
{
    return float4(pow(texture0.Sample(sampler0, IN.uv).xyz, 1.0f / 2.2f), texture1.Sample(sampler0, IN.uv).y);
}

technique colorAlpha
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_position();
        PixelShader = compile ps_5_0 ps_plain();
    }
}

technique colorNoAlpha
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_position();
        PixelShader = compile ps_5_0 ps_plain();
    }
}

technique textured
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_opaque();
    }
}

technique texturedAlphaToColor
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_alpha_as_color();
    }
}

technique texturedAlpha
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_alpha_test();
    }
}

technique texturedAlphaWithColor
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured_color();
        PixelShader = compile ps_5_0 ps_textured_color();
    }
}

technique texturedAlphaWithColorPseudo3D
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured_color_depth();
        PixelShader = compile ps_5_0 ps_textured_color();
    }
}

technique AlphaWithColor3D
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_color_3d();
        PixelShader = compile ps_5_0 ps_color();
    }
}

technique colorAlphaPerVertex
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_color();
        PixelShader = compile ps_5_0 ps_color();
    }
}

technique SetPieceLines
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = Zero;
        ZEnable = true;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_color();
        PixelShader = compile ps_5_0 ps_color();
    }
}

technique ColorDepthCopy
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_color_depth();
    }
}

technique ColorDepthCopyInvertZ
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_color_inverted_depth();
    }
}

technique shadow
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_textured();
    }
}

technique combineRtoA
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_quad();
        PixelShader = compile ps_5_0 ps_combine();
    }
}

technique lightmap
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_lightmap();
    }
}

technique mip
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_textured();
        PixelShader = compile ps_5_0 ps_mip();
    }
}
