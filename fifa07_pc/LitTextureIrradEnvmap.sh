// LitTextureIrradEnvmap: static textured geometry lit per vertex by the irradiance, plus a sphere-mapped reflection
// of constant strength.
// Original: EA FIFA (eaglrm.o), Direct3D 8 assembly (the text is not stored; its disassembly is kept below as
// comments); translated to HLSL here with the original profiles.
// Verified with tools\verify.py (translations): all 10 programs are equivalent: 9 same outputs (checked
// symbolically), 1 same instructions apart from order, operand order or matrix macros.
//
// Techniques (the names are ours) and their implementations; the engine takes the first one the graphics card supports:
//   0 default   1, 3: vertex shader, fixed-function pixels; 2: vertex shader, fixed-function pixels, 2 passes
//   1 fog       1, 3: vertex shader, fixed-function pixels; 2: vertex shader, fixed-function pixels, 2 passes
//   2 simple    1: vertex and pixel shader; 2-3: fixed function only
// FIFA 07 selects fog while SGR::Fog is on, else default; simple for objects created while a certain global flag is
// set.
// The complete states of all implementations are in shaders_full.
//
// Only the simple technique has a pixel shader; the others combine the textures with the fixed-function texture
// stages, and their fog is the fixed-function fog. The two-pass implementation uses three directional lights instead
// of the irradiance.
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
//     mov oT0, v3
//     dp3 r10.x, v1, c4
//     dp3 r10.y, v1, c5
//     mad oT1.x, r10.x, c38.z, c38.z
//     mad oT1.y, -r10.y, c38.z, c38.z
//     dp3 r0.x, v1, c8
//     dp3 r0.y, v1, c9
//     dp3 r0.z, v1, c10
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
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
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

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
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

#Source "VS_LIGHTS"
// Original assembly, default_2_pass1 (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oT0, v3
//     dp3 r0.x, v1, c8
//     dp3 r0.y, v1, c9
//     dp3 r0.z, v1, c10
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     mul r3, r0.x, c30
//     mad r4, r0.y, c31, r3
//     mad r1, r0.z, c32, r4
//     max r1, r1, c37.x
//     mul r5, c33, r1.x
//     mad r6, c34, r1.y, r5
//     mad r7, c35, r1.z, r6
//     mov r7.w, c37.y
//     mad oD0, r7, v2, c36
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c8);
float4 LightBlock[7] : register(c30);        // [0]-[2] directions, [3]-[5] colors, [6] ambient
int4 ZeroOneTwoThree : register(c37);        // the constants 0, 1, 2, 3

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

// Three directional lights (the light directions are the rows of a matrix stored by columns) and ambient light.
float4 ThreeLights(float3 normal)
{
    float3 level = normal.x * LightBlock[0].xyz + normal.y * LightBlock[1].xyz + normal.z * LightBlock[2].xyz;
    level = max(level, ZeroOneTwoThree.x);
    float4 light = level.x * LightBlock[3] + level.y * LightBlock[4] + level.z * LightBlock[5];
    light.w = ZeroOneTwoThree.y;
    return light;
}

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = ThreeLights(normal) * i.Color + LightBlock[6];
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
//     dp3 r10.x, v1, c4
//     dp3 r10.y, v1, c5
//     mad oT0.x, r10.x, c38.z, c38.z
//     mad oT0.y, -r10.y, c38.z, c38.z
//     mov oD0, c39.w
//     slt oD0.w, c0, c0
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
    float4 Diffuse    : COLOR0;
    float2 TextureUV0 : TEXCOORD0;
};

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float2 viewNormal = mul(i.Normal.xyz, (float3x3)ModelViewMatrix).xy;
    Out.TextureUV0 = viewNormal * EnvMapConsts.zz * float2(1, -1) + EnvMapConsts.z;       // sphere map
    Out.Diffuse = float4(ReflectionConsts.www, 0);
    return Out;
}
#End

#Source "VS_IRRAD"
// Original assembly, default_3 (disassembled):
//     vs_1_1
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oT0, v3
//     dp3 r0.x, v1, c8
//     dp3 r0.y, v1, c9
//     dp3 r0.z, v1, c10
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
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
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

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = float4(Irradiance(normal, 0).rgb * i.Color.rgb, i.Color.a);
    return Out;
}
#End

