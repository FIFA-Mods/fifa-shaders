// PitchLitMow: the pitch. Pitch color, mowing stripes from a two-channel normal map (y rebuilt from x and z) with a
// noise normal map mixed in, lit against the eye and fading with the distance, a detail texture at two frequencies,
// pitch-line markings, wear (a mask that blends in a dirt color) and the players' shadows (screen-space shadow map,
// which can be replaced by a constant color).
// Largely rewritten since FIFA 09, which had one detail layer and a color noise instead of the noise normals.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: all 8 blobs (4 techniques x VS/PS) have identical instructions, constants and debug
// variable names. Statement order follows the original; exact line positions are not reproduced.
//
// Techniques and macros (macro names are ours: the technique name in capitals):
//   default    -          source VS + PS
//   highwithz  HIGHWITHZ  also writes depth (distance / 15000) to a second render target; some half variables are
//                         float
//   medium     MEDIUM     source VS + PS_MEDIUM: one detail layer, dirt from the detail texture, stripes do not fade
//                         with the distance
//   low        LOW        source VS + PS_LOW: also no noise and no wear/dirt
// FIFA 10 runs all of them: each frame the engine selects default, medium or low by the shader quality setting, and
// highwithz instead of default while depth of field is on.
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
#if !defined(MEDIUM) && !defined(LOW)
    float2 diffuseCoord2        : TEXCOORD1;
#endif
#ifndef LOW
    float2 noiseCoord           : TEXCOORD2;
#endif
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
#if !defined(MEDIUM) && !defined(LOW)
    Out.diffuseCoord2 = i.TexCoord0 * DetailMapScale.x * 0.69;
#endif
#ifndef LOW
    Out.noiseCoord = i.TexCoord0;
#endif
    Out.diffuseMirroredCoord = float4(i.TexCoord1, i.Position.x, i.Position.z);
    Out.diffuseDefaultCoord = float4(i.TexCoord0, i.TexCoord2 * float2(-1.11, -1));
    Out.eye_vec = normalize(cameraPos.xyz - i.Position);
    return Out;
}
#End

#Source "PS"
float4 PitchColor : register(c17);
float4 DirtColor : register(c18);
float4 ColMapIntensity1 : register(c19);        // x = pitch color, z = detail texture
float4 ColMapIntensity2 : register(c20);        // x = dirt color, y = wear threshold, z = pitch lines, w = mowing stripes
float4 NoiseMixer : register(c22);              // x, y = low- and high-frequency detail, w = noise in the normal
float4 disableShadowTexture : register(c26);    // x > 0: used as the shadow color instead of the texture
sampler2D diffuseTexture : register(s0);        // y = detail
sampler2D normalMap : register(s1);             // mowing stripes: xy = normal xz
sampler2D pitchline : register(s2);
sampler2D PitchWearMask : register(s3);
sampler2D PlayerShadowMap : register(s4);
sampler2D PitchDirt : register(s5);
sampler2D PitchNoise : register(s6);            // normal map

struct PS_INPUT
{
    float2 diffuseCoord         : TEXCOORD0;
    float2 diffuseCoord2        : TEXCOORD1;
    float2 noiseCoord           : TEXCOORD2;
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
    half4 finalcolor = ColMapIntensity1.x * PitchColor;
    float3 eyeVec = normalize(i.eye_vec);

    // player shadows
    float2 shadow_uv = i.playerShadowUV.xy / i.playerShadowUV.z + 0.5;
    half4 shadow_intensities = tex2D(PlayerShadowMap, shadow_uv);
    if (disableShadowTexture.x > 0)
    {
        shadow_intensities = disableShadowTexture;
    }

    // mowing stripes, fading out with the distance; weaker in the shadow
    float4 linesMowMap = tex2D(normalMap, i.diffuseDefaultCoord.xy);
    float3 pitch_normal;
    pitch_normal.xz = linesMowMap.xy * 2 - 1;
    pitch_normal.y = sqrt(1 - (pitch_normal.x * pitch_normal.x + pitch_normal.z * pitch_normal.z));
    float3 noiseMap = tex2D(PitchNoise, i.noiseCoord).xyz;
    float3 noise_normal = noiseMap.xzy * 2 - 1;
    half mowAtten = 1 - length(i.Position) / 15000.0;
    float3 bentnormal = normalize(NoiseMixer.w * noise_normal + pitch_normal);
    float3 sideways = dot(bentnormal.xz, eyeVec.xz);
    float mowMulti = sideways.x * (mowAtten * mowAtten) * ColMapIntensity2.w * shadow_intensities.x + 1;
    finalcolor.rgb *= mowMulti;

