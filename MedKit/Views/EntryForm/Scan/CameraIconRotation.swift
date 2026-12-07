//
//  CameraIconRotation.swift
//  MedKit
//
//  Created by Rishik Dev on 07/12/26.
//

import AVFoundation
import SwiftUI

/// Keeps the camera controls' icons upright while the camera layout stays locked, like the Camera app.
///
/// A rotation coordinator follows how the device is physically held. The icons turn by however far the
/// device has rotated since the layout was last upright, which is when it last rotated with the device.
@MainActor
@Observable
final class CameraIconRotation {
    /// The clockwise rotation to apply to the icons.
    private(set) var angle: Angle = .zero

    @ObservationIgnored private var coordinator: AVCaptureDevice.RotationCoordinator?
    @ObservationIgnored private var observation: NSKeyValueObservation?
    /// The coordinator's capture angle when the layout was last upright.
    @ObservationIgnored private var baseline: CGFloat?
    /// The unwrapped angle in degrees, so animations always take the short way round.
    @ObservationIgnored private var degrees: CGFloat = 0

    func start() {
        // Only the device's physical rotation is needed, so the back camera works for either lens in use.
        // There is no camera in the simulator, so the icons stay as they are there.
        guard coordinator == nil,
              let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else { return }

        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        self.coordinator = coordinator
        baseline = coordinator.videoRotationAngleForHorizonLevelCapture

        // The coordinator delivers its updates on the main queue.
        observation = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: .new) { [weak self] _, change in
            guard let captureAngle = change.newValue else { return }
            MainActor.assumeIsolated { self?.update(captureAngle: captureAngle) }
        }
    }

    func stop() {
        observation?.invalidate()
        observation = nil
        coordinator = nil
    }

    /// Call when the layout itself rotates (the orientation lock wasn't held), which makes it upright again.
    func layoutDidRotate() {
        guard let coordinator else { return }
        baseline = coordinator.videoRotationAngleForHorizonLevelCapture
        rotate(to: 0)
    }

    private func update(captureAngle: CGFloat) {
        guard let baseline else { return }
        // Turning the device anticlockwise lowers the capture angle, so the icons turn clockwise to compensate.
        rotate(to: baseline - captureAngle)
    }

    private func rotate(to target: CGFloat) {
        // Move by the shortest difference, so a change of 270° turns -90° instead.
        var delta = (target - degrees).truncatingRemainder(dividingBy: 360)
        if delta > 180 {
            delta -= 360
        } else if delta < -180 {
            delta += 360
        }
        degrees += delta

        withAnimation(.snappy) {
            angle = .degrees(degrees)
        }
    }
}
