// LitTextureIrradSpecMap_Skin: skinned player kit with a normal map and a woven-fabric pattern (weaveMap tiled 60x).
// Hemisphere-ramp ambient + one directional light + fresnel-weighted cube-map reflection; light and reflection are
// cut where the surface faces away (vd <= 0.17).
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 8 blobs (4 techniques x VS/PS) have identical instructions, constants and
// debug variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default    -          source VS + PS
//   highwithz  HIGHWITHZ  also writes depth (distance / 15000) to a second render target; VS outputs black/zero colors
//   medium     MEDIUM     source VS + PS_MEDIUM (a different program in the original: no weave)
//   low        -          source VS_LOW + PS_LOW: unlike FIFA 09, a separate and much cheaper program: normal map and
//                         diffuse light, but no weave and no reflection
// FIFA 10 runs all of them: each frame the engine selects default, medium or low by the shader quality setting, and
// highwithz instead of default while depth of field is on.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal and the "position" local (not stored),
// and the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT (type names are not stored either).

#Source "VS"
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 cameraPos : register(c49);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float3 Normal       : NORMAL;
    float4 Color        : COLOR0;       // tangent, packed as a color
    float2 TexCoord0    : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos         : POSITION;
    float2 TexCoord0   : TEXCOORD0;
    float2 TexCoord1   : TEXCOORD1;
    float3 LightVector : TEXCOORD2;     // not read by the pixel shader
    float3 Normal      : TEXCOORD3;
    float4 ViewVec     : TEXCOORD4;
    float3 Tangent     : TEXCOORD5;
    float3 Binormal    : TEXCOORD6;
#ifdef HIGHWITHZ
    float  Depth       : TEXCOORD7;
#endif
#if defined(HIGHWITHZ) || defined(MEDIUM)
    float4 Color0      : COLOR0;
    float4 Color1      : COLOR1;
#endif
};

float4 SkinPosition(float3 position, int index)
{
    float4 worldPos;
    worldPos.x = dot(position, BlendMatrices[index * 3 + 0].xyz) + BlendMatrices[index * 3 + 0].w;
    worldPos.y = dot(position, BlendMatrices[index * 3 + 1].xyz) + BlendMatrices[index * 3 + 1].w;
    worldPos.z = dot(position, BlendMatrices[index * 3 + 2].xyz) + BlendMatrices[index * 3 + 2].w;
    worldPos.w = 1.0;
    return worldPos;
}

float3 SkinNormal(float3 normal, int index)
{
    float3 n;
    n.x = dot(normal, BlendMatrices[index * 3 + 0].xyz);
    n.y = dot(normal, BlendMatrices[index * 3 + 1].xyz);
    n.z = dot(normal, BlendMatrices[index * 3 + 2].xyz);
    return n;
}

float4 GpuSkinPosition(float3 position, int4 index, float3 weights)
{
    return SkinPosition(position, index.x) * weights.x
         + SkinPosition(position, index.y) * weights.y
         + SkinPosition(position, index.z) * weights.z;
}

float3 GpuSkinNormal(float3 normal, int4 index, float3 weights)
{
    return SkinNormal(normal, index.x) * weights.x
         + SkinNormal(normal, index.y) * weights.y
         + SkinNormal(normal, index.z) * weights.z;
}

VS_OUTPUT LitTextureIrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out = (VS_OUTPUT)0;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);

    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.Normal = Norm;

    float3 tangent = i.Color.xyz * 2 - 1;
    tangent = mul(SkinNormal(tangent, i.BlendIndex.x), (float3x3)ModelMatrix);
    Out.Tangent = tangent;
    float3 binormal = cross(tangent, Norm);
    Out.Binormal = binormal;
    Out.LightVector = float3(tangent.x, Norm.x, binormal.x);

    float4 modelPos = mul(position, ModelMatrix);
    Out.ViewVec = float4(-normalize(cameraPos.xyz - modelPos.xyz), 1);
#if defined(HIGHWITHZ) || defined(MEDIUM)
    Out.Color0 = float4(0, 0, 0, 1);
#endif
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord0;
#ifdef HIGHWITHZ
    Out.Depth = length(Out.Pos) / 15000.0;
#endif
    return Out;
}
#End

#Source "PS"
float4 frValues : register(c2);     // fresnel: z = scale, w = power
float4 LightVec : register(c4);     // xyz = light direction
float4 KitConsts : register(c5);    // x = ambient (hemisphere ramp), y = diffuse, z = reflection
sampler2D texture0 : register(s0);
samplerCUBE envTex : register(s5);
sampler2D normalMap : register(s7);
sampler2D weaveMap : register(s8);  // at the kit UV: r = shading, b = weave mask; tiled 60x: g = weave pattern

struct PS_INPUT
{
    float2 Tex0     : TEXCOORD0;
    float2 Tex1     : TEXCOORD1;
    float3 LightVec : TEXCOORD2;
    float3 Normal   : TEXCOORD3;
    float4 ViewVec  : TEXCOORD4;
#ifdef HIGHWITHZ
    float4 Col0     : COLOR0;
    float4 Col1     : COLOR1;
#endif
    float3 Tangent  : TEXCOORD5;
    float3 Binormal : TEXCOORD6;
#ifdef HIGHWITHZ
    float  Depth    : TEXCOORD7;
#endif
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
#ifdef HIGHWITHZ
    float4 Depth : COLOR1;
#endif
};

