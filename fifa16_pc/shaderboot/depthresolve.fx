// depthresolve.fx
// build: tools/fxtool.py build (D3DCompiler_46) - output is byte-identical to the FIFA 16 .fxo

string MatrixOrder = "gl";

Texture2D<uint4> TexFMask;

cbuffer cbFMask
{
    uint NumFragments;
    uint NumSamples;
    uint BitsPerSample;
    uint IndexMask;
    uint ValidIndexMask;
    uint InvalidIndexMask;
};

Texture2DMS<float4> textureDepthMS;
Texture2DMS<float4> textureColorMS;
Texture2D textureDepth;
Texture2D textureColor;

float2 sampleOffset = { 0.0f, 0.0f };
uint numSamplesMSAA;
uint gammaCorrection;
float auto_exposure = 1.0f;

struct VS_INPUT
{
    float4 position : POSITION0;
};

struct PS_INPUT
{
    float4 position : SV_POSITION;
};

struct PS_OUTPUT
{
    float depth : SV_Depth;             // first member: this decides the order of the code
    float4 color : SV_Target;
    float depthColor : SV_Target1;
};

struct PS_OUTPUT_COLOR
{
    float depth : SV_Depth;
    float4 color : SV_Target;
};

struct PS_OUTPUT_DEPTH
{
    float depth : SV_Depth;
    float depthColor : SV_Target;
};

float4 vs_main(VS_INPUT IN) : SV_POSITION
{
    return float4(IN.position.xy, 0.0f, 1.0f);
}

float4 vs_far(VS_INPUT IN) : SV_POSITION
{
    return float4(IN.position.xy, 1.0f, 1.0f);
}

float4 to_gamma(float4 color) { return gammaCorrection ? sqrt(color) : color; }

// ---- textures with one sample per pixel
PS_OUTPUT ps_depth_color(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy - sampleOffset, 0);
    PS_OUTPUT OUT;
    OUT.depth = textureDepth.Load(pixel).x;
    OUT.depthColor = OUT.depth;
    OUT.color = textureColor.Load(pixel);
    OUT.color = to_gamma(OUT.color);
    return OUT;
}

PS_OUTPUT_COLOR ps_color(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy - sampleOffset, 0);
    PS_OUTPUT_COLOR OUT;
    OUT.depth = textureDepth.Load(pixel).x;
    OUT.color = textureColor.Load(pixel);
    OUT.color = to_gamma(OUT.color);
    return OUT;
}

float4 ps_blit(PS_INPUT IN) : SV_Target
{
    int3 pixel = int3(IN.position.xy, 0);
    return to_gamma(textureColor.Load(pixel));
}

float4 ps_blit_degamma(PS_INPUT IN) : SV_Target
{
    int3 pixel = int3(IN.position.xy + sampleOffset, 0);
    float4 color = textureColor.Load(pixel);
    return color * color;
}

// ---- several samples per pixel: depth = largest, depthColor = smallest depth, color = average
PS_OUTPUT_DEPTH ps_depth_ms(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy, 0);
    PS_OUTPUT_DEPTH OUT;
    float maxDepth = 0.0f;
    float minDepth = 1.0f;
    for (uint i = 0; i < numSamplesMSAA; i++)
    {
        float depth = textureDepthMS.Load(pixel.xy, i).x;
        maxDepth = max(maxDepth, depth);
        minDepth = min(minDepth, depth);
    }
    OUT.depth = maxDepth;
    OUT.depthColor = minDepth;
    return OUT;
}

PS_OUTPUT ps_depth_color_ms(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy - sampleOffset, 0);
    PS_OUTPUT OUT;
    float4 color = 0.0f;
    float maxDepth = 0.0f;
    float minDepth = 1.0f;
    for (uint i = 0; i < numSamplesMSAA; i++)
    {
        float depth = textureDepthMS.Load(pixel.xy, i).x;
        maxDepth = max(maxDepth, depth);
        minDepth = min(minDepth, depth);
        color += textureColorMS.Load(pixel.xy, i);
    }
    OUT.depth = maxDepth;
    OUT.depthColor = minDepth;
    OUT.color = to_gamma(color / numSamplesMSAA);
    return OUT;
}

