// IrradLitTextureColouredTransparent2x: a placeholder program, the same in Particle, XFadeFixTexture,
// XFadeDigitalScrollTexture, IrradLitTextureColoured2x, IrradLitTextureColouredTransparent2x, LitGouraud. It transforms
// the vertex color as if it were the position and samples a texture with coordinates the vertex shader never writes, so
// it cannot draw anything meaningful; these shaders are presumably unused.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same code.
//
// Names: the assembly originals have no names; ours are descriptive (MVPMatrix as in the engine's render-method
// tables).

#Technique "default"
#VertexShader IrradLitTextureColouredTransparent2x vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_color v0
//     m4x4 oPos, v0, c0
//     mov r0, v0
//     mul r0, v0, r0
//     add oD0, r0, c1.xyz
float4x4 MVPMatrix : register(c0);

struct VS_OUTPUT
{
    float4 Pos   : POSITION;
    float4 Color : COLOR0;
};

// As in the original: the vertex color is transformed as the position, no texture coordinates are written, and
// the color added is c1, which is the second register of MVPMatrix.
VS_OUTPUT IrradLitTextureColouredTransparent2x(float4 Color : COLOR0)
{
    VS_OUTPUT Out;
    Out.Pos = mul(Color, MVPMatrix);
    Out.Color = Color * Color + MVPMatrix._12_22_32_42.xyzz;
    return Out;
}
#End
#PixelShader IrradLitTextureColouredTransparent2x ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     mov r0, t0
sampler2D IrradLitTextureColouredTransparent2xSampler : register(s0);

float4 IrradLitTextureColouredTransparent2x(float4 TexCoord0 : TEXCOORD0) : COLOR0
{
    return tex2D(IrradLitTextureColouredTransparent2xSampler, TexCoord0.xy);
}
#End
#End
