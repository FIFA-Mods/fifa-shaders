// Gouraud_Skin: skinned mesh with plain vertex color.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same code.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Technique "default"
#VertexShader Gouraud_Skin vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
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
//     dp4 oPos.x, r8, c0
//     dp4 oPos.y, r8, c1
//     dp4 oPos.z, r8, c2
//     dp4 oPos.w, r8, c3
//
//     mov oD0, v1
float4x4 MVPMatrix : register(c0);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float4 Position   : POSITION;
    int4   BlendIndex : BLENDINDICES;
    float4 Color      : COLOR0;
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

VS_OUTPUT Gouraud_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(SkinPosition(i.Position, i.BlendIndex.x), MVPMatrix);
    Out.Color = i.Color;
    return Out;
}
#End
#PixelShader Gouraud_Skin ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     mov r0, v0
float4 Gouraud_Skin(float4 Color : COLOR0) : COLOR0
{
    return Color;
}
#End
#End
