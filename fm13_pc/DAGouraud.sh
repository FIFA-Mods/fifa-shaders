// DAGouraud: untextured geometry with plain vertex color.
// Original: EA FIFA, hand-written assembly (the text is not stored; its disassembly is kept below as comments, with a
// blank line where the original has other lines in between); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS equivalent (matrix macros expanded), PS same code.
//
// Names: the assembly originals have no names; ours follow the engine's constant names (MVPMatrix, from GfxCore's
// render-method tables).

#Technique "default"
#VertexShader DAGouraud vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     m4x4 oPos, v0, c0
//     mov oD0, v1
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position : POSITION;
    float4 Color    : COLOR0;
};

struct VS_OUTPUT
{
    float4 Pos   : POSITION;
    float4 Color : COLOR0;
};

VS_OUTPUT DAGouraud(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    return Out;
}
#End
#PixelShader DAGouraud ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     mov r0, v0
float4 DAGouraud(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End
#End