// In this program the colors are literals inside the function, and the blends are spelled out.
float3 normalRamp(float3 normal)
{
    float3 lightColor = float3(0.821, 0.821, 0.847);
    float h = (normal.y + 1) * 0.5;
    if (h > 0.65)
    {
        lightColor = float3(0.821, 0.821, 0.847) + (float3(0.933, 0.98, 1.0) - float3(0.821, 0.821, 0.847)) * (h - 0.65) / 0.35;
    }
    if (h < 0.65)
    {
        lightColor = float3(0.821, 0.821, 0.847) + (float3(0.582, 0.671, 0.582) - float3(0.821, 0.821, 0.847)) * (0.65 - h) / 0.35;
    }
    return lightColor;
}

PS_OUTPUT LitTextureIrradSpecMap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 normal = tex2D(normalMap, i.Tex0);
    float4 weaveColor = tex2D(weaveMap, i.Tex0);
    float2 patternCoord = i.Tex0 * 60;
    float4 weavePattern = tex2D(weaveMap, patternCoord);
    float3 norm = normalize(normal.xyz * 2 - 1);
    float weaveMod = max(weavePattern.y, 1 - weaveColor.z);
    float4 col = texCol0 * weaveMod;

    float3x3 tanbasis = float3x3(normalize(i.Tangent), normalize(i.Binormal), normalize(i.Normal));
    float3 worldNormal = mul(norm, tanbasis);
    float3 ReflectVec = reflect(i.ViewVec.xyz, worldNormal);
    float3 envTexcoord = normalize(ReflectVec);
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;

    float diff = dot(LightVec.xyz, worldNormal);
    diff = max(diff, 0);

    float vd = dot(worldNormal, normalize(i.ViewVec).xyz);
    float fre = pow(1 + vd, frValues.w);
    vd = (vd <= 0.17) ? 1 : 0;
    fre = fre * frValues.z;

    o.Color.rgb = normalRamp(worldNormal) * col.rgb * KitConsts.x
                + vd * (col.rgb * KitConsts.y * diff + specenvmap * KitConsts.z * fre);
    o.Color.rgb = weaveColor.x * o.Color.rgb;
    o.Color.a = 1;
#ifdef HIGHWITHZ
    o.Depth = float4(i.Depth, 0, 0, 1);
#endif
    return o;
}
#End

#Source "PS_MEDIUM"
float4 frValues : register(c2);     // fresnel: z = scale, w = power
float4 LightVec : register(c4);     // xyz = light direction
float4 KitConsts : register(c5);    // x = ambient (hemisphere ramp), y = diffuse, z = reflection
sampler2D texture0 : register(s0);
samplerCUBE envTex : register(s5);
sampler2D normalMap : register(s7);

struct PS_INPUT
{
    float2 Tex0     : TEXCOORD0;
    float2 Tex1     : TEXCOORD1;
    float3 LightVec : TEXCOORD2;
    float3 Normal   : TEXCOORD3;
    float4 ViewVec  : TEXCOORD4;
    float4 Col0     : COLOR0;
    float4 Col1     : COLOR1;
    float3 Tangent  : TEXCOORD5;
    float3 Binormal : TEXCOORD6;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

// In this program the colors are literals inside the function, and the blends are spelled out.
float3 normalRamp(float3 normal)
{
    float h = (normal.y + 1) * 0.5;
    float3 lightColor = float3(0.821, 0.821, 0.847);
    if (h > 0.65)
    {
        lightColor = (float3(0.933, 0.98, 1.0) - float3(0.821, 0.821, 0.847)) * (h - 0.65) / 0.35 + float3(0.821, 0.821, 0.847);
    }
    if (h < 0.65)
    {
        lightColor = (float3(0.582, 0.671, 0.582) - float3(0.821, 0.821, 0.847)) * (0.65 - h) / 0.35 + float3(0.821, 0.821, 0.847);
    }
    return lightColor;
}

PS_OUTPUT LitTextureIrradSpecMap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 normal = tex2D(normalMap, i.Tex0);
    float3 norm = normalize(normal.xyz * 2 - 1);

    float3x3 tanbasis = float3x3(normalize(i.Tangent), normalize(i.Binormal), normalize(i.Normal));
    float3 worldNormal = mul(norm, tanbasis);
    float3 ReflectVec = reflect(i.ViewVec.xyz, worldNormal);
    float3 envTexcoord = normalize(ReflectVec);
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;

    float diff = dot(LightVec.xyz, worldNormal);
    diff = max(diff, 0);

    float vd = dot(worldNormal, normalize(i.ViewVec).xyz);
    float fre = pow(1 + vd, frValues.w);
    vd = (vd <= 0.17) ? 1 : 0;
    fre = fre * frValues.z;

