import SwiftUI
import UIKit
import SceneKit
import ARKit
import Vision

@main
struct SpatialARApp: App {
    var body: some Scene {
        WindowGroup {
            MainARView().ignoresSafeArea()
        }
    }
}

enum ViewMode: String {
    case ar = "AR View"
    case pass = "Passthrough"
    case vr = "Pure VR"
}

struct MainARView: View {
    @StateObject private var mgr = SpatialManager()
    var body: some View {
        ZStack(alignment: .top) {
            if mgr.mode == .ar {
                EyeView(mgr: mgr, offset: 0, showCam: true).ignoresSafeArea()
            } else {
                HStack(spacing: 0) {
                    EyeView(mgr: mgr, offset: -0.0315, showCam: mgr.mode == .pass)
                    EyeView(mgr: mgr, offset: 0.0315, showCam: mgr.mode == .pass)
                }.ignoresSafeArea()
            }
            Text(mgr.status)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .padding(.top, 16)
        }
        .onAppear { mgr.start() }
    }
}

struct EyeView: UIViewRepresentable {
    @ObservedObject var mgr: SpatialManager
    let offset: Float
    let showCam: Bool

    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView()
        v.session = mgr.session
        v.scene = mgr.scene
        v.autoenablesDefaultLighting = true
        let c = SCNCamera()
        c.zNear = 0.05
        c.zFar = 100
        let n = SCNNode()
        n.camera = c
        n.position = SCNVector3(offset, 0, 0)
        v.pointOfView?.addChildNode(n)
        v.pointOfView = n
        return v
    }

    func updateUIView(_ v: ARSCNView, context: Context) {
        v.scene.background.contents = showCam ? mgr.session.currentFrame?.capturedImage : UIColor.black
    }
}