    // detail at two frequencies
    half4 diffuseLow = tex2D(diffuseTexture, i.diffuseCoord2.yx);
    half4 diffuseRep = tex2D(diffuseTexture, i.diffuseCoord.yx);
#ifdef HIGHWITHZ
    float2 diffuseCol = (NoiseMixer.xy * mowAtten) * (float2(diffuseLow.y, diffuseRep.y) * 2 - 1) + 1;
#else
    half2 diffuseCol = (NoiseMixer.xy * mowAtten) * (half2(diffuseLow.y, diffuseRep.y) * 2 - 1) + 1;
#endif
    finalcolor.rgb *= diffuseCol.x * diffuseCol.y * ColMapIntensity1.z;

    // pitch lines
    finalcolor.rgb += tex2D(pitchline, clamp(i.diffuseMirroredCoord.xy * 2, 0, 2)).y * ColMapIntensity2.z;

    // wear: blend towards the dirt color
#ifdef HIGHWITHZ
    float pitchDirtCol = tex2D(PitchDirt, i.diffuseCoord.yx).x;
    float pitchWearMask = saturate(tex2D(PitchWearMask, saturate(i.diffuseMirroredCoord.xy)).x - ColMapIntensity2.y + 1);
    float4 dirtMap = pitchDirtCol * (DirtColor * diffuseCol.y) * ColMapIntensity2.x;
#else
    half pitchDirtCol = tex2D(PitchDirt, i.diffuseCoord.yx).x;
    half pitchWearMask = saturate(tex2D(PitchWearMask, i.diffuseMirroredCoord.xy).x - ColMapIntensity2.y + 1);
    half4 dirtMap = pitchDirtCol * (DirtColor * diffuseCol.y) * ColMapIntensity2.x;
#endif
    finalcolor.rgb = lerp(dirtMap.rgb, finalcolor.rgb, pitchWearMask);

    finalcolor.rgb *= shadow_intensities.rgb;
    o.Color = finalcolor;
#ifdef HIGHWITHZ
    o.Depth = float4(length(i.Position) / 15000.0, 0, 0, 1);
#endif
    return o;
}
#End

#Source "PS_MEDIUM"
float4 PitchColor : register(c17);
float4 DirtColor : register(c18);
float4 ColMapIntensity1 : register(c19);        // x = pitch color, z = detail texture
float4 ColMapIntensity2 : register(c20);        // x = dirt color, y = wear threshold, z = pitch lines, w = mowing stripes
float4 NoiseMixer : register(c22);              // w = noise in the normal
float4 disableShadowTexture : register(c26);    // x > 0: used as the shadow color instead of the texture
sampler2D diffuseTexture : register(s0);        // x = dirt amount, y = detail
sampler2D normalMap : register(s1);             // mowing stripes: xy = normal xz
sampler2D pitchline : register(s2);
sampler2D PitchWearMask : register(s3);
sampler2D PlayerShadowMap : register(s4);
sampler2D PitchNoise : register(s6);            // normal map

