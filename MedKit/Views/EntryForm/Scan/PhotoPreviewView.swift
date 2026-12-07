//
//  PhotoPreviewView.swift
//  MedKit
//
//  Created by Rishik Dev on 15/06/26.
//

import SwiftUI
#if targetEnvironment(simulator)
import SimulatorCameraService
#else
import DeviceCameraService
#endif

struct PhotoPreviewView: View {
    let cameraService: CameraService
    let photo: UIImage
    let dismissButtonAction: () -> Void
    /// Clears the photo after a successful scan without restarting the camera, since the form is about to be shown.
    var scanCompletedAction: (() -> Void)? = nil

    @Environment(NavigationRouter.self) private var router
    @Environment(\.cameraScreen) private var cameraScreen
    @State private var geminiManager: GeminiManager = .init()
    @State private var shouldDisableView: Bool = false
    @State private var showAlert: Bool = false
    
    var body: some View {
        ZStack {
            ZoomablePhotoView(photo: photo)
             
            if (geminiManager.analysisStatus == .loading) {
                loadingView
            }
        }
        .disabled(shouldDisableView)
        .onChange(of: geminiManager.analysisStatus) { oldValue, newValue in
            switch newValue {
            case .reset:
                shouldDisableView = false
            case .loading:
                shouldDisableView = true
            case .success:
                if let cMedicineModel = geminiManager.medicine {
                    let medicine = Medicine(fromCodable: cMedicineModel)
                    geminiManager.analysisStatus = .reset
                    // Restarting the camera here would race with it being stopped as the form appears;
                    // the camera screen restarts it itself when the user navigates back.
                    (scanCompletedAction ?? dismissButtonAction)()
                    // Close the full-screen camera and open the scanned medicine in the detail column.
                    cameraScreen?.close()
                    router.show(.medicineForm(for: medicine))
                }
            case .failure:
                showAlert.toggle()
            }
        }
        .alert("Analysis failed", isPresented: $showAlert) {
            Button("Dismiss") {
                geminiManager.analysisStatus = .reset
            }
        } message: {
            Text(geminiManager.errorMessage)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: dismissButtonAction) {
                    Label("Cancel", systemImage: "xmark")
                }
                .disabled(shouldDisableView)
            }
            
            ToolbarItem(placement: .confirmationAction) {
                Button("Analyse") {
                    geminiManager.analyseImage(photo)
                }
                .disabled(shouldDisableView)
            }
        }
        .onAppear {
            cameraService.stopCamera()
        }
        .navigationBarBackButtonHidden()
        .ignoresSafeArea()
    }
    
    private var loadingView: some View {
        VStack {
            ProgressView()
            Text("Analysing")
        }
        .padding()
        .tint(.primary)
        .background(.ultraThinMaterial)
        .clipShape(.rect(cornerRadius: 8))
    }
}

#Preview {
    NavigationStack {
        PhotoPreviewView(
            cameraService: CameraService(),
            photo: UIImage()
        ) {
            print("Dismiss")
        }
        .environment(NavigationRouter())
    }
}
