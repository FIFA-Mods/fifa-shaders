// LitTextureIrradEnvmap_Skin: textured player geometry lit per vertex by the irradiance, plus a sphere-mapped
// reflection of constant strength. The vertices are already skinned.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 6 programs: same outputs (checked symbolically).
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1: vertex and pixel shader; 2: vertex shader, fixed-function pixels, 3 passes; 3: vertex shader,
//               fixed-function pixels
// The complete states of all implementations are in shaders_full.
//
// Names: the originals have no names; ours follow the later games' versions of these shaders or are descriptive.
// Struct type names are ours.

#Source "VS"
// Original assembly, default (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oT0, v4
//     dp3 r10.x, v2, c4
//     dp3 r10.y, v2, c5
//     mad oT1.x, r10.x, c38.z, c38.z
//     mad oT1.y, -r10.y, c38.z, c38.z
//     dp3 r0.x, v2, c8
//     dp3 r0.y, v2, c9
//     dp3 r0.z, v2, c10
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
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
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
//     mov oD1, c39.w
//     slt oD1.w, c0, c0
float4x4 MVPMatrix : register(c0);
float4x4 ModelViewMatrix : register(c4);
float4x4 ModelMatrix : register(c8);
float4 IrradBlock[10] : register(c20);
float4 EnvMapConsts : register(c38);        // z = 0.5
float4 ReflectionConsts : register(c39);    // w = strength

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Normal     : NORMAL;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 Specular   : COLOR1;
    float2 TextureUV1 : TEXCOORD1;
};

// Irradiance for a unit normal: a quadratic polynomial in the normal (second-order spherical harmonics) with
// the 10 coefficients in IrradBlock; rgb = diffuse light.
// As in the original, the n.x * n.y term is missing: IrradBlock[4] gets n.x * n.z, like IrradBlock[5]. The assembly
// computes the products with "mul r4.yz, r0.yz, r0.x", meaning r4.y = n.y * n.x and r4.z = n.z * n.x, but a short
// source swizzle repeats its last component (.yz is .yzzz), so both get n.z * n.x.
float4 Irradiance(float3 n, int first)
{
    return IrradBlock[first + 0]
         + IrradBlock[first + 1] * (n.x * n.x) + IrradBlock[first + 2] * (n.y * n.y) + IrradBlock[first + 3] * (n.z * n.z)
         + IrradBlock[first + 4] * (n.x * n.z) + IrradBlock[first + 5] * (n.x * n.z) + IrradBlock[first + 6] * (n.y * n.z)
         + IrradBlock[first + 7] * n.x + IrradBlock[first + 8] * n.y + IrradBlock[first + 9] * n.z;
}

VS_OUTPUT LitTextureIrradEnvmap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = float4(Irradiance(normal, 0).rgb * i.Color.rgb, i.Color.a);
    float2 viewNormal = mul(i.Normal.xyz, (float3x3)ModelViewMatrix).xy;
    Out.TextureUV1 = viewNormal * EnvMapConsts.zz * float2(1, -1) + EnvMapConsts.z;       // sphere map
    Out.Specular = float4(ReflectionConsts.www, 0);
    return Out;
}
#End

#Source "VS_IRRAD"
// Original assembly, default_2_pass1, default_2_pass3, default_3 (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oT0, v4
//     dp3 r0.x, v2, c8
//     dp3 r0.y, v2, c9
//     dp3 r0.z, v2, c10
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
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
//     mul oD0, r7, v3
//     mov oD0.w, v3.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c8);
float4 IrradBlock[10] : register(c20);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Normal     : NORMAL;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Diffuse    : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

