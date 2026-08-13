import Combine
import FirebaseFirestore
import FirebaseAuth
import Speech
import AVFoundation
import Vision

// Importers/Callers: Features/Inventory/InventoryView.swift, MainTabView.swift, Features/AIChef/AIChefViewModel.swift
// Affected API: InventoryServiceProtocol, AuthManager
// Data Schemas: InventoryItem, StorageLocation
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

@MainActor
final class InventoryViewModel: ObservableObject {
    @Published private(set) var items: [InventoryItem] = []

    private var listener: ListenerRegistration?
    private let inventoryService: InventoryServiceProtocol
    private let authManager: AuthManager
    private var authListener: AnyCancellable?

    // MARK: Speech Recognition
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    init(authManager: AuthManager, inventoryService: InventoryServiceProtocol = InventoryService()) {
        self.authManager = authManager
        self.inventoryService = inventoryService
        setupAuthListener()
        setupSpeechRecognizer()
    }

    deinit {
        listener?.remove()
        authListener?.cancel()
        stopSpeechRecognition()
    }

    // MARK: - Listener Lifecycle Control

    /// Start listening to inventory changes (called on view appear)
    public func startListeningIfNeeded() {
        guard listener == nil, let user = authManager.currentUser, !user.uid.isEmpty else { return }
        startListening(userId: user.uid)
    }

    /// Stop listening to inventory changes (called on view disappear)
    public func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: Auth Listener
    private func setupAuthListener() {
        authListener = authManager.$currentUser
            .sink { [weak self] user in
                self?.handleUserChange(user)
            }
    }

    private func handleUserChange(_ user: User?) {
        listener?.remove()
        if let user = user, !user.uid.isEmpty {
            startListening(userId: user.uid)
        } else {
            // No user signed in, listen to all items (or handle as needed)
            startListening(userId: nil)
        }
    }

    // MARK: Firestore Listener via Service
    func startListening(userId: String?) {
        listener = inventoryService.listenToItems(userId: userId) { [weak self] result in
            switch result {
            case .success(let items):
                self?.items = items
            case .failure(let error):
                print("Error listening to Firestore: \(error)")
            }
        }
    }

    func enablePersistence() {
        let settings = FirestoreSettings()
        settings.isPersistenceEnabled = true
        Firestore.firestore().settings = settings
        print("Firestore persistence enabled")
    }

    func addItem(_ item: InventoryItem) {
        guard let userId = authManager.currentUser?.uid, !userId.isEmpty else {
            print("No user ID")
            return
        }

        // Check for duplicate (same normalizedName and ownerId) before adding
        let isDuplicate = items.contains { existingItem in
            existingItem.normalizedName == item.normalizedName &&
                existingItem.ownerId == userId
        }

        if isDuplicate {
            print("Duplicate item detected: \(item.displayName)")
            // Optionally, show an alert to the user
            return
        }

        // Add locally; also persist to Firestore
        var itemWithOwner = item
        itemWithOwner.ownerId = userId
        itemWithOwner.createdBy = authManager.currentUser?.email ?? "unknown"
        items.append(itemWithOwner)
        items.sort { $0.displayName < $1.displayName }

        // Persist to Firestore
        inventoryService.addItem(itemWithOwner) { [weak self] result in
            switch result {
            case .failure(let error):
                print("Error adding item: \(error)")
                // If there was an error, we should remove the item from the local array to keep in sync
                if let index = self?.items.firstIndex(where: { $0.id == itemWithOwner.id }) {
                    self?.items.remove(at: index)
                }
            case .success:
                print("Item added successfully")
            }
        }
    }

    func addItems(_ items: [InventoryItem]) {
        guard let userId = authManager.currentUser?.uid, !userId.isEmpty else {
            print("No user ID")
            return
        }

        // Batch add items
        var itemsWithOwner = items
        for i in 0..<itemsWithOwner.count {
            itemsWithOwner[i].ownerId = userId
            itemsWithOwner[i].createdBy = authManager.currentUser?.email ?? "unknown"
        }

        inventoryService.addItems(itemsWithOwner) { [weak self] result in
            switch result {
            case .failure(let error):
                print("Error committing batch: \(error)")
            case .success:
                print("Batch commit successful")
                // Update local items
                self?.items.append(contentsOf: itemsWithOwner)
                self?.items.sort { $0.displayName < $1.displayName }
            }
        }
    }

    func updateItem(_ item: InventoryItem) {
        guard let documentID = item.documentID else {
            print("No document ID for item")
            return
        }

        var itemToUpdate = item
        if itemToUpdate.ownerId.isEmpty {
            itemToUpdate.ownerId = authManager.currentUser?.uid ?? ""
        }
        if itemToUpdate.createdBy.isEmpty {
            itemToUpdate.createdBy = authManager.currentUser?.email ?? "unknown"
        }
        itemToUpdate.updatedAt = Date()

        inventoryService.updateItem(itemToUpdate) { [weak self] result in
            switch result {
            case .failure(let error):
                print("Error updating item: \(error)")
            case .success:
                print("Item updated successfully")
                // Update local item - items are value types, so we need to replace
                if let index = self?.items.firstIndex(where: { $0.id == itemToUpdate.id }) {
                    self?.items[index] = itemToUpdate
                }
            }
        }
    }

