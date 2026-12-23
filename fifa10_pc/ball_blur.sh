// ball_blur: screen-space quad (positions already in clip space) that draws the ball's blur texture, premultiplied by
// its alpha, with an overall opacity in alpha.x.
// Original: EA FIFA, HLSL, compiled with D3DX9_30 (D3DX9 Shader Compiler 9.12.589).
// Verified with tools\verify.py: identical instructions, constants and debug names for VS and PS.
//
// Names come from the original debug info, except the struct type names VS_OUTPUT and PS_INPUT (not stored).
#Technique "default"
#VertexShader ball_blur vs_2_0
struct VS_OUTPUT
{
    float4 Position  : POSITION;
    float2 TextureUV : TEXCOORD0;
};

VS_OUTPUT ball_blur(float3 vPos : POSITION, float2 vTexCoord0 : TEXCOORD0)
{
    VS_OUTPUT Out;
    Out.Position = float4(vPos, 1);
    Out.TextureUV = vTexCoord0;
    return Out;
}
#End
#PixelShader ball_blur ps_2_0
float4 alpha : register(c1);
sampler2D BasicSampler : register(s0);

struct PS_INPUT
{
    float2 TextureUV : TEXCOORD0;
};

float4 ball_blur(PS_INPUT IN) : COLOR0
{
    float4 texcolor = tex2D(BasicSampler, IN.TextureUV);
    return texcolor.a * float4(texcolor.rgb, alpha.x);
}
#End
#End