// Irradiance for a unit normal: a quadratic polynomial in the normal (second-order spherical harmonics) with
// the 10 coefficients in IrradBlock; rgb = diffuse light.
// As in the original, the n.x * n.y term is missing: IrradBlock[4] gets n.x * n.z, like IrradBlock[5]. The assembly
// computes the products with "mul r4.yz, r0.yz, r0.x", meaning r4.y = n.y * n.x and r4.z = n.z * n.x, but a short
// source swizzle repeats its last component (.yz is .yzzz), so both get n.z * n.x.
float4 Irradiance(float3 n, int first)
{
    return IrradBlock[first + 0]
         + IrradBlock[first + 1] * (n.x * n.x) + IrradBlock[first + 2] * (n.y * n.y) + IrradBlock[first + 3] * (n.z * n.z)
         + IrradBlock[first + 4] * (n.x * n.z) + IrradBlock[first + 5] * (n.x * n.z) + IrradBlock[first + 6] * (n.y * n.z)
         + IrradBlock[first + 7] * n.x + IrradBlock[first + 8] * n.y + IrradBlock[first + 9] * n.z;
}

VS_OUTPUT LitTextureIrradEnvmap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = float4(Irradiance(normal, 0).rgb * i.Color.rgb, i.Color.a);
    return Out;
}
#End

#Source "VS_ENVMAP"
// Original assembly, default_2_pass2 (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     dp3 r10.x, v2, c4
//     dp3 r10.y, v2, c5
//     mad oT0.x, r10.x, c38.z, c38.z
//     mad oT0.y, -r10.y, c38.z, c38.z
//     mov oD1, c39.w
//     slt oD1.w, c0, c0
float4x4 MVPMatrix : register(c0);
float4x4 ModelViewMatrix : register(c4);
float4 EnvMapConsts : register(c38);        // z = 0.5
float4 ReflectionConsts : register(c39);    // w = strength

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Normal     : NORMAL;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Specular   : COLOR1;
    float2 TextureUV0 : TEXCOORD0;
};

VS_OUTPUT LitTextureIrradEnvmap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float2 viewNormal = mul(i.Normal.xyz, (float3x3)ModelViewMatrix).xy;
    Out.TextureUV0 = viewNormal * EnvMapConsts.zz * float2(1, -1) + EnvMapConsts.z;       // sphere map
    Out.Specular = float4(ReflectionConsts.www, 0);
    return Out;
}
#End

#Source "PS"
// Original assembly, default (disassembled):
//     ps_1_1
//     tex t0
//     tex t1
//     mad r1, v1, t1, t0
//     mul r0, v0, r1
sampler2D texture0 : register(s0);
sampler2D envMap : register(s1);

struct PS_INPUT
{
    float4 Diffuse    : COLOR0;
    float4 Specular   : COLOR1;
    float4 TextureUV0 : TEXCOORD0;
    float4 TextureUV1 : TEXCOORD1;
};

float4 LitTextureIrradEnvmap_Skin(PS_INPUT i) : COLOR0
{
    float4 texCol0 = tex2D(texture0, i.TextureUV0.xy);
    float4 envCol = tex2D(envMap, i.TextureUV1.xy);
    return i.Diffuse * (i.Specular * envCol + texCol0);
}
#End

#Technique "default"
#VertexShader LitTextureIrradEnvmap_Skin vs_1_1 source=VS
#End
#PixelShader LitTextureIrradEnvmap_Skin ps_1_1 source=PS
#End
#End

#Technique "default_2_pass1"
#VertexShader LitTextureIrradEnvmap_Skin vs_1_1 source=VS_IRRAD
#End
// pixels: fixed function
//   stage 0: color SELECTARG1(TEXTURE), alpha SELECTARG1(TEXTURE)
#End

#Technique "default_2_pass2"
// state: TransparencyMethod = 1
// state: SrcBlend = ONE
// state: DstBlend = ONE
#VertexShader LitTextureIrradEnvmap_Skin vs_1_1 source=VS_ENVMAP
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha SELECTARG1(TEXTURE)
#End

#Technique "default_2_pass3"
// state: TransparencyMethod = 1
// state: SrcBlend = DESTCOLOR
// state: DstBlend = ZERO
#VertexShader LitTextureIrradEnvmap_Skin vs_1_1 source=VS_IRRAD
#End
// pixels: fixed function
//   stage 0: color SELECTARG2(DIFFUSE), alpha SELECTARG1(TEXTURE)
#End

#Technique "default_3"
#VertexShader LitTextureIrradEnvmap_Skin vs_1_1 source=VS_IRRAD
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, CURRENT), alpha SELECTARG1(TEXTURE)
#End
