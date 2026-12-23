// LitTexture2IrradSkinSubSurfSpec: skinned player skin (head and body). Normal map in the second texture (xy, with y
// as "up" in the tangent basis), hemisphere-ramp ambient, diffuse light, base and detail cube-map reflections with
// fresnel, blended by the second texture's alpha; its blue channel is ambient occlusion.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 8 blobs (4 techniques x VS/PS) have identical instructions, constants and
// debug variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default    -          source VS + PS
//   highwithz  HIGHWITHZ  also writes depth (distance / 15000) to a second render target
//   medium     MEDIUM     source VS + PS_MEDIUM (a different program in the original: no detail reflection, normalized
//                         world normal)
//   low        -          source VS_LOW + PS_LOW: unlike FIFA 09, a separate and much cheaper program: the vertex
//                         shader does the lighting (upper half of the hemisphere ramp + diffuse light, no reflection)
// FIFA 10 runs all of them: each frame the engine selects default, medium or low by the shader quality setting, and
// highwithz instead of default while depth of field is on.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal and the "position" local (not stored),
// and the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT (type names are not stored either).

#Source "VS"
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c21);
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
    float4 Pos        : POSITION;
    float4 ReflectVec : TEXCOORD3;
    float2 TexCoord0  : TEXCOORD0;
    float2 TexCoord1  : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float4 ViewVec    : TEXCOORD4;
    float3 Tangent    : TEXCOORD5;
    float3 Binormal   : TEXCOORD6;
#ifdef HIGHWITHZ
    float  Depth      : TEXCOORD7;
#endif
    float4 Color0     : COLOR0;
    float4 Color1     : COLOR1;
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

VS_OUTPUT LitTexture2IrradSkinSubSurfSpec(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Color1 = float4(0, 0, 0, 1);
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);

    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.Normal = Norm;
    float4 modelPos = mul(position, ModelMatrix);
    Out.ViewVec = float4(-normalize(cameraPos.xyz - modelPos.xyz), 1);
    Out.ReflectVec = float4(normalize(reflect(normalize(cameraPos.xyz - modelPos.xyz), normalize(Norm))), 1);

    float3 tangent = i.Color.xyz * 2 - 1;
    tangent = mul(SkinNormal(tangent, i.BlendIndex.x), (float3x3)ModelMatrix);
    Out.Tangent = tangent;
    Out.Binormal = cross(tangent, Norm);

    Out.Color0 = i.Color;
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord0;
#ifdef HIGHWITHZ
    Out.Depth = length(Out.Pos) / 15000.0;
#endif
    return Out;
}
#End

#Source "PS"
float4 frValues : register(c2);      // fresnel: x = scale, y = power
float4 baseScale : register(c3);     // w = ambient (hemisphere ramp)
float4 diffLightVec : register(c4);  // xyz = light direction
float4 specConsts : register(c6);    // x = base reflection, y = detail reflection, z = color scale, w = diffuse
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s4);   // specMap: xy = normal, z = ambient occlusion, w = detail reflection mask
samplerCUBE envTex : register(s5);
samplerCUBE envDetailTex : register(s6);

struct PS_INPUT
{
    float4 ReflectVec : TEXCOORD3;
    float2 Tex0       : TEXCOORD0;
    float2 Tex1       : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float  Depth      : TEXCOORD7;
    float4 Col0       : COLOR0;
    float4 Col1       : COLOR1;
    float4 ViewVec    : TEXCOORD4;
    float3 Tangent    : TEXCOORD5;
    float3 Binormal   : TEXCOORD6;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
#ifdef HIGHWITHZ
    float4 Depth : COLOR1;
#endif
};

#ifdef HIGHWITHZ
// The original highwithz program has the parameter version of the ramp; default has the literal one.
float3 normalRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor, float3 env_lgt_Hemi_GroundColor)
{
    float3 lightColor = env_lgt_Hemi_HorizonColor;
    float h = 0.5 * (normal.y + 1);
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
#else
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
        lightColor = (float3(0.608, 0.7, 0.606) - float3(0.821, 0.821, 0.847)) * (0.65 - h) / 0.35 + float3(0.821, 0.821, 0.847);
    }
    return lightColor;
}
#endif

PS_OUTPUT LitTexture2IrradSkinSubSurfSpec(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 specMap = tex2D(texture1, i.Tex0);
    float3 norm = normalize(float3(1 - specMap.x * 2, 1, 1 - specMap.y * 2));
    float3x3 tanbasis = float3x3(normalize(i.Tangent), normalize(i.Normal), normalize(i.Binormal));
    float3 worldNormal = mul(norm, tanbasis);

    float3 ReflectVec = reflect(i.ViewVec.xyz, worldNormal);
    float3 envTexcoord = normalize(ReflectVec);
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;
    float3 specDetail = texCUBE(envDetailTex, envTexcoord).xyz;
    float3 specBase = specenvmap * specConsts.x;
    specDetail = specDetail * specConsts.y;

    float fre = 1 + dot(worldNormal, normalize(i.ViewVec).xyz);
    fre = pow(fre, frValues.y);
    fre = fre * frValues.x;
    specBase = specBase * fre;

    float diff = dot(diffLightVec.xyz, worldNormal);
    diff = max(diff, 0);

    float3 srcColor = texCol0.rgb * specConsts.z;
#ifdef HIGHWITHZ
    o.Color.rgb = normalRamp(worldNormal, float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847), float3(0.608, 0.7, 0.606)) * srcColor * baseScale.w
