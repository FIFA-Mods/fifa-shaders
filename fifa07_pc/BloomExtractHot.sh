// BloomExtractHot: bloom, first pass: the bright parts of the screen (luminance above a threshold, scaled).
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 3 programs are equivalent: 1 same code, 1 same outputs (checked
// symbolically), 1 same instructions apart from order, operand order or matrix macros.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: vertex shader, fixed-function pixels
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default (disassembled):
//     vs_1_1
//     mov oPos, v0
//     mov oT0, v2
//     mov oD0, v1
struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

// The positions are already in clip space.
VS_OUTPUT BloomExtractHot(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = i.Position;
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
    return Out;
}
#End

#Source "VS_MATRIX"
// Original assembly, default_2 (disassembled):
//     vs_1_1
//     m4x4 oPos, v0, c0
//     mov oT0, v2
//     mov oD0, v1
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float4 Color      : COLOR0;
};

VS_OUTPUT BloomExtractHot(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    Out.Color = i.Color;
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     tex t0
//     dp3 r0, t0, c2
//     sub r0, r0, c0
//     mul_sat r0.xyz, c1, r0
float4 BloomThreshold : register(c0);
float4 BloomScale : register(c1);
float4 LuminanceWeights : register(c2);
sampler2D BloomExtractHotSampler : register(s0);

float4 BloomExtractHot(float4 TextureUV0 : TEXCOORD0) : COLOR0
{
    float luminance = dot(tex2D(BloomExtractHotSampler, TextureUV0.xy).rgb, LuminanceWeights.rgb);
    float4 hot = luminance - BloomThreshold;
    return float4(saturate(BloomScale.rgb * hot.rgb), hot.a);
}
#End

#Technique "default"
#VertexShader BloomExtractHot vs_1_1 source=VS
#End
#PixelShader BloomExtractHot ps_1_1 source=PS
#End
#End

#Technique "default_2"
#VertexShader BloomExtractHot vs_1_1 source=VS_MATRIX
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End