    func deleteItem(at offsets: IndexSet) {
        // Remove locally; also delete from Firestore if needed
        offsets.forEach { index in
            let item = items[index]
            guard let documentID = item.documentID else {
                print("No document ID for item, cannot delete from Firestore")
                // We'll still remove locally
                items.remove(atOffsets: IndexSet(integer: index))
                return
            }

            // Delete from Firestore
            inventoryService.deleteItem(id: documentID) { result in
                switch result {
                case .failure(let error):
                    print("Error removing item: \(error)")
                case .success:
                    print("Item successfully removed!")
                }
            }
        }
        items.remove(atOffsets: offsets)
    }

    // MARK: Filtering and Sorting (as per task 1)
    /// Filters items by barcode (exact match)
    func filterByBarcode(_ barcode: String) -> [InventoryItem] {
        return items.filter { $0.barcode?.lowercased() == barcode.lowercased() }
    }

    /// Sorts items by storage location (pantry, fridge, freezer) and then by name
    func sortByStorageLocation() -> [InventoryItem] {
        let order: [StorageLocation] = [.pantry, .fridge, .freezer]
        return items.sorted { lhs, rhs in
            let lIdx = lhs.storageLocation.flatMap { order.firstIndex(of: $0) } ?? Int.max
            let rIdx = rhs.storageLocation.flatMap { order.firstIndex(of: $0) } ?? Int.max
            if lIdx != rIdx {
                return lIdx < rIdx
            }
            return lhs.displayName < rhs.displayName
        }
    }

    // MARK: Voice Input
    func startVoiceInput(completion: @escaping (String?) -> Void) {
        // Request authorization if not already granted
        SFSpeechRecognizer.requestAuthorization { authStatus in
            DispatchQueue.main.async {
                if authStatus == .authorized {
                    self.startSpeechRecognition(completion: completion)
                } else {
                    print("Speech recognition authorization denied")
                    completion(nil)
                }
            }
        }
    }

    private func startSpeechRecognition(completion: @escaping (String?) -> Void) {
        // Cancel any previous task
        self.recognitionTask?.cancel()
        self.recognitionTask = nil

        // Configure audio session
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            print("Audio session properties weren't set because of an error: \(error)")
            completion(nil)
            return
        }

        // Create recognition request
        self.recognitionRequest = SFSpeechAudioBufferRecognitionRequest()

        guard let recognitionRequest = self.recognitionRequest else {
            print("Unable to create a SFSpeechAudioBufferRecognitionRequest object")
            completion(nil)
            return
        }

        // Configure request so that results are returned before audio recording is finished
        recognitionRequest.shouldReportPartialResults = true

        // Create recognition task
        // Use dynamic locale based on user's preferred language
        let preferredLanguage = Locale.preferredLanguages.first ?? "tr"
        self.speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: preferredLanguage))
        guard let recognitionTask = self.speechRecognizer?.recognitionTask(with: recognitionRequest) { result, error in
            var isFinal = false

            if let result = result {
                // Return the best transcription
                let transcribedString = result.bestTranscription.formattedString
                // For demo, we return after first final result; you can adjust logic
                isFinal = result.isFinal
                if isFinal {
                    self.stopSpeechRecognition()
                    DispatchQueue.main.async {
                        completion(transcribedString)
                    }
                }
            } else if let error = error {
                print("Speech recognition error: \(error)")
                self.stopSpeechRecognition()
                DispatchQueue.main.async {
                    completion(nil)
                }
            }
        } else {
            print("Unable to create a recognition task")
            completion(nil)
            return
        }
        self.recognitionTask = recognitionTask

        // Configure audio input
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            self.recognitionRequest?.append(buffer)
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            print("Audio engine couldn't start because of an error: \(error)")
            self.stopSpeechRecognition()
            completion(nil)
        }
    }

    private func stopSpeechRecognition() {
        self.audioEngine.stop()
        self.audioEngine.inputNode.removeTap(onBus: 0)

        self.recognitionRequest?.endAudio()
        self.recognitionRequest = nil

        self.recognitionTask?.cancel()
        self.recognitionTask = nil
    }

    // MARK: Barcode Scanning
    /// Scans a UIImage for barcodes and returns the first payload string found.
    /// - Parameters:
    ///   - image: The image to scan.
    ///   - completion: Callback with the barcode string or nil if none found or error.
    func scanBarcode(from image: UIImage, completion: @escaping (String?) -> Void) {
        guard let ciImage = CIImage(image: image) else {
            print("Failed to create CIImage from UIImage")
            DispatchQueue.main.async { completion(nil) }
            return
        }

        let request = VNDetectBarcodesRequest { request, error in
            DispatchQueue.main.async {
                if let error = error {
                    print("Barcode detection error: \(error)")
                    completion(nil)
                    return
                }

                guard let results = request.results as? [VNBarcodeObservation],
                      let first = results.first,
                      let payload = first.payloadStringValue else {
                    completion(nil)
                    return
                }
                completion(payload)
            }
        }

        let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            print("Failed to perform barcode detection: \(error)")
            DispatchQueue.main.async { completion(nil) }
        }
    }
}
