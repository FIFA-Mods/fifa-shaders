// fingrass: grass fins on the pitch. Each fin layer (index in BaseTexCoord.z) is sheared by its RotationOffset and
// faded by its crossFadeFactor component; the pixel shader alpha-tests the grass texture, tints it with the pitch
// color and pitch lines, applies the players' shadows (squared, with a height window, ShadowAdjustment; can be
// switched off), and fades the grass out with distance from the eye.
// Changed since FIFA 09: no noise, the color map tiles 1.47 times denser, squared shadow colors, the wear mask is
// read from the red channel and squared.
// Original: EA FIFA, HLSL, compiled with D3DX9_37 (HLSL Shader Compiler 9.22.949.2248).
// Verified with tools\verify.py: identical instructions, constants and debug names for VS and PS. Statement order
// follows the original; exact line positions are not reproduced.
//
// Names come from the original debug info, except the struct type names VS_INPUT, VS_OUTPUT, PS_INPUT, PS_OUTPUT.
#Technique "default"
#VertexShader fingrass vs_2_0
float4x4 MVPMatrix : register(c0);
float4 RotationOffset[8] : register(c16);   // per fin layer: shear of the fin along its height
float4 crossFadeFactor : register(c45);     // per fin layer (component = layer)

struct VS_INPUT
{
    float3 Position                : POSITION;
    float4 Color                   : COLOR0;
    float3 BaseTexCoord            : TEXCOORD0;   // z = fin layer
    float3 pitchlineTexCoord       : TEXCOORD1;
    float3 BaseTiledTexCoord       : TEXCOORD2;
    float3 StadshadowTiledTexCoord : TEXCOORD3;
};

struct VS_OUTPUT
{
    float4 Pos                  : POSITION;
    float3 BaseTexCoord         : TEXCOORD0;
    float3 pitchlineTexCoord    : TEXCOORD1;
    float3 BaseTiledTexCoord    : TEXCOORD2;
    float3 ShadowAdjustTexCoord : TEXCOORD3;
    float4 OriPos               : TEXCOORD4;
    float4 playerShadowUV       : TEXCOORD5;
    float4 Color0               : COLOR0;
};

VS_OUTPUT fingrass(VS_INPUT i)
{
    VS_OUTPUT Out;
    float3 rotPos;
    rotPos.xz = i.Position.xz + i.Position.y * RotationOffset[(int)i.BaseTexCoord.z].xz;
    rotPos.y = i.Position.y * RotationOffset[(int)i.BaseTexCoord.z].y;

    Out.Pos = mul(float4(rotPos, 1), MVPMatrix);
    Out.ShadowAdjustTexCoord = float3(Out.Pos.x, -Out.Pos.y, Out.Pos.w * 2);
    float4 shadowPos = mul(float4(i.Position.x, 0, i.Position.z, 1), MVPMatrix);
    Out.playerShadowUV = float4(shadowPos.x, -shadowPos.y, shadowPos.w * 2, 1);

    Out.BaseTexCoord.xz = i.BaseTexCoord.xz;
    Out.pitchlineTexCoord = i.pitchlineTexCoord;
    Out.BaseTiledTexCoord = i.BaseTiledTexCoord;
    Out.OriPos.xyz = i.Position;
    Out.OriPos.w = max(crossFadeFactor[(int)i.BaseTexCoord.z], 0);

    float height = (i.Position.y > 0) ? i.Position.y : 1;
    Out.BaseTexCoord.y = 1 - i.Position.y / height;
    Out.Color0 = i.Color;
    return Out;
}
#End
#PixelShader fingrass ps_2_0
float4 fadeAlphaSpesCam : register(c14);   // x = overall alpha
float4 ShadowAdjustment : register(c15);   // x = shadow window start, y = fade within the window, z = blend
float4 GrassColor : register(c16);
float4 ColMapIntensity1 : register(c17);   // y = grass color, w = grass brightness
float4 ColMapIntensity2 : register(c18);   // z = pitch lines
float4 DrawingRange : register(c19);       // x = color map tiling, w = fade-out distance
float4 disableShadowTexture : register(c23);   // x > 0: no player shadows
float4 EyePt : register(c26);
sampler2D grassColorTexture : register(s0);
sampler2D pitchWearTexture : register(s3);
sampler2D pitchlineTexture : register(s4);
sampler2D grassTexture : register(s5);
sampler2D PlayerShadowMap : register(s6);

struct PS_INPUT
{
    float3 BaseTexCoord         : TEXCOORD0;
    float3 pitchlineTexCoord    : TEXCOORD1;
    float3 BaseTiledTexCoord    : TEXCOORD2;
    float3 ShadowAdjustTexCoord : TEXCOORD3;
    float4 OriPos               : TEXCOORD4;
    float4 playerShadowUV       : TEXCOORD5;
    float4 Color0               : COLOR0;
};

struct PS_OUTPUT
{
    float4 Color : COLOR0;
};

PS_OUTPUT fingrass(PS_INPUT i)
{
    PS_OUTPUT o;
    // fade out with distance from the eye
    float3 dV = i.OriPos.xyz - EyePt.xyz;
    float fade_scale = pow(max(1 - length(dV) / DrawingRange.w, 0), 2);
    fade_scale *= i.OriPos.w;

    float4 grassTex = tex2D(grassTexture, i.BaseTexCoord.xy);
    clip(grassTex.x - 0.05);

    float4 grassColorBase = tex2D(grassColorTexture, i.BaseTiledTexCoord.xy * DrawingRange.x * 1.47);
    float4 col = (grassTex + grassColorBase.y) * ColMapIntensity1.w;

    float pitchLinesMask = tex2D(pitchlineTexture, clamp(i.pitchlineTexCoord.yx * 2, 0, 2)).y * ColMapIntensity2.z;
    col.rgb = col.rgb * (ColMapIntensity1.y * GrassColor.rgb) + pitchLinesMask;

    // player shadows, with a fade inside the [ShadowAdjustment.x, 1] window of the shadow height
    float2 shadow_uv = i.playerShadowUV.xy / i.playerShadowUV.z + 0.5;
    float2 shadow_adj_uv = i.ShadowAdjustTexCoord.xy / i.ShadowAdjustTexCoord.z + 0.5;
    int isGreaterThanMin = shadow_adj_uv.y >= ShadowAdjustment.x;
    int isSmallerThanMax = shadow_adj_uv.y <= 1;
    bool inWindow = isGreaterThanMin + isSmallerThanMax >= 2;
    if (disableShadowTexture.x < 0.01)
    {
        float4 shadow_intensities = tex2D(PlayerShadowMap, shadow_uv);
        shadow_intensities.rgb *= shadow_intensities.rgb;
        float intensity = shadow_intensities.w;
        if (inWindow)
        {
            float opacity = shadow_intensities.w * (1 - ShadowAdjustment.y * ((shadow_adj_uv.y - ShadowAdjustment.x) / (1 - ShadowAdjustment.x)));
            intensity = opacity;
        }
        float4 shadowColor;
        shadowColor.w = saturate(lerp(shadow_intensities.w, intensity, ShadowAdjustment.z));
        col.rgb = lerp(col.rgb, shadow_intensities.rgb * col.rgb, shadowColor.w);
    }

    float alphaMask = tex2D(pitchWearTexture, i.pitchlineTexCoord.yx).x;
    fade_scale = grassTex.a * (alphaMask * alphaMask) * fade_scale;

    o.Color.rgb = col.rgb;
    o.Color.a = fade_scale * fadeAlphaSpesCam.x;
    return o;
}
#End
#End
