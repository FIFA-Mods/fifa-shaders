// BloomExtractHot: bloom, first pass: the bright parts of the screen (luminance above a threshold, scaled).
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same code, PS same outputs (checked symbolically).
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader BloomExtractHot vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//     mov oPos, v0
//     mov oD0, v1
//     mov oT0, v2
struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

// The positions are already in clip space.
VS_OUTPUT BloomExtractHot(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = i.Position;
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End
#PixelShader BloomExtractHot ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     dp3 r0, t0, c2                      ; convert to grayscale value
//     sub r0, r0, c0                      ; remap [t,1] -> [0,1]
//     mul_sat r0.rgb, c1, r0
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
#End
