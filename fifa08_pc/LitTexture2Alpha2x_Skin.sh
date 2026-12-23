// LitTexture2Alpha2x_Skin: skinned player kit with a second texture blended over the first by its alpha, lit per
// vertex by the irradiance (color doubled). The specular level is output but not used.
// Original: EA FIFA, hand-written assembly (the original text survives in the debug info and is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): default VS, default PS, DepthOfField VS, DepthOfField PS same outputs
// (checked symbolically).
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default       -
//   DepthOfField  DEPTHOFFIELD  also passes the clip-space position on; the pixel shader writes a blur amount
//                               (thin-lens model) to a second render target
// FIFA 08 selects DepthOfField for all shaders while depth of field is on, else default.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Source "VS"
// Original assembly, default technique (recovered from the debug info):
//     vs.1.1
//      dcl_position v0
//      dcl_normal v1
//      dcl_color v2
//      dcl_texcoord0 v3
//      dcl_texcoord1 v4
//      dcl_blendindices v5
//
//      mov r8.x,   v5.x
//      add r8.x,   r8.x, v5.x
//      add r8.x,   r8.x, v5.x
//
//      mov a0.x, r8.x
//
//      dp4 r8.x, v0, c[a0.x+50]
//      dp4 r8.y, v0, c[a0.x+51]
//      dp4 r8.z, v0, c[a0.x+52]
//      mov r8.w, v0.w
//
//      dp4 oPos.x, r8, c0
//      dp4 oPos.y, r8, c1
//      dp4 oPos.z, r8, c2
//      dp4 oPos.w, r8, c3
//
//      mov oT0, v3
//      mov oT1, v4
//
//      dp3 r8.x, v1, c[a0.x+50]
//      dp3 r8.y, v1, c[a0.x+51]
//      dp3 r8.z, v1, c[a0.x+52]
//
//      dp3 r0.x, r8, c[4]
//      dp3 r0.y, r8, c[5]
//      dp3 r0.z, r8, c[6]
//
//      dp3 r0.w, r0, r0
//      rsq r0.w, r0.w
//      mul         r0,     r0,     r0.w
//
//      mul r3,     r0,     r0
//      mul r4.yz,  r0.yz,  r0.x
//      mul r5.y,   r0.y,   r0.z
//      mov r6,  c[16]
//      mad r6,  c[17], r3.x, r6
//      mad r6,  c[18], r3.y, r6
//      mad r6,  c[19], r3.z, r6
//      mad r6,  c[20], r4.y, r6
//      mad r6,  c[21], r4.z, r6
//      mad r6,  c[22], r5.y, r6
//      mad r6,  c[23], r0.x, r6
//      mad r6,  c[24], r0.y, r6
//      mad r7,  c[25], r0.z, r6
//
//      mul oD0, r7, v2
//      mov oD0.w, v2.w
//      mov oD1, r7.w
//      mov oD1.w, v2.w
// Original assembly, DepthOfField technique (recovered from the debug info):
//     vs.1.1
//      dcl_position v0
//      dcl_normal v1
//      dcl_color v2
//      dcl_texcoord0 v3
//      dcl_texcoord1 v4
//      dcl_blendindices v5
//
//      mov r8.x,   v5.x
//      add r8.x,   r8.x, v5.x
//      add r8.x,   r8.x, v5.x
//
//      mov a0.x, r8.x
//
//      dp4 r8.x, v0, c[a0.x+50]
//      dp4 r8.y, v0, c[a0.x+51]
//      dp4 r8.z, v0, c[a0.x+52]
//      mov r8.w, v0.w
//
//      dp4 r0.x, r8, c0
//      dp4 r0.y, r8, c1
//      dp4 r0.z, r8, c2
//      dp4 r0.w, r8, c3
//
//      mov oPos, r0
//      mov oT2, r0
//
//      mov oT0, v3
//      mov oT1, v4
//
//      dp3 r8.x, v1, c[a0.x+50]
//      dp3 r8.y, v1, c[a0.x+51]
//      dp3 r8.z, v1, c[a0.x+52]
//
//      dp3 r0.x, r8, c[4]
//      dp3 r0.y, r8, c[5]
//      dp3 r0.z, r8, c[6]
//
//      dp3 r0.w, r0, r0
//      rsq r0.w, r0.w
//      mul         r0,     r0,     r0.w
//
//      mul r3,     r0,     r0
//      mul r4.yz,  r0.yz,  r0.x
//      mul r5.y,   r0.y,   r0.z
//      mov r6,  c[16]
//      mad r6,  c[17], r3.x, r6
//      mad r6,  c[18], r3.y, r6
//      mad r6,  c[19], r3.z, r6
//      mad r6,  c[20], r4.y, r6
//      mad r6,  c[21], r4.z, r6
//      mad r6,  c[22], r5.y, r6
//      mad r6,  c[23], r0.x, r6
//      mad r6,  c[24], r0.y, r6
//      mad r7,  c[25], r0.z, r6
//
//      mul oD0, r7, v2
//      mov oD0.w, v2.w
//      mov oD1, r7.w
//      mov oD1.w, v2.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 IrradBlock[10] : register(c16);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float4 Position   : POSITION;
    int4   BlendIndex : BLENDINDICES;
    float4 Normal     : NORMAL;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD2;
