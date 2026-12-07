import Foundation
import Testing
@testable import NeYesemCore

// Fixed UTC+3, December 2026: Tue 8, Sat 12, Sun 6 and 13.
private func engageCalendar() throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 3 * 3600))
    return calendar
}

private func engageDate(_ calendar: Calendar, day: Int, hour: Int, minute: Int = 0) throws -> Date {
    try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)))
}

@Suite("EngagementNotificationPlanner")
struct EngagementNotificationPlannerTests {
    @Test("A weekday visit plans dinner idea, re-engagement and Sunday menu on separate days")
    func fullWeek() throws {
        let calendar = try engageCalendar()
        let now = try engageDate(calendar, day: 8, hour: 12)
        let plan = EngagementNotificationPlanner(calendar: calendar)
            .plan(now: now, lastOpenedAt: now, cookableRecipeTitle: "Mercimek çorbası")

        #expect(plan.map(\.kind) == [.dinnerIdea, .reengagement, .weeklyMenu])
        #expect(try engageDate(calendar, day: 9, hour: 17, minute: 30) == plan[0].fireDate)
        #expect(plan[0].body == "Dolabındakilerle Mercimek çorbası yapabilirsin 🍲")
        #expect(try engageDate(calendar, day: 11, hour: 12) == plan[1].fireDate)
        #expect(try engageDate(calendar, day: 13, hour: 11) == plan[2].fireDate)
        #expect(plan[2].title == "Haftalık menünü hazırlayalım mı?")
        #expect(plan.allSatisfy { $0.id.hasPrefix(EngagementNotificationPlanner.identifierPrefix) })
        #expect(plan[0].id == "engage.dinnerIdea.2026-12-09")
    }

    @Test("No cookable recipe: no dinner idea, generic re-engagement text")
    func noRecipe() throws {
        let calendar = try engageCalendar()
        let now = try engageDate(calendar, day: 8, hour: 12)
        let plan = EngagementNotificationPlanner(calendar: calendar)
            .plan(now: now, lastOpenedAt: now, cookableRecipeTitle: "  ")

        #expect(!plan.contains { $0.kind == .dinnerIdea })
        let reengage = try #require(plan.first { $0.kind == .reengagement })
        #expect(reengage.body.contains("bir bakalım mı"))
    }

    @Test("The user's own dinner reminder suppresses the dinner idea")
    func dinnerSuppressed() throws {
        let calendar = try engageCalendar()
        let now = try engageDate(calendar, day: 8, hour: 12)
        let plan = EngagementNotificationPlanner(calendar: calendar)
            .plan(now: now, lastOpenedAt: now, cookableRecipeTitle: "Menemen", includeDinnerIdea: false)
        #expect(!plan.contains { $0.kind == .dinnerIdea })
    }

    @Test("At most one notification per day: Sunday menu beats the dinner idea")
    func onePerDay() throws {
        let calendar = try engageCalendar()
        let now = try engageDate(calendar, day: 12, hour: 10)
        let plan = EngagementNotificationPlanner(calendar: calendar)
            .plan(now: now, lastOpenedAt: now, cookableRecipeTitle: "Menemen")

        #expect(plan.map(\.kind) == [.weeklyMenu, .reengagement])
        let days = plan.map { calendar.startOfDay(for: $0.fireDate) }
        #expect(Set(days).count == days.count)
    }

    @Test("Nothing fires on the day of the last visit")
    func nothingOnVisitDay() throws {
        let calendar = try engageCalendar()
        let now = try engageDate(calendar, day: 6, hour: 9)
        let plan = EngagementNotificationPlanner(calendar: calendar)
            .plan(now: now, lastOpenedAt: now, cookableRecipeTitle: "Menemen")

        let visitDay = calendar.startOfDay(for: now)
        #expect(!plan.isEmpty)
        #expect(plan.allSatisfy { calendar.startOfDay(for: $0.fireDate) != visitDay })
        #expect(!plan.contains { $0.kind == .weeklyMenu })
    }

    @Test("Quiet hours move a late re-engagement to 08:00 the next morning")
    func quietHours() throws {
        let calendar = try engageCalendar()
        let planner = EngagementNotificationPlanner(calendar: calendar)
        let now = try engageDate(calendar, day: 8, hour: 23, minute: 30)
        let plan = planner.plan(now: now, lastOpenedAt: now, cookableRecipeTitle: nil)

        let reengage = try #require(plan.first { $0.kind == .reengagement })
        #expect(try engageDate(calendar, day: 12, hour: 8) == reengage.fireDate)
        #expect(plan.allSatisfy { !planner.isQuietHour($0.fireDate) })
    }

    @Test("Early-morning times move to 08:00 the same day")
    func earlyMorning() throws {
        let calendar = try engageCalendar()
        let planner = EngagementNotificationPlanner(calendar: calendar)
        let early = try engageDate(calendar, day: 9, hour: 6, minute: 15)
        #expect(try engageDate(calendar, day: 9, hour: 8) == planner.outsideQuietHours(early))
        let afternoon = try engageDate(calendar, day: 9, hour: 15)
        #expect(planner.outsideQuietHours(afternoon) == afternoon)
    }

    @Test("An old visit only plans what is still in the future and within the horizon")
    func staleVisit() throws {
        let calendar = try engageCalendar()
        let lastOpened = try engageDate(calendar, day: 1, hour: 12)
        let now = try engageDate(calendar, day: 8, hour: 12)
        let plan = EngagementNotificationPlanner(calendar: calendar)
            .plan(now: now, lastOpenedAt: lastOpened, cookableRecipeTitle: "Menemen")

        #expect(plan.allSatisfy { $0.fireDate > now })
        #expect(plan.map(\.kind) == [.weeklyMenu])
    }
}