    o.Color.rgb = normalRamp(worldNormal) * texCol0.rgb * KitConsts.x
                + vd * (texCol0.rgb * KitConsts.y * diff + specenvmap * KitConsts.z * fre);
    o.Color.a = 1;
    return o;
}
#End

#Source "VS_LOW"
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 cameraPos : register(c49);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float3 Normal       : NORMAL;
    float4 Color        : COLOR0;       // tangent, packed as a color
    float2 TexCoord0    : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
    float3 Normal    : TEXCOORD1;
    float4 ViewVec   : TEXCOORD2;
    float3 Tangent   : TEXCOORD3;
    float3 Binormal  : TEXCOORD4;
};

float4 SkinPosition(float3 position, int index)
{
    float4 worldPos;
    worldPos.x = dot(position, BlendMatrices[index * 3 + 0].xyz) + BlendMatrices[index * 3 + 0].w;
    worldPos.y = dot(position, BlendMatrices[index * 3 + 1].xyz) + BlendMatrices[index * 3 + 1].w;
    worldPos.z = dot(position, BlendMatrices[index * 3 + 2].xyz) + BlendMatrices[index * 3 + 2].w;
    worldPos.w = 1.0;
    return worldPos;
}

float3 SkinNormal(float3 normal, int index)
{
    float3 n;
    n.x = dot(normal, BlendMatrices[index * 3 + 0].xyz);
    n.y = dot(normal, BlendMatrices[index * 3 + 1].xyz);
    n.z = dot(normal, BlendMatrices[index * 3 + 2].xyz);
    return n;
}

float4 GpuSkinPosition(float3 position, int4 index, float3 weights)
{
    return SkinPosition(position, index.x) * weights.x
         + SkinPosition(position, index.y) * weights.y
         + SkinPosition(position, index.z) * weights.z;
}

float3 GpuSkinNormal(float3 normal, int4 index, float3 weights)
{
    return SkinNormal(normal, index.x) * weights.x
         + SkinNormal(normal, index.y) * weights.y
         + SkinNormal(normal, index.z) * weights.z;
}

VS_OUTPUT LitTextureIrradSpecMap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);

    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.Normal = Norm;

    float3 tangent = i.Color.xyz * 2 - 1;
    tangent = mul(SkinNormal(tangent, i.BlendIndex.x), (float3x3)ModelMatrix);
    Out.Tangent = tangent;
    Out.Binormal = cross(tangent, Norm);

    float4 modelPos = mul(position, ModelMatrix);
    Out.ViewVec = float4(-normalize(cameraPos.xyz - modelPos.xyz), 1);
    Out.TexCoord0 = i.TexCoord0;
    return Out;
}
#End

#Source "PS_LOW"
float4 LightVec : register(c4);     // xyz = light direction
float4 KitConsts : register(c5);    // x = ambient (hemisphere ramp), y = diffuse
sampler2D texture0 : register(s0);
sampler2D normalMap : register(s7);

struct PS_INPUT
{
    float2 Tex0     : TEXCOORD0;
    float3 Normal   : TEXCOORD1;
    float4 ViewVec  : TEXCOORD2;
    float3 Tangent  : TEXCOORD3;
    float3 Binormal : TEXCOORD4;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

// Only the upper half of the usual hemisphere ramp (see VS_LOW of LitTexture2x_Skin), with literal colors.
float3 normalRamp(float3 normal)
{
    float h = (normal.y + 1) * 0.5;
    float3 lightColor = lerp(float3(0.821, 0.821, 0.847), float3(0.933, 0.98, 1.0), (h - 0.65) / 0.35);
    return lightColor;
}

PS_OUTPUT LitTextureIrradSpecMap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 normal = tex2D(normalMap, i.Tex0);
    float3 norm = normalize(normal.xyz * 2 - 1);

    float3x3 tanbasis = float3x3(normalize(i.Tangent), normalize(i.Binormal), normalize(i.Normal));
    float3 worldNormal = mul(norm, tanbasis);

    float diff = dot(LightVec.xyz, worldNormal);
    diff = max(diff, 0);

    float vd = dot(worldNormal, normalize(i.ViewVec).xyz);
    vd = (vd <= 0.17) ? 1 : 0;

    o.Color.rgb = texCol0.rgb * (normalRamp(worldNormal) * KitConsts.x + vd * (diff * KitConsts.y));
    o.Color.a = 1;
    return o;
}
#End

#Technique "default"
#VertexShader LitTextureIrradSpecMap_Skin vs_2_0 source=VS
#End
#PixelShader LitTextureIrradSpecMap_Skin ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader LitTextureIrradSpecMap_Skin vs_2_0 source=VS HIGHWITHZ
#End
#PixelShader LitTextureIrradSpecMap_Skin ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "medium"
#VertexShader LitTextureIrradSpecMap_Skin vs_2_0 source=VS MEDIUM
#End
#PixelShader LitTextureIrradSpecMap_Skin ps_2_0 source=PS_MEDIUM
#End
#End

#Technique "low"
#VertexShader LitTextureIrradSpecMap_Skin vs_2_0 source=VS_LOW
#End
#PixelShader LitTextureIrradSpecMap_Skin ps_2_0 source=PS_LOW
#End
#End
