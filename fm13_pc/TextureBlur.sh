// TextureBlur: blends two textures (screen-space quad).
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same code, PS same code.
//
// Names: the assembly originals have no names; ours are descriptive. Struct type names are ours.

#Technique "default"
#VertexShader TextureBlur vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//     dcl_texcoord1 v3
//
//     mov oPos, v0
//     mov oD0, v1
//     mov oT0, v2
//     mov oT1, v3
struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

// The positions are already in clip space.
VS_OUTPUT TextureBlur(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = i.Position;
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV1;
    return Out;
}
#End
#PixelShader TextureBlur ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     tex t1
//     lrp r0, t0, t1, v0.w
sampler2D TextureBlurSampler0 : register(s0);
sampler2D TextureBlurSampler1 : register(s1);

float4 TextureBlur(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0, float4 TextureUV1 : TEXCOORD1) : COLOR0
{
    float4 tex0 = tex2D(TextureBlurSampler0, TextureUV0.xy);
    float4 tex1 = tex2D(TextureBlurSampler1, TextureUV1.xy);
    // As in the original ("lrp r0, t0, t1, v0.w"): the first texture is the blend factor between the vertex alpha
    // and the second texture. A blend of the two textures by the vertex alpha, lerp(tex0, tex1, Color.a), may have
    // been meant.
    return lerp(Color.a, tex1, tex0);
}
#End
#End
