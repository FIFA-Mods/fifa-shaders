// XFadeScrollTexture: scrolling texture (UV offset), modulated by the vertex color (color doubled), opaque.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS, PS same outputs (checked symbolically).
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader XFadeScrollTexture vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     m4x4 oPos, v0, c0
//     add r0, v1, c4
//     mov oT0, r0
//     mov oD0, v2
float4x4 MVPMatrix : register(c0);
float4 UVOffset0 : register(c4);    // texture scroll (GeomName::UVOffset0)

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

VS_OUTPUT XFadeScrollTexture(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0 + UVOffset0;
    Out.Color = i.Color;
    return Out;
}
#End
#PixelShader XFadeScrollTexture ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     def c1, 1.0f, 1.0f, 1.0f, 1.0f
//
//     tex t0
//
//     // result goes in output color
//     mul_x2 r0.rgb, v0, t0
//     mov r0.a, c1.a
sampler2D XFadeScrollTextureSampler : register(s0);

float4 XFadeScrollTexture(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(XFadeScrollTextureSampler, TextureUV0.xy);
    return float4(Color.rgb * texCol.rgb * 2, 1);
}
#End
#End
