// IrradLitGouraud2x: untextured geometry lit per vertex by the irradiance (color doubled, plus specular).
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same outputs (checked
// symbolically).
//
// Names: the assembly originals have no names; ours follow the engine's constant names (MVPMatrix, ModelMatrix,
// IrradBlock, from GfxCore's render-method tables). Struct type names are ours.

#Technique "default"
#VertexShader IrradLitGouraud2x vs_1_1
// Original assembly (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_color v1
//     dcl_normal v2
//
//     // --------------------------------------------------------
//     // Set the address register
//     // --------------------------------------------------------
//     mov a0.x, c26.x
//
//     // --------------------------------------------------------
//     // Transform Coordinates by WVP matrix
//     // --------------------------------------------------------
//
//     // Transform Coordinates
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     // --------------------------------------------------------
//     // Move NORMAL into model/world space and NORMALIZE it
//     // --------------------------------------------------------
//
//     //Transform Normals
//     dp3 r0.x, v2, c4 // MODELMATRIX
//     dp3 r0.y, v2, c5 // MODELMATRIX
//     dp3 r0.z, v2, c6 // MODELMATRIX
//
//     //Re-normalize the normal
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     // Ok, now that we have a normalized normal, do
//     // the irradiance computation:
//     // put squares into r3
//     mul r3, r0, r0
//     mul r4.yz, r0.yz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c[16]
//     mad r6, c[17], r3.x, r6
//     mad r6, c[18], r3.y, r6
//     mad r6, c[19], r3.z, r6
//     mad r6, c[20], r4.y, r6
//     mad r6, c[21], r4.z, r6
//     mad r6, c[22], r5.y, r6
//     mad r6, c[23], r0.x, r6
//     mad r6, c[24], r0.y, r6
//     mad r7, c[25], r0.z, r6
//
//     // --------------------------------------------------------
//     // (IRRADLIGHT)*VERTEX COLOUR
//     // --------------------------------------------------------
//
//     mul oD0, r7, v1
//     mov oD0.w, v1.w
//     mov oD1, r7.w
//     mov oD1.w, v1.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 IrradBlock[10] : register(c16);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 Normal     : NORMAL;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
};

// Irradiance for a unit normal: a quadratic polynomial in the normal (second-order spherical harmonics) with
// the 10 coefficients in IrradBlock; rgb = diffuse light, w = specular level.
// As in the original, the n.x * n.y term is missing: IrradBlock[4] gets n.x * n.z, like IrradBlock[5]. The assembly
// computes the products with "mul r4.yz, r0.yz, r0.x", meaning r4.y = n.y * n.x and r4.z = n.z * n.x, but a short
// source swizzle repeats its last component (.yz is .yzzz), so both get n.z * n.x.
float4 Irradiance(float3 n)
{
    return IrradBlock[0]
         + IrradBlock[1] * (n.x * n.x) + IrradBlock[2] * (n.y * n.y) + IrradBlock[3] * (n.z * n.z)
         + IrradBlock[4] * (n.x * n.z) + IrradBlock[5] * (n.x * n.z) + IrradBlock[6] * (n.y * n.z)
         + IrradBlock[7] * n.x + IrradBlock[8] * n.y + IrradBlock[9] * n.z;
}

// The assembly also loads the address register a0 from a constant and never uses it; HLSL cannot express that.
VS_OUTPUT IrradLitGouraud2x(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    float4 irrad = Irradiance(normal);
    Out.Diffuse = float4(irrad.rgb * i.Color.rgb, i.Color.a);
    Out.Specular = float4(irrad.www, i.Color.a);
    return Out;
}
#End
#PixelShader IrradLitGouraud2x ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//
//     mov_x2 r0, v0
//     add r0, v1, r0
//     mov r0.a, v0
float4 IrradLitGouraud2x(float4 Diffuse : COLOR0, float4 Specular : COLOR1) : COLOR0
{
    return float4(Diffuse.rgb * 2 + Specular.rgb, Diffuse.a);
}
#End
#End
