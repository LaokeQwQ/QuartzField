import SwiftUI
import MetalKit

// A single full-resolution draw on resize. No animation loop while the game is running.
struct Landscape: NSViewRepresentable {
    final class Vista: MTKView {
        var pipeline: MTLRenderPipelineState?
        var queue: MTLCommandQueue?
        override func draw(_ dirtyRect: NSRect) {
            guard let pipeline, let drawable = currentDrawable, let descriptor = currentRenderPassDescriptor,
                  let buffer = queue?.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: descriptor) else { return }
            var size = SIMD2<Float>(Float(drawableSize.width), Float(drawableSize.height))
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&size, length: MemoryLayout.size(ofValue: size), index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }
    }
    func makeNSView(context: Context) -> Vista {
        let device = MTLCreateSystemDefaultDevice()
        let v = Vista(frame: .zero, device: device)
        v.isPaused = true
        v.enableSetNeedsDisplay = true
        v.queue = device?.makeCommandQueue()
        do {
            let lib = try device?.makeLibrary(source: Self.source, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = lib?.makeFunction(name: "vertexMain")
            desc.fragmentFunction = lib?.makeFunction(name: "ridge")
            desc.colorAttachments[0].pixelFormat = v.colorPixelFormat
            v.pipeline = try device?.makeRenderPipelineState(descriptor: desc)
        } catch { NSLog("QuartzField Metal: %@",error.localizedDescription) }
        return v
    }
    func updateNSView(_ v: Vista, context: Context) { v.needsDisplay = true }
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    vertex float4 vertexMain(uint i [[vertex_id]]) {
        return float4(i==1?3.:-1.,i==2?3.:-1.,0,1);
    }
    float h(float x){return fract(sin(x*31.137)*7125.12);}
    float n(float x){float i=floor(x);return mix(h(i),h(i+1.),fract(x));}
    float ridgeY(float x,float seed){
        float a=.14, b=0.;
        for(int i=0;i<9;i++){b+=a*(n(x+seed)-.48);x*=2.08;a*=.57;}
        return b;
    }
    fragment float4 ridge(float4 position [[position]],constant float2 &size [[buffer(0)]]) {
        float2 uv=position.xy/size;
        float2 p=(uv-float2(.708,.36))*float2(size.x/size.y,1.);
        float r=length(p);
        float3 ink=float3(.045,.059,.082), c=mix(float3(.09,.155,.205),float3(.64,.71,.72),smoothstep(0.,.66,uv.y));
        c+=float3(.75,.42,.105)*exp(-4.6*r);
        float noise=fract(52.982*fract(dot(position.xy,float2(.06711056,.00583715))));
        if(noise>.9982 && uv.y<.4) c+=.45;
        c=mix(c,float3(1.,.845,.34)+p.y*float3(0.,-.67,-.9),1.-smoothstep(.22,.221,r));
        c+=float3(.6,.59,.46)*(1.-smoothstep(.0004,.0014,abs(r-.244)));
        for(int j=0;j<6;j++){
            float k=float(j);
            float x=p.x*4.+k*61.;
            float y=uv.y-.405-k*.074;
            float t=ridgeY(x,3.+k)+.067*sin(x*2.);
            if(j==2)t-=.185*max(0.,1.-abs(p.x-.114)*3.4);
            float depth=y-t;
            float detail=ridgeY(6.*x-y*18.,k)*.23;
            float shade=smoothstep(-.013,.022,ridgeY(x-.045,k+3.)-ridgeY(x,k+3.)+detail);
            float3 rock=mix(float3(.41,.49,.525),ink,k*.19);
            rock+=shade*float3(.65,.53,.35)*exp(-max(depth,0.)*13.)*(1.-k*.16);
            rock+=smoothstep(.015,.17,depth)*(.23-k*.041);
            c=mix(c,rock,smoothstep(-.001,.001,depth));
        }
        c=mix(ink,c,smoothstep(.04,.72,uv.x)*(1.-smoothstep(.68,1.03,uv.y)));
        return float4(c+(.5-noise)*.032,1);
    }
    """
}
