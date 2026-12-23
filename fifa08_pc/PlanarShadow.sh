// PlanarShadow: projected shadow of static geometry, flat color with a height-based alpha fade.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same code.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader PlanarShadow vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//
//     mul r1.x, v0.y, c17.z
//     min r1.x, r1.x, c18.y
//     mov oD0.xyz, c16.xyz
//     mad oD0.w, c17.y, r1.x, c17.x
//
//     m4x4 oPos, v0, c0
float4x4 MVPMatrix : register(c0);
float4 IrradBlock[3] : register(c16);       // [0].xyz = color; alpha = [1].x + [1].y * min(height * [1].z, [2].y)

struct VS_INPUT
{
    float4 Position   : POSITION;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
};

VS_OUTPUT PlanarShadow(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = i.Position;
    float temp = min(position.y * IrradBlock[1].z, IrradBlock[2].y);
    Out.Color = float4(IrradBlock[0].xyz, IrradBlock[1].x + IrradBlock[1].y * temp);
    Out.Pos = mul(position, MVPMatrix);
    return Out;
}
#End
#PixelShader PlanarShadow ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     mov r0, v0
float4 PlanarShadow(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End
#End
