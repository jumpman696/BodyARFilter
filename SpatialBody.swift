import UIKit
import SceneKit
import ARKit

extension SpatialARManager {
    func titleFor(_ id: String) -> String {
        switch id {
        case "mode_ar": return "AR View"
        case "mode_pass": return "Passthrough"
        case "mode_vr": return "Pure VR"
        case "toggle_armor": return showBodyOverlay ? "Armor: ON" : "Armor: OFF"
        default: return ""
        }
    }
    
    func clickMenu(_ id: String) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch id {
        case "mode_ar": mode = .normalAR; handStatus = "Mode: Normal AR"
        case "mode_pass": mode = .passthroughVR; handStatus = "Mode: Stereo Passthrough"
        case "mode_vr": mode = .pureVR; handStatus = "Mode: Pure VR"
        case "toggle_armor":
            showBodyOverlay.toggle()
            handStatus = showBodyOverlay ? "Body Overlay: ON" : "Body Overlay: OFF"
        default: break
        }
        for (_, nodes) in bodyNodes { nodes["root"]?.isHidden = !showBodyOverlay }
    }
    
    nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        let bodies = anchors.compactMap { $0 as? ARBodyAnchor }
        guard !bodies.isEmpty else { return }
        
        Task { @MainActor in
            for body in bodies {
                let id = body.identifier
                if self.bodyNodes[id] == nil {
                    let root = SCNNode()
                    root.isHidden = !self.showBodyOverlay
                    self.sharedScene.rootNode.addChildNode(root)
                    
                    let chest: SCNNode
                    if let url = Bundle.main.url(forResource: "Model", withExtension: "usdz"),
                       let scene = try? SCNScene(url: url, options: nil) {
                        chest = scene.rootNode.clone()
                    } else {
                        let box = SCNBox(width: 0.24, height: 0.30, length: 0.14, chamferRadius: 0.03)
                        box.firstMaterial?.diffuse.contents = UIColor.cyan
                        chest = SCNNode(geometry: box)
                    }
                    
                    let handGeo = SCNSphere(radius: 0.08)
                    handGeo.firstMaterial?.diffuse.contents = UIColor.magenta
                    let lHand = SCNNode(geometry: handGeo)
                    let rHand = SCNNode(geometry: handGeo)
                    
                    root.addChildNode(chest)
                    root.addChildNode(lHand)
                    root.addChildNode(rHand)
                    self.bodyNodes[id] = [
                        "root": root,
                        "spine_4_joint": chest,
                        "left_hand_joint": lHand,
                        "right_hand_joint": rHand
                    ]
                }
                
                guard let nodes = self.bodyNodes[id] else { continue }
                nodes["root"]?.simdTransform = body.transform
                for (joint, node) in nodes where joint != "root" {
                    if let t = body.skeleton.modelTransform(for: ARSkeleton.JointName(rawValue: joint)) {
                        node.simdTransform = t
                    }
                }
            }
        }
    }
}
