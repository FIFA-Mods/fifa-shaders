// fifaparticles.fx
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

float lgtMap_useDynamicEncoding : global = 1.0f;

Texture2DArray coverageMap;

cbuffer GenericLightingCB_SHARED : register(b3)
{
    float4x4 shadowMapLightViewProj;
    float4 sun_direction;
    float4 sun_color;
    float4 back_light_color;
    float benchplayerShadowAO;
    int hasRadiosity;
    int debug;
};

Texture2D stadiumShadowMap;

// ambient light as spherical harmonics, 9 coefficients per colour
struct SH_DATA
{
    float r[9];
    float g[9];
    float b[9];
    float unused;
};
StructuredBuffer<SH_DATA> in_sh_data;
Texture1DArray skin_indirect_brdf;
TextureCube INDIRECT_DIFFUSE_TEXTURE;

SamplerState INDIRECT_DIFFUSE_SAMPLER = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

TextureCube INDIRECT_SPECULAR_TEXTURE;

SamplerState INDIRECT_SPECULAR_SAMPLER = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

cbuffer ParticlesVSCBuffer
{
    float4x4 View;
    float4x4 ViewProjection;
    float4 EyePt;
    float4 covmap_handles;
};

cbuffer ParticlesPSCBuffer
{
    float4 CameraInfo;
    float Exposure;
};

Texture2DArray textures;
Texture2D depthTexture;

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
StructuredBuffer<RENDER_PARTICLE> particles;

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
StructuredBuffer<EMITTER> emitterParams;

int DebugMode = 0;

// EMITTER.flags
#define FLAG_LIT              4
#define FLAG_ADDITIVE         32
#define FLAG_ALPHA_FROM_COLOR 64
#define FLAG_FEATHER          512

// ambient light from the direction n
float3 sh_ambient(float3 n)
{
    static const float band[9] = { 1.0f, 2.0f / 3.0f, 2.0f / 3.0f, 2.0f / 3.0f, 0.25f, 0.25f, 0.25f, 0.25f, 0.25f };
    float basis[9];
    basis[0] = 0.2820948f;
    basis[1] = -0.48860252f * n.y;
    basis[2] = 0.48860252f * n.z;
    basis[3] = -0.48860252f * n.x;
    basis[4] = 1.0925485f * n.x * n.y;
    basis[5] = -1.0925485f * n.y * n.z;
    basis[6] = 0.9461747f * n.z * n.z - 0.31539157f;
    basis[7] = -1.0925485f * n.x * n.z;
    basis[8] = 0.54627424f * (n.x * n.x - n.y * n.y);
    float3 light = 0.0f;
    for (int i = 0; i < 9; i++)
    {
        float3 c = float3(in_sh_data[0].r[i], in_sh_data[0].g[i], in_sh_data[0].b[i]);
        light.x += c.x * basis[i] * band[i];
        light.y += c.y * basis[i] * band[i];
        light.z += c.z * basis[i] * band[i];
    }
    return light;
}

// distance from the camera (negative) of a value in the depth buffer
float view_depth(float depth)
{
    return CameraInfo.z - CameraInfo.x / (-depth - CameraInfo.y);
}

struct VS_INPUT
{
    float2 corner : POSITION0;           // -1..1
    uint instanceId : SV_InstanceID;
};

struct VS_OUTPUT
{
    float4 position : SV_Position;
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
    uint3 data : TEXCOORD1;             // x = texture, y = flags, z = emitter
};

VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    RENDER_PARTICLE particle = particles[IN.instanceId];
    EMITTER emitter = emitterParams[particle.emitter];
    float4 color = DebugMode == 1 ? 1.0f : particle.color;

    // quad along the up vector, turned to the camera
    float2 size = particle.size * IN.corner;
    float3 view = normalize(particle.position - EyePt.xyz);
    float3 right = cross(view, particle.up);
    size *= 0.5f;
    float3 pos = particle.position + right * size.x + particle.up * size.y;

    // light from the sun (with the shadow of the stadium on the ground) and from the sky
    [branch] if ((emitter.flags & FLAG_LIT) && DebugMode != 2)
    {
        float2 ground = -pos.y / sun_direction.y * sun_direction.zx + pos.zx;
        float shadow = coverageMap.SampleLevel(Sampler_LinearClamp, float3(ground / 14000.0f + 0.5f, 1.0f), 0.0f).w;
        shadow *= shadow;
        shadow *= shadow;
        float NdotL = saturate(normalize(-sun_direction.xyz).y);
        float3 sun = sun_direction.w * sun_color.xyz * sun_color.w * NdotL;
        color.xyz *= sun * shadow + sh_ambient(float3(0.0f, 1.0f, 0.0f));
    }

    OUT.position = mul(float4(pos, 1.0f), ViewProjection);
    float2 uv = IN.corner * 0.5f + 0.5f;
    if (emitter.numFrames > 1)
    {
        float columns = emitter.numFrames / emitter.framesPerRow;
        float rows = emitter.framesPerRow;
        uint column = particle.frame % emitter.framesPerRow;
        uint row = particle.frame / emitter.framesPerRow;
        float2 frameSize = float2(1.0f / columns, 1.0f / rows);
        float2 frame;
        frame.x = column * frameSize.x;
        frame.y = row * frameSize.y;
        uv = uv * frameSize + frame;
    }
    OUT.uv = uv * emitter.uvScale;
    OUT.color = color;
    OUT.data = uint3(emitter.textureIndex, emitter.flags, particle.emitter);
    return OUT;
}

// soft edge at the distance 0, nothing behind it
float feather(float range, float z, float edge)
{
    float result = 1.0f;
    if (range > 0.0f)
    {
        float dist = z - edge;
        clip(dist);
        float x = saturate(dist / range);
        if (x < 1.0f)
        {
            // the contrast (exponent) is 1
            float y = saturate(2.0f * (x > 0.5f ? 1.0f - x : x)) * 0.5f;
            result = x > 0.5f ? 1.0f - y : y;
        }
    }
    return result;
}

float4 ps_main(VS_OUTPUT IN) : SV_Target
{
    float z = view_depth(IN.position.z);
    float scene = view_depth(depthTexture.Load(int3(IN.position.xy, 0), int2(0, 0)).x);
    float dist = scene - z;
    clip(dist);

    bool textured = IN.data.x != -1 && DebugMode == 0;
    float4 color = textures.Sample(Sampler_LinearClamp, float3(IN.uv, IN.data.x));
    [branch] if (textured)
    {
        if (IN.data.y & FLAG_ALPHA_FROM_COLOR)
            color.w = max(color.x, max(color.y, color.z));
        color *= color;
        color *= IN.color;
    }
    else
        color = IN.color;

    [branch] if (IN.data.y & FLAG_FEATHER)
    {
        float near = view_depth(0.0f);
        float far = view_depth(1.0f);
        float3 range = emitterParams[IN.data.z].featherRange;
        color.w *= feather(range.x, z, near);
        color.w *= feather(range.y, far, z);
        color.w *= feather(range.z, scene, z);
    }
    float alpha = color.w * Exposure;
    return saturate(float4(color.xyz * alpha, (IN.data.y & FLAG_ADDITIVE) ? 0.0f : alpha));
}

technique Draw
{
    pass p0
    {
        AlphaBlendEnable = true;
        SrcBlend = One;
        DestBlend = InvSrcAlpha;
        ZEnable = false;
        ZWriteEnable = false;
        CullMode = None;
        VertexShader = compile vs_5_0 vs_main();
        PixelShader = compile ps_5_0 ps_main();
    }
}
