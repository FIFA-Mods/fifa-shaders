// LitTexture2IrradSpecMap_Skin: skinned player kit with a second texture blended over the first by its alpha, lit per
// vertex by the irradiance (color doubled), plus a specular highlight (times the specular map) and a rim light from
// above that are added per pixel.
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
// The DepthOfField vertex shader computes the rim light from the unskinned normal, the default one from the skinned
// normal.
//
// Names: the assembly originals have no names; ours follow the later games' versions of these shaders or are
// descriptive. Struct type names are ours.

#Source "VS"
// Original assembly, default technique (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_normal v2
//     dcl_color v3
//     dcl_texcoord0 v4
//     dcl_texcoord1 v5
//     dcl_blendindices v6
//
//     mov r8.x,   v6.x
//     add r8.x,   r8.x, v6.x
//     add r8.x,   r8.x, v6.x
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
//     dp3 r1.x, v2, c[a0.x+50]
//     dp3 r1.y, v2, c[a0.x+51]
//     dp3 r1.z, v2, c[a0.x+52]
//
//     dp3 r0.x, r1, c[4]
//     dp3 r0.y, r1, c[5]
//     dp3 r0.z, r1, c[6]
//
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     dp3 r3.x, r0, c26
//     dp3 r3.y, r0, c29
//     mov r3.w, c27.w
//     lit r4, r3
//     mul oD1.xyz, c27, r4.z
//
//     mul r3, r0, r0
//     mul r4.yz, r0.yz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c[8]
//     mad r6, c[9], r3.x, r6
//     mad r6, c[10], r3.y, r6
//     mad r6, c[11], r3.z, r6
//     mad r6, c[12], r4.y, r6
//     mad r6, c[13], r4.z, r6
//     mad r6, c[14], r5.y, r6
//     mad r6, c[15], r0.x, r6
//     mad r6, c[16], r0.y, r6
//     mad r7, c[17], r0.z, r6
//
//     mov r4.xyzw, c25.xyxy    // put "up vector" (0,1,0,1) into r4
//     dp3 r4.x, r1, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     dp3 r3.x, r1, c28
//     sub r3.x, c25.y, r3.x
//     mul oD1.w, r3.x, r4.x
//
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v5
//     mov oT2, v4
// Original assembly, DepthOfField technique (recovered from the debug info):
//     vs.1.1
//     dcl_position v0
//     dcl_normal v2
//     dcl_color v3
//     dcl_texcoord0 v4
//     dcl_texcoord1 v5
//     dcl_blendindices v6
//
//     mov r8.x,   v6.x
//     add r8.x,   r8.x, v6.x
//     add r8.x,   r8.x, v6.x
//
//     mov a0.x, r8.x
//
//     dp4 r0.x, v0, c[a0.x+50]
//     dp4 r0.y, v0, c[a0.x+51]
//     dp4 r0.z, v0, c[a0.x+52]
//     mov r0.w, v0.w
//
//     dp4 r8.x, r0, c0
//     dp4 r8.y, r0, c1
//     dp4 r8.z, r0, c2
//     dp4 r8.w, r0, c3
//     mov oPos, r8
//     mov oT3, r8
//
//     dp3 r1.x, v2, c[a0.x+50]
//     dp3 r1.y, v2, c[a0.x+51]
//     dp3 r1.z, v2, c[a0.x+52]
//
//     dp3 r0.x, r1, c[4]
//     dp3 r0.y, r1, c[5]
//     dp3 r0.z, r1, c[6]
//
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//
//     dp3 r3.x, r0, c26
//     dp3 r3.y, r0, c29
//     mov r3.w, c27.w
//     lit r4, r3
//     mul oD1.xyz, c27, r4.z
//
//     mul r3, r0, r0
//     mul r4.yz, r0.yz, r0.x
//     mul r5.y, r0.y, r0.z
//     mov r6, c[8]
//     mad r6, c[9], r3.x, r6
//     mad r6, c[10], r3.y, r6
//     mad r6, c[11], r3.z, r6
//     mad r6, c[12], r4.y, r6
//     mad r6, c[13], r4.z, r6
//     mad r6, c[14], r5.y, r6
//     mad r6, c[15], r0.x, r6
//     mad r6, c[16], r0.y, r6
//     mad r7, c[17], r0.z, r6
//
//     mov r4.xyzw, c25.xyxy    // put "up vector" (0,1,0,1) into r4
//     dp3 r4.x, v2, r4
//     max r4.x, r4.x, c25.x
//     mul r4.x, r4.x, r4.x
//     dp3 r3.x, v2, c28
//     sub r3.x, c25.y, r3.x
//     mul oD1.w, r3.x, r4.x
//
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oT0, v4
//     mov oT1, v5
//     mov oT2, v4
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 IrradBlock[10] : register(c8);
float4 ZeroOneTwoThree : register(c25);     // the constants 0, 1, 2, 3
float4 LightVec : register(c26);
float4 SpecColor : register(c27);           // rgb = color, w = power
float4 RimVec : register(c28);
float4 HalfVec : register(c29);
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
    float4 TextureUV2 : TEXCOORD2;
#ifdef DEPTHOFFIELD
    float4 Position   : TEXCOORD3;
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
// the 10 coefficients in IrradBlock; rgb = diffuse light.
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

// Blinn-Phong highlight.
float3 SpecularLight(float3 normal)
{
    return SpecColor.rgb * lit(dot(normal, LightVec.xyz), dot(normal, HalfVec.xyz), SpecColor.w).z;
}

