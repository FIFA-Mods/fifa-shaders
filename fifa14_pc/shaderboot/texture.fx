// texture.fx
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
float4x4 Projection : PROJECTION;
float4 Color : fifarna;

texture texture0 : fifarna < string name = "checker1.dds"; >;
sampler2D sampler0 : fifarna < string Texture = "texture0"; string name = "checker1.dds"; > = sampler_state
{
    Texture = <texture0>;
    MipFilter = Linear;
    MinFilter = Anisotropic;
    MaxAnisotropy = 4;
    MagFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

texture texture1 : fifarna < string name = "checker1.dds"; >;
sampler2D sampler1 : fifarna < string Texture = "texture1"; string name = "checker1.dds"; > = sampler_state
{
    Texture = <texture1>;
    MipFilter = Linear;
    MinFilter = Anisotropic;
    MaxAnisotropy = 4;
    MagFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

float4 vs_position(float4 position : POSITION) : POSITION
{
    return mul(float4(position.xy, 0.0f, 1.0f), Projection);
}

struct VS_INPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT vs_textured(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position.xy, 0.0f, 1.0f), Projection);
    OUT.uv = IN.uv.xy;
    return OUT;
}

struct VS_INPUT_COLOR
{
    float4 position : POSITION;
    float4 color : COLOR0;
    float4 uv : TEXCOORD0;
};

struct VS_OUTPUT_COLOR
{
    float4 position : POSITION;
    float4 color : TEXCOORD1;
    float2 uv : TEXCOORD0;
};

VS_OUTPUT_COLOR vs_color(VS_INPUT_COLOR IN)
{
    VS_OUTPUT_COLOR OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), Projection);
    OUT.color = IN.color;
    OUT.uv = IN.uv.xy;
    return OUT;
}

VS_OUTPUT_COLOR vs_pseudo3d(VS_INPUT_COLOR IN)
{
    VS_OUTPUT_COLOR OUT;
    // z > 0: the vertex is moved to the depth z without changing its place on the screen
    float4 pos = mul(float4(IN.position.xyz, 1.0f), Projection);
    float scale = IN.position.z / pos.w;
    if (pos.w != 0.0f && IN.position.z > 0.0f)
        pos = float4(pos.xy * scale, 0.0f, pos.w * scale);
    OUT.position = pos;
    OUT.color = IN.color;
    OUT.uv = IN.uv.xy;
    return OUT;
}

struct VS_INPUT_3D
{
    float4 position : POSITION;
    float4 color : COLOR0;
};

struct VS_OUTPUT_3D
{
    float4 position : POSITION;
    float4 color : TEXCOORD1;
};

VS_OUTPUT_3D vs_3d(VS_INPUT_3D IN)
{
    VS_OUTPUT_3D OUT;
    OUT.position = mul(float4(IN.position.xyz, 1.0f), Projection);
    OUT.color = IN.color;
    return OUT;
}

// full screen quad: xy = position, zw = uv
VS_OUTPUT vs_quad(float4 quad : POSITION)
{
    VS_OUTPUT OUT;
    OUT.position = float4(quad.xy, 0.0f, 1.0f);
    OUT.uv = quad.zw;
    return OUT;
}

float4 ps_flat() : COLOR
{
    return Color;
}

float4 ps_opaque(VS_OUTPUT IN) : COLOR
{
    return float4(tex2D(sampler0, IN.uv).xyz, 1.0f);
}

float4 ps_textured(VS_OUTPUT IN) : COLOR
{
    return tex2D(sampler0, IN.uv);
}

float4 ps_color(VS_OUTPUT_COLOR IN) : COLOR
{
    return tex2D(sampler0, IN.uv) * IN.color;
}

float4 ps_3d(VS_OUTPUT_3D IN) : COLOR
{
    return IN.color;
}

void ps_depth(VS_OUTPUT IN, out float4 color : COLOR, out float depth : DEPTH)
{
    color = tex2D(sampler0, IN.uv);
    depth = tex2D(depthmap_pointsampler, IN.uv).x;
}

void ps_depth_inverted(VS_OUTPUT IN, out float4 color : COLOR, out float depth : DEPTH)
{
    color = tex2D(sampler0, IN.uv);
    depth = 1.0f - tex2D(depthmap_pointsampler, IN.uv).x;
}

// colour of the first texture, green of the second one as alpha
float4 ps_combine(VS_OUTPUT IN) : COLOR
{
    return float4(tex2D(sampler0, IN.uv).xyz, tex2D(sampler1, IN.uv).y);
}

// RGB * (A * 2) encoded
float4 ps_lightmap(VS_OUTPUT IN) : COLOR
{
    float4 color = tex2D(sampler0, IN.uv);
    return float4(color.xyz * color.w * 2.0f, 1.0f);
}

technique colorAlpha
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_position();
        PixelShader = compile ps_2_0 ps_flat();
    }
}
technique textured
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        VertexShader = compile vs_2_0 vs_textured();
        PixelShader = compile ps_2_0 ps_opaque();
    }
}
technique texturedAlpha
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_textured();
        PixelShader = compile ps_2_0 ps_textured();
    }
}
technique texturedAlphaWithColor
{
    pass P0
    {
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_color();
        PixelShader = compile ps_2_0 ps_color();
    }
}
technique texturedAlphaWithColorPseudo3D
{
    pass P0
    {
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        VertexShader = compile vs_2_0 vs_pseudo3d();
        PixelShader = compile ps_2_0 ps_color();
    }
}
technique AlphaWithColor3D
{
    pass P0
    {
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = true;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_3d();
        PixelShader = compile ps_2_0 ps_3d();
    }
}
technique AlphaWithColor3DNoZWrite
{
    pass P0
    {
        ZEnable = true;
        ZFunc = Greater;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_3d();
        PixelShader = compile ps_2_0 ps_3d();
    }
}
technique SetPieceLines
{
    pass P0
    {
        ZEnable = true;
        ZFunc = LessEqual;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = true;
        VertexShader = compile vs_2_0 vs_3d();
        PixelShader = compile ps_2_0 ps_3d();
    }
}
technique ColorDepthCopy
{
    pass P0
    {
        ZEnable = true;
        ZFunc = Always;
        ZWriteEnable = true;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        VertexShader = compile vs_2_0 vs_textured();
        PixelShader = compile ps_2_0 ps_depth();
    }
}
technique ColorDepthCopyInvertZ
{
    pass P0
    {
        ZEnable = true;
        ZFunc = Always;
        ZWriteEnable = true;
        CullMode = None;
        AlphaBlendEnable = false;
        AlphaTestEnable = false;
        VertexShader = compile vs_2_0 vs_textured();
        PixelShader = compile ps_2_0 ps_depth_inverted();
    }
}
technique shadow
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 vs_textured();
        PixelShader = compile ps_2_0 ps_textured();
    }
}
technique combineRtoA
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 vs_quad();
        PixelShader = compile ps_2_0 ps_combine();
    }
}
technique lightmap
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        AlphaBlendEnable = false;
        VertexShader = compile vs_2_0 vs_textured();
        PixelShader = compile ps_2_0 ps_lightmap();
    }
}
