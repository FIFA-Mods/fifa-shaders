// gpurain_cs.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

cbuffer RainParams
{
    float3 GridSize;
    float FrameTime;
    float2 WindSpeed;
    float WeatherBlend;
    uint MaxParticles;
};

// the original only tells the size: 16 bytes
struct RAIN_PARTICLE
{
    float3 position;
    float speed;            // 0..1 between the slowest and the fastest
};
RWStructuredBuffer<RAIN_PARTICLE> particles;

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

// moves the drops, a drop that leaves the box comes back on the other side
[numthreads(1024, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    if (id.x < MaxParticles)
    {
        RAIN_PARTICLE particle = particles[id.x];
        float2 range = lerp(params[0].fallSpeed, params[1].fallSpeed, WeatherBlend);
        float speed = lerp(range.x, range.y, particle.speed);
        float3 position = particle.position + float3(WindSpeed.x, speed, WindSpeed.y) * FrameTime;
        particles[id.x].position = position - GridSize * floor(position / GridSize);
    }
}

technique AdvanceRain
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
