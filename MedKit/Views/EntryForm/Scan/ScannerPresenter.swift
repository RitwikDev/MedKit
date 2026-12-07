//
//  ScannerPresenter.swift
//  MedKit
//
//  Created by Rishik Dev on 07/12/26.
//

import SwiftUI
import UIKit

extension EnvironmentValues {
    /// Closes the full-screen camera. `nil` outside it.
    @Entry var cameraScreen: CameraScreen? = nil
}

/// Lets the camera's views close it by dismissing its view controller directly, rather than relying on
/// the presenting view to re-render. A class compares by identity, so the environment value stays stable.
@MainActor
final class CameraScreen {
    fileprivate weak var controller: CameraHostingController?

    /// `NavigationRouter.isScannerPresented` resets once the camera has gone.
    func close() {
        controller?.dismissCamera()
    }
}

/// Presents the camera full screen from UIKit, so its view controller can ask the system to lock the
/// interface orientation while the camera is showing. SwiftUI's `fullScreenCover` can't express that preference.
struct ScannerPresenter: UIViewControllerRepresentable {
    /// Set `NavigationRouter.isScannerPresented` to present the camera; use `CameraScreen.close()` to close it.
    let isPresented: Bool
    let router: NavigationRouter

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ anchor: UIViewController, context: Context) {
        let coordinator = context.coordinator

        if isPresented, coordinator.controller == nil {
            let screen = CameraScreen()
            let controller = CameraHostingController(rootView: AnyView(
                NavigationStack {
                    CameraAndPhotoPickerView()
                }
                .environment(router)
                .environment(\.cameraScreen, screen)
            ))
            screen.controller = controller
            controller.modalPresentationStyle = .fullScreen
            // Forget the controller only once it has fully gone, so a new one is never presented over it.
            controller.onDismissed = { [weak coordinator, router] in
                coordinator?.controller = nil
                router.isScannerPresented = false
            }
            coordinator.controller = controller
            anchor.present(controller, animated: true)
        } else if !isPresented, let controller = coordinator.controller {
            controller.dismissCamera()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var controller: CameraHostingController?
    }
}

/// Hosts the camera and asks for the interface orientation to stay locked for as long as it's shown,
/// including the photo preview. Releasing the lock and asking for it again isn't reliably honoured.
/// The system only honours it while the app fills the screen, and may still rotate the interface
/// (e.g. when an iPhone Duo is folded or unfolded).
final class CameraHostingController: UIHostingController<AnyView> {
    /// Called once the controller has finished being dismissed.
    var onDismissed: (() -> Void)?
    /// Set when closing is requested while the presentation is still animating, which UIKit would ignore.
    private var isDismissPending = false

    override var prefersInterfaceOrientationLocked: Bool {
        true
    }

    func dismissCamera() {
        if isBeingPresented {
            isDismissPending = true
        } else if !isBeingDismissed, presentingViewController != nil {
            dismiss(animated: true)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if isDismissPending {
            isDismissPending = false
            dismiss(animated: true)
        }
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed {
            onDismissed?()
        }
    }
}