PS_OUTPUT_COLOR ps_color_ms(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy - sampleOffset, 0);
    PS_OUTPUT_COLOR OUT;
    float4 color = 0.0f;
    float maxDepth = 0.0f;
    for (uint i = 0; i < numSamplesMSAA; i++)
    {
        float depth = textureDepthMS.Load(pixel.xy, i).x;
        maxDepth = max(maxDepth, depth);
        color += textureColorMS.Load(pixel.xy, i);
    }
    OUT.depth = maxDepth;
    OUT.color = to_gamma(color / numSamplesMSAA);
    return OUT;
}

// ---- the same with exposure; the samples are limited to 1 if every channel is below 1 in at least one of them
bool below_one(float3 color) { return color.x < 1.0f && color.y < 1.0f && color.z < 1.0f; }

PS_OUTPUT ps_exposure_ms(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy - sampleOffset, 0);
    PS_OUTPUT OUT;
    float4 limited = 0.0f;
    float4 color = 0.0f;
    float4 sum = 0.0f;
    float4 limitedSum = 0.0f;
    float3 darkest = 1.0f;
    float maxDepth = 0.0f;
    float minDepth = 1.0f;
    for (uint i = 0; i < numSamplesMSAA; i++)
    {
        float depth = textureDepthMS.Load(pixel.xy, i).x;
        maxDepth = max(maxDepth, depth);
        minDepth = min(minDepth, depth);
        float4 s = auto_exposure * textureColorMS.Load(pixel.xy, i);
        darkest = min(darkest, s.xyz);
        sum += s;
        limitedSum += saturate(s);
        limited = limitedSum;
        color = sum;
    }
    OUT.depth = maxDepth;
    OUT.depthColor = minDepth;
    limited /= numSamplesMSAA;
    color /= numSamplesMSAA;
    OUT.color = to_gamma(below_one(darkest) ? limited : color);
    return OUT;
}

// EQAA: TexFMask tells for every sample which stored colour belongs to it, BitsPerSample bits each
PS_OUTPUT ps_exposure_eqaa(PS_INPUT IN)
{
    int3 pixel = int3(IN.position.xy, 0);
    PS_OUTPUT OUT;
    uint2 mask = TexFMask.Load(pixel).xy;
    float4 sum = 0.0f;
    float4 limitedSum = 0.0f;
    float maxDepth = 0.0f;
    float3 darkest = 1.0f;
    float minDepth = 1.0f;
    uint bits = mask.x;
    uint count = 0;
    for (uint i = 0; i < NumSamples; )
    {
        uint index = bits & IndexMask;
        bits >>= BitsPerSample;
        i++;
        if (i * BitsPerSample == 32)
            bits = mask.y;
        [branch] if (index < NumFragments)
        {
            float depth = textureDepthMS.Load(pixel.xy, index).x;
            maxDepth = max(maxDepth, depth);
            minDepth = min(minDepth, depth);
            float4 s = auto_exposure * textureColorMS.Load(pixel.xy, index);
            darkest = min(darkest, s.xyz);
            sum += s;
            limitedSum += saturate(s);
            count++;
        }
    }
    OUT.depth = maxDepth;
    OUT.depthColor = minDepth;
    float total = count > 0 ? (float)count : 1.0f;
    limitedSum /= total;
    sum /= total;
    OUT.color = below_one(darkest) ? limitedSum : sum;
    return OUT;
}

technique resolveDepthColor
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_depth_color();
    }
}

technique resolveColor
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_color();
    }
}

technique resolveDepthMS
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_depth_ms();
    }
}

technique resolveDepthColorMS
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_depth_color_ms();
    }
}

technique resolveDepthColorExposureMS
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_exposure_ms();
    }
}

technique resolveDepthColorExposureEQAA
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_exposure_eqaa();
    }
}

technique resolveColorMS
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_color_ms();
    }
}

technique blitDegamma2
{
    pass P0
    {
        ZEnable = true;
        ZWriteEnable = true;
        ZFunc = Always;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_far();
        PixelShader = compile ps_4_1 ps_blit_degamma();
    }
}

technique blit
{
    pass P0
    {
        ZEnable = false;
        ZWriteEnable = true;
        CullMode = None;
        VertexShader = compile vs_4_1 vs_main();
        PixelShader = compile ps_4_1 ps_blit();
    }
}
