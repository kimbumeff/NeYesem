import Foundation

@main
struct LinkTests {
    @MainActor static func main() async throws {
        typealias Link = PurchaseLink
        let a = Link.Session(uid: "A", generation: UUID(), environment: .sandbox)
        let b = Link.Session(uid: "B", generation: UUID(), environment: .sandbox)
        let again = Link.Session(uid: "A", generation: UUID(), environment: .sandbox)
        let id = UUID()
        let good = Link.ServerReply(uid: "A", environment: .sandbox, token: id.uuidString)
        var session: Link.Session? = a
        var calls = 0
        var count = 0
        func expect(_ ok: Bool) { precondition(ok); count += 1 }
        @MainActor func prepare(_ response: Link.ServerReply?, change: Link.Session?) async throws -> Link.Binding {
            try await Link.prepare(session: a, current: {session}) {
                calls += 1
                session = change
                guard let response else { throw URLError(.timedOut) }
                return response
            }
        }
        for other in [nil, b, again] {
            session = other
            expect((try? await prepare(good, change: a)) == nil)
        }
        expect(calls == 0)
        for other in [nil, b, again] {
            session = a
            expect((try? await prepare(good, change: other)) == nil)
        }
        session = a
        for bad: Link.ServerReply? in [nil, .init(uid:"B",environment:.sandbox,token:id.uuidString),
            .init(uid:"A",environment:.production,token:id.uuidString),
            .init(uid:"A",environment:.sandbox,token:"invalid"),
            .init(uid:"A",environment:.sandbox,token:"00000000-0000-0000-0000-000000000000")] {
            expect((try? await prepare(bad, change: a)) == nil)
        }
        let link = try await prepare(good, change: a)
        expect(try Link.check(link,current:a) == id)
        @MainActor func permits(_ active: Link.Session?, _ token: UUID?, _ env: Link.Environment = .sandbox, _ own: Bool = true) -> Bool {
            Link.permitsProof(link,current:active,token:token,environment:env,directlyPurchased:own)
        }
        expect(permits(a,id))
        expect(!permits(nil,id))
        expect(!permits(b,id))
        expect(!permits(again,id))
        expect(!permits(a,nil))
        expect(!permits(a,UUID()))
        expect(!permits(a,id,.production))
        expect(!permits(a,id,.sandbox,false))
        expect(calls == 9)
        let wire = try JSONDecoder().decode(Link.ServerReply.self, from: Data("""
        {"uid":"A","environment":"Sandbox","token":"\(id.uuidString)"}
        """.utf8))
        expect(wire.environment == .sandbox && wire.token == id.uuidString)
        expect((try? Link.check(link,current:b)) == nil)
        expect((try? Link.check(link,current:again)) == nil)
        let cancelled = Task { @MainActor in
            withUnsafeCurrentTask { $0?.cancel() }
            return (try? Link.check(link,current:a)) == nil
        }
        expect(await cancelled.value)
        precondition(count == 26)
        print("Purchase link cases passed:",count)
    }
}
