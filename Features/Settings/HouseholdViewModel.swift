import Foundation
import Combine
import FirebaseAuth

// Importers/Callers: Features/Settings/SettingsView.swift (will use HouseholdViewModel)
// Affected API: HouseholdServiceProtocol, Household, HouseholdMember models
// Data Schemas: Household, HouseholdMember, MemberRole
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasını oku. NEXT_SESSION.md dosyasını oku. Kaldığın yerden devam et. Önce PROJECT_STATUS.md ve TODO.md ile mevcut kodu karşılaştır. Eksik veya yarım kalan işleri tespit et. Planı güncelle. Sonra hiçbir soru sormadan çalışmaya devam et.

@MainActor
final class HouseholdViewModel: ObservableObject {
    @Published var currentHousehold: Household?
    @Published var householdMembers: [HouseholdMember] = []
    @Published var userHouseholds: [Household] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let householdService: HouseholdServiceProtocol
    private let authManager: AuthManager
    private var householdListener: ListenerRegistration?
    private var membersListener: ListenerRegistration?
    private var cancellables = Set<AnyCancellable>()

    init(authManager: AuthManager, householdService: HouseholdServiceProtocol = HouseholdService()) {
        self.authManager = authManager
        self.householdService = householdService
        setupAuthListener()
    }

    deinit {
        householdListener?.remove()
        membersListener?.remove()
    }

    private func setupAuthListener() {
        authManager.$currentUser
            .sink { [weak self] user in
                self?.handleUserChange(user)
            }
            .store(in: &cancellables)
    }

    private func handleUserChange(_ user: User?) {
        householdListener?.remove()
        membersListener?.remove()
        currentHousehold = nil
        householdMembers = []

        if let user = user, !user.uid.isEmpty {
            fetchUserHouseholds(userId: user.uid)
        }
    }

    // MARK: - Household Operations

