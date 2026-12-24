import AppIntents
import Foundation

/// A person in a breakbread party, resolvable by the assistant when adding people or assigning items.
struct PartyMemberEntity: AppEntity {
    static var typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Person",
        numericFormat: "\(placeholder: .int) people"
    )

    static var defaultQuery = PartyMemberEntityQuery()

    var id: UUID
    var name: String
    var venmoUsername: String?
    var cashAppUsername: String?
    var isCurrentUser: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: subtitleText.map { LocalizedStringResource(stringLiteral: $0) },
            image: .init(systemName: isCurrentUser ? "person.crop.circle.fill" : "person.crop.circle")
        )
    }

    private var subtitleText: String? {
        if let venmoUsername, !venmoUsername.isEmpty {
            return "@\(venmoUsername)"
        }
        if let cashAppUsername, !cashAppUsername.isEmpty {
            return "$\(cashAppUsername)"
        }
        return isCurrentUser ? "You" : nil
    }

    init(from member: PartyMember) {
        id = member.id
        name = member.name
        venmoUsername = member.venmoUsername
        cashAppUsername = member.cashAppUsername
        isCurrentUser = member.isCurrentUser
    }

    func asPartyMember() -> PartyMember {
        PartyMember(
            id: id,
            name: name,
            venmoUsername: venmoUsername,
            cashAppUsername: cashAppUsername,
            isCurrentUser: isCurrentUser
        )
    }
}

struct PartyMemberEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [PartyMemberEntity] {
        let store = await SplitIntentStore.shared
        return await store.members(matching: identifiers)
    }

    func suggestedEntities() async throws -> [PartyMemberEntity] {
        let store = await SplitIntentStore.shared
        return await store.suggestedMembers(limit: 12)
    }
}

extension PartyMemberEntityQuery: EntityStringQuery {
    func entities(matching string: String) async throws -> [PartyMemberEntity] {
        let store = await SplitIntentStore.shared
        return await store.searchMembers(query: string, limit: 12)
    }
}