#else
    o.Color.rgb = normalRamp(worldNormal) * srcColor * baseScale.w
#endif
                + diff * specConsts.w * srcColor
                + specBase * (1 - specMap.a)
                + specDetail * specMap.a;
    o.Color.rgb = specMap.b * o.Color.rgb;
    o.Color.a = 1;
#ifdef HIGHWITHZ
    o.Depth = float4(i.Depth, 0, 0, 1);
#endif
    return o;
}
#End

#Source "PS_MEDIUM"
float4 frValues : register(c2);      // fresnel: x = scale, y = power
float4 baseScale : register(c3);     // w = ambient (hemisphere ramp)
float4 diffLightVec : register(c4);  // xyz = light direction
float4 specConsts : register(c6);    // x = base reflection, y = detail reflection, z = color scale, w = diffuse
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s4);   // specMap: xy = normal, z = ambient occlusion, w = detail reflection mask
samplerCUBE envTex : register(s5);

struct PS_INPUT
{
    float4 ReflectVec : TEXCOORD3;
    float2 Tex0       : TEXCOORD0;
    float2 Tex1       : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float4 Col0       : COLOR0;
    float4 Col1       : COLOR1;
    float4 ViewVec    : TEXCOORD4;
    float3 Tangent    : TEXCOORD5;
    float3 Binormal   : TEXCOORD6;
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
        lightColor = (float3(0.608, 0.7, 0.606) - float3(0.821, 0.821, 0.847)) * (0.65 - h) / 0.35 + float3(0.821, 0.821, 0.847);
    }
    return lightColor;
}

PS_OUTPUT LitTexture2IrradSkinSubSurfSpec(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 specMap = tex2D(texture1, i.Tex0);
    float3 norm = normalize(float3(1 - specMap.x * 2, 1, 1 - specMap.y * 2));
    float3x3 tanbasis = float3x3(normalize(i.Tangent), normalize(i.Normal), normalize(i.Binormal));
    float3 worldNormal = normalize(mul(norm, tanbasis));

    float3 ReflectVec = reflect(i.ViewVec.xyz, worldNormal);
    float3 envTexcoord = normalize(ReflectVec);
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;
    float3 specBase = specenvmap * specConsts.x;

    float fre = 1 + dot(worldNormal, normalize(i.ViewVec).xyz);
    fre = pow(fre, frValues.y);
    fre = fre * frValues.x;

    float diff = dot(diffLightVec.xyz, worldNormal);
    diff = max(diff, 0);

    float3 srcColor = texCol0.rgb * specConsts.z;
    o.Color.rgb = normalRamp(worldNormal) * srcColor * baseScale.w
                + diff * specConsts.w * srcColor
                + specBase * fre;
    o.Color.rgb = specMap.b * o.Color.rgb;
    o.Color.a = 1;
    return o;
}
#End

#Source "VS_LOW"
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c21);
float4 baseScale : register(c44);    // w = ambient (hemisphere ramp)
float4 LightVec : register(c45);     // xyz = light direction
float4 specConsts : register(c47);   // w = diffuse
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float3 Normal       : NORMAL;
    float2 TexCoord0    : TEXCOORD0;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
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

VS_OUTPUT LitTexture2IrradSkinSubSurfSpec(VS_INPUT i)
{
    VS_OUTPUT Out;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);
    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.TexCoord0 = i.TexCoord0;

    float diff = dot(LightVec.xyz, Norm);
    diff = max(diff, 0);

    Out.Color.rgb = normalRamp(Norm, float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847)) * baseScale.w
                  + diff * specConsts.w;
    Out.Color.a = 1;
    return Out;
}
#End

#Source "PS_LOW"
float4 specConsts : register(c6);    // z = color scale
sampler2D texture0 : register(s0);

struct PS_INPUT
{
    float2 Tex0  : TEXCOORD0;
    float3 Color : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT LitTexture2IrradSkinSubSurfSpec(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float3 srcColor = texCol0.rgb * specConsts.z;
    o.Color.rgb = srcColor * i.Color;
    o.Color.a = 1;
    return o;
}
#End

#Technique "default"
#VertexShader LitTexture2IrradSkinSubSurfSpec vs_2_0 source=VS
#End
#PixelShader LitTexture2IrradSkinSubSurfSpec ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader LitTexture2IrradSkinSubSurfSpec vs_2_0 source=VS HIGHWITHZ
#End
#PixelShader LitTexture2IrradSkinSubSurfSpec ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "medium"
#VertexShader LitTexture2IrradSkinSubSurfSpec vs_2_0 source=VS MEDIUM
#End
#PixelShader LitTexture2IrradSkinSubSurfSpec ps_2_0 source=PS_MEDIUM
#End
#End

#Technique "low"
#VertexShader LitTexture2IrradSkinSubSurfSpec vs_2_0 source=VS_LOW
#End
#PixelShader LitTexture2IrradSkinSubSurfSpec ps_2_0 source=PS_LOW
#End
#End
