// debuglightprobes.fx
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

float4x4 ViewProjection;
float4 center;
float4 camera;
float mipLevel;

TextureCube specMap;
TextureCube in_sh_texture;
Texture1DArray skin_sh_data;

SamplerState specMapSampler = sampler_state
{
    MinFilter = Linear;
    MagFilter = Linear;
    MipFilter = Linear;
    AddressU = Clamp;
    AddressV = Clamp;
};

// light probe: spherical harmonics, 9 coefficients per colour (written by envcubemap_sh.fx)
struct SH_DATA
{
    float r[9];
    float g[9];
    float b[9];
    float solidAngle;
};
StructuredBuffer<SH_DATA> in_sh_data;
TextureCube envMap;

float roughness = 0.0f;

static const float PI = 3.14159265f;
static const int SAMPLES = 512;

struct VS_INPUT
{
    float3 position : POSITION0;
    float4 color : COLOR0;
};

struct VS_OUTPUT
{
    float4 color : COLOR0;                // not used by the pixel shaders
    float3 normal : NORMAL0;
    float4 position : SV_POSITION;
};

// sphere around center
VS_OUTPUT vs_main(VS_INPUT IN)
{
    VS_OUTPUT OUT;
    OUT.color = IN.color;
    OUT.normal = normalize(IN.position - center.xyz);
    OUT.position = mul(float4(IN.position, 1.0f), ViewProjection);
    return OUT;
}

// ---- cube maps and light probe without further calculation
float4 ps_specular_map(VS_OUTPUT IN) : SV_Target
{
    return float4(specMap.SampleLevel(specMapSampler, normalize(IN.normal), mipLevel).xyz, 1.0f);
}

float4 ps_sh_texture(VS_OUTPUT IN) : SV_Target
{
    return float4(in_sh_texture.SampleLevel(specMapSampler, normalize(IN.normal), 0.0f).xyz, 1.0f);
}

float sh_light(float c[9], float basis[9])
{
    static const float band[9] = { 1.0f, 2.0f / 3.0f, 2.0f / 3.0f, 2.0f / 3.0f, 0.25f, 0.25f, 0.25f, 0.25f, 0.25f };
    float light = 0.0f;
    for (int i = 0; i < 9; i++)
        light += c[i] * basis[i] * band[i];
    return light;
}

float3 sh_ambient(float3 n)
{
    float r[9], g[9], b[9];
    int i;
    for (i = 0; i < 9; i++)
    {
        r[i] = in_sh_data[0].r[i];
        g[i] = in_sh_data[0].g[i];
        b[i] = in_sh_data[0].b[i];
    }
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
    return float3(sh_light(r, basis), sh_light(g, basis), sh_light(b, basis));
}

float4 ps_sh(VS_OUTPUT IN) : SV_Target
{
    return float4(sh_ambient(normalize(IN.normal)), 1.0f);
}

// the same with light under the skin: skin_sh_data has the strength of the three bands
float3 skin_band(float scatter, float band)
{
    return skin_sh_data.SampleLevel(specMapSampler, float2(min(scatter + 0.1f, 0.9f), band), 0.0f).xyz * 0.5f;
}

float3 sh_ambient_skin(float3 n, float scatter)
{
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
    // factors: sqrt(4 * pi / (2 * band + 1))
    int i;
    float3 c = float3(in_sh_data[0].r[0], in_sh_data[0].g[0], in_sh_data[0].b[0]);
    float3 light = c * skin_band(scatter, 0.0f) * basis[0] * 3.5449077f;
    for (i = 1; i < 4; i++)
    {
        c = float3(in_sh_data[0].r[i], in_sh_data[0].g[i], in_sh_data[0].b[i]);
        float3 k = skin_band(scatter, 1.0f);
        light.x += c.x * basis[i] * k.x * 2.0466534f;
        light.y += c.y * basis[i] * k.y * 2.0466534f;
        light.z += c.z * basis[i] * k.z * 2.0466534f;
    }
    for (i = 4; i < 9; i++)
    {
        c = float3(in_sh_data[0].r[i], in_sh_data[0].g[i], in_sh_data[0].b[i]);
        float3 k = skin_band(scatter, 2.0f);
        light.x += c.x * basis[i] * k.x * 1.58533092f;
        light.y += c.y * basis[i] * k.y * 1.58533092f;
        light.z += c.z * basis[i] * k.z * 1.58533092f;
    }
    return light;
}

float4 ps_skin(VS_OUTPUT IN) : SV_Target
{
    return float4(sh_ambient_skin(normalize(IN.normal), 0.6f), 1.0f);
}

// ---- light of a cube map from many samples, for comparison
// Hammersley sequence, as in the Unreal Engine 4 (Karis, "Real Shading in Unreal Engine 4")
uint reverse_bits(uint bits)
{
    bits = (bits << 16) + (bits >> 16);
    bits = ((bits & 0x55555555) << 1) + ((bits & 0xaaaaaaaa) >> 1);
    bits = ((bits & 0x33333333) << 2) + ((bits & 0xcccccccc) >> 2);
    bits = ((bits & 0x0f0f0f0f) << 4) + ((bits & 0xf0f0f0f0) >> 4);
    bits = ((bits & 0x00ff00ff) << 8) + ((bits & 0xff00ff00) >> 8);
    return bits;
}

