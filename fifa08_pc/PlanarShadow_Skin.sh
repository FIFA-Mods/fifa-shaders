// PlanarShadow_Skin: projected shadow of a skinned mesh (one bone per vertex), flat color with a height-based alpha
// fade.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same code.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader PlanarShadow_Skin vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_blendindices v5
//
//     mov r8.x,   v5.x
//     add r8.x,   r8.x, v5.x
//     add r8.x,   r8.x, v5.x
//
//     mov a0.x, r8.x
//
//     dp4 r8.x, v0, c[a0.x+50]
//     dp4 r8.y, v0, c[a0.x+51]
//     dp4 r8.z, v0, c[a0.x+52]
//     mov r8.w, v0.w
//
//     mul r1.x, r8.y, c17.z
//     min r1.x, r1.x, c18.y
//     mov oD0.xyz, c16.xyz
//     mad oD0.w, c17.y, r1.x, c17.x
//     m4x4 oPos, r8, c0
float4x4 MVPMatrix : register(c0);
float4 IrradBlock[3] : register(c16);       // [0].xyz = color; alpha = [1].x + [1].y * min(height * [1].z, [2].y)
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float4 Position   : POSITION;
    int4   BlendIndex : BLENDINDICES;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
};

// One bone per vertex.
float4 SkinPosition(float4 position, int index)
{
    float4 skinned;
    skinned.x = dot(position, BlendMatrices[index * 3 + 0]);
    skinned.y = dot(position, BlendMatrices[index * 3 + 1]);
    skinned.z = dot(position, BlendMatrices[index * 3 + 2]);
    skinned.w = position.w;
    return skinned;
}

VS_OUTPUT PlanarShadow_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = SkinPosition(i.Position, i.BlendIndex.x);
    float temp = min(position.y * IrradBlock[1].z, IrradBlock[2].y);
    Out.Color = float4(IrradBlock[0].xyz, IrradBlock[1].x + IrradBlock[1].y * temp);
    Out.Pos = mul(position, MVPMatrix);
    return Out;
}
#End
#PixelShader PlanarShadow_Skin ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     mov r0, v0
float4 PlanarShadow_Skin(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End
#End
