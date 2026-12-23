// LitTexture2Haircap_Skin: skinned player hair cap (the hair layer on the scalp). Same shading as
// LitTexture2Hair_Skin; alpha comes from the second texture's green channel.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 8 blobs (4 techniques x VS/PS) have identical instructions, constants and
// debug variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default    -          source VS + PS
//   highwithz  HIGHWITHZ  also outputs depth (distance / 15000) and model-space height to a second render target
//   medium     -          source VS_MEDIUM + PS_MEDIUM (different programs in the original); VS_MEDIUM is the same
//                         code as LitTexture2Hair_Skin's
//   low        -          source VS_LOW + PS_LOW: unlike FIFA 09, a separate and much cheaper program: no lighting,
//                         only the hair texture; alpha from the second texture
// FIFA 10 runs all of them: each frame the engine selects default, medium or low by the shader quality setting, and
// highwithz instead of default while depth of field is on.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal, lightRamp and the "position" local
// (not stored), the parameter names of normalRamp/lightRamp in "PS" (kept as in LitTexture2x_Skin), and the struct
// type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT (type names are not stored either).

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
    float4 Color        : COLOR0;
    float2 TexCoord0    : TEXCOORD0;
    float2 TexCoord1    : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float2 TexCoord0  : TEXCOORD0;
    float2 TexCoord1  : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float4 ReflectVec : TEXCOORD3;
#ifdef HIGHWITHZ
    float2 Depth      : TEXCOORD7;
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

VS_OUTPUT LitTexture2Haircap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out = (VS_OUTPUT)0;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);

    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.Normal = Norm;
    float4 modelPos = mul(position, ModelMatrix);
    float3 eyeVec = normalize(cameraPos.xyz - modelPos.xyz);
    Out.ReflectVec = float4(normalize(reflect(-eyeVec, normalize(Norm))), 1);
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord1;
#ifdef HIGHWITHZ
    Out.Depth = float2(length(Out.Pos) / 15000.0, i.Position.y);
#endif
    return Out;
}
#End

#Source "VS_MEDIUM"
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
    float4 Color        : COLOR0;
    float2 TexCoord0    : TEXCOORD0;
    float2 TexCoord1    : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos        : POSITION;
    float2 TexCoord0  : TEXCOORD0;
    float2 TexCoord1  : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float4 ReflectVec : TEXCOORD3;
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

VS_OUTPUT LitTexture2Haircap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out = (VS_OUTPUT)0;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);

    float3 Norm = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    Out.Normal = Norm;
    float4 modelPos = mul(position, ModelMatrix);
    float3 eyeVec = normalize(cameraPos.xyz - modelPos.xyz);
    Out.ReflectVec = float4(normalize(reflect(-eyeVec, normalize(Norm))), 1);
    Out.Color0 = float4(0, 0, 0, i.Color.a);
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord1;
    return Out;
}
#End

#Source "PS"
float4 LightVec : register(c4);     // xyz = light direction
float4 Light1 : register(c11);      // scales the sky/horizon/ground colors of the height ramp
float4 Light2 : register(c12);      // scales the sky/horizon/ground colors of the light-direction ramp
sampler2D texture0 : register(s2);
sampler2D texture1 : register(s3);  // .g = alpha

struct PS_INPUT
{
    float2 Tex0       : TEXCOORD0;
    float2 Tex1       : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float4 ReflectVec : TEXCOORD3;
#ifdef HIGHWITHZ
    float2 Depth      : TEXCOORD7;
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

// The same ramp on the angle to the light instead of the normal's height.
float3 lightRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor, float3 env_lgt_Hemi_GroundColor)
{
    float ny = dot(LightVec.xyz, normal);
    float h = (ny + 1) * 0.5;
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

PS_OUTPUT LitTexture2Haircap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 texCol1 = tex2D(texture1, i.Tex1);
    float3 worldNormal = normalize(i.Normal);

    float3 Color1 = Light1.x * float3(0.933, 0.98, 1.0);
    float3 Color2 = Light1.y * float3(0.821, 0.821, 0.847);
    float3 Color3 = Light1.z * float3(0.608, 0.7, 0.606);
    float3 heightRamp = normalRamp(worldNormal, Color1, Color2, Color3);

    Color1 = Light2.x * float3(0.933, 0.98, 1.0);
    Color2 = Light2.y * float3(0.821, 0.821, 0.847);
    Color3 = Light2.z * float3(0.608, 0.7, 0.606);
    float3 directionRamp = lightRamp(worldNormal, Color1, Color2, Color3);

    float3 totalRamp = heightRamp + directionRamp;
    o.Color.rgb = texCol0.rgb * totalRamp;
    o.Color.a = texCol1.g;
#ifdef HIGHWITHZ
    o.Depth = float4(i.Depth.x, 0, 0, 1);
#endif
    return o;
}
#End

