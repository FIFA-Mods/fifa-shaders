// earadiositydebug.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

float4x4 viewProj : ViewProjection;
uint useCheckersPattern;
uint usePointSampling;
uint drawMode;

SamplerState PointSampler = sampler_state
{
    MinFilter = Point;
    MagFilter = Point;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

SamplerState LinearSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

Texture2D irradianceTexture;
Texture2D directTexture;
Texture2D AlbedoTexture;

StructuredBuffer<uint> colourTexture;

struct VS_INPUT
{
    float3 position : POSITION0;
    float2 uv : TEXCOORD2;
};

struct VS_OUTPUT
{
    float2 uv : TEXCOORD1;
    float4 position : SV_POSITION;
};

struct PS_INPUT_CHART
{
    float2 uv : TEXCOORD1;
    float4 position : SV_Position;
    uint chart : SV_PrimitiveID;
};

struct VS_INPUT_PATCH
{
    float3 position : POSITION0;
    float3 color : COLOR0;
};

struct VS_INPUT_UV
{
    float2 uv : TEXCOORD0;
    float3 color : COLOR0;
};

struct VS_OUTPUT_COLOR
{
    float3 color : COLOR0;
    float4 position : SV_POSITION;
};

VS_OUTPUT vs_stadium(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.uv = IN.uv;
    OUT.position = mul(float4(IN.position, 1.0f), viewProj);
    return OUT;
}

// drawMode: 0 = direct light, 1 = indirect light, 2 = albedo, 3 = all light, others = lit colour
float3 ps_stadium(VS_OUTPUT IN) : SV_TARGET
{
    float3 irradiance;
    float3 direct;
    float3 albedo;
    [branch] if (useCheckersPattern)
    {
        // checkers with the size of the texels
        float2 size;
        irradianceTexture.GetDimensions(size.x, size.y);
        float2 texel = floor(IN.uv * size);
        uint index = texel.y * size.x + texel.x;
        index += texel.y % 2.0f == 1.0f ? 1 : 0;
        float3 colors[2] = { float3(1.0f, 0.51555f, 0.0f), float3(0.0f, 0.6f, 0.6f) };
        float3 color = colors[index % 2];
        color *= color;
        direct = max(irradianceTexture.Sample(LinearSampler, IN.uv).xyz, 0.2f);
        irradiance = color * direct;
        albedo = 1.0f;
    }
    else
    {
        [branch] if (usePointSampling)
        {
            irradiance = irradianceTexture.Sample(PointSampler, IN.uv).xyz;
            direct = directTexture.Sample(PointSampler, IN.uv).xyz;
            albedo = AlbedoTexture.Sample(PointSampler, IN.uv).xyz;
        }
        else
        {
            irradiance = irradianceTexture.Sample(LinearSampler, IN.uv).xyz;
            direct = directTexture.Sample(LinearSampler, IN.uv).xyz;
            albedo = AlbedoTexture.Sample(LinearSampler, IN.uv).xyz;
        }
    }
    [branch] if (drawMode == 0)
        return direct;
    else [branch] if (drawMode == 1)
        return irradiance;
    else [branch] if (drawMode == 2)
        return albedo;
    else [branch] if (drawMode == 3)
        return irradiance + direct;
    else
        return (irradiance + direct) * albedo;
}

// one colour per triangle, stored as 8 bits per channel
float3 ps_chart(PS_INPUT_CHART IN) : SV_Target
{
    float3 light = max(irradianceTexture.Sample(LinearSampler, IN.uv).xyz, 0.2f);
    uint packed = colourTexture[IN.chart];
    float3 color = uint3(packed & 255, (packed >> 8) & 255, (packed >> 16) & 255);
    return light * color / 255.0f;
}

VS_OUTPUT_COLOR vs_patch(VS_INPUT_PATCH IN)
{
    VS_OUTPUT_COLOR OUT;
    OUT.color = IN.color;
    OUT.position = mul(float4(IN.position, 1.0f), viewProj);
    return OUT;
}

float3 ps_patch(VS_OUTPUT_COLOR IN) : SV_TARGET
{
    return IN.color;
}

// draws the triangles at their place in the texture
VS_OUTPUT_COLOR vs_uv(VS_INPUT_UV IN)
{
    VS_OUTPUT_COLOR OUT;
    OUT.color = IN.color;
    OUT.position = float4(IN.uv * float2(2.0f, -2.0f) + float2(-1.0f, 1.0f), 0.0f, 1.0f);
    return OUT;
}

float4 ps_uv(VS_OUTPUT_COLOR IN) : SV_TARGET
{
    return float4(IN.color, 1.0f);
}

technique StadiumRender
{
    pass P0
    {
        AlphaBlendEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_stadium();
        PixelShader = compile ps_5_0 ps_stadium();
    }
}

technique StadiumRenderWireframe
{
    pass P0
    {
        AlphaBlendEnable = false;
        CullMode = CW;
        FillMode = Wireframe;
        VertexShader = compile vs_5_0 vs_stadium();
        PixelShader = compile ps_5_0 ps_stadium();
    }
}

technique PatchRender
{
    pass P0
    {
        AlphaBlendEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_patch();
        PixelShader = compile ps_5_0 ps_patch();
    }
}

technique UVRender
{
    pass P0
    {
        AlphaBlendEnable = false;
        CullMode = None;
        FillMode = Wireframe;
        VertexShader = compile vs_5_0 vs_uv();
        PixelShader = compile ps_5_0 ps_uv();
    }
}

technique ChartVisRender
{
    pass P0
    {
        AlphaBlendEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_stadium();
        PixelShader = compile ps_5_0 ps_chart();
    }
}
