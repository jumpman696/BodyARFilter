import UIKit
import SceneKit
import ARKit
import Vision

extension SpatialARManager {
    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let camTransform = frame.camera.transform
        let pixelBuffer = frame.capturedImage
        
        Task { @MainActor in
            var t = matrix_identity_float4x4
            t.columns.3.z = -0.65
            t.columns.3.y = -0.10
            self.menuRoot.simdTransform = simd_mul(camTransform, t)
            
            guard !self.isProcessingHand else { return }
            self.isProcessingHand = true
            
            let req = VNDetectHumanHandPoseRequest()
            req.maximumHandCount = 2
            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
            
            if (try? handler.perform([req])) != nil, let obs = req.results?.first {
                self.handleHand(obs, camTransform: camTransform)
            } else {
                self.handCursorNode.isHidden = true
                self.wasPinching = false
            }
            self.isProcessingHand = false
        }
    }
    
    func handleHand(_ obs: VNHumanHandPoseObservation, camTransform: simd_float4x4) {
        guard let idx = try? obs.recognizedPoint(.indexTip),
              let thm = try? obs.recognizedPoint(.thumbTip),
              idx.confidence > 0.6, thm.confidence > 0.6 else { return }
        
        let pinching = hypot(idx.location.x - thm.location.x, idx.location.y - thm.location.y) (Float((idx.location.x - 0.5) * 0.85), Float((idx.location.y - 0.5) * 0.50), -0.635, 1.0)
        
        handCursorNode.isHidden = false
        handCursorNode.simdTransform = simd_mul(camTransform, local)
        handCursorNode.geometry?.firstMaterial?.diffuse.contents = pinching ? UIColor.green : UIColor.white
        
        var hovered: String? = nil
        for (id, btn) in menuButtons {
            let hit = hypot(handCursorNode.worldPosition.x - btn.worldPosition.x, handCursorNode.worldPosition.y - btn.worldPosition.y) < 0.075
            if hit { hovered = id }
            (btn.geometry as? SCNPlane)?.firstMaterial?.diffuse.contents = renderLabel(titleFor(id), active: hit)
        }
        
        if pinching && !wasPinching, let clicked = hovered { clickMenu(clicked) }
        wasPinching = pinching
    }
}
