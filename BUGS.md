# Bugs in the FIFA 07 to FIFA Manager 13 shaders

Dec 23, 2026 · @Damian

The original shaders of the five games contain 30 mistakes: 24 can change the picture, 6 have no visible effect. All come from the shader and engine code itself; none has been confirmed in-game yet. The reconstructed sources in `D:\fifa_eagl_shaders` keep them on purpose.

## Overview

“Code only” means the mistake is in the file but can’t show, because FM13 never turns depth of field on.

| No. | Bug | FIFA 07 | FIFA 08 | FIFA 09 | FIFA 10 | FM13 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 50 pixel shaders never load |  |  |  |  | Yes |
| 2 | Shader search stops inside debug data |  |  | Yes | Yes | Yes |
| 3 | Sky uses another shader’s program |  |  | Yes | Yes |  |
| 4 | Nothing selects the RenderZ version |  |  | Yes | Yes | Code only |
| 5 | Irradiance uses one wrong product | Yes | Yes | Yes | Yes | Yes |
| 6 | View vector is 29% too short |  |  | Yes | Yes | Yes |
| 7 | Normals follow only the first bone |  |  |  |  | Yes |
| 8 | Tangents follow only the first bone |  |  | Yes | Yes | Yes |
| 9 | Fog amount read from a constant channel | Yes |  |  |  |  |
| 10 | Skin rim light reads the wrong register |  | Yes |  |  |  |
| 11 | Blue leaks into the alpha of menu shapes | Yes | Yes | Yes | Yes | Yes |
| 12 | TextureBlur blends by a texture |  | Yes | Yes | Yes | Yes |
| 13 | Characters get 1.4 times the depth |  |  | Yes | Yes | Code only |
| 14 | Crowd depth ignores the distance |  |  |  | Yes |  |
| 15 | Game face never writes its depth |  |  | Yes | Yes | Code only |
| 16 | Pitch changes with depth of field |  | Yes |  |  |  |
| 17 | Vertex color dropped with depth of field |  | Yes |  |  |  |
| 18 | Same blur at every distance |  | Yes |  |  |  |
| 19 | Alpha doubled in the depth versions |  |  | Yes | Yes | Code only |
| 20 | Texture gains the vertex color |  |  | Yes | Yes | Code only |
| 21 | LitTexture2x loses its specular light |  | Yes | Yes | Yes | Code only |
| 22 | Rim light from the unskinned normal |  | Yes |  |  |  |
| 23 | Fog versions differ from the normal ones | Yes |  |  |  |  |
| 24 | Pitch wear mask not clamped in default |  |  |  | Yes |  |
| 25 | Placeholder shaders that cannot work |  | Yes | Yes | Yes | Yes |
| 26 | Pitch fog version reads the model matrix | Yes |  |  |  |  |
| 27 | Texture2x\_Skin reads a constant it never sets |  | Yes |  |  |  |
| 28 | Vertex layout with overlapping fields |  | Yes | Yes | Yes | Yes |
| 29 | Address register loaded, never used | Yes | Yes | Yes | Yes | Yes |
| 30 | Unused, scrambled LightVector output |  |  | Yes | Yes | Yes |

## Engine bugs: the shader is fine, but the game doesn’t run it

The class `Shader::Shader` finds each technique’s program by searching for a marker value. Three of these four bugs come from that search.

### 1. 50 pixel shaders never load (FM13)

FM13’s pixel shaders are separated by `0xDEADBEEF`, but its `GfxCore.dll` searches for `0x0000FFFF`. Every pixel shader after the first therefore starts at the marker and cannot be created, so the technique falls back to `default`. The `medium` and `low` quality settings, the shadow pass and all depth versions lose their own shaders. FIFA 09 and 10 search for the right value.

Fix: search for `0xDEADBEEF`, or skip it. In UCP, setting `SHADERS_VANILLA_TECHNIQUES` to 0 brings these shaders back from the `.sh` files.

### 2. The shader search stops inside debug data (FIFA 09, FIFA 10, FM13)

Vertex shaders are found by searching for `0x0000FFFF`, which can also occur in a shader’s debug information.

- `ClipTextureNodepthwrite`, all three games: `medium` is not found and falls back to `default`, and `low` gets the `medium` program. This is invisible, because all three are the same code.
- `FIFABannerRustle`, FIFA 10: the `DepthOfField` version is never found, so the banner always uses `default` and writes no depth.

Fix: walk through the shader instruction by instruction to find its real end.

### 3. The sky uses another shader’s program (FIFA 09, FIFA 10)