struct PS_INPUT
{
    float2 diffuseCoord         : TEXCOORD0;
    float2 noiseCoord           : TEXCOORD2;
    float4 diffuseMirroredCoord : TEXCOORD3;
    float3 eye_vec              : TEXCOORD4;
    float4 diffuseDefaultCoord  : TEXCOORD5;
    float4 playerShadowUV       : TEXCOORD6;
    float3 Position             : TEXCOORD7;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT PitchLitMow(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 finalcolor = float4(ColMapIntensity1.x * PitchColor.rgb, 1);
    float3 eyeVec = normalize(i.eye_vec);

    // player shadows
    float2 shadow_uv = i.playerShadowUV.xy / i.playerShadowUV.z + 0.5;
    float4 shadow_intensities = tex2D(PlayerShadowMap, shadow_uv);
    if (disableShadowTexture.x > 0)
    {
        shadow_intensities = disableShadowTexture;
    }

    // mowing stripes; weaker in the shadow
    float4 linesMowMap = tex2D(normalMap, i.diffuseDefaultCoord.xy);
    float3 pitch_normal;
    pitch_normal.xz = linesMowMap.xy * 2 - 1;
    pitch_normal.y = sqrt(1 - (pitch_normal.x * pitch_normal.x + pitch_normal.z * pitch_normal.z));
    float3 noiseMap = tex2D(PitchNoise, i.noiseCoord).xyz;
    float3 noise_normal = noiseMap.xzy * 2 - 1;
    float3 bentnormal = normalize(NoiseMixer.w * 0.5 * noise_normal + pitch_normal);
    float3 sideways = dot(bentnormal.xz, eyeVec.xz);
    float mowMulti = sideways.x * ColMapIntensity2.w * shadow_intensities.x + 1;
    finalcolor.rgb *= mowMulti;

    float4 diffuseCol = tex2D(diffuseTexture, i.diffuseCoord.yx);
    finalcolor.rgb *= diffuseCol.y * ColMapIntensity1.z * 2;

    // pitch lines
    finalcolor.rgb += tex2D(pitchline, clamp(i.diffuseMirroredCoord.xy * 2, 0, 2)).y * ColMapIntensity2.z;

    // wear: blend towards the dirt color
    float pitchWearMask = saturate(tex2D(PitchWearMask, saturate(i.diffuseMirroredCoord.xy)).x - ColMapIntensity2.y + 1);
    float4 dirtMap = diffuseCol.x * DirtColor * ColMapIntensity2.x;
    finalcolor.rgb = lerp(dirtMap.rgb, finalcolor.rgb, pitchWearMask);

    finalcolor.rgb *= shadow_intensities.rgb;
    o.Color = finalcolor;
    return o;
}
#End

#Source "PS_LOW"
float4 PitchColor : register(c17);
float4 ColMapIntensity1 : register(c19);        // x = pitch color, z = detail texture
float4 ColMapIntensity2 : register(c20);        // z = pitch lines, w = mowing stripes
float4 disableShadowTexture : register(c26);    // x > 0: used as the shadow color instead of the texture
sampler2D diffuseTexture : register(s0);        // y = detail
sampler2D normalMap : register(s1);             // mowing stripes: xy = normal xz
sampler2D pitchline : register(s2);
sampler2D PlayerShadowMap : register(s4);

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
};

PS_OUTPUT PitchLitMow(PS_INPUT i)
{
    PS_OUTPUT o;
    float4 finalcolor = float4(ColMapIntensity1.x * PitchColor.rgb, 1);
    float3 eyeVec = normalize(i.eye_vec);

    // player shadows
    float2 shadow_uv = i.playerShadowUV.xy / i.playerShadowUV.z + 0.5;
    float4 shadow_intensities = tex2D(PlayerShadowMap, shadow_uv);
    if (disableShadowTexture.x > 0)
    {
        shadow_intensities = disableShadowTexture;
    }

    // mowing stripes
    float4 linesMowMap = tex2D(normalMap, i.diffuseDefaultCoord.xy);
    float3 pitch_normal;
    pitch_normal.xz = linesMowMap.xy * 2 - 1;
    pitch_normal.y = sqrt(1 - (pitch_normal.x * pitch_normal.x + pitch_normal.z * pitch_normal.z));
    half3 sideways = dot(pitch_normal, eyeVec);
    half mowMulti = sideways.x * ColMapIntensity2.w * 0.25 + 1;
    finalcolor.rgb *= mowMulti;

    float4 diffuseCol = tex2D(diffuseTexture, i.diffuseCoord.yx);
    finalcolor.rgb *= diffuseCol.y * ColMapIntensity1.z * 2;

    // pitch lines
    finalcolor.rgb += tex2D(pitchline, clamp(i.diffuseMirroredCoord.xy * 2, 0, 2)).y * ColMapIntensity2.z;

    finalcolor.rgb *= shadow_intensities.rgb;
    o.Color = finalcolor;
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
#PixelShader PitchLitMow ps_2_0 source=PS_MEDIUM
#End
#End

#Technique "low"
#VertexShader PitchLitMow vs_2_0 source=VS LOW
#End
#PixelShader PitchLitMow ps_2_0 source=PS_LOW
#End
#End
