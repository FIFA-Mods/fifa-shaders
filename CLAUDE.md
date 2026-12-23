# FIFA shader reconstruction

We turn the compiled DX9 effects of FIFA games (`.fxo`) back into readable HLSL (`.fx`).
This file is for people and for Claude Code (which loads it automatically).

**Definition of done:** the `.fx` compiles to a file that is **byte-identical** to the original `.fxo`.
The only proof is this output, nothing else counts:

```
> python tools/fxtool.py compare ball
IDENTICAL FILE: ball.fx == ball.fxo (18952 bytes)
```

This is realistic for every file. All 862 shaders in the 177 FIFA 14 PC files were built by the same compiler
(9.29.952.3111, DirectX SDK June 2010) with the same flags (`fxc /T fx_2_0 /Op /Gec`), and we have that compiler.

## Setup

- Windows, Python 3.8 or newer (no packages needed).
- `D3DCompiler_43.dll`: part of "DirectX End-User Runtimes (June 2010)" from Microsoft. Many PCs with games have it already.
  Do not replace it with another D3DCompiler version, those generate different code.
- Optional: the DirectX SDK June 2010. Its `fxc.exe` gives the same result as our tool:
  `fxc /nologo /T fx_2_0 /Op /Gec /Fo out.fxo in.fx`

Check the setup with `python tools/fxtool.py status`. It must list the finished shaders as byte-identical.

## Repository

| Path | Content |
|---|---|
| `original_files/<game>/...` | original `.fxo` files, **never change them** |
| `<game>/...` | our `.fx` files, same relative path and name as the original |
| `tools/fxtool.py` | inspect, compile, compare |
| `scratch/` | your experiments, ignored by git |

## Tool

Run from the repository root. `NAME` is for example `ball` or `shaderboot/texture`.

| Command | Use |
|---|---|
| `status` | progress, and the remaining effects sorted by size |
| `similar NAME` | closest other effects, and which of them already have source |
| `skeleton NAME` | creates the `.fx`: all parameters, samplers, states and techniques, with stub functions |
| `asm NAME [filter]` | constant register map and instructions of every unique shader; filter for example `PixelShader` |
| `dump NAME -noasm` | parameters, annotations, sampler states, pass states |
| `compare NAME [-q]` | compile and compare; `-q` hides the instruction diff |

## Workflow

1. **Claim** the effect (see "Working together"), then run `similar NAME`. Effects come in families. Start from the closest
   solved one and read its source first: most of the code is usually already there.
2. **`skeleton NAME`**. Compare it once: it must say `declarations: BYTE-IDENTICAL`. Do not retype or reorder this part.
3. **`asm NAME`**. One HLSL function per unique shader. The skeleton comments say which techniques use which function.
4. **Vertex shader first.** It is short and defines the interpolators (`dcl_texcoordN oM`) that the pixel shader reads.
5. **Pixel shader.** Translate the assembly block by block into normal HLSL, using the real parameter names from the register map.
   Understand what a block does and write that (`normalize`, `lerp`, `reflect`), not one line per instruction.
6. **`compare NAME`** and fix in this order: wrong or missing logic, then instruction count, then order, then operands.
7. **Clean up** (see "Style") and compare again. Every edit except comments and renames can break the match.

## Reading the differences

The compiler keeps a lot of the source structure. Use it as evidence instead of guessing.

**Literals (`def` lines).** Literals are packed into registers roughly in the order the source first uses them. If the code is
the same but the `def` lines differ, a statement is in the wrong place: find the literal that is too early or too late and move the
statement that uses it. If every `def` number is just shifted, ignore it until the rest matches.

