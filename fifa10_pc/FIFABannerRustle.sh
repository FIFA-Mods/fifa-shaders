// FIFABannerRustle: a waving banner. The vertex shader moves it along z with one sine wave (strongest at u = 0, fixed
// at u = 1); the pixel shader brightens it with a second, scrolling texture, more on the crests of the wave. New in
// FIFA 10.
// Original: EA FIFA. default VS/PS and DepthOfField PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler
// 9.22.949.2248).
// DepthOfField VS: hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profile.
// Verified with tools\verify.py: the HLSL originals have identical instructions, constants and debug names. The
// DepthOfField VS is a translation: same outputs (checked symbolically).
//
// Techniques:
//   default       the waving banner
//   DepthOfField  no wave: scrolls the texture and writes depth (distance / 15000) to a second render target
// In FIFA 10 the DepthOfField technique never runs: to split the vertex shaders, the engine looks for the DWORD
// 0x0000FFFF, which also occurs in the default vertex shader's debug data. It finds no valid shader there and falls
// back to default.
//
// Names come from the original debug info, except the struct type names. The assembly VS has no names; ours follow
// the pixel shader, and TimeOffset the default VS (same register).

#Technique "default"
#VertexShader FIFABannerRustle vs_2_0
float4x4 MVPMatrix : register(c0);
float4 TimeOffset : register(c4);     // x = scroll of the shadow texture, y = phase of the wave

struct VS_INPUT
{
    float3 Position  : POSITION;
    float4 Color     : COLOR0;
    float2 TexCoord0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float4 Color     : COLOR0;
    float2 TexCoord0 : TEXCOORD0;
    float2 TexCoord1 : TEXCOORD1;
};

VS_OUTPUT FIFABannerRustle(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    // one sine wave along the banner, strongest at u = 0 and fixed at u = 1
    float fAmp = 1 - IN.TexCoord0.x;
    float fWave = sin(IN.TexCoord0.x * 6.28318 + TimeOffset.y);
    float fOffset = fAmp * fWave + fAmp;
    float4 pos = float4(IN.Position, 1);
    pos.z += fOffset * 200;
    OUT.Pos = mul(pos, MVPMatrix);
    OUT.TexCoord0 = IN.TexCoord0;
    OUT.Color.rgb = IN.Color.rgb;
    OUT.TexCoord1 = float2(IN.TexCoord0.x + TimeOffset.x, IN.TexCoord0.y);
    OUT.Color.a = (fWave + 1) * 0.5;
    return OUT;
}
#End
#PixelShader FIFABannerRustle ps_2_0
sampler2D BannerTextureSampler : register(s0);
sampler2D ShadowTextureSampler : register(s1);

struct PS_INPUT
{
    float4 Color      : COLOR0;       // a = height of the wave, 0..1
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float3 Position   : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT FIFABannerRustle(PS_INPUT i)
{
    PS_OUTPUT o;
    half4 fBase = tex2D(BannerTextureSampler, i.TextureUV0.xy) * i.Color;
    half4 fShadow = tex2D(ShadowTextureSampler, i.TextureUV1.xy);
    half3 fLight = fShadow.rgb * fShadow.a * (i.Color.a + 1) * 2.5 + 1;
    o.Color.rgb = fBase.rgb * fLight;
    o.Color.a = 1;
    return o;
}
#End
#End

#Technique "DepthOfField"
#VertexShader FIFABannerRustle vs_2_0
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

VS_OUTPUT FIFABannerRustle(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0 + TimeOffset;
    Out.Position = Out.Pos;
    return Out;
}
#End
#PixelShader FIFABannerRustle ps_2_0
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

PS_OUTPUT FIFABannerRustle(PS_INPUT i)
{
    PS_OUTPUT o;
    o.Color = tex2D(BannerTextureSampler, i.TextureUV0.xy) * i.Color * 2;
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
    return o;
}
#End
#End
