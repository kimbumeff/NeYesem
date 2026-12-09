import XCTest

/// Roadmap #98: memory and scrolling while the recipe list (487 cut-out PNGs in the catalog)
/// scrolls. XCTest records the numbers in the result bundle on every CI run, so a change that
/// decodes images at full size or drops frames shows up as a jump between runs.
final class PerformanceUITests: XCTestCase {
    func test01_recipeListScrolling() {
        let app = nyLaunchApp()
        app.nyOpenTab("Tarifler")
        app.buttons["Tüm Tarifler"].nyTapWhenHittable()
        let list = app.collectionViews.firstMatch.exists ? app.collectionViews.firstMatch : app.scrollViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 10))

        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(
            metrics: [XCTMemoryMetric(application: app), XCTOSSignpostMetric.scrollingAndDecelerationMetric],
            options: options
        ) {
            list.swipeUp(velocity: .fast)
            list.swipeUp(velocity: .fast)
            list.swipeDown(velocity: .fast)
            list.swipeDown(velocity: .fast)
        }
    }
}