The pixel shaders of `ClipTextureNodepthwriteSky` have no `0xDEADBEEF` between them. The search runs on to the next marker in memory and picks the `DepthOfField` pixel shader of `ClipTextureNodepthwriteWithAlpha`. The sky then writes its real depth instead of the constant far depth (1) that EA wrote for it.

### 4. Nothing selects the RenderZ version (FIFA 09, FIFA 10, FM13)

`ClipTextureAlphablend` calls its depth version `RenderZ`; the other shaders use `DepthOfField` or `highwithz`. No code asks for `RenderZ`, so this shader never writes depth. In FIFA 08 it was still called `DepthOfField`.

## Shader bugs that change the picture

Eight bugs sit in the normal rendering path, so they show in ordinary play wherever the shader is used.

### 5. Irradiance uses one wrong product (all games)

The light from the surroundings is a polynomial of the surface normal. EA computes two of its products with `mul r4.yz, r0.yz, r0.x`. A short source swizzle repeats its last letter, so both results are `n.z * n.x`, and `n.x * n.y` is never used. Light is wrong on surfaces that face sideways and up or down at the same time.

- FIFA 07: 9 shaders (kits, skin, environment maps, `LitTexture2x`)
- FIFA 08: 6 shaders (kits, skin, `LitTexture2x`)
- FIFA 09 and 10: only `LitTexture2x`
- FM13: `LitTexture2x` and eight of the `IrradLit…` shaders

Fix: `mul r4.yz, r0.xyzz, r0.x`; in the HLSL, `IrradBlock[4] * (n.x * n.y)`.

### 6. The view vector is 29% too short (FIFA 09, FIFA 10, FM13)

The vertex shader outputs a unit vector with w = 1. The pixel shader normalizes all four components, so x, y and z end up at 0.71 of their length. The fresnel term `1 + dot(view, normal)` then never drops below 0.29, and surfaces facing the camera keep part of the reflection they should lose. This affects ten character shaders, eleven in FIFA 10.

Fix: `normalize(i.ViewVec.xyz)`.

### 7. Normals follow only the first bone (FM13)

`GpuSkinNormal` blends three bones but uses the first bone’s index three times. Lighting is wrong where several bones share the skin, such as elbows, knees and shoulders. Ten character shaders are affected; the head and the main hair cap version are correct, and so are FIFA 09 and 10.

Fix: `index.x`, `index.y`, `index.z`.

### 8. Tangents follow only the first bone (FIFA 09, FIFA 10, FM13)

The tangent is moved with one bone while the normal (in FIFA 09 and 10) uses three. This tilts the normal map near joints on the two woven kits and on the skin. `LitTexture2x_Skin` and `LitTexture2Alpha2x_Skin` do the same, but their pixel shaders don’t use the tangent. It may be a deliberate saving.

### 9. The fog amount comes from a constant channel (FIFA 07)

All 19 fog pixel shaders read the amount of fog from the alpha of `texcoord`. Direct3D [documents that alpha as always 1](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/texcoord---ps), which means no fog. The effect can only appear on graphics cards that pass the fourth coordinate through anyway.

Fix: ps\_2\_0, as in the reconstructed files, or pass the amount in a color register.

### 10. The skin’s rim light reads the wrong register (FIFA 08)

`LitTexture2IrradSkinSubSurfSpec` takes the direction of its rim light from c26, which holds the subsurface color in this shader. FIFA 07 uses c29, the direction.

Fix: `dp3 r3.x, r1, c29`.

### 11. Blue leaks into the alpha of menu shapes (all games)

`GouraudApt` draws the untextured shapes of EA’s Flash-based menus. It ends with `add oD0, r0, c5.xyz`; the swizzle again repeats its last letter, so the added blue also goes into the alpha. `TextureApt` clears that alpha correctly.

Fix: add the color to rgb only.

### 12. TextureBlur blends by a texture (FIFA 08, FIFA 09, FIFA 10, FM13)

`lrp r0, t0, t1, v0.a` uses the first texture as the blend factor between the second texture and the vertex alpha. The operands look shuffled: `lrp r0, v0.a, t0, t1` would fade between the two textures.

## Depth of field and fog versions that don’t match the normal ones

Each shader has extra versions for depth of field or fog. They should give the same picture as `default`, plus the extra output, but many change something else. FM13 never turns depth of field on, so there these mistakes can’t show.

### 13. Characters get 1.4 times the depth (FIFA 09, FIFA 10)

Character shaders compute the depth as the length of all four clip-space components. The pitch, stadium and most other shaders use three. Near the middle of the screen the fourth is about as large as z, so a player gets about 1.41 times the depth of the grass under the feet. The blur compares both with the same distances. This affects 12 shaders in FIFA 09 and 13 in FIFA 10, including `ClipTextureNodepthwrite`.

