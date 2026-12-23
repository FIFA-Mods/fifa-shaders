// skinbrdf.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

RWTexture2D<float4> Texture;

float4 skin_sss_color;

RWTexture1DArray<float4> IndirectBRDF;
Texture2D DirectBRDF;

SamplerState LinearSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Wrap;
    AddressV = Wrap;
};

// the value used by the original, not exactly pi
#define PI 3.141526f

// one diffusion profile of the skin, v = variance
float gaussian(float v, float r)
{
    return 1.0f / (2.0f * PI * v) * exp(-r * r / (2.0f * v));
}

// one colour: sum of six profiles, a and b = their weights
float scatter_channel(float r, float4 a, float2 b)
{
    float g0 = gaussian(0.0064f, r);
    float g1 = gaussian(0.0484f, r);
    float g2 = gaussian(0.187f, r);
    float g3 = gaussian(0.567f, r);
    float g4 = gaussian(1.99f, r);
    float g5 = gaussian(7.41f, r);
    return a.x * g0 + a.y * g1 + a.z * g2 + a.w * g3 + b.x * g4 + b.y * g5;
}

// how much light comes out of the skin at the distance r, red goes further than green and blue
float3 scatter(float r)
{
    return float3(scatter_channel(r, float4(0.333f, 0.1f, 0.188f, 0.163f), float2(0.188f, 0.028f)),
                  scatter_channel(r, float4(0.355f, 0.336f, 0.198f, 0.012f), float2(0.009f, 0.0f)),
                  scatter_channel(r, float4(0.549f, 0.344f, 0.0f, 0.012f), float2(0.005f, 0.0f)));
}

// Light on a sphere of skin. x = cosine of the angle to the light (-1 to 1), y = curvature (0 to 1, flipped)
[numthreads(16, 16, 1)]
void cs_direct(uint3 id : SV_DispatchThreadID)
{
    float2 size;
    Texture.GetDimensions(size.x, size.y);
    size -= 1.0f;
    float NdotL = id.x / (size.x * 0.5f) - 1.0f;
    float radius = 1.0f / (id.y / size.y);
    float theta = acos(NdotL);
    int2 texel = int2(id.x, size.y - id.y);
    float3 light = 0.0f;
    float3 total = 0.0f;
    for (float x = -PI; x < PI; x += PI * 0.01f)
    {
        float dist = 2.0f * radius * sin(x * 0.5f);
        if (dist < 0.3f && dist > 0.0f) dist = 0.3f;
        if (dist < 0.0f && dist > -0.3f) dist = -0.3f;
        float3 weight = scatter(dist);
        light += max(cos(theta + x), 0.0f) * weight;
        total += weight;
    }
    Texture[texel] = max(float4(NdotL.xxx, 1.0f), float4(light / total, 1.0f));
}

// Legendre polynomials with the factors of the spherical harmonics
float sh_basis(uint band, float cosine)
{
    if (band == 0) return 0.5f * sqrt(1.0f / PI);
    if (band == 1) return 0.5f * sqrt(3.0f / PI) * cosine;
    if (band == 2) return 0.25f * sqrt(5.0f / PI) * (3.0f * cosine * cosine - 1.0f);
    if (band == 3) return 0.25f * sqrt(1.0f / PI) * (sqrt(7.0f) * cosine * (5.0f * cosine * cosine - 3.0f));
    return 0.0f;
}

// the same light as strength of the spherical harmonics bands: x = curvature, layer = band
[numthreads(256, 1, 1)]
void cs_indirect(uint3 id : SV_DispatchThreadID)
{
    float width, layers;
    IndirectBRDF.GetDimensions(width, layers);
    float curvature = id.x / width;
    float3 total = 0.0f;
    for (float theta = 0.0f; theta < PI; theta += PI * 0.01f)
    {
        float sine, cosine;
        sincos(theta, sine, cosine);
        float3 light = DirectBRDF.SampleLevel(LinearSampler, float2(cosine * 0.5f + 0.5f, curvature), 0.0f).xyz;
        total += light * sine * sh_basis(id.y, cosine);
    }
    IndirectBRDF[id.xy] = total.xyzx * (4.0f * PI * 0.01f);
}

technique main
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_direct();
    }
}

technique indirect
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_indirect();
    }
}