float2 hammersley(int i, int count)
{
    return float2(frac((float)i / count), reverse_bits(i % count) * 2.3283064365386963e-10f);
}

// from the direction z to the direction N
float3 to_world(float3 v, float3 N)
{
    float3 up = abs(N.z) < 0.999f ? float3(0.0f, 0.0f, 1.0f) : float3(1.0f, 0.0f, 0.0f);
    float3 tangentX = normalize(cross(up, N));
    float3 tangentY = cross(N, tangentX);
    return tangentX * v.x + tangentY * v.y + N * v.z;
}

// half vector for a random number, distributed like the GGX highlight
float3 importance_sample_ggx(float2 random, float a2, float3 N)
{
    float phi = 2.0f * PI * random.x;
    float cosTheta = sqrt((1.0f - random.y) / (1.0f + (a2 - 1.0f) * random.y));
    float sinTheta = sqrt(1.0f - cosTheta * cosTheta);
    return to_world(float3(sinTheta * cos(phi), sinTheta * sin(phi), cosTheta), N);
}

// direction distributed like diffuse light
float3 importance_sample_diffuse(float2 random, float3 N)
{
    float sinTheta = sqrt(random.y);
    float phi = 2.0f * PI * random.x;
    float cosTheta = sqrt(1.0f - random.y);
    return to_world(float3(sinTheta * cos(phi), sinTheta * sin(phi), cosTheta), N);
}

float4 ps_reference_diffuse(VS_OUTPUT IN) : SV_Target
{
    float3 N = normalize(IN.normal);
    float3 sum = 0.0f;
    [loop] for (int i = 0; i < SAMPLES; i++)
    {
        float3 L = importance_sample_diffuse(hammersley(i, SAMPLES), N);
        sum += envMap.SampleLevel(specMapSampler, L, 0.0f).xyz;
    }
    return float4(sum / SAMPLES, 1.0f);
}

// shadow between the facets (Smith) for one direction
float smith(float NdotX, float r)
{
    float a = r * r;
    return 2.0f / (sqrt(a * (1.0f - NdotX * NdotX) / (NdotX * NdotX) + 1.0f) + 1.0f);
}

// highlight of a light from the direction -z
float light_highlight(float3 N, float3 V, float NdotV)
{
    float r = max(roughness, 0.005f);
    float3 L = float3(0.0f, 0.0f, -1.0f);
    float3 H = normalize(V + L);
    float LdotH = saturate(dot(L, H));
    float NdotH = saturate(dot(N, H));
    float NV = abs(NdotV) + 0.00001f;
    float NL = saturate(dot(N, L));
    float f0 = 0.16f;
    float x = 1.0f - LdotH;
    float x2 = x * x;
    float fresnel = f0 + (1.0f - f0) * (x2 * x2 * x);
    float visibility = smith(NL, r) * smith(NV, r) / (4.0f * NV);
    float a = r * r;
    float d = max((NdotH * a - NdotH) * NdotH + 1.0f, 0.005f);
    return a / (d * d) * fresnel * visibility;
}

float4 ps_reference_specular(VS_OUTPUT IN) : SV_Target
{
    float3 N = normalize(IN.normal);
    float3 V = normalize(camera.xyz - center.xyz);
    float a = roughness * roughness;
    float3 sum = 0.0f;
    [loop] for (int i = 0; i < SAMPLES; i++)
    {
        float3 H = importance_sample_ggx(hammersley(i, SAMPLES), a * a, N);
        float VdotH = dot(V, H);
        float3 L = 2.0f * VdotH * H - V;
        float NdotL = saturate(dot(N, L));
        [branch] if (NdotL > 0.0f)
        {
            float NdotH = saturate(dot(N, H));
            VdotH = saturate(VdotH);
            float NV = saturate(dot(N, V));
            float3 color = envMap.SampleLevel(specMapSampler, L, 0.0f).xyz;
            float G = smith(NdotL, roughness) * smith(NV, roughness);
            sum += color * G * VdotH / (NV * NdotH);
        }
    }
    return float4(sum / SAMPLES + light_highlight(N, V, dot(N, V)), 1.0f);
}

// as in the game: blurred cube map
float4 ps_ingame_specular(VS_OUTPUT IN) : SV_Target
{
    float3 N = normalize(IN.normal);
    float3 V = normalize(camera.xyz - center.xyz);
    float NdotV = dot(V, N);
    float highlight = light_highlight(N, V, NdotV);
    float3 R = 2.0f * NdotV * N - V;
    return float4(highlight + specMap.SampleLevel(specMapSampler, R, sqrt(roughness) * 4.0f).xyz, 1.0f);
}

technique debugobjectspec
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_specular_map();
    }
}

technique debugobjectsh
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_sh();
    }
}

technique debugrefsh
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_sh_texture();
    }
}

technique debugrefspec
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_reference_specular();
    }
}

technique debugrefdiffuse
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_reference_diffuse();
    }
}

technique debugskindiffuse
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_skin();
    }
}

technique debugingamespec
{
    pass P0
    {
        AlphaBlendEnable = false;
        SrcBlend = SrcAlpha;
        DestBlend = InvSrcAlpha;
        ZEnable = true;
        ZWriteEnable = true;
        CullMode = CW;
        VertexShader = compile vs_4_0 vs_main();
        PixelShader = compile ps_4_0 ps_ingame_specular();
    }
}