#Source "PS_MEDIUM"
float4 hairConsts : register(c3);   // x = overall brightness, y = ambient (hemisphere ramp), z = cube-map highlight
sampler2D texture0 : register(s2);  // .a = highlight mask
sampler2D texture1 : register(s3);  // .g = alpha
samplerCUBE envTex : register(s5);

struct PS_INPUT
{
    float2 Tex0       : TEXCOORD0;
    float2 Tex1       : TEXCOORD1;
    float3 Normal     : TEXCOORD2;
    float4 ReflectVec : TEXCOORD3;
    float  Depth      : TEXCOORD7;
    float4 Col        : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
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

PS_OUTPUT LitTexture2Haircap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 texCol1 = tex2D(texture1, i.Tex1);
    float3 envTexcoord = normalize(i.ReflectVec).xyz;
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;
    o.Color.rgb = normalRamp(normalize(i.Normal), float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847), float3(0.608, 0.7, 0.606)) * texCol0.rgb * hairConsts.y
                + texCol0.a * specenvmap * hairConsts.z * 0.6;
    o.Color.rgb *= hairConsts.x;
    o.Color.a = texCol1.g;
    return o;
}
#End

#Source "VS_LOW"
float4x4 MVPMatrix : register(c0);
float4 BlendMatrices[208] : register(c50);  // 3 rows (float3x4) per bone

struct VS_INPUT
{
    float3 Position     : POSITION;
    int4   BlendIndex   : BLENDINDICES;
    float3 BlendWeights : BLENDWEIGHT;
    float2 TexCoord0    : TEXCOORD0;
    float2 TexCoord1    : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
    float2 TexCoord1 : TEXCOORD1;
    float4 Color0    : COLOR0;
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

float4 GpuSkinPosition(float3 position, int4 index, float3 weights)
{
    return SkinPosition(position, index.x) * weights.x
         + SkinPosition(position, index.y) * weights.y
         + SkinPosition(position, index.z) * weights.z;
}

VS_OUTPUT LitTexture2Haircap_Skin(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights), MVPMatrix);
    Out.TexCoord0 = i.TexCoord0;
    Out.TexCoord1 = i.TexCoord1;
    Out.Color0 = 0;
    return Out;
}
#End

#Source "PS_LOW"
sampler2D texture0 : register(s2);
sampler2D texture1 : register(s3);   // g = alpha

struct PS_INPUT
{
    float2 Tex0 : TEXCOORD0;
    float2 Tex1 : TEXCOORD1;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT LitTexture2Haircap_Skin(PS_INPUT i)
{
    PS_OUTPUT o;
    // no lighting
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 texCol1 = tex2D(texture1, i.Tex1);
    o.Color = float4(texCol0.rgb, texCol1.g);
    return o;
}
#End

#Technique "default"
#VertexShader LitTexture2Haircap_Skin vs_2_0 source=VS
#End
#PixelShader LitTexture2Haircap_Skin ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader LitTexture2Haircap_Skin vs_2_0 source=VS HIGHWITHZ
#End
#PixelShader LitTexture2Haircap_Skin ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "medium"
#VertexShader LitTexture2Haircap_Skin vs_2_0 source=VS_MEDIUM
#End
#PixelShader LitTexture2Haircap_Skin ps_2_0 source=PS_MEDIUM
#End
#End

#Technique "low"
#VertexShader LitTexture2Haircap_Skin vs_2_0 source=VS_LOW
#End
#PixelShader LitTexture2Haircap_Skin ps_2_0 source=PS_LOW
#End
#End
