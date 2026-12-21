// THE TUBE: a small program that runs on the phone's graphics chip once for
// every dot on the scope's screen, every frame. It's written in Metal, Apple's
// shader language (it looks like C). Each value it takes is handed in from
// ScopeScreen.swift; most come straight from ScopeLook and ScopeTuning.
//
// For each dot it works out, in order:
//   1. the bulge of the glass (where on the picture this dot looks),
//   2. the shake of its scanline and the roll of the picture,
//   3. the picture there, in coarse blocks, smeared sideways and with a little glow,
//   4. how much color is left, and how much snow covers it,
//   5. the dark gaps between scanlines and the dark corners,
//   6. then, if Asunder has the screen, crisp square pixels instead.

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// A repeatable "random" number for a spot: the same spot always gives the same number.
// (No sin() in it: sin-based versions show patterns on some graphics chips.)
static float hash2(float2 p) {
    float3 q = fract(float3(p.x, p.y, p.x) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

// Look up a picture at a point on the screen, the picture scaled to cover the
// whole screen (cropping its edges if the shapes differ), like a TV would.
static float3 cover(texture2d<half> image, sampler s, float2 imageSize, float2 p, float2 size) {
    float scale = max(size.x / imageSize.x, size.y / imageSize.y);
    float2 at = (p - size * 0.5) / scale + imageSize * 0.5;
    return float3(image.sample(s, at / imageSize).rgb);
}

struct Tube {
    float2 size;
    float time, roll, pictureAmount, snow, smear, jitter, color;
    float lines, columns, lineDepth, glow, snowRate;
};

// The picture as the tube shows it, at a spot on the glass (0...1 each way).
static float3 tube(float2 uv, Tube t, texture2d<half> picture, float2 pictureSize) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    float line = floor(uv.y * t.lines);
    float tick = floor(t.time * t.snowRate);
    float shake = (hash2(float2(line, tick)) - 0.5) * 2.0 * t.jitter;
    // Blocky picture: every dot in the same cell (one scanline tall, one
    // column wide) looks at the same spot of the picture, the cell's middle.
    float2 cell = float2((floor((uv.x + shake) * t.columns) + 0.5) / t.columns, (line + 0.5) / t.lines);
    float2 p = float2(cell.x, fract(cell.y + t.roll)) * t.size;

    float s = t.smear * t.size.x;
    float3 c = cover(picture, smooth, pictureSize, p, t.size) * 0.5
             + cover(picture, smooth, pictureSize, p - float2(s, 0.0), t.size) * 0.3
             + cover(picture, smooth, pictureSize, p - float2(2.0 * s, 0.0), t.size) * 0.2;

    float g = 0.01 * t.size.x;
    float3 bloom = (cover(picture, smooth, pictureSize, p + float2(g, 0.0), t.size)
                  + cover(picture, smooth, pictureSize, p - float2(g, 0.0), t.size)
                  + cover(picture, smooth, pictureSize, p + float2(0.0, g), t.size)
                  + cover(picture, smooth, pictureSize, p - float2(0.0, g), t.size)) * 0.25;
    c = c + bloom * t.glow * 0.5;

    float luma = dot(c, float3(0.299, 0.587, 0.114));
    c = mix(float3(luma), c, t.color);

    // The snow comes in the same blocks as the picture.
    float n = hash2(floor(float2((uv.x + shake) * t.columns, line)) + float2(tick * 1.7, tick * 3.1));
    c = mix(c * t.pictureAmount, float3(n), t.snow);

    float gap = 0.5 + 0.5 * cos(uv.y * t.lines * 6.2831853);
    return c * (1.0 - t.lineDepth * gap);
}

[[ stitchable ]] half4 scopeTube(float2 xy, half4 color,
                                 float2 size, float time, float roll,
                                 float pictureAmount, float snow, float smear, float jitter, float colorLeft,
                                 float lines, float columns, float lineDepth, float bulge, float vignette,
                                 float glow, float snowRate, float overrideAmount, float overridePixels,
                                 texture2d<half> picture, float2 pictureSize,
                                 texture2d<half> overridePicture, float2 overrideSize) {
    Tube t = { size, time, roll, pictureAmount, snow, smear, jitter, colorLeft,
               lines, columns, lineDepth, glow, snowRate };
    float2 uv = xy / size;
    float2 cc = uv - 0.5;
    // When Asunder has the screen, even the glass stops bulging.
    float k = bulge * (1.0 - overrideAmount);
    float2 g = 0.5 + cc * (1.0 + k * dot(cc, cc) * 2.0);

    float3 crt = float3(0.0);
    if (g.x >= 0.0 && g.x <= 1.0 && g.y >= 0.0 && g.y <= 1.0) {
        crt = tube(g, t, picture, pictureSize);
        float2 v = g * (1.0 - g);
        crt = crt * pow(clamp(v.x * v.y * 16.0, 0.0, 1.0), vignette);
    }

    // Asunder's pixels: snap each dot to the middle of its square, so every
    // square is one flat, perfectly sharp color.
    constexpr sampler sharp(filter::nearest, address::clamp_to_edge);
    float cell = size.x / overridePixels;
    float2 snapped = (floor(xy / cell) + 0.5) * cell;
    float3 o = cover(overridePicture, sharp, overrideSize, snapped, size);

    return half4(half3(mix(crt, o, overrideAmount)), 1.0h);
}
