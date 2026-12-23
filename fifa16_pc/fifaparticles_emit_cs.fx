// fifaparticles_emit_cs.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

cbuffer CommonParams
{
    uint NumEmitters;
    uint MaxParticles;
    float FrameDelta;
    float FrameTime;
    float Wetness;
};

// changing values of an emitter (the original only tells the size: 40 bytes)
struct EMITTER_STATE
{
    uint seed;
    float count;                // particles to emit, the rest smaller than 1 stays for the next frame
    float2 time;                // start and end, position and velocity: only for emitters that follow a particle
    float3 position;
    float3 velocity;
};
RWStructuredBuffer<EMITTER_STATE> emitterDynamicParams;

// the original only tells the size: 48 bytes
struct PARTICLE
{
    float3 position;
    float4 velocity;            // w = remaining time
    float rotation;
    float rotationSpeed;
    uint emitter;
    uint isNew;
    uint frame;
};
RWStructuredBuffer<PARTICLE> particlesOut;
RWByteAddressBuffer activeCount;

// start and end of the emission (the original only tells the size: 8 bytes)
StructuredBuffer<float2> emitterTriggerParams;

// settings of an emitter (the original only tells the size: 228 bytes), unknown = not used by the shaders
struct EMITTER
{
    float unknown0;
    float life;                 // in seconds
    float rate;                 // particles per second
    float stretch;              // longer with the speed
    float referenceSpeed;       // > 0: rate and speed of the particles depend on the speed of the emitter
    float drag;
    float rotation;
    float rotationSpread;
    float inheritSpin;
    uint flags;
    uint numInstances;
    uint firstInstance;
    uint textureIndex;          // -1 = no texture
    uint numFrames;
    uint framesPerRow;
    float2 uvScale;
    float3 featherRange;        // soft edges: near plane, far plane, objects behind the particle
    float3 volume;              // place where the particles appear: size of a box, or x = diameter of a sphere
    float3 offset;
    float3 velocity;
    float3 velocitySpread;
    float3 inheritVelocity;
    float3 spreadBySpeed;
    float3 acceleration;
    uint children[4];           // emitters that follow the particles: distance from this one in the list, 0 = none
    float4 startColor;
    float4 endColor;
    float2 startSize;
    float2 endSize;
};
StructuredBuffer<EMITTER> emitterStaticParams;

// place of an emitter (the original only tells the size: 88 bytes)
struct INSTANCE
{
    float4x4 world;
    float3 velocity;
    float3 spin;                // axis, length = speed
};
StructuredBuffer<INSTANCE> emitterInstanceParams;

// EMITTER.flags
#define FLAG_RANDOM_FRAME     256
#define FLAG_CHILD            2048
#define FLAG_WET              4096
#define FLAG_SPHERE           24576
#define FLAG_SPHERE_SURFACE   16384

// linear congruential generator
uint next_random(uint seed)
{
    return 1103515245 * seed + 12345;
}

// 0..1
float random(inout uint seed)
{
    seed = next_random(seed);
    return seed * (1.0f / 4294967296.0f);
}

// -1..1
float3 random3(inout uint seed)
{
    float3 r;
    seed = next_random(seed);
    r.x = seed;
    seed = next_random(seed);
    r.y = seed;
    seed = next_random(seed);
    r.z = seed;
    return r * (2.0f / 4294967296.0f) - 1.0f;
}

[numthreads(256, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    if (id.x < NumEmitters && FrameDelta > 0.0f)
    {
        float2 time = emitterTriggerParams[id.x];
        EMITTER_STATE state = emitterDynamicParams[id.x];
        EMITTER emitter = emitterStaticParams[id.x];
        bool isChild = emitter.flags & FLAG_CHILD;
        if (isChild)
            time = state.time;
        if (time.x >= 0.0f && FrameTime >= time.x && (time.y < 0.0f || FrameTime < time.y))
        {
            INSTANCE instance = emitterInstanceParams[emitter.firstInstance];

            // the rate depends on the speed of the emitter and on the wetness
            bool useSpeed = emitter.referenceSpeed > 0.0f;
            float speed = length(instance.velocity) / emitter.referenceSpeed;
            float rate = emitter.rate * (useSpeed ? speed : 1.0f);
            if (emitter.flags & FLAG_WET)
                rate *= Wetness;
            float count = state.count + rate * FrameDelta;
            float interval = 1.0f / rate;
            PARTICLE particle;
            uint seed = next_random(state.seed);

            uint index;
            activeCount.InterlockedAdd(4, 1, index);
            float3 emitterVelocity = isChild ? state.velocity : instance.velocity;
            float3 spread = abs(emitterVelocity * emitter.spreadBySpeed) * 0.5f + emitter.velocitySpread;
            speed = saturate(speed);
            float numFrames = emitter.numFrames;
            bool inheritSpin = emitter.inheritSpin > 0.0f;
            float3 axis = normalize(instance.spin);
            float spinSpeed = length(instance.spin);
            bool isSingle = emitter.numInstances == 1;

            while (index < MaxParticles && count >= 1.0f)
            {
                count -= 1.0f;
                // time since this particle left the emitter
                float time = interval * count;

                float3 rnd = random3(seed);
                float3 position;
                if (emitter.flags & FLAG_SPHERE)
                {
                    float radius = random(seed);
                    if (emitter.flags & FLAG_SPHERE_SURFACE)
                        radius = 1.0f;
                    position = normalize(rnd) * radius * emitter.volume.x * 0.5f;
                }
                else
                    position = emitter.volume * rnd * 0.5f;
                if (isChild)
                    position += state.position;

                float3 velocity = spread * random3(seed) + emitter.velocity;
                if (useSpeed)
                    velocity *= speed;
                position += emitter.offset;
                position += velocity * random(seed) * time;

                particle.velocity.w = -count * interval + emitter.life;
                particle.rotation = (random(seed) - 0.5f) * emitter.rotationSpread + emitter.rotation;
                particle.frame = 0;
                if (emitter.flags & FLAG_RANDOM_FRAME)
                {
                    seed = next_random(seed);
                    particle.frame = fmod(seed, numFrames);
                }

                // velocity of a point that turns around the axis of the emitter
                float4 spin = float4(spinSpeed * (position - axis * dot(position, axis)), spinSpeed);
                spin = inheritSpin ? spin : 0.0f;

                // with several instances the particles stay relative to the emitter
                if (!isChild)
                {
                    if (isSingle)
                    {
                        position = mul(float4(position, 1.0f), instance.world).xyz;
                        velocity = mul(velocity, (float3x3)instance.world);
                    }
                }
                velocity += spin.xyz * emitter.inheritSpin;
                velocity += emitterVelocity * emitter.inheritVelocity;

                particle.position = position;
                particle.velocity.xyz = velocity;
                particle.rotationSpeed = spin.w;
                particle.emitter = id.x;
                particle.isNew = 1;
                particlesOut[index] = particle;
                activeCount.InterlockedAdd(4, 1, index);
            }
            activeCount.InterlockedAdd(4, -1);
            emitterDynamicParams[id.x].seed = seed;
            emitterDynamicParams[id.x].count = frac(count);
        }
    }
}

technique Emit
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
