import os
import SwiftUI
import Vision
import VisionKit

/// Live barcode camera (VisionKit). Reports every EAN-13 / EAN-8 / UPC-E code that comes into view;
/// UPC-A arrives as EAN-13. Check `BarcodeCameraView.isUsable` before showing it.
struct BarcodeCameraView: UIViewControllerRepresentable {
    /// Paused while a sheet is up, so the same package is not scanned again behind it.
    let isActive: Bool
    let onCode: (String) -> Void

    @MainActor static var isSupported: Bool { DataScannerViewController.isSupported }
    /// Supported and the camera may be used (permission given, not restricted).
    @MainActor static var isUsable: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean13, .ean8, .upce])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onCode = onCode
        if isActive, !scanner.isScanning {
            do {
                try scanner.startScanning()
            } catch {
                context.coordinator.reportStartFailure(error)
            }
        } else if !isActive, scanner.isScanning {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCode: onCode)
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var onCode: (String) -> Void

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didAdd addedItems: [RecognizedItem],
            allItems: [RecognizedItem]
        ) {
            for item in addedItems {
                if case let .barcode(barcode) = item, let payload = barcode.payloadStringValue {
                    onCode(payload)
                }
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case let .barcode(barcode) = item, let payload = barcode.payloadStringValue {
                onCode(payload)
            }
        }

        func reportStartFailure(_ error: Error) {
            barcodeCameraLogger.error("Scanner start failed: \(String(describing: error), privacy: .private)")
        }
    }
}

private let barcodeCameraLogger = Logger(subsystem: "com.neyesem.app", category: "BarcodeCamera")
