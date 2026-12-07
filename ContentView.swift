import SwiftUI
import SceneKit
import ARKit
import Vision

enum ViewMode: String, CaseIterable {
    case normalAR = "AR"
    case passthroughVR = "Passthrough"
    case pureVR = "Pure VR"
}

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

class SpatialARManager: NSObject, ObservableObject, ARSessionDelegate {
    @Published var mode: ViewMode = .passthroughVR
    @Published var showBodyOverlay: Bool = true
    @Published var handStatus: String = "Raise hand & pinch to click floating menu"
    
    let session = ARSession()
    let sharedScene = SCNScene()
    
    private var bodyNodes: [UUID: [String: SCNNode]] = [:]
    private let menuRoot = SCNNode()
    private var menuButtons: [String: SCNNode] = [:]
    private let handCursorNode = SCNNode()
    
    private let handPoseRequest: VNDetectHumanHandPoseRequest = {
        let req = VNDetectHumanHandPoseRequest()
        req.maximumHandCount = 2
        return req
    }()
    
    private var isProcessingHand = false
    private var wasPinching = false
    
    override init() {
        super.init()
        session.delegate = self
        setupSpatialGlassMenu()
        setupHandCursor()
    }
    
    func start() {
        guard ARBodyTrackingConfiguration.isSupported else { return }
        let config = ARBodyTrackingConfiguration()
        config.automaticSkeletonScaleEstimationEnabled = true
        if ARBodyTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            config.frameSemantics.insert(.personSegmentationWithDepth)
        }
        session.run(config)
    }
    
    private func setupSpatialGlassMenu() {
        sharedScene.rootNode.addChildNode(menuRoot)
        
        let backPlane = SCNPlane(width: 0.68, height: 0.16)
        backPlane.cornerRadius = 0.035
        let glassMat = SCNMaterial()
        glassMat.diffuse.contents = UIColor(white: 0.12, alpha: 0.72)
        glassMat.roughness.contents = 0.15
        glassMat.metalness.contents = 0.1
        glassMat.isDoubleSided = true
        backPlane.materials = [glassMat]
        
        let panelNode = SCNNode(geometry: backPlane)
        menuRoot.addChildNode(panelNode)
        
        let buttonSpecs: [(id: String, title: String, xOffset: Float)] = [
            ("mode_ar", "AR View", -0.24),
            ("mode_pass", "Passthrough", -0.08),
            ("mode_vr", "Pure VR", 0.08),
            ("toggle_armor", "Toggle Armor", 0.24)
        ]
        
        for spec in buttonSpecs {
            let btnNode = createSpatialButton(id: spec.id, label: spec.title)
            btnNode.position = SCNVector3(spec.xOffset, 0, 0.006)
            menuRoot.addChildNode(btnNode)
            menuButtons[spec.id] = btnNode
        }
    }
    
    private func createSpatialButton(id: String, label: String) -> SCNNode {
        let plane = SCNPlane(width: 0.145, height: 0.085)
        plane.cornerRadius = 0.02
        
        let mat = SCNMaterial()
        mat.diffuse.contents = renderButtonTexture(text: label, highlighted: false)
        mat.emission.contents = UIColor(white: 0.15, alpha: 1.0)
        plane.materials = [mat]
        
        let node = SCNNode(geometry: plane)
        node.name = id
        return node
    }
    
    private func renderButtonTexture(text: String, highlighted: Bool) -> UIImage {
        let size = CGSize(width: 300, height: 170)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let rect = CGRect(origin: .zero, size: size)
            let bgColor = highlighted ? UIColor.systemCyan : UIColor(white: 1.0, alpha: 0.22)
            bgColor.setFill()
            UIBezierPath(roundedRect: rect.insetBy(dx: 8, dy: 8), cornerRadius: 34).fill()
            
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .semibold),
                .foregroundColor: highlighted ? UIColor.black : UIColor.white,
                .paragraphStyle: paragraph
            ]
            let textRect = CGRect(x: 10, y: (size.height - 44) / 2, width: size.width - 20, height: 48)
            text.draw(in: textRect, withAttributes: attrs)
        }
    }
    
    private func setupHandCursor() {
        let sphere = SCNSphere(radius: 0.012)
        sphere.firstMaterial?.diffuse.contents = UIColor.white
        sphere.firstMaterial?.emission.contents = UIColor.cyan
        handCursorNode.geometry = sphere
        handCursorNode.isHidden = true
        sharedScene.rootNode.addChildNode(handCursorNode)
    }
    
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let camTransform = frame.camera.transform
        var translation = matrix_identity_float4x4
        translation.columns.3.z = -0.65
        translation.columns.3.y = -0.10
        menuRoot.simdTransform = simd_mul(camTransform, translation)
        
        guard !isProcessingHand else { return }
        isProcessingHand = true
        let pixelBuffer = frame.capturedImage
        
        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            guard let self = self else { return }
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
            try? handler.perform([self.handPoseRequest])
            
            if let observation = self.handPoseRequest.results?.first {
                self.processHandObservation(observation, cameraTransform: camTransform)
            } else {
                DispatchQueue.main.async {
                    self.handCursorNode.isHidden = true
                    self.wasPinching = false
                }
            }
            self.isProcessingHand = false
        }
    }
    
    private func processHandObservation(_ observation: VNHumanHandPoseObservation, cameraTransform: simd_float4x4) {
        guard let indexTip = try? observation.recognizedPoint(.indexTip),
              let thumbTip = try? observation.recognizedPoint(.thumbTip),
              indexTip.confidence > 0.6, thumbTip.confidence > 0.6 else {
            return
        }
        
        let dx = indexTip.location.x - thumbTip.location.x
        let dy = indexTip.location.y - thumbTip.location.y
        let isPinching = hypot(dx, dy) (xMeters, yMeters, -0.635, 1.0)
        let worldPos = simd_mul(cameraTransform, localPos)
        
        DispatchQueue.main.async {
            self.handCursorNode.isHidden = false
            self.handCursorNode.simdTransform = worldPos
            self.handCursorNode.geometry?.firstMaterial?.diffuse.contents = isPinching ? UIColor.green : UIColor.white
            
            let cursorWorld = self.handCursorNode.worldPosition
            var hoveredID: String? = nil
            
            for (id, btn) in self.menuButtons {
                let btnWorld = btn.worldPosition
                let dist = hypot(cursorWorld.x - btnWorld.x, cursorWorld.y - btnWorld.y)
                let isHovered = dist < 0.075
                if isHovered { hoveredID = id }
                
                if let plane = btn.geometry as? SCNPlane {
                    let title = self.buttonTitle(for: id)
                    plane.firstMaterial?.diffuse.contents = self.renderButtonTexture(text: title, highlighted: isHovered)
                }
            }
            
            if isPinching && !self.wasPinching, let clickedID = hoveredID {
                self.handleMenuClick(clickedID)
            }
            self.wasPinching = isPinching
        }
    }
    
    private func buttonTitle(for id: String) -> String {
        switch id {
        case "mode_ar": return "AR View"
        case "mode_pass": return "Passthrough"
        case "mode_vr": return "Pure VR"
        case "toggle_armor": return showBodyOverlay ? "Armor: ON" : "Armor: OFF"
        default: return ""
        }
    }
    
    private func handleMenuClick(_ id: String) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch id {
        case "mode_ar":
            mode = .normalAR
            handStatus = "Mode: Normal AR"
        case "mode_pass":
            mode = .passthroughVR
            handStatus = "Mode: Stereo Passthrough Headset"
        case "mode_vr":
            mode = .pureVR
            handStatus = "Mode: Pure VR"
        case "toggle_armor":
            showBodyOverlay.toggle()
            handStatus = showBodyOverlay ? "Body Overlay: ON" : "Body Overlay: OFF"
        default:
            break
        }
        
        for (_, nodes) in bodyNodes {
            nodes["root"]?.isHidden = !showBodyOverlay
        }
    }
    