| You see | Usual fix |
|---|---|
| `mul r0, a, b` instead of `mul r0, b, a` (also `add`, `min`, `max`, `dp3`) | swap the operands in the source |
| same instructions, other registers or other order | change the statement order |
| `mad` where the original has `mul` + `add`, or the reverse | split or join the expression; store the product in a variable; `float4(1.0f, 1.0f, 1.0f, 1.0f) - x` instead of `1.0f - x` |
| original has an extra `mov r, c#` | the value was part of a vector, for example `float2 a = b * float2(p.w, q.w)` |
| original computes the same thing twice | the source wrote it differently: `normalize(v.zxy)` is not merged with `length(v)`, `normalize(v).zxy` is |
| a literal sits in a later register although a slot is free | it was used as part of a `float2` / `float3` |
| `(0, 1)` pair in the wrong place | comes from `sign`, `lit`, comparisons; or use `cond ? a : b` instead of `if`, or the reverse |
| a variable that is always 1 or 0 | remove it completely, it can still move literals around |
| a literal inside a product is allocated too early or too late | use parentheses: `a * (b * 0.05f)` and `a * b * 0.05f` give the same instructions but another literal order |
| `(x * p) * 10` instead of `x * (10 * p)` | the compiler regroups scalar products; write the whole product as one vector: `float2 k = float2(10.0f * p.w, q.x); v = k * (spec * diff);` |
| an output component (`oC0.w`) is written much earlier than in ours | assign that component first: `result.w = ...; result.xyz = ...;` |
| the original computes two products again that ours shares (or the reverse) | swap the order of the two statements that use them, for example the two colours of a `lerp` |
| `mul` + `add` on a vector where ours has one `mad` | compute the components in separate statements, then add the vector |
| `mad r, c#, r#.x, ...` instead of `mad r, r#.x, c#, ...` in a colour matrix | write the sum: `A.xyz * m.x + B.xyz * m.y + C.xyz * m.z` instead of `mul(m, float3x3(A, B, C))` |
| `mul` + `lrp` where ours has two `mad` (or the reverse) | write the blend out: `t * b + (1.0f - t) * a` instead of `lerp(a, b, t)` |
| everything matches except the order of two `def` vectors | `x * (1.0f / 23.0f)` instead of `x / 23.0f`, or a `static const` for the literal that comes first |
| `if_lt` ... `else` ... `endif` stays in the code | a normal `if` / `else if` chain that fills one result variable; early `return`s give other code |
| `def` with `(0, 1)` comes first although an earlier instruction uses another literal | compute the value into a variable before that statement (`float3 pos = ...;`) and assign the output (`OUT.position = ...`) after it |
| literals that the compiler merged itself (`1.99999988`, `0.0795774758`) sit in the first instead of the last `def`, or the reverse | assign the components in another order, or swap the calls of the function that contains them |
| a function is called several times and only one of the calls has a swapped operand | put one factor into a variable: `float size = 2.0f - u; ... 1.5f * size * h` |
| `same instructions, different constant table` | a parameter has its own type entry: declare it `const` (seen on `LUMINANCE_VECTOR` and `gRenderXform`), or a sampler was bound by hand: `sampler2D sampler0 : MATERIAL : register(s0) < ... >` |
| `undeclared identifier` for a parameter that must stand behind the technique | write a prototype of the entry point before the technique and the functions behind the parameter, see `covmap_lmgfinal.fx` |
| a `clip` calculation is merged with the first texture coordinate, or the reverse | move the `clip` behind the texture samples, or before them |
| products of `f` and `1 - f` are expanded or repeated | keep the weights in one vector and use swizzles, see `filter_solid` in `lightmapgen_dir.fx` |
| a `1` stands alone in its own `def` although another one has room | it was part of a vector: `float3(1.0f, 1.0f, 1.0f) - x`; the same for `0`: `float2(0.0f, 0.0f)` as uv |
| `-0` in a `def` | a vector was subtracted: `x - float4(0.75f, 0.5f, 0.25f, 0.0f)` |
| `mul r, a, a` + `add` where ours has `dp2add` | store the square first: `float2 s = p * p; sqrt(s.x + s.y)` |
| `mul r, r, 0.5` followed by `mad` with `(1, -1)` and `0.5` | write the components separately: `float2(p.x * 0.5f + 0.5f, 0.5f - p.y * 0.5f)` |
| all instructions match, only `def` registers are numbered or packed differently | try the equivalent spellings of every optional factor: `if (b) x = m;`, `if (b) x *= m;`, `x *= b ? m : 1.0f;`, `x = b ? x * m : x;`, and other places for the statement that writes the uv |
| all instructions match, only two whole `def` vectors are swapped | store literal factors in `float` variables (`float k = 11.0f; frac(s * k)`) and move the statement that writes an output, both together, see `random4` and `OUT.uv` in `lynxZFeather.fx` |
| `def` constants of folded products differ in the last digit | the source literals had more digits: find decimals that fit all products together, see `random4` in `lynx.fx` |
| `if b0` ... `endif` or `if_lt` in the original, ours has no branch | `[branch] if (...)` |
| the original has no branch, ours has `if b0` | compute the value before the `if` and only apply it inside |
| the vertical part of a vector is negated through a second `mov r.zw, -r.xy` | `float3(c.x, -c.x, -c.x) * right + float3(c.y, -c.y, c.y) * up` with `right` and `up` as variables |
| `mov r, -12000` and later `-r` instead of `12000` | `static const` vector plus a second vector: `box + float3(0.0f, h, 0.0f)` |
| `_pp` on a `dcl` or an instruction | the pixel shader input or the variable is `half`, not `float` |
| `declarations: DIFFER only in textual order` | a parameter must stand before or after a technique, as in the skeleton |

