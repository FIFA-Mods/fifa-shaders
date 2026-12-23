// FIFABannerShadow: the shadow of the waving banner (FIFABannerRustle), switched off: the default programs put every
// vertex in the same point and output a constant. New in FIFA 10.
// Original: EA FIFA. default VS/PS and DepthOfField VS: hand-written assembly (the text is not stored; its
// disassembly is kept below as comments, with a blank line where the original has other lines in between); translated
// to HLSL here with the original profiles.
// DepthOfField PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: DepthOfField PS identical instructions, constants and debug names. The others are
// translations: same outputs (checked symbolically).
//
// Techniques:
//   default       draws nothing
//   DepthOfField  draws the banner texture (the same code as in FIFABannerRustle) and writes depth (distance / 15000)
//                 to a second render target
// The engine selects DepthOfField for all shaders when it turns depth of field on.
//
// Names: the DepthOfField PS names come from its debug info; the assembly originals have no names, ours follow that
// pixel shader and FIFABannerRustle (TimeOffset). Struct type names are ours.

#Technique "default"
#VertexShader FIFABannerShadow vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_texcoord v1
//     dcl_color v2
//     def c1, 1, 1, 1, 1
//
//     mov oPos, c1
//     mov oT0, c1
//     mov oD0, c1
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

// Every vertex goes to the same point, so nothing is drawn.
VS_OUTPUT FIFABannerShadow(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = 1;
    Out.TextureUV0 = 1;
    Out.Color = 1;
    return Out;
}
#End
#PixelShader FIFABannerShadow ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     def c1, 1, 1, 1, 0
//
//     mov r0, c1
float4 FIFABannerShadow() : COLOR0
{
    return float4(1, 1, 1, 0);
}
#End
#End

#Technique "DepthOfField"
#VertexShader FIFABannerShadow vs_2_0
// Original assembly (disassembled; the text is not stored):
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
float4 TimeOffset : register(c4);     // texture scroll

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 Position   : TEXCOORD7;
};

VS_OUTPUT FIFABannerShadow(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0 + TimeOffset;
    Out.Position = Out.Pos;
    return Out;
}
#End
#PixelShader FIFABannerShadow ps_2_0
sampler2D BannerTextureSampler : register(s0);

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

PS_OUTPUT FIFABannerShadow(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(BannerTextureSampler, i.TextureUV0.xy) * i.Color * 2;
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
    return o;
}
#End
#End
