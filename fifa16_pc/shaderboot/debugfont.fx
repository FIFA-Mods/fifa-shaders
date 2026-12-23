// debugfont.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

cbuffer DebugFont
{
    float4x4 Projection;
    float4 ShadowData_X_Y_ColorMul = { 0.0f, 0.0f, 1.0f, 0.0f };
    float4 FontTextureOffset = { 0.0f, 0.0f, 0.0f, 0.0f };
    float4 FontParams = { 0.0f, 0.0f, 0.0f, 0.0f };
};

SamplerState sampler0 = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState sampler1 = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D texture0;

struct VS_INPUT
{
    float4 position : POSITION0;
    float2 uv : TEXCOORD0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float3 uv : TEXCOORD0;               // z = position.w, larger = sharper edges
    float4 color : COLOR0;
    float4 position : SV_POSITION;
};

// ShadowData_X_Y_ColorMul: xy = offset, z = colour factor
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = float3(IN.uv + FontTextureOffset.xy, IN.position.w);
    OUT.color = float4(ShadowData_X_Y_ColorMul.zzz, 1.0f) * IN.color;

    // z > 0: the vertex is moved to the depth z without changing its place on the screen
    float4 pos = mul(float4(IN.position.xy + ShadowData_X_Y_ColorMul.xy, IN.position.z, 1.0f), Projection);
    float scale = IN.position.z / pos.w;
    if (pos.w != 0.0f && IN.position.z > 0.0f)
    {
        pos *= scale;
        pos.z = 0.0f;
    }
    OUT.position = pos;
    return OUT;
}

// FontParams: x = softness, y < 1 = plain texture, zw = range of the outline
float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float4 result;
    [branch] if (FontParams.y < 1.0f)
        result = float4(IN.color.xyz, texture0.Sample(sampler1, IN.uv.xy).x * IN.color.w);
    else
    {
        // the texture is used as distance from the edge, 0.5 = on the edge
        float dist = texture0.Sample(sampler0, IN.uv.xy).x;
        float4 color;
        color.xyz = IN.color.xyz * ShadowData_X_Y_ColorMul.z;
        float soft = 0.25f / IN.uv.z;
        float inside = smoothstep(0.5f - soft * FontParams.x, 0.5f + soft * FontParams.x, dist);
        color.w = inside * IN.color.w;
        float outline = smoothstep(FontParams.z - soft * FontParams.x, FontParams.w + soft * FontParams.x, dist) * IN.color.w * 0.7f;
        result = lerp(float4(0.0f, 0.0f, 0.0f, outline), color, inside);
    }
    return result;
}

technique debugfont
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