Test several ideas at once instead of one after another. Save as `scratch/try.py` and run `python scratch/try.py`:

```python
import sys; sys.path.insert(0, 'tools')
import fxtool

A = 'float3 H = normalize(L + V);'
fxtool.try_variants('ball', {
    'swap':  [(A, 'float3 H = normalize(V + L);')],
    'split': [(A, 'float3 H = L + V;\n    H = normalize(H);')],
}, 'basic/P0/PixelShader')
```

It prints the number of differing lines for each variant (0 = identical) and the diff of the best one.
Test edits in pairs too: in `lynxZFeather.fx` each of the two needed edits alone made the result worse (15 differing lines instead of 4), both together gave 0.
When only the statement order is open, generate the variants with `itertools.permutations` and stop after a time limit.
In an effect with many techniques, let every variant also replace the technique list by the one technique you test: much faster.
For long shaders, compare twice: once as is, and once with the literal registers replaced by their values. The second number shows if the code itself is right.

## Common patterns

| Assembly | HLSL |
|---|---|
| `dp4` with c0..c3 | `mul(v, World)` |
| `mul` / `mad` / `mad` with three vectors | `mul(n, float3x3(T, B, N))`, or a colour matrix |
| `dp3 x, x` + `rsq` + `mul`, or `nrm` | `normalize` |
| `dp2add r, a, b, 0` | `dot` of two `float2` |
| `mul r, a, a` / `mad` with `1 - k * (1 - d * d)` and a `sqrt` | `refract` |
| `max` + `min` with two literals | `clamp` |
| `texldb` | `tex2Dbias` / `texCUBEbias` |
| `cmp` between `2 * a * b` and `1 - 2 * (1 - a) * (1 - b)` | overlay blend |
| `rsq` + `rcp` | `sqrt` or `length` (`dp2add x, x, 0` first: `length` of a `float2`) |
| `add_sat`, `mov_sat` | `saturate` |
| `mul_sat` / `mad r, t, -2, 3` / `mul t, t` / `mul` | `smoothstep`; the first factor is `1 / (b - a)` |
| `frc r, -x` + `add` | `ceil(x)` |
| `frc r, x` + `add x, -r` | `floor(x)`; with two extra `cmp` it is a cast to `int` (the vertex shader uses `slt`) |
| `cmp r, -x, 0, 1` | `x > 0`; together with `cmp r, x, -0, -1` it is `sign(x)` |
| `x * (x > 0)`, then a `pow` switched by a second `cmp` | `lit(NdotL, NdotH, power)` |
| `dp3` / `add r, r, r` / `mad` | `reflect` |
| `0.0208350997, -0.0851330012, ...` | `atan` |
| `0.159154937, 0.5` / `frc` / `6.28318548, -3.14159274` / `sincos` | `sin` or `cos`; `sincos r.x` is the cosine, `r.y` the sine |
| `sge` / `rcp` / `frc` with a large literal `n` and `-2 * n` | `(int)x % n` |
| `dsx`, `dsy` | `ddx`, `ddy` |
| `frc` of `x_abs` / `sge x, -x` / `lrp r, -r` | `fmod(x, n)` |
| `mul r, a.yzx, b.zxy` + `mad` with `-r` | `cross` |
| vertex shader: two `slt` of `x` and `-x`, then `add` | `sign(x)` |
| `sincos` with a polynomial `-2.52e-007, 2.47e-005, -0.00138, 0.0416, -0.5` | `sin` or `cos` of a vector (`+ 0.25` first: `sin`) |
| `-0.0187292993, 0.0742610022, -0.212114394, 1.57072878` with a square root | `acos` |
| `frac(x) + frac(x * k1) + ...`, then `frac` | pseudo random number from a seed |
| `frc r, -x` + `add` on `depth - texture` | `ceil(depth - d)`: shadow test, 1 = in shadow |
| vertex shader 2.0: `mul r, x, x`, then `slt -r, r` | `x != 0` |
| `(1, 1, 1, x)` from one channel | `float4(1.0f, 1.0f, 1.0f, tex.x)`: font or mask texture |
| `1.1641444, 1.5957862, -0.39, -0.81, 2.0178` | video colours (YUV) to RGB |
| array index: `mova a0, v#` directly / with `frc` / with `slt` + `frc` | the input is `int` or `uint` / `floor(x)` / `(int)x` |
| `frc` + `mul` + `frc` without `sge` | `%` on a `uint` |
| `0.299, 0.587, 0.114` | luminance |
| `texkill` | `clip` |
| `x * x` after a texture, `sqrt` at the end | textures and output use gamma 2.0 |
| texture `rgb / a` | encoded environment or light map |
| `float4(p.xy, 0, 1)` as a single `mad` | normal with `/Gec`, write it simply |

