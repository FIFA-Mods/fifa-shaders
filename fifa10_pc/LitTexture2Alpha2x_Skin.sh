// LitTexture2Alpha2x_Skin: skinned player kit with a second texture blended over the first by its alpha
// (e.g. kit + overlay). Same lighting as LitTexture2x_Skin, without the back-facing reflection cut-off (vd).
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 8 blobs (4 techniques x VS/PS) have identical instructions, constants and
// debug variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default    -          Depth, Color0 and Color1 are output as zero
//   highwithz  HIGHWITHZ  also writes depth (distance / 15000) to a second render target
//   medium     MEDIUM     no LightVector/Depth outputs; outputs black (Color0) and zero (Color1)
//   low        -          source VS_LOW + PS_LOW: unlike FIFA 09, a separate and much cheaper program: the vertex
//                         shader does the lighting (upper half of the hemisphere ramp + diffuse light, no reflection)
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
    float2 TexCoord1    : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos         : POSITION;
    float2 TexCoord0   : TEXCOORD0;
    float2 TexCoord1   : TEXCOORD1;
#ifndef MEDIUM
    float3 LightVector : TEXCOORD2;     // not read by the pixel shader
#endif
    float3 Normal      : TEXCOORD3;
    float4 ViewVec     : TEXCOORD4;
    float3 Tangent     : TEXCOORD5;
    float3 Binormal    : TEXCOORD6;
#ifndef MEDIUM
    float  Depth       : TEXCOORD7;
#endif
#ifndef HIGHWITHZ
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

VS_OUTPUT LitTexture2Alpha2x_Skin(VS_INPUT i)
{
    VS_OUTPUT Out = (VS_OUTPUT)0;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);

    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.Normal = Norm;

    float3 tangent = i.Color.xyz * 2 - 1;
    tangent = mul(SkinNormal(tangent, i.BlendIndex.x), (float3x3)ModelMatrix);
    Out.Tangent = tangent;
#ifdef MEDIUM
    Out.Binormal = cross(tangent, Norm);
#else
    float3 binormal = cross(tangent, Norm);
    Out.Binormal = binormal;
    Out.LightVector = float3(tangent.x, Norm.x, binormal.x);
#endif

    float4 modelPos = mul(position, ModelMatrix);
    Out.ViewVec = float4(-normalize(cameraPos.xyz - modelPos.xyz), 1);
#ifdef MEDIUM
    Out.Color0 = float4(0, 0, 0, 1);
#endif
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord1;
#ifdef HIGHWITHZ
    Out.Depth = length(Out.Pos) / 15000.0;
#endif
    return Out;
}
#End

#Source "PS"
float4 frValues : register(c2);     // fresnel: x = scale, y = power
float4 LightVec : register(c4);     // xyz = light direction, w = overall brightness
float4 KitConsts : register(c5);    // x = ambient (hemisphere ramp), y = diffuse, z = reflection
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);
samplerCUBE envTex : register(s5);

struct PS_INPUT
{
    float2 Tex0     : TEXCOORD0;
    float2 Tex1     : TEXCOORD1;
#ifndef MEDIUM
    float3 LightVec : TEXCOORD2;
#endif
    float3 Normal   : TEXCOORD3;
    float4 ViewVec  : TEXCOORD4;
#ifdef MEDIUM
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

// Hemisphere ambient: horizon color around h = 0.65, blending to sky above and to ground below.
float3 normalRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor, float3 env_lgt_Hemi_GroundColor)
{
    float h = (normal.y + 1) * 0.5;
    float3 lightColor = env_lgt_Hemi_HorizonColor;
    if (h > 0.65)
    {
        lightColor = lerp(env_lgt_Hemi_HorizonColor, env_lgt_Hemi_SkyColor, (h - 0.65) / 0.35);
    }
    if (h < 0.65)
    {
        lightColor = lerp(env_lgt_Hemi_HorizonColor, env_lgt_Hemi_GroundColor, (0.65 - h) / 0.35);
    }
    return lightColor;
}

