// motion_blur: full-screen camera motion blur. Each pixel's view position is rebuilt from the depth buffer,
// reprojected with the previous frame's matrix, and the screen-space difference is used to blur along the motion with
// 9 samples (weighted by their alpha). Pixels whose blur flag (depth texture x) is not above 0.5 are left unchanged.
// Original: EA FIFA, HLSL, compiled with D3DX9_30 (D3DX9 Shader Compiler 9.12.589).
// Verified with tools\verify.py: identical instructions, constants and debug names for VS and PS.
//
// Names come from the original debug info, except the struct type name VS_OUTPUT (not stored) and the parameter names
// of GetMotionVector and ConvertZToWorldDist (not recorded).
#Technique "default"
#VertexShader motion_blur vs_2_0
struct VS_OUTPUT
{
    float4 Position  : POSITION;
    float2 TextureUV : TEXCOORD0;
};

VS_OUTPUT motion_blur(float3 vPos : POSITION, float2 vTexCoord0 : TEXCOORD0)
{
    VS_OUTPUT Out;
    Out.Position = float4(vPos, 1);
    Out.TextureUV = vTexCoord0;
    return Out;
}
#End
#PixelShader motion_blur ps_2_0
float4 g_MotionBlurMatrix_row1 : register(c1);  // previous frame: view position -> old view position
float4 g_MotionBlurMatrix_row2 : register(c2);
float4 g_MotionBlurMatrix_row3 : register(c3);
float4 g_DOFCameraInfoX : register(c4);         // x: depth conversion numerator
float4 g_DOFCameraInfoY : register(c5);         // x: depth conversion offset
float4 g_MotionblurIntensity : register(c6);    // x: blur strength, y: depth scale
float4 sampleOffsets[9] : register(c8);         // w: position of each sample along the motion vector
sampler2D BasicSampler : register(s0);          // the rendered frame
sampler2D DepthSampler : register(s1);          // x: blur flag, z: depth

struct VS_OUTPUT
{
    float4 Position  : POSITION;
    float2 TextureUV : TEXCOORD0;
};

float ConvertZToWorldDist(float z)
{
    return g_DOFCameraInfoX.x / (z / g_MotionblurIntensity.y - g_DOFCameraInfoY.x);
}

float2 GetMotionVector(float2 uv, float dist)
{
    float4 ViewPos;
    ViewPos.xy = (uv - 0.5) * float2(2, -2);
    float4 ScreenDelta;
    ScreenDelta.xy = ViewPos.xy;
    ViewPos.xy *= dist;
    ViewPos.z = dist;
    ViewPos.w = 1;

    float4 OldViewPos;
    OldViewPos.x = dot(ViewPos, g_MotionBlurMatrix_row1);
    OldViewPos.y = dot(ViewPos, g_MotionBlurMatrix_row2);
    OldViewPos.z = dot(ViewPos, g_MotionBlurMatrix_row3);

    float4 oldScreenPos;
    oldScreenPos.z = max(OldViewPos.z, dist * 0.5);
    oldScreenPos.xy = OldViewPos.xy / oldScreenPos.z;

    ScreenDelta.xy = ScreenDelta.xy - oldScreenPos.xy;
    ScreenDelta.xy *= float2(-0.5625, 1) * g_MotionblurIntensity.x;
    return ScreenDelta.xy;
}

float4 motion_blur(VS_OUTPUT IN) : COLOR0
{
    float needBlur = tex2D(DepthSampler, IN.TextureUV).x;
    float4 color = 0;
    float TotalBlur = 0;
    if (needBlur > 0.5)
    {
        float2 ScreenDelta = GetMotionVector(IN.TextureUV, ConvertZToWorldDist(tex2D(DepthSampler, IN.TextureUV).z));
        for (int i = 0; i < 9; i++)
        {
            float4 col = tex2D(BasicSampler, IN.TextureUV + ScreenDelta * sampleOffsets[i].w);
            color.rgb += col.rgb * col.a;
            TotalBlur += col.a;
        }
        color.rgb /= TotalBlur;
        float4 col = tex2D(BasicSampler, IN.TextureUV);
        color.a = col.a;
    }
    else
    {
        color = tex2D(BasicSampler, IN.TextureUV);
    }
    return color;
}
#End
#End
