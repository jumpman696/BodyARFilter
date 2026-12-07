import SwiftUI
import UIKit
import SceneKit
import ARKit
import Vision

enum ViewMode: String, CaseIterable {
    case normalAR = "AR"
    case passthroughVR = "Passthrough"
    case pureVR = "Pure VR"
}

@MainActor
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
        glassMat.isDoubleSided = true
        backPlane.materials = [glassMat]
        menuRoot.addChildNode(SCNNode(geometry: backPlane))
        
        let specs: [(String, String, Float)] = [
            ("mode_ar", "AR View", -0.24),
            ("mode_pass", "Passthrough", -0.08),
            ("mode_vr", "Pure VR", 0.08),
            ("toggle_armor", "Toggle Armor", 0.24)
        ]
        for (id, title, x) in specs {
            let btn = makeButton(id: id, label: title)
            btn.position = SCNVector3(x, 0, 0.006)
            menuRoot.addChildNode(btn)
            menuButtons[id] = btn
        }
    }
    
    private func makeButton(id: String, label: String) -> SCNNode {
        let plane = SCNPlane(width: 0.145, height: 0.085)
        plane.cornerRadius = 0.02
        let mat = SCNMaterial()
        mat.diffuse.contents = renderLabel(label, active: false)
        plane.materials = [mat]
        let node = SCNNode(geometry: plane)
        node.name = id
        return node
    }
    
    private func renderLabel(_ text: String, active: Bool) -> UIImage {
        let size = CGSize(width: 300, height: 170)
        return UIGraphicsImageRenderer(size: size).image { _ in
            (active ? UIColor.systemCyan : UIColor(white: 1.0, alpha: 0.22)).setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8), cornerRadius: 34).fill()
            let p = NSMutableParagraphStyle()
            p.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .semibold),
                .foregroundColor: active ? UIColor.black : UIColor.white,
                .paragraphStyle: p
            ]
            text.draw(in: CGRect(x: 10, y: 63, width: 280, height: 48), withAttributes: attrs)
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
}
