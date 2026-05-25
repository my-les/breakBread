import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

/// Rescan / upload from review when the line list is empty (mirrors `ReceiptCaptureView` pickers + OCR).
struct ReceiptRescanSheet: View {
    @Environment(SplitFlowViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var imageData: Data?
    @State private var showingCamera = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isProcessing = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var cameraPermission: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var showingFileImporter = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: BBSpacing.md)

                if let data = imageData, !data.isEmpty {
                    receiptPreview(data)
                } else {
                    uploadArea
                }

                Spacer(minLength: BBSpacing.md)

                if imageData != nil {
                    VStack(spacing: BBSpacing.sm) {
                        BBButton(title: "extract line items", isLoading: isProcessing) {
                            Task { await runOCR() }
                        }

                        Button("choose different image") {
                            imageData = nil
                            selectedPhotoItem = nil
                        }
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)
                    }
                    .padding(.horizontal, BBSpacing.lg)
                    .padding(.bottom, BBSpacing.lg)
                } else {
                    Text("pick a receipt image, then extract items")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BBSpacing.lg)
                        .padding(.bottom, BBSpacing.lg)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BBColor.background)
            .navigationTitle("scan receipt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel") {
                        dismiss()
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            #if canImport(UIKit)
            CameraPicker(image: Binding(
                get: { imageData.flatMap { UIImage(data: $0) } },
                set: { imageData = $0?.jpegData(compressionQuality: 0.92) }
            ))
            #else
            EmptyView()
            #endif
        }
        .fileImporter(isPresented: $showingFileImporter, allowedContentTypes: [.image, .pdf]) { result in
            handleFileImport(result)
        }
        .alert("error", isPresented: $showError) {
            Button("ok") {}
        } message: {
            Text(errorMessage)
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            Task {
                guard let newItem else { return }
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    await MainActor.run { imageData = data }
                }
            }
        }
    }

    // MARK: - Upload Area

    private var uploadArea: some View {
        VStack(spacing: BBSpacing.lg) {
            BBCard(padding: BBSpacing.xxl) {
                VStack(spacing: BBSpacing.lg) {
                    Image(systemName: "doc.text.viewfinder")
                        .font(.system(size: 48, weight: .light))
                        .foregroundStyle(BBColor.secondaryText)

                    Text("upload receipt")
                        .font(BBFont.body)
                        .foregroundStyle(BBColor.secondaryText)

                    Text("camera, photos, or file")
                        .font(BBFont.caption)
                        .foregroundStyle(BBColor.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }

            HStack(spacing: BBSpacing.sm) {
                uploadOption(icon: "camera.fill", label: "camera") {
                    requestCameraAndOpen()
                }

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    VStack(spacing: BBSpacing.sm) {
                        Image(systemName: "photo.fill")
                            .font(.system(size: 22))
                        Text("photos")
                            .font(BBFont.caption)
                            .tracking(0.5)
                    }
                    .foregroundStyle(BBColor.primaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 76)
                    .background(BBColor.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
                }

                uploadOption(icon: "doc.fill", label: "file") {
                    showingFileImporter = true
                }
            }
            .padding(.horizontal, BBSpacing.lg)
        }
        .padding(.horizontal, BBSpacing.lg)
    }

    private func uploadOption(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: BBSpacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: 22))
                Text(label)
                    .font(BBFont.caption)
                    .tracking(0.5)
            }
            .foregroundStyle(BBColor.primaryText)
            .frame(maxWidth: .infinity)
            .frame(height: 76)
            .background(BBColor.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: BBRadius.md))
        }
    }

    private func receiptPreview(_ data: Data) -> some View {
        Group {
            #if canImport(UIKit)
            if let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 360)
                    .clipShape(RoundedRectangle(cornerRadius: BBRadius.lg))
                    .padding(.horizontal, BBSpacing.lg)
                    .shadow(color: .black.opacity(0.1), radius: 12, y: 4)
            }
            #endif
        }
    }

    private func requestCameraAndOpen() {
        switch cameraPermission {
        case .authorized:
            showingCamera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    cameraPermission = AVCaptureDevice.authorizationStatus(for: .video)
                    if granted {
                        showingCamera = true
                    }
                }
            }
        case .denied, .restricted:
            errorMessage = "Camera access is denied. Go to Settings > breakbread to enable it."
            showError = true
        @unknown default:
            break
        }
    }

    private func handleFileImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            guard url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }

            if let data = try? Data(contentsOf: url),
               ReceiptImageData.cgImage(from: data) != nil {
                imageData = data
            } else {
                errorMessage = "Could not read this file as an image."
                showError = true
            }
        case .failure:
            break
        }
    }

    private func runOCR() async {
        guard let data = imageData else { return }
        isProcessing = true
        do {
            let result = try await ReceiptOCRPipeline.processReceiptImage(data: data)
            await MainActor.run {
                vm.receiptImageData = data
                vm.applyOCRResult(result)
                if result.lineItems.isEmpty {
                    vm.ocrError = "No line items were found. Try a clearer photo or add items manually."
                }
                isProcessing = false
                dismiss()
            }
        } catch {
            await MainActor.run {
                isProcessing = false
                let message = error.localizedDescription
                vm.ocrError = message
                errorMessage = message
                showError = true
            }
        }
    }
}