Read constant components carefully: `c10.z` is the third value of that `def` line.

## Code to reuse

| Need | Take it from |
|---|---|
| skinning, fade and silhouette techniques, 8-tap shadow filter | `body.fx` |
| key light + environment light, gloss map, custom colours | `shoe.fx` |
| the same without normal map or shadow | `shoe_lod.fx` |
| cloth weave, decals, numbers, name arc | `jersey.fx` |
| expression wrinkles | `face.fx` |
| hair strand highlights (Kajiya-Kay), overlay colour, rim light | `hair.fx` |
| skinning with an extra world matrix | `benchplayer_skinned.fx` |
| static object with `World` matrix, normal map, overlay colour | `trophy_plastic.fx` |
| anisotropic highlight, metal reflection, refraction | `trophy_ribbon.fx`, `trophy_metal.fx`, `trophy_glass.fx` |
| stadium objects with a baked light map | `env_Diff.fx` |
| the same with point lights, coefficient map, cube map, bump map | `env_DiffCoeffCubicEnvBump.fx` |
| animated texture frames, scrolling | `env_tanimFrame.fx`, `env_tanimScroll.fx` |
| confetti and streamers: three mask colours, waving vertices | `env_tanimConfetti.fx`, `env_tanimStreamer.fx` |
| instanced meshes, billboards from a `uint` corner index | `crowd3d_body.fx`, `crowd_billboard_dynamic.fx` |
| LED pattern, big screen | `adboarddigitalambient.fx`, `jumbotron.fx` |
| ad board rows, mip level by hand | `env_PowerRing.fx`, `env_PowerRingGlow.fx` |
| lightmap encoding, screen space shadow | `hdr_pitch.fx` |
| waving cloth and its pole | `flag.fx`, `pole.fx` |
| grass blades, one light on top of the coverage map | `3dfingrass.fx`, `goalbase.fx` |
| depth pass with and without skinning, alpha test, shadow map for hair | `zpass.fx`, `shadowmap.fx` |
| projected character shadow | `character_shadow.fx` |
| key light + environment light on a static object with coefficient map | `wipe_diffcoeffenvbump.fx` |
| full screen pass | `pitchlines.fx`, `bloom.fx` |
| many techniques that switch the same effects on and off: `uniform bool` arguments | `combiners.fx` |
| particles: age, colour and size ramps, random numbers, wrapping around the camera, stretched quads, animated textures | `lynx.fx` (everything as runtime switch), `skyfireworks_pclGroup_burst.fx` (short version) |
| ribbons, streamers, light beams, lens flares | `lynxRibbon.fx`, `lynxStreamers.fx`, `lynxVbeam.fx`, `lynxGlare.fx` |
| shadow filter with 4 x 4 samples and bilinear edges, also for transparent objects; sun and spot light | `lightmapgen_dir.fx`, `lightmapgen_spot.fx` |
| light of rectangular lamps, many point lights in a loop | `lightmapgen_area.fx`, `lightmapgen_point.fx` |
| light map colour grading, RGBM encoding, masked blur, filling empty texels | `lightmapgen_final.fx`, `lightmapgen_post.fx` |
| user interface, fonts, stereo depth, video | `shaderboot/adaptFixedShader.fx`, `shaderboot/adaptEATextFontShader.fx`, `shaderboot/adaptYuvShader.fx` |
| blur and downsample filters | `resample.fx`, `dof.fx` |
| position from depth, movement since the last frame | `depthcolourcube.fx`, `motionblur.fx` |

