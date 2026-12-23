// IrradLitTextureEnvmapMasked2x: textured geometry lit per vertex by the irradiance (color doubled) with a sphere-map
// reflection masked by the texture alpha.
// Original: FM09 (Bright Future), hand-written assembly (the text is not stored; its disassembly is kept below as
// comments, with a blank line where the original has other lines in between); translated to HLSL here with the original
// profiles.
// Verified with tools\verify.py (translations): VS same outputs (checked symbolically), PS same outputs (checked
// symbolically).
//
// Written for FM09 by Bright Future, after EA's IrradLit shaders: the same irradiance computation, plus a sphere-map
// reflection. As in the original, the specular alpha is set to 0 (the assembly does it with "slt oD1.w, c0, c0").
//
// Names: the assembly originals have no names; MVPMatrix, ModelMatrix and IrradBlock follow the engine's render-method
// tables (here IrradBlock sits at c20 instead of EA's c16), the others are descriptive guesses from how the code uses
// them.

#Technique "default"
#VertexShader IrradLitTextureEnvmapMasked2x vs_1_1
// Original assembly (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//     dcl_normal v3
//
//     m4x4 r9, v0, c0
//
//     mov oPos, r9
//     mov oT0, v2
//
//     dp3 r0.x, v3, c4
//     dp3 r0.y, v3, c5
//     dp3 r0.z, v3, c6
//
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     m4x4 r1, v0, c4
//
//     dp3 r1.w, r1, r1
//     rsq r1.w, r1.w
//     mul r1, r1, r1.w
//
//     dp3 r2, r1, r0
//     mul r3, c37.z, r2
//     mul r4, r3, r0
//     add r5, r1, -r4
//
//     mad oT1.x, r5.x, c38.z, c38.z
//     mad oT1.y, -r5.y, c38.z, c38.z
//
//     dp3 r0.x, v3, c8
//     dp3 r0.y, v3, c9
//     dp3 r0.z, v3, c10
//
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     mul r3, r0, r0
//     mul r4.yz, r0.yzzz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c20
//     mad r6, c21, r3.x, r6
//     mad r6, c22, r3.y, r6
//     mad r6, c23, r3.z, r6
//     mad r6, c24, r4.y, r6
//     mad r6, c25, r4.z, r6
//     mad r6, c26, r5.y, r6
//     mad r6, c27, r0.x, r6
//     mad r6, c28, r0.y, r6
//     mad r7, c29, r0.z, r6
//
//     mul oD0, r7, v1
//     mov oD0.w, v1.w
//
//     mov oD1, c31.x
//     slt oD1.w, c0, c0
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4x4 IrradNormalMatrix : register(c8);   // rotates the normal for the irradiance (only c8-c10 are read)
float4 IrradBlock[10] : register(c20);
float4 EnvmapLevel : register(c31);           // x = strength of the reflection
float4 ReflectConsts : register(c37);         // z = reflection factor (2 for a mirror reflection)
float4 SphereMapConsts : register(c38);       // z = scale and offset from the reflected vector to sphere-map UVs

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 Normal     : NORMAL;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 TextureUV0 : TEXCOORD0;
    float2 TextureUV1 : TEXCOORD1;   // sphere-map coordinates
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;      // rgb = reflection strength, a = 0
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

VS_OUTPUT IrradLitTextureEnvmapMasked2x(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;

    // sphere map: the view direction (from the origin of world space) reflected on the normal
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    float3 viewDir = normalize(mul(i.Position, ModelMatrix).xyz);
    float3 reflectVec = viewDir - ReflectConsts.z * dot(viewDir, normal) * normal;
    Out.TextureUV1 = float2(reflectVec.x, -reflectVec.y) * SphereMapConsts.z + SphereMapConsts.z;

    float3 irradNormal = normalize(mul(i.Normal.xyz, (float3x3)IrradNormalMatrix));
    float4 irrad = Irradiance(irradNormal);
    Out.Diffuse = float4(irrad.rgb * i.Color.rgb, i.Color.a);
    Out.Specular = float4(EnvmapLevel.xxx, 0);
    return Out;
}
#End
#PixelShader IrradLitTextureEnvmapMasked2x ps_1_1
// Original assembly (disassembled; the text is not stored):
//     ps_1_1
//     tex t0
//     tex t1
//
//     mul_x2 r1, v0, t0
//     mul r0, t1, v1
//     mad r0.xyz, r0, t0.w, r1
//     mad r0.w, t1.w, v1, r1
sampler2D IrradLitTextureEnvmapMasked2xSampler : register(s0);
sampler2D EnvmapSampler : register(s1);

float4 IrradLitTextureEnvmapMasked2x(float4 Diffuse : COLOR0, float4 Specular : COLOR1, float4 TextureUV0 : TEXCOORD0,
            float2 TextureUV1 : TEXCOORD1) : COLOR0
{
    float4 texCol = tex2D(IrradLitTextureEnvmapMasked2xSampler, TextureUV0.xy);
    float4 envCol = tex2D(EnvmapSampler, TextureUV1);
    float4 base = Diffuse * texCol * 2;
    // the texture alpha masks the reflection
    return float4(envCol.rgb * Specular.rgb * texCol.a + base.rgb, envCol.a * Specular.a + base.a);
}
#End
#End
