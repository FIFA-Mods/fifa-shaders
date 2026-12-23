// lightprobes_lightrig.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

SamplerState Sampler_LinearWrap = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_AnisoWrap = sampler_state
{
    MinFilter = Anisotropic;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
    MaxAnisotropy = 2;
};

SamplerState Sampler_LinearBorder = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Border;
    AddressV = Border;
};

SamplerState Sampler_LinearClamp = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState Sampler_PointWrap = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Point;
    AddressU = Wrap;
    AddressV = Wrap;
};

SamplerState Sampler_PointClamp = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = None;
    AddressU = Clamp;
    AddressV = Clamp;
};

float4x4 ViewProj;
float4x4 World;
float3 position;
float3 direction;
float3 color;
float intensity;
float cosAngle;
int2 screenSize;

struct VS_INPUT
{
    float3 position : POSITION0;
};

struct VS_INPUT_AREA
{
    float3 position : POSITION0;
    float3 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 position : SV_POSITION;
    float3 color : COLOR0;
};

VS_OUTPUT vs_light(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 worldPos = mul(float4(IN.position.xy * 1500.0f, 0.0f, 1.0f), World);
    OUT.position = mul(worldPos, ViewProj);
    OUT.color = color * intensity;
    return OUT;
}

VS_OUTPUT vs_light_debug(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    float4 worldPos = mul(float4(IN.position.xy * 200.0f, 0.0f, 1.0f), World);
    OUT.position = mul(worldPos, ViewProj);
    OUT.color = 1.0f;
    return OUT;
}

VS_OUTPUT vs_area(VS_INPUT_AREA IN)
{
    VS_OUTPUT OUT;
    OUT.position = mul(float4(IN.position, 1.0f), ViewProj);
    OUT.color = IN.color;
    return OUT;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    return IN.color.xyzz;
}

technique Render
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_light();
        PixelShader = compile ps_4_1 ps_main();
    }
}

technique RenderArea
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_area();
        PixelShader = compile ps_4_1 ps_main();
    }
}

technique RenderDebug
{
    pass P0
    {
        AlphaBlendEnable = false;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_light_debug();
        PixelShader = compile ps_4_1 ps_main();
    }
}

technique RenderDebugArea
{
    pass P0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = One;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_area();
        PixelShader = compile ps_4_1 ps_main();
    }
}
