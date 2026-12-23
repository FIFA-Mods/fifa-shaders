// LitTextureIrradEnvmap: static (non-skinned) textured geometry with the kit lighting: hemisphere-ramp ambient, one
// directional light and a cube-map reflection.
// Original: EA FIFA. VS: hand-written assembly (vs_1_1, the same program in all techniques but low), translated to HLSL here
// with the original profile. PS: HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all PS identical instructions, constants and debug names. The VS is a translation: same
// outputs (checked symbolically). Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default    -
//   highwithz  HIGHWITHZ  the pixel shader also writes depth (distance / 15000) to a second render target
//   medium     MEDIUM     same code as default
//   low        -          source VS_LOW + PS_LOW: unlike FIFA 09, a separate program: texture only, no lighting
// FIFA 10 runs all of them: each frame the engine selects default, medium or low by the shader quality setting, and
// highwithz instead of default while depth of field is on.
//
// Names: the PS names come from its debug info. The assembly VS has no names; ours follow the PS input struct and the
// other shaders (MVPMatrix, ModelMatrix, cameraPos at the same registers). Struct type names are ours.

#Source "VS"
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
//     mov oT7, r9
//     mov oD0, v1
//     mov oT0, v2
//     m3x3 r0.xyz, v3, c4
//     mov r0.w, v3.w
//     mov oT1, r0
//
//     m4x4 r8, v0, c4
//     add r8, r8, -c49
//     mov oT2, r8
float4x4 MVPMatrix : register(c0);
float4x4 ModelMatrix : register(c4);
float4 cameraPos : register(c49);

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
    float4 Position   : TEXCOORD7;
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
    float4 Normal     : TEXCOORD1;
    float4 ViewVec    : TEXCOORD2;
};

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Position = Out.Pos;
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    Out.Normal = float4(mul(i.Normal.xyz, (float3x3)ModelMatrix), i.Normal.w);
    Out.ViewVec = mul(i.Position, ModelMatrix) - cameraPos;
    return Out;
}
#End

#Source "PS"
float4 LightVec : register(c4);     // xyz = light direction, w = overall brightness
float4 KitConsts : register(c5);    // x = ambient (hemisphere ramp), y = diffuse, w = diffuse + reflection
sampler2D LitTextureIrradEnvmapSampler : register(s0);
samplerCUBE envTex : register(s5);

struct PS_INPUT
{
    float4 Color      : COLOR0;
    float4 TextureUV0 : TEXCOORD0;
#ifndef MEDIUM
    float3 Position   : TEXCOORD7;
#endif
    float3 Normal     : TEXCOORD1;
    float3 ViewVec    : TEXCOORD2;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
#ifdef HIGHWITHZ
    float4 Depth : COLOR1;
#endif
};

#ifdef HIGHWITHZ
// Hemisphere ambient: horizon color around h = 0.65, blending to sky above and to ground below. The colors are parameters
// in this program; the two blends are spelled differently because only that gives the original's order of the literals.
float3 normalRamp(float3 normal, float3 env_lgt_Hemi_SkyColor, float3 env_lgt_Hemi_HorizonColor, float3 env_lgt_Hemi_GroundColor)
{
    float3 lightColor = env_lgt_Hemi_HorizonColor;
    float h = (normal.y + 1) * 0.5;
    if (h > 0.65)
    {
        lightColor = (env_lgt_Hemi_SkyColor - env_lgt_Hemi_HorizonColor) * (h - 0.65) / 0.35 + env_lgt_Hemi_HorizonColor;
    }
    if (h < 0.65)
    {
        lightColor = lerp(env_lgt_Hemi_HorizonColor, env_lgt_Hemi_GroundColor, (0.65 - h) / 0.35);
    }
    return lightColor;
}
#else
// In this program the colors are literals inside the function.
float3 normalRamp(float3 normal)
{
    float h = (normal.y + 1) * 0.5;
    float3 lightColor = float3(0.821, 0.821, 0.847);
    if (h > 0.65)
    {
        lightColor = lerp(float3(0.821, 0.821, 0.847), float3(0.933, 0.98, 1.0), (h - 0.65) / 0.35);
    }
    if (h < 0.65)
    {
        lightColor = lerp(float3(0.821, 0.821, 0.847), float3(0.582, 0.671, 0.582), (0.65 - h) / 0.35);
    }
    return lightColor;
}
#endif

PS_OUTPUT LitTextureIrradEnvmap(PS_INPUT i)
{
    PS_OUTPUT o;
    float3 worldNormal = normalize(i.Normal);
    float3 lightVec = normalize(LightVec.xyz);
    float3 ReflectVec = reflect(i.ViewVec, worldNormal);
    float3 envTexcoord = normalize(ReflectVec);
    float3 specenvmap = texCUBE(envTex, envTexcoord).xyz;

    float diff = dot(worldNormal, lightVec);
    diff = max(diff, 0);

    float3 Color = tex2D(LitTextureIrradEnvmapSampler, i.TextureUV0.xy).xyz;
#ifdef HIGHWITHZ
    o.Color.rgb = normalRamp(worldNormal, float3(0.933, 0.98, 1.0), float3(0.821, 0.821, 0.847), float3(0.582, 0.671, 0.582)) * Color * KitConsts.x
#else
    o.Color.rgb = normalRamp(worldNormal) * Color * KitConsts.x
#endif
                + (Color * KitConsts.y * diff + specenvmap) * KitConsts.w;
    o.Color.rgb *= LightVec.w;
    o.Color.a = 1;
#ifdef HIGHWITHZ
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
#endif
    return o;
}
#End

#Source "VS_LOW"
// Original assembly, low technique (disassembled; the text is not stored):
//     vs_1_1
//     dcl_position v0
//     dcl_color v1
//     dcl_texcoord v2
//
//     m4x4 r9, v0, c0
//
//     mov oPos, r9
//     mov oD0, v1
//     mov oT0, v2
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

VS_OUTPUT LitTextureIrradEnvmap(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(i.Position, MVPMatrix);
    Out.Color = i.Color;
    Out.TextureUV0 = i.TextureUV0;
    return Out;
}
#End

#Source "PS_LOW"
sampler2D LitTextureIrradEnvmapSampler : register(s0);

struct PS_INPUT
{
    float4 TextureUV0 : TEXCOORD0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

// Texture only, no lighting.
PS_OUTPUT LitTextureIrradEnvmap(PS_INPUT i)
{
    PS_OUTPUT o;
    float3 Color = tex2D(LitTextureIrradEnvmapSampler, i.TextureUV0.xy).xyz;
    o.Color = float4(Color, 1);
    return o;
}
#End

#Technique "default"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS
#End
#PixelShader LitTextureIrradEnvmap ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS HIGHWITHZ
#End
#PixelShader LitTextureIrradEnvmap ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "medium"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS MEDIUM
#End
#PixelShader LitTextureIrradEnvmap ps_2_0 source=PS MEDIUM
#End
#End

#Technique "low"
#VertexShader LitTextureIrradEnvmap vs_1_1 source=VS_LOW
#End
#PixelShader LitTextureIrradEnvmap ps_2_0 source=PS_LOW
#End
#End
