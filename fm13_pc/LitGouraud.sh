// LitGouraud: a placeholder program, the same in Particle, XFadeFixTexture, XFadeDigitalScrollTexture,
// IrradLitTextureColoured2x, IrradLitTextureColouredTransparent2x, LitGouraud. It transforms the vertex color as if it
// were the position and samples a texture with coordinates the vertex shader never writes, so it cannot draw anything
// meaningful; these shaders are presumably unused.
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same code.
//
// Names: the assembly originals have no names; ours are descriptive (MVPMatrix as in the engine's render-method
// tables).

#Technique "default"
#VertexShader LitGouraud vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_color v0
//     m4x4 oPos, v0, c0
//     mov r0, v0
//     mul r0, v0, r0
//     add oD0, r0, c1.xyzz
float4x4 MVPMatrix : register(c0);

struct VS_OUTPUT
{
    float4 Pos   : POSITION;
    float4 Color : COLOR0;
};

// As in the original: the vertex color is transformed as the position, no texture coordinates are written, and
// the color added is c1, which is the second register of MVPMatrix.
VS_OUTPUT LitGouraud(float4 Color : COLOR0)
{
    VS_OUTPUT Out;
    Out.Pos = mul(Color, MVPMatrix);
    Out.Color = Color * Color + MVPMatrix._12_22_32_42.xyzz;
    return Out;
}
#End
#PixelShader LitGouraud ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     mov r0, t0
sampler2D LitGouraudSampler : register(s0);

float4 LitGouraud(float4 TexCoord0 : TEXCOORD0) : COLOR0
{
    return tex2D(LitGouraudSampler, TexCoord0.xy);
}
#End
#End
