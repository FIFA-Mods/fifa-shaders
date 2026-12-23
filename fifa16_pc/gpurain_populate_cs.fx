// gpurain_populate_cs.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

cbuffer RainParams
{
    uint NumParticles;
    uint NumInstances;
    float WeatherBlend;
};

RWByteAddressBuffer particlesOut;

// the original only tells the size: 16 bytes
struct RAIN_PARTICLE
{
    float3 position;
    float speed;            // 0..1 between the slowest and the fastest
};
StructuredBuffer<RAIN_PARTICLE> particles;

// position of every instance of the box (the original only tells the size: 12 bytes)
StructuredBuffer<float3> instVert;

// two kinds of rain, WeatherBlend is between them (the original only tells the size: 60 bytes, not all parts are used)
struct RAIN_PARAMS
{
    float2 unknown0;
    float2 size;            // half size of a drop
    float2 fallSpeed;       // slowest and fastest
    float2 unknown1;
    float3 distance;        // x = where the fade ends, y and z = scale near and far
    float4 color;
};
StructuredBuffer<RAIN_PARAMS> params;

// writes every drop once per instance of the box: position and speed
[numthreads(1024, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    if (id.x < NumParticles)
    {
        RAIN_PARTICLE particle = particles[id.x];
        float2 range = lerp(params[0].fallSpeed, params[1].fallSpeed, WeatherBlend);
        float speed = lerp(range.x, range.y, particle.speed);
        for (uint i = 0; i < NumInstances; i++)
        {
            float4 vertex = float4(particle.position + instVert[i], speed);
            particlesOut.Store4((i * NumParticles + id.x) * 16, asuint(vertex));
        }
    }
}

technique PopulateRain
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
