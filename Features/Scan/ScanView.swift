import SwiftUI
import FirebaseStorage
import FirebaseFunctions

struct ScanView: View {
    @State private var isShowingImagePicker = false
    @State private var selectedImages: [UIImage] = []
    @State private var isUploading = false
    @State private var uploadError: String? = nil
    @State private var scanResults: [ScanResult] = []
    @State private var showingReview = false

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Button(action: {
                    isShowingImagePicker = true
                }) {
                    HStack {
                        Image(systemName: "camera.fill")
                        Text("Fotoğraf Çek veya Seç")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.green)
                    .cornerRadius(10)
                }
                .padding(.horizontal)

                if !selectedImages.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(selectedImages.indices, id: \.self) { index in
                                Image(uiImage: selectedImages[index])
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 100, height: 100)
                                    .cornerRadius(8)
                            }
                        }
                        .padding(.horizontal)
                    }
                }

                Button(action: {
                    processScan()
                }) {
                    HStack {
                        Image(systemName: "wand.and.stars")
                        Text("Tarama Başlat")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(selectedImages.isEmpty || isUploading ? Color.gray : Color.blue)
                    .cornerRadius(10)
                }
                .padding(.horizontal)
                .disabled(selectedImages.isEmpty || isUploading)

                if isUploading {
                    ProgressView("Yükleniyor ve işleniyor...")
                        .padding()
                }

                if let error = uploadError {
                    Text("Hata: \(error)")
                        .foregroundColor(.red)
                        .padding()
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Tarama")
            .sheet(isPresented: $isShowingImagePicker) {
                ImagePicker(images: $selectedImages)
            }
            .sheet(isPresented: $showingReview) {
                ScanReviewView(results: scanResults) { confirmedResults in
                    // Add confirmed results to inventory
                    addToInventory(items: confirmedResults)
                    showingReview = false
                }
            }
        }
    }

    private func processScan() {
        guard let image = selectedImages.first else { return }
        isUploading = true
        uploadError = nil
        ScanService.shared.uploadImage(image) { result in
            switch result {
            case .failure(let error):
                self.uploadError = error.localizedDescription
                self.isUploading = false
            case .success(let url):
                self.callVisionFunction(with: url)
            }
        }
    }

    private func callVisionFunction(with url: URL) {
        ScanService.shared.callVisionFunction(with: url) { result in
            switch result {
            case .failure(let error):
                self.uploadError = error.localizedDescription
                self.isUploading = false
            case .success(_):
                // For demo, produce mock scan results
                self.scanResults = [
                    ScanResult(name: "Domates", normalizedName: "domates", quantity: 2, unit: "adet", brand: nil, confidence: 0.95),
                    ScanResult(name: "Peynir", normalizedName: "peynir", quantity: 200, unit: "gram", brand: "Pınar", confidence: 0.88),
                    ScanResult(name: "Salatalık", normalizedName: "salatalık", quantity: 1, unit: "adet", brand: nil, confidence: 0.92)
                ]
                self.isUploading = false
                self.showingReview = true
            }
        }
    }

    private func addToInventory(items: [ScanResult]) {
        // Add confirmed items to inventory via Firebase/Firestore
        // This would typically involve calling a view model or service
        print("Adding \(items.count) items to inventory")
    }
}

struct ScanResult: Identifiable {
    let id = UUID()
    let name: String
    let normalizedName: String
    let quantity: Double?
    let unit: String?
    let brand: String?
    let confidence: Double
}

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var images: [UIImage]

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        picker.sourceType = .photoLibrary
        picker.mediaTypes = ["public.image"]
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            picker.dismiss(animated: true)

            if let image = info[.originalImage] as? UIImage {
                parent.images.append(image)
            }
        }
    }
}

struct ScanReviewView: View {
    let results: [ScanResult]
    let onConfirm: ([ScanResult]) -> Void
    @State private var editedResults: [ScanResult]

    init(results: [ScanResult], onConfirm: @escaping ([ScanResult]) -> Void) {
        self.results = results
        self.onConfirm = onConfirm
        _editedResults = State(initialValue: results)
    }

    var body: some View {
        NavigationView {
            List {
                ForEach($editedResults) { $result in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(result.name)
                                .font(.headline)
                            if let brand = result.brand {
                                Text(brand)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        VStack(alignment: .trailing) {
                            if let quantity = result.quantity, let unit = result.unit {
                                Text("\(quantity, specifier: "%.0f") \(unit)")
                                    .font(.subheadline)
                            } else {
                                Text("Miktar belirsiz")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onDelete(perform: delete)
            }
            .navigationTitle("Tarama Sonuçlarını İncele")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("İptal") {
                        // Dismiss without saving
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Onayla") {
                        onConfirm(editedResults)
                    }
                    .disabled(editedResults.isEmpty)
                }
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        editedResults.remove(atOffsets: offsets)
    }
}