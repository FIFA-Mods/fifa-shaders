// XFadeScrollTexture: scrolling texture (UV offset), modulated by the vertex color (color doubled), opaque.
// Original: EA FIFA. default VS, default PS, DepthOfField VS: hand-written assembly (the text is not stored; its
// disassembly is kept below as comments, with a blank line where the original has other lines in between); translated
// to HLSL here with the original profiles.
// DepthOfField PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: DepthOfField PS identical instructions, constants and debug names. Translations:
// default VS same outputs (checked symbolically), default PS same outputs (checked symbolically), DepthOfField VS same
// outputs (checked symbolically).
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also passes the clip-space position on; the pixel shader writes depth
//                               (distance / 15000) to a second render target
// In vanilla FM13 only "default" runs: the engine cannot reach the DepthOfField pixel shader (RECONSTRUCTION_PLAN.md
// 1.6). Loading this file brings that technique back.
//
// Names: the assembly originals have no names; ours follow the DepthOfField pixel shader's debug info
// (XFadeScrollTextureSampler, Color, TextureUV0, Position, o) and the engine's constant names (MVPMatrix, UVOffset0,
// from GfxCore's render-method tables). Struct type names are ours.

#Source "VS"
// Original assembly, default technique (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     m4x4 oPos, v0, c0
//     add r0, v1, c4
//     mov oT0, r0
//     mov oD0, v2
// Original assembly, DepthOfField technique (disassembled; the text is not stored):
//     vs_2_0
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//
//     m4x4 r1, v0, c0
//     add r0, v1, c4
//     mov oPos, r1
//     mov oD0, v2
//     mov oT0, r0
//     mov oT7, r1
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
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD7;
#endif
};

VS_OUTPUT XFadeScrollTexture(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0 + UVOffset0;
    Out.Color = i.Color;
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    return Out;
}
#End

#Technique "default"
#VertexShader XFadeScrollTexture vs_1_1 source=VS
#End
#PixelShader XFadeScrollTexture ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     def c1, 1, 1, 1, 1
//
//     tex t0
//
//     mul_x2 r0.xyz, v0, t0
//     mov r0.w, c1.w
sampler2D XFadeScrollTextureSampler : register(s0);

float4 XFadeScrollTexture(float4 Color : COLOR0, float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float4 texCol = tex2D(XFadeScrollTextureSampler, TextureUV0.xy);
    return float4(Color.rgb * texCol.rgb * 2, 1);
}
#End
#End

#Technique "DepthOfField"
#VertexShader XFadeScrollTexture vs_2_0 source=VS DEPTHOFFIELD
#End
#PixelShader XFadeScrollTexture ps_2_0
sampler2D XFadeScrollTextureSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float3 Position   : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Depth : COLOR1;
};

PS_OUTPUT XFadeScrollTexture(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(XFadeScrollTextureSampler, i.TextureUV0.xy) * i.Color * 2;
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
    return o;
}
#End
#End
