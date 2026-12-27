import CoreGraphics
import Foundation
import Metal
import os
import QuartzCore

/// The colours of the liquid, as sRGB components. `thin` is where there is little of it and `deep` where there
/// is much; `sheen` is the light that gathers where it stands highest, `ember` the warm heart. The fourth
/// number is a strength: how opaque the thin part is, how much the lighting and the fine detail count, how far
/// the others are mixed in. `mote` is the colour of the grains that are not warm.
struct LiquidPalette: Equatable {
    var thin, deep, ember, sheen, mote: SIMD4<Float>
}

extension LiquidPalette {
    /// Made of the page's own colours. On the night ground the body is `edge` let down into `ground`, the heart
    /// is `glow`, the light in it a paler `edge`, and the grains are nearly `ink`. On the pale ground it is ink
    /// in water: a night blue made of `edge` and `ink`, deeper where there is more of it, with the heart a clean
    /// lit `glow` and the grains dark. Increase Contrast takes `ink2` for `edge` and makes all of it denser.
    static func standard(ground: SIMD4<Float>, raised: SIMD4<Float>, edge: SIMD4<Float>, glow: SIMD4<Float>, ink: SIMD4<Float>,
                         dark: Bool, contrast: Bool) -> LiquidPalette {
        func blend(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ k: Float, _ strength: Float) -> SIMD4<Float> {
            var c = a + (b - a) * k
            c.w = strength
            return c
        }
        if dark {
            return LiquidPalette(thin: blend(ground, edge, contrast ? 0.55 : 0.22, contrast ? 0.9 : 0.7),
                                 deep: blend(ground, edge, contrast ? 1 : 0.62, 1),
                                 ember: blend(glow, glow, 0, contrast ? 1 : 0.80),
                                 sheen: blend(edge, raised, 0.30, 0.45),
                                 mote: blend(edge, ink, 0.6, contrast ? 1 : 0.9))
        }
        // The grey of `edge` towards `ink`, with its blue brought out.
        var night = blend(edge, ink, 0.40, 1)
        let grey = (night.x + night.y + night.z) / 3
        night = SIMD4(grey + (night.x - grey) * 2.6, grey + (night.y - grey) * 2.2, grey + (night.z - grey) * 2.6, 1)
        night = SIMD4(min(1, max(0, night.x)), min(1, max(0, night.y)), min(1, max(0, night.z)), 1)
        let lit = SIMD4<Float>(min(1, glow.x * 1.24), min(1, glow.y * 1.50), min(1, glow.z * 1.30), 1)
        return LiquidPalette(thin: blend(ground, night, contrast ? 0.5 : 0.26, contrast ? 0.9 : 0.75),
                             deep: blend(ground, night, contrast ? 1 : 0.66, 0.45),
                             ember: blend(lit, lit, 0, contrast ? 1 : 0.92),
                             sheen: blend(night, ink, 0.35, 0.55),
                             mote: blend(night, ink, 0.55, contrast ? 1 : 0.88))
    }

