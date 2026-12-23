// PitchLitMow: the pitch. Pitch color modulated by the detail texture, mowing stripes from a two-channel normal map
// (y rebuilt from x and z) lit against the eye, pitch-line markings, wear (a mask that blends in a dirt color), the
// players' shadows (screen-space shadow map) and a four-channel noise mix.
// Original: EA FIFA (also in FIFA 09, with the same instructions; this copy was compiled in the FM09 source tree), HLSL,
// compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 8 blobs (4 techniques x VS/PS) have identical instructions, constants and debug
// variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals). The VS is the same in all of them.
//   default    -
//   highwithz  HIGHWITHZ  also writes depth (distance / 15000) to a second render target
//   medium     MEDIUM     no noise
//   low        LOW        no noise, no wear/dirt
// In vanilla FM13 only "default" runs: the engine cannot reach the highwithz/medium/low pixel shaders
// (RECONSTRUCTION_PLAN.md 1.6). Loading this file brings those techniques back.
//
// Names come from the original debug info, except the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT.

#Source "VS"
float4x4 MVPMatrix : register(c0);
float4 cameraPos : register(c8);
float4 DetailMapScale : register(c48);

struct VS_INPUT
{
    float3 Position  : POSITION;
    float4 Color     : COLOR0;
    float2 TexCoord0 : TEXCOORD0;
    float2 TexCoord1 : TEXCOORD1;
    float2 TexCoord2 : TEXCOORD2;
};

struct VS_OUTPUT
{
    float4 Pos                  : POSITION;
    float4 Color0               : COLOR0;
    float4 Color1               : COLOR1;
    float2 diffuseCoord         : TEXCOORD0;
    float4 diffuseMirroredCoord : TEXCOORD3;
    float3 eye_vec              : TEXCOORD4;
    float4 diffuseDefaultCoord  : TEXCOORD5;
    float4 playerShadowUV       : TEXCOORD6;
    float3 Position             : TEXCOORD7;
};

VS_OUTPUT PitchLitMow(VS_INPUT i)
{
    VS_OUTPUT Out;
    Out.Pos = mul(float4(i.Position, 1), MVPMatrix);
    Out.Position = Out.Pos.xyz;
    Out.playerShadowUV = float4(Out.Pos.x, -Out.Pos.y, Out.Pos.w * 2, 1);
    Out.Color0 = i.Color;
    Out.Color1 = i.Color;
    Out.diffuseCoord = i.TexCoord0 * DetailMapScale.x * 3;
    Out.diffuseMirroredCoord = float4(i.TexCoord1, i.Position.x, i.Position.z);
    Out.diffuseDefaultCoord = float4(i.TexCoord0, i.TexCoord2 * float2(-1.11, -1));
    Out.eye_vec = normalize(cameraPos.xyz - i.Position);
    return Out;
}
#End

#Source "PS"
float4 PitchColor : register(c17);
float4 DirtColor : register(c18);
float4 ColMapIntensity1 : register(c19);    // x = pitch color, z = detail texture
float4 ColMapIntensity2 : register(c20);    // y = wear threshold, z = pitch lines, w = mowing stripes
float4 NoiseMixer : register(c22);
float4 NoiseOffset : register(c23);         // x = noise UV scale
float4 NoiseAmp : register(c24);            // x = amplitude, w = offset
sampler2D diffuseTexture : register(s0);    // x = dirt amount, y = detail
sampler2D normalMap : register(s1);         // mowing stripes: xy = normal xz
sampler2D pitchline : register(s2);
sampler2D PitchWearMask : register(s3);
sampler2D PlayerShadowMap : register(s4);
sampler2D PitchNoise : register(s6);

struct PS_INPUT
{
    float2 diffuseCoord         : TEXCOORD0;
    float4 diffuseMirroredCoord : TEXCOORD3;
    float3 eye_vec              : TEXCOORD4;
    float4 diffuseDefaultCoord  : TEXCOORD5;
    float4 playerShadowUV       : TEXCOORD6;
    float3 Position             : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
#ifdef HIGHWITHZ
    float4 Depth : COLOR1;
#endif
};

PS_OUTPUT PitchLitMow(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 finalcolor = ColMapIntensity1.x * PitchColor;
    float3 eyeVec = normalize(i.eye_vec);
    float4 diffuseCol = tex2D(diffuseTexture, i.diffuseCoord.yx);
    finalcolor *= float4(diffuseCol.y, diffuseCol.y, diffuseCol.y, 1) * ColMapIntensity1.z;

    // mowing stripes
    float4 linesMowMap = tex2D(normalMap, i.diffuseDefaultCoord.xy);
    float3 pitch_normal;
    pitch_normal.xz = linesMowMap.xy * 2 - 1;
    pitch_normal.y = sqrt(1 - (pitch_normal.x * pitch_normal.x + pitch_normal.z * pitch_normal.z));
    finalcolor = (dot(pitch_normal, eyeVec) * ColMapIntensity2.w + 1) * finalcolor;

    // pitch lines
    finalcolor.rgb += tex2D(pitchline, clamp(i.diffuseMirroredCoord.xy * 2, 0, 2)).y * ColMapIntensity2.z;

#ifndef LOW
    // wear: blend towards the dirt color
    float pitchWearMask = saturate(tex2D(PitchWearMask, saturate(i.diffuseMirroredCoord.xy)).x - ColMapIntensity2.y + 1);
    float4 dirtMap = diffuseCol.x * DirtColor;
    finalcolor.rgb = lerp(dirtMap.rgb, finalcolor.rgb, pitchWearMask);
#endif

    // player shadows
    float2 shadow_uv = i.playerShadowUV.xy / i.playerShadowUV.z + 0.5;
    float4 shadow_intensities = tex2D(PlayerShadowMap, shadow_uv);
    finalcolor.rgb *= shadow_intensities.rgb;

#if !defined(MEDIUM) && !defined(LOW)
    // noise
    float4 noiseMap = tex2D(PitchNoise, i.diffuseDefaultCoord.yx * NoiseOffset.x);
    float4 mixNoise = noiseMap * NoiseMixer;
    mixNoise.x = NoiseAmp.x * dot(mixNoise, 1) + NoiseAmp.w;
    finalcolor.rgb *= mixNoise.x;
#endif

    o.Color = finalcolor;
#ifdef HIGHWITHZ
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
#endif
    return o;
}
#End

#Technique "default"
#VertexShader PitchLitMow vs_2_0 source=VS
#End
#PixelShader PitchLitMow ps_2_0 source=PS
#End
#End

#Technique "highwithz"
#VertexShader PitchLitMow vs_2_0 source=VS HIGHWITHZ
#End
#PixelShader PitchLitMow ps_2_0 source=PS HIGHWITHZ
#End
#End

#Technique "medium"
#VertexShader PitchLitMow vs_2_0 source=VS MEDIUM
#End
#PixelShader PitchLitMow ps_2_0 source=PS MEDIUM
#End
#End

#Technique "low"
#VertexShader PitchLitMow vs_2_0 source=VS LOW
#End
#PixelShader PitchLitMow ps_2_0 source=PS LOW
#End
#End
