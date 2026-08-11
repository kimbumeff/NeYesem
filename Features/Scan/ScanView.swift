// Importers/Callers: MainTabView.swift (Scan tab calls ScanView), HomeView.swift (Quick action button for Scan)
// Affected API: SwiftUI, FirebaseFunctions, FirebaseFirestore, Vision, UIKit, Combine, OpenFoodFactsService
// Data Schemas: ScanResult, OpenFoodFactsProduct, Nutriments
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

import SwiftUI
import FirebaseFunctions
import FirebaseFirestore
import Vision
import UIKit
import Combine

struct ScanView: View {
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var viewModel: ScanViewModel

    init(viewModel: ScanViewModel? = nil) {
        _viewModel = StateObject(wrappedValue: viewModel ?? ScanViewModel(authManager: authManager))
    }

    var body: some View {
        NavigationView {
            VStack(spacing: AppSpacing.large) {
                if viewModel.isProcessing {
                    ProgressView("İşleniyor...")
                        .progressViewStyle(CircularProgressViewStyle(tint: AppColor.primary))
                        .scaleEffect(1.5)
                        .animation(.easeInOut(duration: 0.3), value: viewModel.isProcessing)
                        .accessibilityIdentifier("progress_processing")
                }

                Button(action: {
                    viewModel.presentImagePicker()
                }) {
                    Label("Galeriden Seç", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.primary)
                .accessibilityLabel("Galeriden görsel seç")
                .accessibilityHint("Fotoğraf kütüphanésinden bir görsele ürün tanıma uygular")
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: !viewModel.isProcessing)
                .accessibilityIdentifier("button_gallery_picker")

                Button(action: {
                    viewModel.presentBarcodeScanner()
                }) {
                    Label("Kameradan Çek", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.secondary)
                .accessibilityLabel("Kamera ile fotoğraf çek")
                .accessibilityHint("Kamerayı açarak barkod okutur")
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: !viewModel.isProcessing)
                .accessibilityIdentifier("button_camera")

                Button(action: {
                    viewModel.presentBarcodeScanner()
                }) {
                    Label("Barkod Tara", systemImage: "barcode")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.tertiary)
                .accessibilityLabel("Barkod tarama modunu başlat")
                .accessibilityHint("Kamerayı kullanarak barkod okur")
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: !viewModel.isProcessing)
                .accessibilityIdentifier("button_barcode_scanner")

                Spacer()
            }
            .padding()
            .animation(.easeInOut(duration: 0.3), value: viewModel.isProcessing)
            .navigationTitle("Tarama")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(AppColor.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .sheet(isPresented: $viewModel.isShowingImagePicker) {
                ImagePicker(sourceType: viewModel.sourceType) { image in
                    if let image = image {
                        if viewModel.sourceType == .camera {
                            viewModel.processBarcode(image)
                        } else {
                            viewModel.processImage(image)
                        }
                    }
                }
                .transition(.move(edge: .bottom))
            }
            .sheet(isPresented: $viewModel.isShowingReview) {
                if let firstResult = viewModel.visionResults.first {
                    VStack(spacing: AppSpacing.medium) {
                        // Product image if available from OpenFoodFacts
                        if let product = firstResult.openFoodFactsProduct,
                           let imageUrl = product.imageURL {
                            AsyncImage(url: imageUrl) { phase in
                                switch phase {
                                case .empty:
                                    ProgressView()
                                        .frame(height: 200)
                                case .success(let image):
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(height: 200)
                                        .cornerRadius(AppRadius.medium)
                                case .failure:
                                    Image(systemName: "photo")
                                        .font(.system(size: 60))
                                        .foregroundColor(AppColor.secondaryLabel)
                                        .frame(height: 200)
                                @unknown default:
                                    EmptyView()
                                }
                            }
                            .accessibilityLabel("\(product.displayName) ürün görseli")
                        }

                        Text(firstResult.title)
                            .font(AppFont.title2)
                            .bold()
                            .foregroundColor(AppColor.label)

                        if let summary = firstResult.summary {
                            Text(summary)
                                .font(AppFont.body)
                                .foregroundColor(AppColor.secondaryLabel)
                        }

                        // Show nutrition info if available
                        if let nutrition = firstResult.nutritionInfo {
                            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                                if let calories = nutrition.energyKcal {
                                    HStack {
                                        Text("Kalori")
                                            .font(AppFont.caption1)
                                            .foregroundColor(AppColor.secondaryLabel)
                                        Spacer()
                                        Text("\(calories, specifier: "%.0f") kcal")
                                            .font(AppFont.caption1)
                                            .fontWeight(.semibold)
                                    }
                                }
                                if let protein = nutrition.proteins, protein > 0 {
                                    HStack {
                                        Text("Protein")
                                            .font(AppFont.caption1)
                                            .foregroundColor(AppColor.secondaryLabel)
                                        Spacer()
                                        Text("\(protein, specifier: "%.1f") g")
                                            .font(AppFont.caption1)
                                            .fontWeight(.semibold)
                                    }
                                }
                                if let fat = nutrition.fat, fat > 0 {
                                    HStack {
                                        Text("Yağ")
                                            .font(AppFont.caption1)
                                            .foregroundColor(AppColor.secondaryLabel)
                                        Spacer()
                                        Text("\(fat, specifier: "%.1f") g")
                                            .font(AppFont.caption1)
                                            .fontWeight(.semibold)
                                    }
                                }
                                if let carbs = nutrition.carbohydrates, carbs > 0 {
                                    HStack {
                                        Text("Karbonhidrat")
                                            .font(AppFont.caption1)
                                            .foregroundColor(AppColor.secondaryLabel)
                                        Spacer()
                                        Text("\(carbs, specifier: "%.1f") g")
                                            .font(AppFont.caption1)
                                            .fontWeight(.semibold)
                                    }
                                }
                            }
                            .padding()
                            .background(AppColor.secondaryBackground)
                            .cornerRadius(AppRadius.medium)
                        }

                        // Show allergens if available
                        if let allergens = firstResult.allergens, !allergens.isEmpty {
                            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                                Text("Alerjenler")
                                    .font(AppFont.caption1)
                                    .foregroundColor(AppColor.quaternary)
                                FlowLayout {
                                    ForEach(allergens, id: \.self) { allergen in
                                        Text(allergen)
                                            .font(AppFont.caption2)
                                            .padding(.horizontal, AppSpacing.xSmall)
                                            .padding(.vertical, AppSpacing.xxxSmall)
                                            .background(AppColor.quaternary.opacity(0.2))
                                            .foregroundColor(AppColor.quaternary)
                                            .cornerRadius(AppRadius.xxxSmall)
                                    }
                                }
                                .frame(height: 30)
                            }
                            .padding()
                            .background(AppColor.secondaryBackground)
                            .cornerRadius(AppRadius.medium)
                        }

                        // Show nutrition grade if available
                        if let product = firstResult.openFoodFactsProduct {
                            if let grade = product.nutritionGrades, !grade.isEmpty {
                                HStack(spacing: AppSpacing.small) {
                                    Image(systemName: "star.fill")
                                        .foregroundColor(.yellow)
                                    Text("Besin Değeri Notu: \(grade.uppercased())")
                                        .font(AppFont.caption1)
                                        .foregroundColor(AppColor.label)
                                }
                                .padding()
                                .background(AppColor.secondaryBackground)
                                .cornerRadius(AppRadius.medium)
                            }

                            if let novaGroup = product.novaGroup, novaGroup > 0 {
                                HStack(spacing: AppSpacing.small) {
                                    Image(systemName: "chart.bar.fill")
                                        .foregroundColor(novaGroup <= 2 ? AppColor.secondary : (novaGroup == 3 ? AppColor.tertiary : AppColor.quaternary))
                                    Text("NOVA Grubu: \(novaGroup)")
                                        .font(AppFont.caption1)
                                        .foregroundColor(AppColor.label)
                                }
                                .padding()
                                .background(AppColor.secondaryBackground)
                                .cornerRadius(AppRadius.medium)
                            }
                        }

                        Button("Envantere Ekle") {
                            viewModel.addToInventory(firstResult)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppColor.primary)
                        .accessibilityLabel("Seçili ürünü envantere ekle")
                        .accessibilityIdentifier("button_add_to_inventory")

                        Button("İptal", role: .cancel) {
                            viewModel.reset()
                        }
                        .accessibilityLabel("İptal et")
                        .accessibilityIdentifier("button_cancel_review")
                    }
                    .padding()
                    .background(AppColor.background)
                }
            }
            .alert(item: $viewModel.errorMessage) { message in
                Alert(title: Text("Hata"), message: Text(message), dismissButton: .default(Text("Tamam")))
            }
            .onChange(of: viewModel.barcodeResult) { newValue in
                // Show barcode result in a sheet
            }
            .accentColor(AppColor.primary)
        }
        .accentColor(AppColor.primary)
        .accessibilityIdentifier("screen_scan")
    }

    // Simple ImagePicker wrapper struct
    struct ImagePicker: UIViewControllerRepresentable {
        var sourceType: UIImagePickerController.SourceType
        var completion: (UIImage?) -> Void

        func makeCoordinator() -> Coordinator {
            Coordinator(self)
        }

        func makeUIViewController(context: Context) -> UIImagePickerController {
            let picker = UIImagePickerController()
            picker.sourceType = sourceType
            picker.delegate = context.coordinator
            return picker
        }

        func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) { }

        class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
            let parent: ImagePicker

            init(_ parent: ImagePicker) {
                self.parent = parent
            }

            func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
                if let image = info[.originalImage] as? UIImage {
                    parent.completion(image)
                }
                picker.dismiss(animated: true)
            }

            func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
                parent.completion(nil)
                picker.dismiss(animated: true)
            }
        }
    }
}