#endif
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

float3 SkinNormal(float3 normal, int index)
{
    float3 skinned;
    skinned.x = dot(normal, BlendMatrices[index * 3 + 0].xyz);
    skinned.y = dot(normal, BlendMatrices[index * 3 + 1].xyz);
    skinned.z = dot(normal, BlendMatrices[index * 3 + 2].xyz);
    return skinned;
}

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

VS_OUTPUT LitTexture2Alpha2x_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = SkinPosition(i.Position, i.BlendIndex.x);
    Out.Pos = mul(position, MVPMatrix);
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    float3 skinnedNormal = SkinNormal(i.Normal.xyz, i.BlendIndex.x);
    float3 normal = normalize(mul(skinnedNormal, (float3x3)ModelMatrix));
    float4 irrad = Irradiance(normal);
    Out.Diffuse = float4(irrad.rgb * i.Color.rgb, i.Color.a);
    Out.Specular = float4(irrad.www, i.Color.a);
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV1;
    return Out;
}
#End

#Technique "default"
#VertexShader LitTexture2Alpha2x_Skin vs_1_1 source=VS
#End
#PixelShader LitTexture2Alpha2x_Skin ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//     tex t0
//     tex t1
//
//     mul r0, v0, t1
//     mul r1, v0, t0
//     lrp_x2 r0.rgb, t1.a, r0, r1
//
//     mov r0.a, t0.a
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha

float4 LitTexture2Alpha2x_Skin(float4 Diffuse : COLOR0, float4 TextureUV0 : TEXCOORD0, float4 TextureUV1 : TEXCOORD1) : COLOR0
{
    float4 texCol0 = tex2D(texture0, TextureUV0.xy);
    float4 texCol1 = tex2D(texture1, TextureUV1.xy);
    return float4(lerp(Diffuse.rgb * texCol0.rgb, Diffuse.rgb * texCol1.rgb, texCol1.a) * 2, texCol0.a);
}
#End
#End

#Technique "DepthOfField"
#VertexShader LitTexture2Alpha2x_Skin vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader LitTexture2Alpha2x_Skin ps_2_0
// Original assembly (recovered from the debug info):
//             ps.2.0
//             dcl t0
//             dcl t1
//             dcl t2
//             dcl v0
//             dcl_2d s0
//             dcl_2d s1
//             def c5, 1.0f, 1.0f, 0.0f, 1.0f
//
//             texld r4, t0, s0
//             texld r5, t1, s1
//
//             mul r0, v0, r5
//             mul r1, v0, r4
//             lrp r0.rgb, r5.a, r0, r1
//             add r0, r0, r0
//
//             mov r0.a, r4.a
//             mov oC0, r0
//
//     ; calculate blend factor here
//     mov r1, c5
//     sub r1.x, c8.z, t2.z
//     mul r1.x, r1.x, c9.x
//     sub r2.x, t2.z, c8.x
//     rcp r2.x, r2.x
//     mul r1.x, r1.x, r2.x
//     abs r1.x, r1.x
//
//     mul r1.x, r1.x, c9.z
//
//     mov oC1, r1
float4 LensConsts : register(c8);     // x = focal length, y = f-stop, z = focus distance
float4 BlurConsts : register(c9);     // x = focal length^2 / (f-stop * focus distance), z = strength
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 Position   : TEXCOORD2;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
    float4 Blur  : COLOR1;
};

// Thin-lens blur amount at the distance z; the DepthOfField shader reads it from the second render target.
float BlurFactor(float z)
{
    return abs((LensConsts.z - z) * BlurConsts.x / (z - LensConsts.x)) * BlurConsts.z;
}

PS_OUTPUT LitTexture2Alpha2x_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.TextureUV0.xy);
    float4 texCol1 = tex2D(texture1, i.TextureUV1.xy);
    o.Color = float4(lerp(i.Diffuse.rgb * texCol0.rgb, i.Diffuse.rgb * texCol1.rgb, texCol1.a) * 2, texCol0.a);
    o.Blur = float4(BlurFactor(i.Position.z), 1, 0, 1);
    return o;
}
#End
#End