// Light from above on surfaces turned away from RimVec.
float RimLight(float3 normal)
{
    float up = max(dot(normal, ZeroOneTwoThree.xyx), ZeroOneTwoThree.x);
    return (ZeroOneTwoThree.y - dot(normal, RimVec.xyz)) * (up * up);
}

VS_OUTPUT LitTexture2IrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = SkinPosition(i.Position, i.BlendIndex.x);
    Out.Pos = mul(position, MVPMatrix);
#ifdef DEPTHOFFIELD
    Out.Position = Out.Pos;
#endif
    float3 skinnedNormal = SkinNormal(i.Normal.xyz, i.BlendIndex.x);
    float3 normal = normalize(mul(skinnedNormal, (float3x3)ModelMatrix));
    Out.Diffuse = float4(Irradiance(normal).rgb * i.Color.rgb, i.Color.a);
#ifdef DEPTHOFFIELD
    float rim = RimLight(i.Normal.xyz);     // as in the original: the unskinned normal
#else
    float rim = RimLight(skinnedNormal);
#endif
    Out.Specular = float4(SpecularLight(normal), rim);
    Out.TextureUV0 = i.TextureUV0;
    Out.TextureUV1 = i.TextureUV1;
    Out.TextureUV2 = i.TextureUV0;
    return Out;
}
#End

#Technique "default"
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS
#End
#PixelShader LitTexture2IrradSpecMap_Skin ps_1_1
// Original assembly (recovered from the debug info):
//     ps.1.1
//
//     tex t0
//     tex t1
//     tex t2
//
//     mul r0, v0, t1
//     mul r1, v0, t0
//     lrp_x2 r0.rgb, t1.a, r0, r1
//     mov r0.a, t0.a
//     mad r0.rgb, v1.a, c0, r0
//     mad r0.rgb, v1, t2, r0
float4 RimColor : register(c0);
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha
sampler2D specMap : register(s2);

float4 LitTexture2IrradSpecMap_Skin(float4 Diffuse : COLOR0, float4 Specular : COLOR1, float4 TextureUV0 : TEXCOORD0, float4 TextureUV1 : TEXCOORD1,
    float4 TextureUV2 : TEXCOORD2) : COLOR0
{
    float4 texCol0 = tex2D(texture0, TextureUV0.xy);
    float4 texCol1 = tex2D(texture1, TextureUV1.xy);
    float4 specCol = tex2D(specMap, TextureUV2.xy);
    float3 color = lerp(Diffuse.rgb * texCol0.rgb, Diffuse.rgb * texCol1.rgb, texCol1.a) * 2;
    color += Specular.a * RimColor.rgb;
    color += Specular.rgb * specCol.rgb;
    return float4(color, texCol0.a);
}
#End
#End

#Technique "DepthOfField"
#VertexShader LitTexture2IrradSpecMap_Skin vs_1_1 source=VS DEPTHOFFIELD
#End
#PixelShader LitTexture2IrradSpecMap_Skin ps_2_0
// Original assembly (recovered from the debug info):
//     ps.2.0
//     dcl t0
//     dcl t1
//     dcl t2
//     dcl t3
//     dcl v0
//     dcl v1
//     dcl_2d s0
//     dcl_2d s1
//     dcl_2d s2
//     def c5, 1.0f, 1.0f, 0.0f, 1.0f
//     def c7, 2.0f, 2.0f, 2.0f, 2.0f
//
//     texld r4, t0, s0
//     texld r5, t1, s1
//     texld r6, t2, s2
//
//     mul r0, v0, r5
//     mul r1, v0, r4
//     lrp r0.rgb, r5.a, r0, r1
//     mul r0, r0, c7
//     mov r0.a, r4.a
//     mad r0.rgb, v1.a, c0, r0
//     mad r0.rgb, v1, r6, r0
//
//     mov oC0, r0
//
//     ; calculate blend factor here
//     mov r1, c5
//     sub r1.x, c8.z, t3.z
//     mul r1.x, r1.x, c9.x
//     sub r2.x, t3.z, c8.x
//     rcp r2.x, r2.x
//     mul r1.x, r1.x, r2.x
//     abs r1.x, r1.x
//
//     mul r1.x, r1.x, c9.z
//
//     mov oC1, r1
float4 RimColor : register(c0);
float4 LensConsts : register(c8);     // x = focal length, y = f-stop, z = focus distance
float4 BlurConsts : register(c9);     // x = focal length^2 / (f-stop * focus distance), z = strength
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha
sampler2D specMap : register(s2);

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
    float4 TextureUV2 : TEXCOORD2;
    float4 Position   : TEXCOORD3;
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

PS_OUTPUT LitTexture2IrradSpecMap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.TextureUV0.xy);
    float4 texCol1 = tex2D(texture1, i.TextureUV1.xy);
    float4 specCol = tex2D(specMap, i.TextureUV2.xy);
    o.Color.rgb = lerp(i.Diffuse.rgb * texCol0.rgb, i.Diffuse.rgb * texCol1.rgb, texCol1.a) * 2;
    o.Color.rgb += i.Specular.a * RimColor.rgb;
    o.Color.rgb += i.Specular.rgb * specCol.rgb;
    o.Color.a = texCol0.a;
    o.Blur = float4(BlurFactor(i.Position.z), 1, 0, 1);
    return o;
}
#End
#End