Fix: `length(Out.Pos.xyz)`.

### 14. Crowd depth ignores the distance (FIFA 10)

The vertex shaders of `FIFACrowda` and `FIFACrowdh` pass on only x and y of the position, but the pixel shaders take the length of x, y and z. The crowd’s depth therefore depends on its place on the screen, not on its distance.

Fix: output `OUT.Pos.xyz`.

### 15. The game face never writes its depth (FIFA 09, FIFA 10)

The vertex shader of `LitTexture2IrradSkinSubSurfSpecGameface` computes the depth, but the pixel shader has no output for it.

### 16. The pitch changes with depth of field (FIFA 08)

ps\_2\_0 has no `_x2` modifier, so EA doubled the color by hand in `PitchLitMow` and got it wrong. `mul r0, r0, v1; mul r3, r0, v1; add r0, r0, r3` gives `c * v1 * (1 + v1)` instead of `c * v1 * 2`. The same happens for the texture, and a third doubling is missing. The alpha comes from the texture coordinate instead of the texture.

### Other differences

| No. | Games | Shaders | What the extra version does differently |
| --- | --- | --- | --- |
| 17 | FIFA 08 | Six `ClipTexture…` shaders, `Texture2x_Skin` | Outputs the plain texture: vertex color, doubling and vertex alpha are missing |
| 18 | FIFA 08 | `ClipTextureAlphablend`, `ClipTextureNodepthwriteFade`, `Texture2x_Skin`, game face | Defines c8 as 0, which hides the engine’s lens constants: the blur is the same at every distance |
| 19 | FIFA 09, FIFA 10 | Six `ClipTexture…` shaders, `Texture2x`, `Texture2x_Skin`, `LitTexture2x`, `XFadeScrollTexture` | Doubles the alpha together with the color; in `XFadeScrollTexture` the alpha should be 1 |
| 20 | FIFA 09, FIFA 10 | `Texture` | Multiplies by the vertex color, which `default` ignores |
| 21 | FIFA 08, FIFA 09, FIFA 10 | `LitTexture2x` | Leaves the specular light out |
| 22 | FIFA 08 | `LitTexture2IrradSpecMap_Skin` | Uses the unskinned normal for the rim light |
| 23 | FIFA 07 (fog) | `PitchLitMow` | No brightening at flat viewing angles |
| 23 | FIFA 07 (fog) | `LitTexture2Alpha2x_Skin` | Adds the specular light, which `default` computes but doesn’t use |
| 23 | FIFA 07 (fog) | `LitTexture2IrradSpecMap_Skin` | Multiplies the alpha by the vertex alpha |
| 24 | FIFA 10 | `PitchLitMow` | `highwithz` and `medium` clamp the wear mask’s coordinates to 0–1, `default` doesn’t |

## Mistakes without a visible effect

| No. | Games | Shaders | Mistake | Why it doesn’t show |
| --- | --- | --- | --- | --- |
| 25 | FIFA 08, FIFA 09, FIFA 10, FM13 | `LitGouraud`; in FM13 also `Particle`, `XFadeFixTexture`, `XFadeDigitalScrollTexture`, `IrradLitTextureColoured2x`, `IrradLitTextureColouredTransparent2x` | Use the vertex color as the position and sample a texture with coordinates that are never set | Placeholders, probably never used. FIFA 07 still has a working `LitGouraud` |
| 26 | FIFA 07 | `PitchLitMow`, fog version | Reads its brightening constants from c4, a row of the model matrix, instead of c9 | The fog pixel shader ignores the result |
| 27 | FIFA 08 | `Texture2x_Skin`, depth of field | Reads c5 without setting it; EA set c8 instead (see 18) | Only the first component of the blur output is used, and c5 fills the others |
| 28 | FIFA 08, FIFA 09, FIFA 10, FM13 | `DepthOfField` | In the vertex layout, the third component of TEXCOORD1 overlaps the color | Only two components are used |
| 29 | All | `LitTexture2x` and others | Load the address register from a constant and never use it | Costs one instruction |
| 30 | FIFA 09, FIFA 10, FM13 | Four kit shaders, five in FIFA 10 | Output a `LightVector` made of the x components of tangent, normal and binormal | No pixel shader reads it |

## Still to check in-game

- Which depth versions run in FIFA 09 and 10? The engine selects `DepthOfField` when it switches the effect on and `highwithz` when it starts a frame, and a shader has only one of the two. If `highwithz` wins, bugs 14 and 19 to 21 don’t show there.
- Are bugs 8 and 12 mistakes at all? One bone for tangents may be a saving, and the intended `TextureBlur` formula is a guess.
- Does the fog in FIFA 07 (bug 9) appear on current graphics drivers?
