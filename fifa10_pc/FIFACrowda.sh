// FIFACrowda: the crowd, textured and tinted with CrowdTint (c9). New in FIFA 10. The vertex color's y is the
// brightness. Pixels whose texture alpha is near 0.2 get the tint; the others keep the (doubled) texture color.
// Same code as FIFACrowdh, except for the register of CrowdTint.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 4 blobs (2 techniques x VS/PS) have identical instructions, constants and debug
// variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -             the texture is read with a mip bias of -2 and alpha-tested; greenish pixels are tinted too
//   DepthOfField  DEPTHOFFIELD  no bias or alpha test; also passes the clip-space x and y on, and the pixel shader writes
//                               depth (distance / 15000) to a second render target
// The engine selects DepthOfField for all shaders when it turns depth of field on.
//
// Names come from the original debug info, except the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT.

#Source "VS"
float4x4 MVPMatrix : register(c0);
float4 CrowdTint : register(c9);

struct VS_INPUT
{
    float3 Position  : POSITION;
    float4 Color     : COLOR0;        // only y is used: brightness
    float2 TexCoord0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float4 Color     : COLOR0;
    float2 TexCoord0 : TEXCOORD0;
#ifdef DEPTHOFFIELD
    float2 Position  : TEXCOORD7;
#endif
};

VS_OUTPUT FIFACrowda(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.Pos = mul(float4(IN.Position, 1), MVPMatrix);
#ifdef DEPTHOFFIELD
    OUT.Position = OUT.Pos.xy;
#endif
    OUT.TexCoord0 = IN.TexCoord0;
    OUT.Color = float4(CrowdTint.rgb, IN.Color.y);
    return OUT;
}
#End

#Technique "default"
#VertexShader FIFACrowda vs_2_0 source=VS
#End
#PixelShader FIFACrowda ps_2_0
sampler2D CrowdTextureSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;       // rgb = tint, a = brightness
    float4 TextureUV0 : TEXCOORD0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT FIFACrowda(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCrowd = tex2Dbias(CrowdTextureSampler, float4(i.TextureUV0.xyz, -2));
    clip(texCrowd.a - 0.15);
    texCrowd.rgb *= 2;
    // 1 = keep the texture color, 0 = tint: tinted are the pixels with an alpha near 0.2 and the green ones
    half alphafilter = saturate(abs(0.2 - texCrowd.a) * 10) * ((texCrowd.g - texCrowd.r) <= 0.5);
    half4 tinted = float4((texCrowd.g - 0.75) * i.Color.rgb, 1);
    o.Color = lerp(tinted, texCrowd, alphafilter);
    o.Color.rgb *= i.Color.a;
    return o;
}
#End
#End

#Technique "DepthOfField"
#VertexShader FIFACrowda vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader FIFACrowda ps_2_0
sampler2D CrowdTextureSampler : register(s0);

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

PS_OUTPUT FIFACrowda(PS_INPUT i)
{
    PS_OUTPUT o;
    half4 texCrowd = tex2D(CrowdTextureSampler, i.TextureUV0.xy);
    half alphafilter = saturate(abs(0.2f - texCrowd.a) * 10);   // the f suffixes keep full precision
    half4 tinted = float4(texCrowd.g / 0.425f * i.Color.rgb, 1);
    o.Color = tinted * (1 - alphafilter) + half4(texCrowd.rgb + texCrowd.rgb, texCrowd.a) * alphafilter;
    o.Color.rgb *= i.Color.a;
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
    return o;
}
#End
#End