    /// A colour where equal steps look equal (Oklab), keeping its strength.
    static func oklab(_ color: SIMD4<Float>) -> SIMD4<Float> {
        func linear(_ v: Float) -> Float { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let r = linear(color.x), g = linear(color.y), b = linear(color.z)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return SIMD4(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                     1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                     0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s, color.w)
    }
}

extension LiquidScene {
    /// The scene as the shader reads it. `origin` is where the drawn surface starts in the scene's space and
    /// `scale` its pixels to a point.
    func uniforms(palette: LiquidPalette, origin: CGPoint, scale: Double) -> [SIMD4<Float>] {
        func pack(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> {
            SIMD4(Float(a), Float(b), Float(c), Float(d))
        }
        var values = [
            pack(Double(origin.x), Double(origin.y), scale, phase.truncatingRemainder(dividingBy: 3600)),
            pack(Double(size.width), Double(size.height), clear, unit),
            pack(softness, gain, detail, warp),
            pack(drift.x, drift.y, release, Double(masses.count)),
            pack(pulse.x, pulse.y, pulse.radius, pulse.strength),
            pack(mould.x, mould.y, mould.half, mould.corner),
            pack(mould.weight, max(0.5, mould.reach), character.warm, character.streak),
            pack(character.grainX, character.grainY, carried.x.truncatingRemainder(dividingBy: 512), carried.y.truncatingRemainder(dividingBy: 512)),
            pack(character.strand, fallen.truncatingRemainder(dividingBy: 512), character.grains, character.spiral),
            pack(plate.x, plate.y, plate.halfWidth, plate.halfHeight),
            pack(tilt, reach, Double(motes), letGo),
            pack(figure.n1, figure.m1, figure.n2, figure.m2),
            pack(stir.blend, stir.shake, stir.pour, stir.time),
            pack(wake.blend, wake.shake, wake.pour, wake.time),
            // The size of what is drawn into, in pixels: the renderer fills it in.
            .zero,
            LiquidPalette.oklab(palette.thin), LiquidPalette.oklab(palette.deep),
            LiquidPalette.oklab(palette.ember), LiquidPalette.oklab(palette.sheen), LiquidPalette.oklab(palette.mote)
        ]
        for index in 0..<LiquidScene.most {
            values.append(index < masses.count ? pack(masses[index].x, masses[index].y, masses[index].radius, masses[index].weight) : .zero)
        }
        for ember in embers.prefix(2) { values.append(pack(ember.x, ember.y, ember.radius, ember.weight)) }
        return values
    }
}

/// Draws the liquid with the graphics processor: one triangle over the surface and everything else per pixel.
/// The shader is compiled from the text below when the app first needs it, so nothing has to be built ahead.
nonisolated final class LiquidRenderer: @unchecked Sendable {
    /// Nil where there is no graphics processor to ask, or the shader does not compile: the drawing stands in.
    static let shared = LiquidRenderer()

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let grains: MTLRenderPipelineState

    static let format = MTLPixelFormat.bgra8Unorm
    /// Where the number of grains and the size of the sheet stand in what the shader reads.
    private static let skyAt = 10, sheetAt = 14

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        let library: any MTLLibrary
        do {
            library = try device.makeLibrary(source: Self.source, options: nil)
        } catch {
            // Without this the page quietly falls back to the plain drawing and nobody learns why.
            Logger(subsystem: "it.pernozzoli.Echoes-Music", category: "liquid")
                .fault("The liquid shader did not compile: \(String(describing: error), privacy: .public)")
            return nil
        }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "liquidVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "liquidFragment")
        descriptor.colorAttachments[0].pixelFormat = Self.format
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        // The grains are laid over the liquid, each one's colour already weighed by how much of it there is.
        descriptor.vertexFunction = library.makeFunction(name: "moteVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "moteFragment")
        let colour = descriptor.colorAttachments[0]!
        colour.isBlendingEnabled = true
        colour.sourceRGBBlendFactor = .one
        colour.sourceAlphaBlendFactor = .one
        colour.destinationRGBBlendFactor = .oneMinusSourceAlpha
        colour.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let grains = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        self.grains = grains
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
    }

    /// One frame into the layer. It is shown with the layer's own transaction, so it is never a frame behind the page.
    func draw(_ uniforms: [SIMD4<Float>], in layer: CAMetalLayer) {
        guard layer.drawableSize.width >= 1, layer.drawableSize.height >= 1, let drawable = layer.nextDrawable(),
              let buffer = encode(uniforms, to: drawable.texture) else { return }
        buffer.commit()
        buffer.waitUntilScheduled()
        drawable.present()
    }

    /// One frame into a texture: the liquid, and over it the grains when it has any.
    func encode(_ uniforms: [SIMD4<Float>], to texture: MTLTexture) -> MTLCommandBuffer? {
        var uniforms = uniforms
        uniforms[Self.sheetAt] = SIMD4(Float(texture.width), Float(texture.height), 0, 0)
        let motes = Int(uniforms[Self.skyAt].z)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .store
        guard let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encoder.setRenderPipelineState(pipeline)
        uniforms.withUnsafeBytes { encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 0) }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if motes > 0 {
            encoder.setRenderPipelineState(grains)
            uniforms.withUnsafeBytes { encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 0) }
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: motes)
        }
        encoder.endEncoding()
        return buffer
    }

    /// Positions are points of the scene's space. The masses are summed as soft bells in a space bent by two
    /// layers of slow currents, so their contour is never a circle. Everything seen is read from that one sum
    /// in one pass: there are no layers, so there is no edge between layers.
    private static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Liquid {
        float4 frame;      // origin x y, pixels to a point, the currents' time
        float4 field;      // width, height, kept clear at the top, unit
        float4 look;       // softness, gain, detail, warp
        float4 flow;       // drift x y, release, masses
        float4 pulse;      // x, y, radius, strength
        float4 mouldRect;  // x, y, half side, corner
        float4 mould;      // weight, reach, how much of the body is warm, how much it streaks
        float4 grain;      // the smoke's stretch x y, how far it has been carried x y
        float4 temper;     // fine thread, how far the streaks have fallen, how much of it is grains, how much a spiral
        float4 plate;      // the grains' surface: middle x y, half extents
        float4 sky;        // the spiral's tilt and reach, how many grains, how far it has let go
        float4 figure;     // the numbers of the figure the grains leave, and of the one they settle in
        float4 stir;       // how far towards the second figure, how shaken, how far into the pour, the clock
        float4 wake;       // the same a moment before
        float4 sheet;      // pixels across and down
        float4 thin, deep, ember, sheen, mote;   // Oklab, with a strength each
        float4 masses[12];
        float4 embers[2];
    };

    struct Corner { float4 position [[position]]; };

    vertex Corner liquidVertex(uint id [[vertex_id]]) {
        Corner corner;
        corner.position = float4(float2((id << 1) & 2, id & 2) * 2.0 - 1.0, 0.0, 1.0);
        return corner;
    }

    static float hash(float2 p) {
        float3 q = fract(float3(p.xyx) * 0.1031);
        q += dot(q, q.yzx + 33.33);
        return fract((q.x + q.y) * q.z);
    }

    static float noise(float2 p) {
        float2 i = floor(p), f = fract(p);
        float2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
        return mix(mix(hash(i), hash(i + float2(1, 0)), u.x), mix(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
    }

    static float fbm(float2 p) {
        float value = 0.0, share = 0.5;
        for (int octave = 0; octave < 3; octave++) {
            value += share * noise(p);
            p = float2x2(0.8, 0.6, -0.6, 0.8) * p * 2.03 + 17.0;
            share *= 0.5;
        }
        return value / 0.875;
    }

    // Smoke: veils carried by the currents, folding over each other, and fine threads where they fold.
    static float smoke(float2 c, float t, float fibre) {
        float veil = fbm(c);
        float fold = 2.0 * fbm(c * 1.35 + 2.0 * veil + float2(-t * 0.03, t * 0.017)) - 1.0;
        float strand = 1.0 - sqrt(fold * fold + 0.03);
        return 0.42 + 0.95 * veil + fibre * (strand * strand - 0.3) + 0.1;
    }

    static float roundBox(float2 p, float side, float corner) {
        float2 d = abs(p) - (side - corner);
        return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - corner;
    }

    // Oklab back to the display's own colours.
    static float3 shown(float3 color) {
        float3 lms = float3(color.x + 0.3963377774 * color.y + 0.2158037573 * color.z,
                            color.x - 0.1055613458 * color.y - 0.0638541728 * color.z,
                            color.x - 0.0894841775 * color.y - 1.2914855480 * color.z);
        lms = lms * lms * lms;
        float3 lin = float3(4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
                            -1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
                            -0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076147010 * lms.z);
        lin = saturate(lin);
        return mix(12.92 * lin, 1.055 * pow(lin, float3(1.0 / 2.4)) - 0.055, step(0.0031308, lin));
    }

    // Where it may be: it thins out to nothing before the bounds of its space and under the words, until it is let go.
    static float window(float2 p, constant Liquid &l) {
        float unit = l.field.w, margin = 0.14 * unit;
        float inside = smoothstep(0.0, margin, p.x) * smoothstep(0.0, margin, l.field.x - p.x)
            * smoothstep(0.0, margin * 1.3, l.field.y - p.y) * smoothstep(l.field.z * 0.55, l.field.z + 0.18 * unit, p.y);
        return mix(inside, 1.0, l.flow.z);
    }

    // Which way the spiral's arms lie at a point: twice round is once through.
    static float arms(float2 from, constant Liquid &l, thread float &far) {
        float c = cos(l.sky.x), s = sin(l.sky.x);
        float2 g = float2(from.x * c + from.y * s, (from.y * c - from.x * s) / 0.62) / l.sky.y;
        far = length(g);
        return 2.0 * (atan2(g.y, g.x) - l.stir.w * 0.045 / (0.25 + far) - 2.6 * log(far + 0.08));
    }

    fragment float4 liquidFragment(Corner in [[stage_in]], constant Liquid &l [[buffer(0)]]) {
        const float level = 0.5;
        float2 p = in.position.xy / l.frame.z + l.frame.xy;
        float unit = l.field.w, t = l.frame.w;
        float2 uv = p / unit + l.flow.xy;

        // The currents: a slow one, and a finer one carried by it.
        float2 a = uv * 1.5;
        float2 slow = float2(fbm(a + float2(0.0, t * 0.045)), fbm(a + float2(5.2, 1.3) - float2(t * 0.038, 0.0))) - 0.5;
        float2 b = uv * 2.9 + 1.8 * slow;
        float2 fine = float2(fbm(b + float2(1.7, 9.2) + t * 0.06), fbm(b + float2(8.3, 2.8) - t * 0.05)) - 0.5;
        float2 q = p + l.look.w * (1.5 * slow + 1.1 * fine);

        // The engine moved on: a ring runs outwards and carries the liquid with it for a moment.
        float2 away = p - l.pulse.xy;
        float reach = length(away);
        float ring = l.pulse.w * exp(-pow((reach - l.pulse.z) / (0.16 * unit), 2.0));
        q -= away / (reach + 1.0) * ring * 0.06 * unit;

        float sum = 0.0;
        float2 lean = float2(0.0);
        int count = int(l.flow.w);
        for (int i = 0; i < count; i++) {
            float4 m = l.masses[i];
            float2 d = (q - m.xy) / m.z;
            float bell = m.w * exp(-dot(d, d));
            sum += bell;
            lean -= bell * 2.0 * d / m.z;
        }

        // The smoke in it, and which way it leans at this point: read a point further on each way, not from the
        // neighbouring pixels, so the light on it has no grain.
        float detail = l.look.z;
        float2 c = (uv * 4.6 + 3.2 * fine + 1.4 * slow) * l.grain.xy - l.grain.zw;
        float2 aside = 4.6 * 0.75 / unit * l.grain.xy;
        // On the pale ground fine threads and thin streaks read as scratches: they are drawn softer there.
        float fine_work = 0.25 + 0.75 * l.deep.a;
        float fibre = l.temper.x * fine_work;
        float dense = smoke(c, t, fibre);
        float2 turn = float2(smoke(c + float2(aside.x, 0.0), t, fibre), smoke(c + float2(0.0, aside.y), t, fibre)) - dense;

        // Streaks: thin lengths of it that fall, two depths of them at two speeds.
        float streak = l.mould.w;
        float2 r = float2(uv.x * 24.0 + 2.0 * slow.x, uv.y * 1.5 - 1.5 * l.temper.y);
        float falls = smoothstep(0.42, 0.98, noise(r)) + 0.6 * smoothstep(0.48, 0.98, noise(r * float2(1.7, 1.25) + float2(11.3, -0.9 * l.temper.y)));
        dense *= mix(1.0, 0.68 + 0.62 * falls, streak * (0.45 + 0.55 * l.deep.a));

        // A spiral: more of it along two arms that wind about the middle, with a lane of less beside each.
        float spiral = l.temper.w, far;
        float wind = arms(q - l.plate.xy, l, far) + 1.6 * slow.x;
        float arm = 0.5 + 0.5 * cos(wind);
        float lane = pow(0.5 + 0.5 * cos(wind + 1.3), 5.0);
        dense *= mix(1.0, (0.16 + 1.55 * arm * sqrt(arm)) * (1.0 - 0.5 * lane), spiral * smoothstep(0.05, 0.40, far));
        float thick = mix(1.0, dense, detail);
        lean = lean * thick + sum * detail * turn / 0.75;
        sum *= thick;

        // The cover's shape, filling. Its level falls away over `reach` on both sides of its edge, so what arrives joins it.
        float sd = roundBox(p - l.mouldRect.xy, l.mouldRect.z, l.mouldRect.w);
        float fall = level * exp(-abs(sd) / l.mould.y);
        float total = sum + l.mould.x * (sd > 0.0 ? fall : 2.0 * level - fall);

        // One field, read three ways, each without a step in it: how much is there, how high it stands, how warm it is.
        float soft = l.look.x;
        float there = smoothstep(level - soft, level + soft, total);
        float tone = saturate(1.0 - exp(-1.05 * total));

        float warmth = 0.0;
        for (int i = 0; i < 2; i++) {
            float4 e = l.embers[i];
            float2 d = (q + l.look.w * 0.8 * fine - e.xy) / e.z;
            warmth += e.w * exp(-dot(d, d));
        }
        warmth *= mix(1.0, 1.25 * dense - 0.15, detail);
        warmth = smoothstep(0.0, 1.5, warmth);
        // Where it burns the warmth is in all of it, thickest where the body is.
        float burn = l.mould.z * smoothstep(0.45, 1.9, total) * saturate(0.15 + 0.95 * dense);
        warmth = 1.0 - (1.0 - warmth) * (1.0 - burn);
        warmth = saturate(warmth) * there;

        // The colours are mixed where equal steps look equal, so the cold body runs into the warm heart with no grey between.
        float3 color = mix(l.thin.xyz, l.deep.xyz, smoothstep(0.0, 0.78, tone));
        color = mix(color, l.sheen.xyz, smoothstep(0.50, 1.0, tone) * l.sheen.a);
        color = mix(color, l.ember.xyz, warmth * l.ember.a);

        // Light from the upper left on a surface that swells where there is more of it: a little brighter on the
        // side that faces it, a little darker on the other, with no hard glint anywhere.
        float3 normal = normalize(float3(-lean * unit * 0.075, 1.0));
        float3 light = normalize(float3(-0.42, -0.58, 0.70));
        float lit = dot(normal, light) - light.z;
        color.x += (0.06 * lit + 0.05 * streak * (falls - 0.35) + 0.07 * burn * burn) * there * l.deep.a;

        float3 srgb = shown(color);
        // Where it is mostly grains the liquid is only a mist under them.
        float alpha = there * mix(l.thin.a, 1.0, smoothstep(0.0, 0.6, tone)) * l.look.y * window(p, l)
            * (1.0 - l.temper.z * mix(0.50, 0.12, spiral));
        float3 rgb = srgb * alpha;
        // A grain finer than the eye, two throws to a channel, so the long slopes never show their steps.
        float2 px = in.position.xy;
        float3 grain = float3(hash(px + 11.1) + hash(px + 71.9), hash(px + 23.7) + hash(px + 53.3), hash(px + 41.3) + hash(px + 97.1)) - 1.0;
        float fine_grain = hash(px + 0.37) + hash(px + 31.7) - 1.0;
        rgb = max(rgb + grain / 255.0 * saturate(alpha * 40.0), 0.0);
        alpha = saturate(alpha + fine_grain / 255.0 * saturate(alpha * 40.0));
        return float4(rgb, alpha);
    }

    // The grains. Each has a place on a ringing surface and creeps towards the nearest of its still lines;
    // or a place in a spiral that turns faster near its middle. Where one stands is only a matter of the clock,
    // so nothing has to be remembered from one frame to the next.
    struct Mote {
        float4 position [[position]];
        float2 at;
        float3 color;
        float alpha;
        float halo;
    };

    static float2 settle(float2 u, float n, float m, float how) {
        const float pi = 3.14159265;
        for (int k = 0; k < 2; k++) {
            float an = cos(n * pi * u.x), am = cos(m * pi * u.x), bn = cos(n * pi * u.y), bm = cos(m * pi * u.y);
            float f = an * bm - am * bn;
            float2 g = pi * float2(m * sin(m * pi * u.x) * bn - n * sin(n * pi * u.x) * bm,
                                   n * am * sin(n * pi * u.y) - m * an * sin(m * pi * u.y));
            u -= how * f * g / (dot(g, g) + 3.0);
        }
        return u;
    }

    static float2 moteAt(float i, constant Liquid &l, float4 stir) {
        float t = stir.w;
        float2 h = float2(hash(float2(i, 1.5)), hash(float2(i, 7.25)));
        float own = hash(float2(i, 13.75)), turn = 6.2832 * own;
        // On the surface.
        float2 u = h * 2.0 - 1.0;
        u += 0.045 * float2(sin(t * (0.11 + 0.09 * h.x) + turn), cos(t * (0.13 + 0.08 * h.y) + turn * 1.7));
        // Not all of them reach a line: what stands is a band of grains, thickest at its middle.
        float how = mix(0.12, 1.0, own) * (1.0 - 0.75 * stir.y);
        u = mix(settle(u, l.figure.x, l.figure.y, how), settle(u, l.figure.z, l.figure.w, how), stir.x);
        u += (stir.y * 0.09 * (0.3 + h.x) + 0.012) * float2(cos(turn * 3.0), sin(turn * 3.0));
        float2 flat = l.plate.xy + u * l.plate.zw;
        // In the spiral: gathered along its arms.
        float far = pow(h.x, 0.8) * 1.05 + 0.02;
        float angle = 6.2832 * h.y;
        angle -= 0.36 * sin(2.0 * (angle - 2.6 * log(far + 0.08)));
        angle += t * 0.045 / (0.25 + far);
        float2 g = far * float2(cos(angle), 0.62 * sin(angle));
        float c = cos(l.sky.x), s = sin(l.sky.x);
        float2 turning = l.plate.xy + float2(g.x * c - g.y * s, g.x * s + g.y * c) * l.sky.y;
        float2 p = mix(flat, turning, l.temper.w);
        // Letting go: outwards a little.
        p += (p - l.plate.xy) * 0.10 * l.sky.w;
        // The pour: each one is drawn round and in, to its own place in the cover's shape.
        if (stir.z > 0.0) {
            float k = smoothstep(0.0, 1.0, (stir.z - 0.22 * own) / 0.62);
            float2 d = h * 2.0 - 1.0;
            d *= max(abs(d.x), abs(d.y)) / (length(d) + 0.0001);
            float2 rel = mix(p - l.mouldRect.xy, d * l.mouldRect.z * 0.8, k);
            float round = 2.0 * k * (1.0 - k);
            p = l.mouldRect.xy + float2(rel.x * cos(round) - rel.y * sin(round), rel.x * sin(round) + rel.y * cos(round));
        }
        return p;
    }

    vertex Mote moteVertex(uint corner [[vertex_id]], uint which [[instance_id]], constant Liquid &l [[buffer(0)]]) {
        float i = float(which);
        float2 p = moteAt(i, l, l.stir), was = moteAt(i, l, l.wake);
        float spiral = l.temper.w;
        float big = hash(float2(i, 21.5));
        big = big * big * big;
        float depth = hash(float2(i, 33.25));
        // Most are fine and a few are large; the far ones are fainter.
        float size = mix(1.0, 0.80, spiral) * mix(0.95 + 1.1 * big, 0.70 + 1.9 * big, spiral) * (0.8 + 0.4 * depth);
        float2 moved = p - was;
        float speed = length(moved);
        float2 along = speed > 0.02 ? moved / speed : float2(1.0, 0.0);
        float trail = min(speed * 0.6, 8.0);
        float2 square = float2(float(corner & 1), float(corner >> 1)) * 2.0 - 1.0;
        float reach = size * 3.0;
        float2 q = p - along * trail * 0.5 + along * square.x * (reach + trail * 0.5) + float2(-along.y, along.x) * square.y * reach;

        // Only where the liquid is: there is no grain outside it, so the cloud has the liquid's own contour.
        float sum = 0.0;
        int count = int(l.flow.w);
        for (int n = 0; n < count; n++) {
            float2 d = (p - l.masses[n].xy) / l.masses[n].z;
            sum += l.masses[n].w * exp(-dot(d, d));
        }
        float sd = roundBox(p - l.mouldRect.xy, l.mouldRect.z, l.mouldRect.w);
        sum += l.mould.x * (sd > 0.0 ? 0.5 * exp(-sd / l.mould.y) : 1.0);
        float inside = smoothstep(mix(0.26, 0.10, spiral), mix(0.80, 0.50, spiral), sum);

        float far = pow(hash(float2(i, 1.5)), 0.8) * 1.05 + 0.02;
        float warm = step(hash(float2(i, 47.75)), mix(0.72, 0.10 + 0.75 * exp(-3.5 * far), spiral));
        Mote mote;
        mote.position = float4((q - l.frame.xy) * l.frame.z / l.sheet.xy * float2(2.0, -2.0) + float2(-1.0, 1.0), 0.0, 1.0);
        mote.at = square * 3.0;
        mote.color = shown(mix(l.mote.xyz, l.ember.xyz, warm));
        mote.alpha = l.temper.z * inside * window(p, l) * l.look.y * (0.40 + 0.60 * depth) * mix(l.mote.a, 1.0, 0.3 * warm)
            * (1.0 - smoothstep(0.38, 0.86, l.stir.z)) / (1.0 + 0.35 * trail / reach);
        mote.halo = smoothstep(0.35, 1.0, big);
        return mote;
    }

    fragment float4 moteFragment(Mote in [[stage_in]]) {
        float d = dot(in.at, in.at);
        float edge = saturate(1.0 - d / 9.0);
        // A soft grain, and round the largest a faint light of their own.
        float a = (exp(-1.5 * d) + 0.20 * in.halo * exp(-0.30 * d)) * edge * edge * in.alpha;
        return float4(in.color * a, a);
    }
    """
}
