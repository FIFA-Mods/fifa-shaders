// lynx_quad_novfetch.fx
// build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo

float3 cameraPosition : PARTICLE;
float fZBias : PARTICLE;
float4x4 gWorldXform : WORLD;
float4x4 gViewXform : VIEW;
float4x4 gProjectionXform : PROJECTION;
float4x4 gWorldViewXform : WORLDVIEW;
float4x4 gWorldViewProjectionXform : WORLDVIEWPROJECTION;
float4x4 gWorldITXform : WORLDIT;
float4x4 gViewITXform : VIEWIT;
float4x4 gProjectionInverse : PROJECTIONINV;
float4x4 gViewInverse : VIEWINVERSE;
string MatrixOrder = "gl";

texture texture0 : PARTICLE < string name = "white.dds"; >;
sampler textureSampler : PARTICLE < string Texture = "texture0"; string name = "white.dds"; > = sampler_state
{
    AddressU = Wrap;
    AddressV = Wrap;
    BorderColor = 0;
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    MipMapLodBias = -1.0f;
    MaxMipLevel = 0;
    MaxAnisotropy = 1;
    AddressW = Wrap;
    Texture = <texture0>;
};

struct VS_OUTPUT
{
    float4 position : POSITION;
    float4 uv : TEXCOORD1;
};

// corners of the two triangles
static const float2 corners[6] = { float2(0.0f, 1.0f), float2(0.0f, 0.0f), float2(1.0f, 0.0f), float2(1.0f, 0.0f), float2(1.0f, 1.0f), float2(0.0f, 1.0f) };

// w = corner index * 1000 + size
VS_OUTPUT vs_main(float4 position : POSITION)
{
    VS_OUTPUT OUT;
    float3 worldPos = mul(gWorldXform, float4(position.xyz, 1.0f)).xyz;
    float3 viewPos = mul(gViewXform, float4(worldPos, 1.0f)).xyz;
    float2 uv = corners[floor(position.w * 0.001f)];
    float size = position.w % 1000.0f;
    viewPos.xy += size * float2(uv.x - 0.5f, 0.5f - uv.y);
    OUT.position = mul(gProjectionXform, float4(viewPos, 1.0f));
    OUT.position.z -= fZBias;
    OUT.uv = uv.xyxy * float4(1.0f, 1.0f, 0.0f, 0.0f) + float4(0.0f, 0.0f, 0.0f, 1.0f);
    return OUT;
}

// red frame and diagonals, the rest is transparent
float4 ps_main(VS_OUTPUT IN) : COLOR
{
    float2 uv = IN.uv.xy;
    float4 color = float4(1.0f, 1.0f, 1.0f, 0.0f);
    if (uv.x < 0.1f || uv.x > 0.9f || uv.y < 0.1f || uv.y > 0.9f || abs(abs(uv.y - 0.5f) - abs(uv.x - 0.5f)) < 0.003f)
        color.yzw = float3(0.0f, 0.0f, 1.0f);
    return color;
}

technique AlphaBlend
{
    pass Pass0
    {
        AlphaTestEnable = true;
        AlphaRef = 5;
        AlphaFunc = Greater;
        AlphaBlendEnable = true;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        CullMode = None;
        ZEnable = true;
        ZWriteEnable = false;
        ZFunc = LessEqual;
        VertexShader = compile vs_3_0 vs_main();
        PixelShader = compile ps_3_0 ps_main();
    }
}