#Source "VS_FOG"
// Original assembly, fog (disassembled):
//     vs_1_1
//     dp4 r11.x, v0, c0
//     dp4 r11.y, v0, c1
//     dp4 r11.z, v0, c2
//     dp4 r11.w, v0, c3
//     mov oPos, r11
//     mul r10.w, c40.w, r11.w
//     mul r10.w, r10.w, r10.w
//     exp oFog.x, -r10.w
//     mov oT0, v3
//     dp3 r10.x, v1, c4
//     dp3 r10.y, v1, c5
//     mad oT1.x, r10.x, c38.z, c38.z
//     mad oT1.y, -r10.y, c38.z, c38.z
//     dp3 r0.x, v1, c8
//     dp3 r0.y, v1, c9
//     dp3 r0.z, v1, c10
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
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
//     mov oD1, c39.w
//     slt oD1.w, c0, c0
float4x4 MVPMatrix : register(c0);
float4x4 ModelViewMatrix : register(c4);
float4x4 ModelMatrix : register(c8);
float4 IrradBlock[10] : register(c20);
float4 EnvMapConsts : register(c38);        // z = 0.5
float4 ReflectionConsts : register(c39);    // w = strength
float4 FogConsts : register(c40);           // w = density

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
    float  Fog        : FOG;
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

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float fogDepth = FogConsts.w * Out.Pos.w;
    Out.Fog = exp2(-(fogDepth * fogDepth));
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = float4(Irradiance(normal, 0).rgb * i.Color.rgb, i.Color.a);
    float2 viewNormal = mul(i.Normal.xyz, (float3x3)ModelViewMatrix).xy;
    Out.TextureUV1 = viewNormal * EnvMapConsts.zz * float2(1, -1) + EnvMapConsts.z;       // sphere map
    Out.Specular = float4(ReflectionConsts.www, 0);
    return Out;
}
#End

#Source "VS_LIGHTS_FOG"
// Original assembly, fog_2_pass1 (disassembled):
//     vs_1_1
//     dp4 r11.x, v0, c0
//     dp4 r11.y, v0, c1
//     dp4 r11.z, v0, c2
//     dp4 r11.w, v0, c3
//     mov oPos, r11
//     mov oFog.x, r11.w
//     mov oT0, v3
//     dp3 r0.x, v1, c8
//     dp3 r0.y, v1, c9
//     dp3 r0.z, v1, c10
//     dp3 r0.w, r0, r0
//     rsq r0.w, r0.w
//     mul r0, r0, r0.w
//     mul r3, r0.x, c30
//     mad r4, r0.y, c31, r3
//     mad r1, r0.z, c32, r4
//     max r1, r1, c37.x
//     mul r5, c33, r1.x
//     mad r6, c34, r1.y, r5
//     mad r7, c35, r1.z, r6
//     mov r7.w, c37.y
//     mad oD0, r7, v2, c36
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c8);
float4 LightBlock[7] : register(c30);        // [0]-[2] directions, [3]-[5] colors, [6] ambient
int4 ZeroOneTwoThree : register(c37);        // the constants 0, 1, 2, 3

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
    float  Fog        : FOG;
    float4 Diffuse    : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

// Three directional lights (the light directions are the rows of a matrix stored by columns) and ambient light.
float4 ThreeLights(float3 normal)
{
    float3 level = normal.x * LightBlock[0].xyz + normal.y * LightBlock[1].xyz + normal.z * LightBlock[2].xyz;
    level = max(level, ZeroOneTwoThree.x);
    float4 light = level.x * LightBlock[3] + level.y * LightBlock[4] + level.z * LightBlock[5];
    light.w = ZeroOneTwoThree.y;
    return light;
}

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Fog = Out.Pos.w;
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = ThreeLights(normal) * i.Color + LightBlock[6];
    return Out;
}
#End

#Source "VS_ENVMAP_FOG"
// Original assembly, fog_2_pass2 (disassembled):
//     vs_1_1
//     dp4 r11.x, v0, c0
//     dp4 r11.y, v0, c1
//     dp4 r11.z, v0, c2
//     dp4 r11.w, v0, c3
//     mov oPos, r11
//     mov oFog.x, r11.w
//     dp3 r10.x, v1, c4
//     dp3 r10.y, v1, c5
//     mad oT0.x, r10.x, c38.z, c38.z
//     mad oT0.y, -r10.y, c38.z, c38.z
//     mov oD0, c39.w
//     slt oD0.w, c0, c0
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
    float  Fog        : FOG;
    float4 Diffuse    : COLOR0;
    float2 TextureUV0 : TEXCOORD0;
};

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Fog = Out.Pos.w;
    float2 viewNormal = mul(i.Normal.xyz, (float3x3)ModelViewMatrix).xy;
    Out.TextureUV0 = viewNormal * EnvMapConsts.zz * float2(1, -1) + EnvMapConsts.z;       // sphere map
    Out.Diffuse = float4(ReflectionConsts.www, 0);
    return Out;
}
#End