PS_OUTPUT LitTexture2Alpha2x_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 texCol1 = tex2D(texture1, i.Tex1);
    float4 col = lerp(texCol0, texCol1, texCol1.a);
    float3 worldNormal = normalize(i.Normal);
    float3 viewVec = normalize(i.ViewVec).xyz;
    float3 ReflectVec = reflect(viewVec, worldNormal);

    float diff = dot(LightVec.xyz, worldNormal);
    diff = max(diff, 0);

    float3 specenvmap = texCUBE(envTex, ReflectVec).xyz;
    float fre = 1 + dot(viewVec, worldNormal);
    fre = pow(fre, frValues.y);
    fre = fre * frValues.x;

    o.Color.rgb = normalRamp(worldNormal, float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847), float3(0.582, 0.671, 0.582)) * col.rgb * KitConsts.x
                + col.rgb * KitConsts.y * diff
                + specenvmap * KitConsts.z * fre;
    o.Color.rgb *= LightVec.w;
    o.Color.a = 1;
#ifdef HIGHWITHZ
    o.Depth = float4(i.Depth, 0, 0, 1);
#endif
    return o;
}
#End

#Source "VS_LOW"
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 LightVec : register(c45);     // xyz = light direction
float4 KitConsts : register(c46);    // x = ambient (hemisphere ramp), y = diffuse
float4 cameraPos : register(c49);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float3 Normal       : NORMAL;
    float2 TexCoord0    : TEXCOORD0;
    float2 TexCoord1    : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
    float2 TexCoord1 : TEXCOORD1;
    float4 Color     : COLOR0;       // light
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

// Only the upper half of the usual hemisphere ramp: horizon color at h = 0.65, sky at h = 1, extrapolated below.
float3 normalRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor)
{
    float h = (normal.y + 1) * 0.5;
    float3 lightColor = lerp(env_lgt_Hemi_HorizonColor, env_lgt_Hemi_SkyColor, (h - 0.65) / 0.35);
    return lightColor;
}

VS_OUTPUT LitTexture2Alpha2x_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);
    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    float4 modelPos = mul(position, ModelMatrix);
    float3 viewVec = -normalize(cameraPos.xyz - modelPos.xyz);
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord1;

    float diff = dot(LightVec.xyz, Norm);
    diff = max(diff, 0);
    float vd = dot(Norm, viewVec);
    vd = (vd <= 0.17) ? 1 : 0;

    Out.Color.rgb = normalRamp(Norm, float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847)) * KitConsts.x
                  + diff * KitConsts.y * vd;
    Out.Color.a = 1;
    return Out;
}
#End

#Source "PS_LOW"
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s1);   // blended over texture0 by its alpha

struct PS_INPUT
{
    float2 Tex0 : TEXCOORD0;
    float2 Tex1 : TEXCOORD1;
    float4 Col0 : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT LitTexture2Alpha2x_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 texCol1 = tex2D(texture1, i.Tex1);
    float4 col = lerp(texCol0, texCol1, texCol1.a);
    o.Color.rgb = col.rgb * i.Col0.rgb;
    o.Color.a = 1;
    return o;
}
#End

#Technique "default"
#VertexShader LitTexture2Alpha2x_Skin vs_2_0 source=VS
#End
#PixelShader LitTexture2Alpha2x_Skin ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader LitTexture2Alpha2x_Skin vs_2_0 source=VS HIGHWITHZ
#End
#PixelShader LitTexture2Alpha2x_Skin ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "medium"
#VertexShader LitTexture2Alpha2x_Skin vs_2_0 source=VS MEDIUM
#End
#PixelShader LitTexture2Alpha2x_Skin ps_2_0 source=PS MEDIUM
#End
#End

#Technique "low"
#VertexShader LitTexture2Alpha2x_Skin vs_2_0 source=VS_LOW
#End
#PixelShader LitTexture2Alpha2x_Skin ps_2_0 source=PS_LOW
#End
#End
