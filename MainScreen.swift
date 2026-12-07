import SwiftUI
import SceneKit
import ARKit

struct ContentView: View {
    @StateObject private var arManager = SpatialARManager()
    
    var body: some View {
        ZStack(alignment: .top) {
            if arManager.mode == .normalAR {
                StereoEyeView(arManager: arManager, eyeOffset: 0.0, showCamera: true)
                    .ignoresSafeArea()
            } else {
                HStack(spacing: 0) {
                    StereoEyeView(arManager: arManager, eyeOffset: -0.0315, showCamera: arManager.mode == .passthroughVR)
                    StereoEyeView(arManager: arManager, eyeOffset: 0.0315, showCamera: arManager.mode == .passthroughVR)
                }
                .ignoresSafeArea()
            }
            
            Text(arManager.handStatus)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .padding(.top, 16)
        }
        .onAppear { arManager.start() }
    }
}

struct StereoEyeView: UIViewRepresentable {
    @ObservedObject var arManager: SpatialARManager
    let eyeOffset: Float
    let showCamera: Bool
    
    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.session = arManager.session
        view.scene = arManager.sharedScene
        view.autoenablesDefaultLighting = true
        
        let eyeCamera = SCNCamera()
        eyeCamera.zNear = 0.05
        eyeCamera.zFar = 100.0
        let eyeNode = SCNNode()
        eyeNode.camera = eyeCamera
        eyeNode.position = SCNVector3(eyeOffset, 0, 0)
        view.pointOfView?.addChildNode(eyeNode)
        view.pointOfView = eyeNode
        return view
    }
    
    func updateUIView(_ uiView: ARSCNView, context: Context) {
        if showCamera {
            uiView.scene.background.contents = arManager.session.currentFrame?.capturedImage
        } else {
            uiView.scene.background.contents = UIColor.black
        }
    }
}