#Source "VS_IRRAD_FOG"
// Original assembly, fog_3 (disassembled):
//     vs_1_1
//     dp4 r11.x, v0, c0
//     dp4 r11.y, v0, c1
//     dp4 r11.z, v0, c2
//     dp4 r11.w, v0, c3
//     mov oPos, r11
//     mul r10.w, c40.w, r11.w
//     mul r10.w, r10.w, r10.w
//     exp oFog.x, -r10.w
//     mov oT0, v3
//     dp3 r0.x, v1, c8
//     dp3 r0.y, v1, c9
//     dp3 r0.z, v1, c10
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
//     mul oD0, r7, v2
//     mov oD0.w, v2.w
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c8);
float4 IrradBlock[10] : register(c20);
float4 FogConsts : register(c40);           // w = density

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
    float  Fog        : FOG;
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

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    float fogDepth = FogConsts.w * Out.Pos.w;
    Out.Fog = exp2(-(fogDepth * fogDepth));
    Out.TextureUV0 = i.TextureUV0;
    float3 normal = normalize(mul(i.Normal.xyz, (float3x3)ModelMatrix));
    Out.Diffuse = float4(Irradiance(normal, 0).rgb * i.Color.rgb, i.Color.a);
    return Out;
}
#End

#Source "VS_SIMPLE"
// Original assembly, simple (disassembled):
//     vs_1_1
//     mov a0.x, c37.x
//     dp4 oPos.x, v0, c0
//     dp4 oPos.y, v0, c1
//     dp4 oPos.z, v0, c2
//     dp4 oPos.w, v0, c3
//     mov oD0, v2
//     mov oT0, v3
float4x4 MVPMatrix : register(c0);

struct VS_INPUT
{
    float4 Position   : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

// The assembly also loads the address register a0 from a constant and never uses it; HLSL cannot express that.
VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End

#Source "PS_SIMPLE"
// Original assembly, simple (disassembled):
//     ps_1_1
//     tex t0
//     mul_x2 r0.xyz, v0, t0
//     mul r0.w, v0, t0
sampler2D LitTextureIrradEnvmapSampler : register(s0);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
};

float4 LitTextureIrradEnvmap(PS_INPUT i) : COLOR0
{
    float4 texCol = tex2D(LitTextureIrradEnvmapSampler, i.TextureUV0.xy);
    float4 color = float4(texCol.rgb * i.Color.rgb * 2, texCol.a * i.Color.a);
    return color;
}
#End

#Technique "default"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE2X(TEXTURE, DIFFUSE)
//   stage 1: color MULTIPLYADD(CURRENT, TEXTURE, SPECULAR), alpha DISABLE
#End

#Technique "default_2_pass1"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_LIGHTS
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End

#Technique "default_2_pass2"
// state: TransparencyMethod = 1
// state: SrcBlend = ONE
// state: DstBlend = ONE
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_ENVMAP
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha SELECTARG1(TEXTURE)
#End

#Technique "default_3"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_IRRAD
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, CURRENT), alpha SELECTARG1(TEXTURE)
#End

#Technique "fog"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_FOG
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE2X(TEXTURE, DIFFUSE)
//   stage 1: color MULTIPLYADD(CURRENT, TEXTURE, SPECULAR), alpha DISABLE
#End

#Technique "fog_2_pass1"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_LIGHTS_FOG
#End
// pixels: fixed function
//   stage 0: color MODULATE2X(TEXTURE, DIFFUSE), alpha MODULATE(TEXTURE, DIFFUSE)
#End

#Technique "fog_2_pass2"
// state: TransparencyMethod = 1
// state: SrcBlend = ONE
// state: DstBlend = ONE
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_ENVMAP_FOG
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, DIFFUSE), alpha SELECTARG1(TEXTURE)
#End

#Technique "fog_3"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_IRRAD_FOG
#End
// pixels: fixed function
//   stage 0: color MODULATE(TEXTURE, CURRENT), alpha SELECTARG1(TEXTURE)
#End

#Technique "simple"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_SIMPLE
#End
#PixelShader LitTextureIrradEnvmap ps_1_1 source=PS_SIMPLE
#End
#End
