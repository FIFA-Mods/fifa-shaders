// fifaparticles_update_cs.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

cbuffer CommonParams
{
    uint MaxRenderParticles;
    float FrameTime;
    float FrameDelta;
    float4 EyePt;
    float4x4 View;
    float4 Frustum[6];
};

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

// one quad (the original only tells the size: 56 bytes)
struct RENDER_PARTICLE
{
    float4 color;
    float3 position;
    float3 up;
    float2 size;
    uint emitter;
    uint frame;
};
RWStructuredBuffer<RENDER_PARTICLE> renderParticles;
RWByteAddressBuffer activeCountOut;
RWByteAddressBuffer renderCountOut;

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

StructuredBuffer<PARTICLE> particlesIn;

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
ByteAddressBuffer activeCountIn;

// EMITTER.flags
#define FLAG_ALONG_VELOCITY   2
#define FLAG_GROUND           8
#define FLAG_DIE_ON_GROUND    16

// Returns the remaining lifetime. The caller stores it in velocity.w.
float update(inout PARTICLE particle, EMITTER emitter)
{
    // new particles stay where they are for one frame
    if (particle.isNew & 1)
        return particle.velocity.w;

    float4 v = particle.velocity;
    v.xyz += emitter.acceleration * FrameDelta;
    v.xyz -= v.xyz * emitter.drag * FrameDelta;
    float3 pos = particle.position + v.xyz * FrameDelta;
    particle.rotation += particle.rotationSpeed * FrameDelta;
    v.w -= FrameDelta;

    if (emitter.flags & FLAG_GROUND)
    {
        if (v.y < 0.0f && pos.y <= 0.0f)
        {
            if (emitter.flags & FLAG_DIE_ON_GROUND)
                v.w = 0.0f;
            else
            {
                v.xyz = float3(v.x, abs(v.y), v.z) * 0.2f;
                pos.y = 0.0f;
            }
        }
    }

    // emitters that follow this particle
    for (int i = 0; i < 4; i++)
    {
        uint child = emitter.children[i];
        if (child)
        {
            child += particle.emitter;
            emitterDynamicParams[child].position = pos;
            emitterDynamicParams[child].time = float2(FrameTime, FrameTime + FrameDelta);
            emitterDynamicParams[child].velocity = v.xyz;
        }
    }

    particle.position = pos;
    // Separate writes preserve the original register layout across the early return.
    particle.velocity.x = v.x;
    particle.velocity.y = v.y;
    particle.velocity.z = v.z;
    return v.w;
}

// adds a quad to the list if it is visible
void draw(float3 position, float3 up, float2 size, float4 color, float stretch, PARTICLE particle)
{
    // completely on the outer side of a plane
    float radius = length(size * 0.5f);
    for (uint i = 0; i < 6; i++)
    {
        if (dot(float4(position, 1.0f), Frustum[i]) + radius < 0.0f)
            return;
    }

    uint index;
    renderCountOut.InterlockedAdd(4, 1, index);
    if (index < MaxRenderParticles)
    {
        // particles along the velocity do not turn
        bool canTurn = stretch == 0.0f;
        float3 view = normalize(position - EyePt.xyz);
        float3 right = cross(view, up);
        float c = cos(particle.rotation);
        float s = sin(-particle.rotation);
        float3 turned = s * right + c * up;
        RENDER_PARTICLE quad;
        quad.color = color;
        quad.position = position;
        quad.up = canTurn ? turned : up;
        quad.size = size;
        quad.emitter = particle.emitter;
        quad.frame = particle.frame;
        renderParticles[index] = quad;
    }
    else
        renderCountOut.InterlockedAdd(4, -1);
}

// the same for one of several instances
void draw_instance(float3 position, float3 up, float2 size, float4 color, float stretch, PARTICLE particle)
{
    // particles along the velocity do not turn
    bool canTurn = stretch == 0.0f;
    float c = cos(particle.rotation);
    float s = sin(-particle.rotation);
    float3 turnedUp = c * up;

    // completely on the outer side of a plane
    float radius = length(size * 0.5f);
    for (uint i = 0; i < 6; i++)
    {
        if (dot(float4(position, 1.0f), Frustum[i]) + radius < 0.0f)
            return;
    }

    uint index;
    renderCountOut.InterlockedAdd(4, 1, index);
    if (index < MaxRenderParticles)
    {
        float3 view = normalize(position - EyePt.xyz);
        float3 right = cross(view, up);
        float3 turned = s * right + turnedUp;
        RENDER_PARTICLE quad;
        quad.color = color;
        quad.position = position;
        quad.up = canTurn ? turned : up;
        quad.size = size;
        quad.emitter = particle.emitter;
        quad.frame = particle.frame;
        renderParticles[index] = quad;
    }
    else
        renderCountOut.InterlockedAdd(4, -1);
}

[numthreads(1024, 1, 1)]
void cs_main(uint3 id : SV_DispatchThreadID)
{
    if (id.x < activeCountIn.Load(4))
    {
        PARTICLE particle = particlesIn[id.x];
        EMITTER emitter = emitterStaticParams[particle.emitter];

        float life = update(particle, emitter);
        particle.velocity.w = life;

        if (life > 0.0f && life <= emitter.life)
        {
            particle.isNew &= ~1;
            uint index;
            activeCountOut.InterlockedAdd(4, 1, index);
            particlesOut[index] = particle;

            float age = 1.0f - saturate(life / emitter.life);
            float4 color = lerp(emitter.startColor, emitter.endColor, age);
            float2 size = lerp(emitter.startSize, emitter.endSize, age);
            float3 up;
            if (emitter.flags & FLAG_ALONG_VELOCITY)
                up = normalize(particle.velocity.xyz);
            else
                up = normalize(View[1].xyz);
            color.xyz *= color.xyz;

            // longer and more transparent the faster it is
            if (emitter.flags & FLAG_ALONG_VELOCITY)
            {
                float stretch = length(particle.velocity.xyz) * emitter.stretch + 1.0f;
                size.y *= stretch;
                color.w *= 1.0f - (1.0f - 1.0f / stretch);
            }

            [branch] if (emitter.numInstances > 1)
            {
                for (uint i = 0; i < emitter.numInstances; i++)
                {
                    INSTANCE instance = emitterInstanceParams[emitter.firstInstance + i];
                    draw_instance(mul(float4(particle.position, 1.0f), instance.world).xyz, up, size, color, emitter.stretch, particle);
                }
            }
            else
                draw(particle.position, up, size, color, emitter.stretch, particle);
        }
    }
}

technique Update
{
    pass p0
    {
        ComputeShader = compile cs_5_0 cs_main();
    }
}