## Rules

1. **One self-contained `.fx` per effect.** No `#include`, no `#if` switches for variants, even if code is repeated.
   Shared code can be moved to include files later, when everything is done.
2. **Real HLSL only.** No `asm { }` blocks and no embedded bytecode.
3. **Never change names that exist in the `.fxo`**: parameters, textures, samplers, techniques, passes, semantics, annotations.
   Keep unused parameters too.
4. **Only claim what was checked.** Write "byte-identical" in the header only after `compare` printed `IDENTICAL FILE`.
5. **Comments state facts visible in the code.** If a meaning is a guess, say so or leave it out.
6. **Do not change the compiler, the flags or the comparison** to get a match.

## Style

- 4 spaces, `float` literals with `f`, states and types as in the finished files.
- Header, second line exactly like this once it matches:
  ```
  // ball.fx
  // build: fxc /T fx_2_0 /Op /Gec (9.29.952.3111) - output is byte-identical to the FIFA 14 .fxo
  ```
- Entry points: `vs_main` / `ps_main`, or a descriptive name if there are several (`vs_skinned`, `ps_fade`).
- Function and variable names are ours to choose. Prefer names already used in the finished files.
- Short comments for things that are not obvious: texture channel use, meaning of parameter components, units.
- Derived constants as expressions if the origin is clear (`1.0f / 1280.0f`), otherwise the plain number.

## Working together

Everybody has write access and pushes directly to `main`. The tool does the review: a file matches or it does not.

1. **Claim a family:** `git pull`, write your name into a free row of the table below, commit and push that right away.
   Take whole families, not single files: solving the first one solves most of the others. Clear your name if you stop.
2. **Work on it.** Every effect is its own file, so people do not get in each other's way.
3. **Push:** run `python tools/fxtool.py status` and commit only files it lists as byte-identical, unfinished ones stay local.
   Then `git pull --rebase --autostash` and `git push`. Never force-push.

| Family | Effects | Who |
|---|---|---|
| characters | `eye*` `hair*` `benchplayer*` `slc_character*` | done |
| trophies | `trophy*` `wipe_trophy*` | done |
| stadium | `env_*` | done |
| ad boards, screens | `adboard*` `jumbotron` | done |
| crowd | `crowd*` | done |
| particles | `lynx*` `raindrops` | done |
| confetti, fireworks | `confetti*` `skyfireworks*` | done |
| light map generation | `lightmapgen_*` `covmap*` | done |
| post processing | `autoexp` `bloom` `lumbloom` `*colourcube` `combiners` `vignette` `dof` `motionblur` `final` `resample` `rectilineardistortion` `glare_occlusion` `missingblue` `uvoffset` `texcomp` | done |
| shadows, depth | `shadowmap*` `character_shadow*` `zpass*` `depth_mrt` | done |
| pitch and objects | `hdr_pitchnoline` `3dfingrass` `goal*` `*pole` `*flag` `skydome` | done |
| transitions | `wipe_*` (without trophies) | done |
| engine | `shaderboot/*` | done |

- **Only byte-identical files go to `main`.** Push often, a finished file does not have to wait for its family.
- **Stuck on the last lines?** Push the unfinished file to your own branch and ask the others: a second pair of eyes often finds it.
- **`tools/fxtool.py` is used by everybody.** Tell the others before you change it, and run `status` afterwards.
- **Share what you learn.** If you find a new pattern or trick, add it to the tables above.

## For Claude Code

- Before starting an effect, check the "Who" column. If the family belongs to somebody else, tell your user first.
- Follow the workflow in order. Start with `similar` and read the closest finished source before you write code.
- Run `compare` after every change and base decisions on its output. Report the real result, including the number of differing lines.
- Use `try_variants` with many ideas per run when only order or operands differ.
- Keep experiments in `scratch/`. Do not touch `original_files/` or finished shaders of other families.
- Do not commit or push unless your user asks for it, and never force-push.