    func createHousehold(name: String) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Hane adı boş olamaz"
            return
        }

        isLoading = true
        errorMessage = nil

        householdService.createHousehold(name: name.trimmingCharacters(in: .whitespacesAndNewlines)) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let household):
                    self?.currentHousehold = household
                    self?.startListeningToHousehold(householdId: household.documentID ?? household.id.uuidString)
                    self?.startListeningToMembers(householdId: household.documentID ?? household.id.uuidString)
                case .failure(let error):
                    self?.errorMessage = "Hane oluşturulamadı: \(error.localizedDescription)"
                }
            }
        }
    }

    func joinHousehold(inviteCode: String) {
        guard !inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Davet kodu boş olamaz"
            return
        }

        isLoading = true
        errorMessage = nil

        householdService.joinHousehold(inviteCode: inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success(let household):
                    self?.currentHousehold = household
                    self?.startListeningToHousehold(householdId: household.documentID ?? household.id.uuidString)
                    self?.startListeningToMembers(householdId: household.documentID ?? household.id.uuidString)
                case .failure(let error):
                    self?.errorMessage = "Haneye katılınamadı: \(error.localizedDescription)"
                }
            }
        }
    }

    func fetchUserHouseholds(userId: String) {
        householdService.fetchUserHouseholds(userId: userId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let households):
                    self?.userHouseholds = households
                    // If user has only one household and no current, auto-select it
                    if self?.currentHousehold == nil, let first = households.first {
                        self?.currentHousehold = first
                        self?.startListeningToHousehold(householdId: first.documentID ?? first.id.uuidString)
                        self?.startListeningToMembers(householdId: first.documentID ?? first.id.uuidString)
                    }
                case .failure(let error):
                    self?.errorMessage = "Haneler yüklenemedi: \(error.localizedDescription)"
                }
            }
        }
    }

    func leaveHousehold() {
        guard let household = currentHousehold,
              let currentUser = authManager.currentUser else {
            errorMessage = "Aktif hane bulunamadı"
            return
        }

        // Only owner can delete, others leave
        if household.isOwner {
            deleteHousehold()
        } else {
            removeCurrentUserFromHousehold()
        }
    }

    private func deleteHousehold() {
        guard let household = currentHousehold else { return }

        isLoading = true
        errorMessage = nil

        householdService.deleteHousehold(householdId: household.documentID ?? household.id.uuidString) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success:
                    self?.currentHousehold = nil
                    self?.householdMembers = []
                    self?.householdListener?.remove()
                    self?.membersListener?.remove()
                case .failure(let error):
                    self?.errorMessage = "Hane silinemedi: \(error.localizedDescription)"
                }
            }
        }
    }

    private func removeCurrentUserFromHousehold() {
        guard let household = currentHousehold,
              let currentUser = authManager.currentUser,
              let member = householdMembers.first(where: { $0.userId == currentUser.uid }) else {
            errorMessage = "Üye bilgisi bulunamadı"
            return
        }

        isLoading = true
        errorMessage = nil

        householdService.removeMember(householdId: household.documentID ?? household.id.uuidString, memberId: member.documentID ?? member.id.uuidString) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success:
                    self?.currentHousehold = nil
                    self?.householdMembers = []
                    self?.householdListener?.remove()
                    self?.membersListener?.remove()
                case .failure(let error):
                    self?.errorMessage = "Hane terk edilemedi: \(error.localizedDescription)"
                }
            }
        }
    }

    func updateHouseholdName(_ name: String) {
        guard var household = currentHousehold else { return }

        household.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        household.updatedAt = Date()

        householdService.updateHousehold(household) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.currentHousehold = household
                case .failure(let error):
                    self?.errorMessage = "Hane güncellenemedi: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Member Operations

    func inviteMember(email: String, role: MemberRole) {
        guard let household = currentHousehold else {
            errorMessage = "Aktif hane bulunamadı"
            return
        }

        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "E-posta boş olamaz"
            return
        }

        isLoading = true
        errorMessage = nil

        householdService.inviteMember(householdId: household.documentID ?? household.id.uuidString, email: email.trimmingCharacters(in: .whitespacesAndNewlines), role: role) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .success:
                    // Member added, listener will update the list
                    break
                case .failure(let error):
                    self?.errorMessage = "Üye davet edilemedi: \(error.localizedDescription)"
                }
            }
        }
    }

    func removeMember(_ member: HouseholdMember) {
        guard let household = currentHousehold else { return }

        isLoading = true
        errorMessage = nil

        householdService.removeMember(householdId: household.documentID ?? household.id.uuidString, memberId: member.documentID ?? member.id.uuidString) { [weak self] result in
            DispatchQueue.main.async {
                self?.isLoading = false
                switch result {
                case .failure(let error):
                    self?.errorMessage = "Üye kaldırılamadı: \(error.localizedDescription)"
                case .success:
                    // Listener will update
                    break
                }
            }
        }
    }

    func updateMemberRole(_ member: HouseholdMember, role: MemberRole) {
        guard let household = currentHousehold else { return }

        householdService.updateMemberRole(householdId: household.documentID ?? household.id.uuidString, memberId: member.documentID ?? member.id.uuidString, role: role) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .failure(let error):
                    self?.errorMessage = "Rol güncellenemedi: \(error.localizedDescription)"
                case .success:
                    break
                }
            }
        }
    }

    // MARK: - Real-time Listeners

    private func startListeningToHousehold(householdId: String) {
        householdListener = householdService.listenToHousehold(householdId: householdId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let household):
                    self?.currentHousehold = household
                case .failure(let error):
                    self?.errorMessage = "Hane dinlenirken hata: \(error.localizedDescription)"
                }
            }
        }
    }

    private func startListeningToMembers(householdId: String) {
        membersListener = householdService.listenToHouseholdMembers(householdId: householdId) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let members):
                    self?.householdMembers = members
                case .failure(let error):
                    self?.errorMessage = "Üyeler dinlenirken hata: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Helpers

    var inviteCode: String {
        currentHousehold?.inviteCode ?? ""
    }

    var isOwner: Bool {
        currentHousehold?.isOwner ?? false
    }

    var currentUserRole: MemberRole {
        guard let currentUser = authManager.currentUser,
              let member = householdMembers.first(where: { $0.userId == currentUser.uid }) else {
            return .member
        }
        return member.role
    }

    var canManageMembers: Bool {
        currentUserRole == .owner || currentUserRole == .admin
    }

    func clearError() {
        errorMessage = nil
    }

    // MARK: - Listener Lifecycle Control

    /// Start listening to household changes (called on view appear)
    public func startListeningIfNeeded() {
        guard let user = authManager.currentUser, !user.uid.isEmpty else { return }
        if householdListener == nil || membersListener == nil {
            fetchUserHouseholds(userId: user.uid)
        }
    }

    /// Stop listening to household changes (called on view disappear)
    public func stopListening() {
        householdListener?.remove()
        householdListener = nil
        membersListener?.remove()
        membersListener = nil
    }
}