// LitTexture2IrradSkinSubSurfSpecGameface: skinned player face ("game face"): the normal-map light of
// LitTexture4Head_Skin (fixed light in lightConsts) on the color, hemisphere-ramp ambient, diffuse light, base and
// detail cube-map reflections with fresnel; the detail reflection is masked by the second texture's alpha and cut
// below 0.15. The vertex shader always writes depth (distance / 15000) for the second render target.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: identical instructions, constants and debug names for VS and PS. Statement
// order follows the original; exact line positions are not reproduced.
//
// Names come from the original debug info, except: SkinPosition, SkinNormal (not stored) and the struct type names
// VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT (type names are not stored either).
#Technique "default"
#VertexShader LitTexture2IrradSkinSubSurfSpecGameface vs_2_0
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
    float4 Color        : COLOR0;
    float2 TexCoord0    : TEXCOORD0;
    float2 TexCoord1    : TEXCOORD1;
};

struct VS_OUTPUT
{
    float4 Pos       : POSITION;
    float2 TexCoord0 : TEXCOORD0;
    float3 Normal    : TEXCOORD3;
    float4 ViewVec   : TEXCOORD4;
    float  Depth     : TEXCOORD7;
    float4 Color0    : COLOR0;
    float4 Color1    : COLOR1;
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

// As in the original: all three terms use bone index.x, so normals follow only the first bone.
float3 GpuSkinNormal(float3 normal, int4 index, float3 weights)
{
    return SkinNormal(normal, index.x) * weights.x
         + SkinNormal(normal, index.x) * weights.y
         + SkinNormal(normal, index.x) * weights.z;
}

VS_OUTPUT LitTexture2IrradSkinSubSurfSpecGameface(VS_INPUT i)
{
    VS_OUTPUT Out = (VS_OUTPUT)0;
    float4 position = GpuSkinPosition(i.Position, i.BlendIndex, i.BlendWeights);
    Out.Pos = mul(position, MVPMatrix);
    Out.Normal = mul(GpuSkinNormal(i.Normal, i.BlendIndex, i.BlendWeights), (float3x3)ModelMatrix);
    float4 modelPos = mul(position, ModelMatrix);
    Out.ViewVec = float4(-normalize(cameraPos.xyz - modelPos.xyz), 1);
    Out.Color0 = float4(0, 0, 0, 1);
    Out.TexCoord0 = i.TexCoord0;
    Out.Depth = length(Out.Pos) / 15000.0;
    return Out;
}
#End
#PixelShader LitTexture2IrradSkinSubSurfSpecGameface ps_2_0
float4 frValues : register(c2);      // fresnel: x = scale, y = power
float4 diffLightVec : register(c4);  // xyz = light direction
float4 specConsts : register(c6);    // x = base reflection, y = detail reflection, w = diffuse
float4 lightConsts : register(c7);   // normal-map light: x, y = direction (x and z), z = bias, w = power
sampler2D texture0 : register(s0);
sampler2D texture1 : register(s4);   // specMap: xy = normal, z = ambient occlusion, w = detail reflection mask
samplerCUBE envTex : register(s5);
samplerCUBE envDetailTex : register(s6);

struct PS_INPUT
{
    float2 Tex0     : TEXCOORD0;
    float3 LightVec : TEXCOORD2;
    float3 Normal   : TEXCOORD3;
    float4 ViewVec  : TEXCOORD4;
    float4 Col0     : COLOR0;
    float4 Col1     : COLOR1;
    float3 Tangent  : TEXCOORD5;
    float3 Binormal : TEXCOORD6;
    float  Depth    : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

// Hemisphere ambient: horizon color around h = 0.65, blending to sky above and to ground below.
float3 normalRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor, float3 env_lgt_Hemi_GroundColor)
{
    float h = 0.5 * (normal.y + 1);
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

PS_OUTPUT LitTexture2IrradSkinSubSurfSpecGameface(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 texCol0 = tex2D(texture0, i.Tex0);
    float4 specMap = tex2D(texture1, i.Tex0);

    float diff = dot(float3(lightConsts.x, 0, lightConsts.y), normalize(float3(specMap.xy, 1))) + lightConsts.z;
    diff = saturate(pow(diff, lightConsts.w));
    float4 col = texCol0 * diff;

    float3 ReflectVec = reflect(normalize(i.ViewVec).xyz, normalize(i.Normal));
    float3 envTexcoord = normalize(ReflectVec);
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;
    float3 specDetail = texCUBE(envDetailTex, envTexcoord).xyz;
    float3 specBase = specenvmap * specConsts.x;
    specDetail = specDetail * specConsts.y * specMap.a;

    diff = dot(diffLightVec.xyz, normalize(i.Normal));
    diff = max(diff, 0);

    float fre = 1 + dot(normalize(i.ViewVec).xyz, normalize(i.Normal));
    fre = pow(fre, frValues.y);
    fre = fre * frValues.x;
    specBase = fre * specBase;

    specDetail *= (specDetail.x >= 0.15) ? 1 : 0;

    o.Color.rgb = col.rgb * normalRamp(normalize(i.Normal), float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847), float3(0.708, 0.7, 0.706))
                + diff * specConsts.w * col.rgb
                + specBase * (1 - specMap.a)
                + specDetail * specMap.a;
    o.Color.rgb = specMap.b * o.Color.rgb;
    o.Color.a = 1;
    return o;
}
#End
#End
