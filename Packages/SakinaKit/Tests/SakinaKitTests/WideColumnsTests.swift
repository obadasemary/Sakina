import Foundation
@testable import SakinaKit
import Testing

struct WideColumnsTests {
    private func decode(_ json: String) throws -> WideColumns {
        try JSONDecoder().decode(WideColumns.self, from: Data(json.utf8))
    }

    private func encode(_ columns: WideColumns) throws -> String {
        String(decoding: try JSONEncoder().encode(columns), as: UTF8.self)
    }

    @Test func unknownAndRepeatedNamesAreSkippedButKept() throws {
        var columns = try decode(#"{"home":["music","weather","music","times"]}"#)
        #expect(columns.chosen(in: .home) == [.music, .times])
        columns.move(.times, by: -1, in: .home)
        #expect(columns.chosen(in: .home) == [.times, .music])
        #expect(try encode(columns).contains("weather"))
    }

    @Test func aNewPageJoinsTheEndOfItsTabButNotHome() throws {
        let columns = try decode(#"{"home":["music"],"today":["habits","tasks"]}"#)
        #expect(columns.chosen(in: .today) == [.habits, .tasks, .focus, .history])
        #expect(columns.chosen(in: .home) == [.music])
    }

    @Test func aPageOfAnotherTabIsOnlyAllowedOnHome() throws {
        #expect(try decode(#"{"tools":["quran","system"]}"#).chosen(in: .tools) == [.system, .clipboard, .shortcuts])
    }

    @Test func aFeatureThatIsOffKeepsItsPlace() throws {
        let columns = try decode(#"{"home":["shelf","music"]}"#)
        #expect(columns.shown(in: .home) { $0 != .shelf } == [.music])
        #expect(columns.chosen(in: .home) == [.shelf, .music])
    }

    @Test func aTabOtherThanHomeLeavesOutWhatIsOff() throws {
        let columns = try decode(#"{"tools":["system","clipboard"]}"#)
        #expect(columns.shown(in: .tools) { $0 != .clipboard } == [.system, .shortcuts])
        #expect(columns.shown(in: .tools) { _ in false }.isEmpty)
        #expect(columns.chosen(in: .tools) == [.system, .clipboard, .shortcuts])
    }

    @Test(arguments: [#"{"home":[]}"#, #"{"home":["weather"]}"#, "{}"])
    func homeIsNeverEmpty(json: String) throws {
        #expect(try decode(json).chosen(in: .home) == WideTab.home.defaultColumns)
    }

    @Test func homeShowsItsDefaultsWhenAllItsColumnsAreOff() throws {
        #expect(try decode(#"{"home":["shelf"]}"#).shown(in: .home) { $0 != .shelf } == WideTab.home.defaultColumns)
    }

    @Test func theDefaultsShownForHomeLeaveOutWhatIsOff() throws {
        let columns = try decode(#"{"home":["shelf"]}"#)
        #expect(columns.shown(in: .home) { $0 != .shelf && $0 != .clock } == [.music, .upNext, .habitsAndFocus])
    }

    @Test func theLastHomeColumnStays() throws {
        var columns = try decode(#"{"home":["music"]}"#)
        columns.remove(.music)
        #expect(columns.chosen(in: .home) == [.music])
    }

    @Test func movesStopAtTheEnds() {
        var columns = WideColumns()
        columns.move(.music, by: -3, in: .home)
        columns.move(.habitsAndFocus, by: 3, in: .home)
        #expect(columns.chosen(in: .home) == WideTab.home.defaultColumns)
        columns.move(.habitsAndFocus, before: .music, in: .home)
        #expect(columns.chosen(in: .home) == [.habitsAndFocus, .music, .clock, .upNext])
    }

    @Test func onlyColumnsThatAreNotOnHomeCanBeAdded() {
        var columns = WideColumns()
        columns.add(.quran)
        columns.add(.quran)
        #expect(columns.chosen(in: .home).filter { $0 == .quran }.count == 1)
        #expect(!columns.addable.contains(.quran))
        #expect(columns.addable.contains(.shelf))
    }

    @Test func addingToUntouchedHomeKeepsTheDefaults() {
        var columns = WideColumns()
        columns.add(.quran)
        #expect(columns.chosen(in: .home) == WideTab.home.defaultColumns + [.quran])
    }

    @Test(arguments: [
        #"{"home":["music","weather","times","clock"]}"#,
        #"{"home":["music","music","times","music","clock"]}"#,
    ])
    func oneStepMovesOneVisibleRow(json: String) throws {
        var columns = try decode(json)
        columns.move(.music, by: 1, in: .home)
        #expect(columns.chosen(in: .home) == [.times, .music, .clock])
        columns.move(.clock, by: -1, in: .home)
        #expect(columns.chosen(in: .home) == [.times, .clock, .music])
    }

    @Test func oneStepSkipsAPageOfAnotherTab() throws {
        var columns = try decode(#"{"tools":["system","quran","shortcuts","clipboard"]}"#)
        columns.move(.system, by: 1, in: .tools)
        #expect(columns.chosen(in: .tools) == [.shortcuts, .system, .clipboard])
        #expect(try encode(columns).contains("quran"))
    }

    @Test func aPageThatWasNeverSavedCanBeMoved() throws {
        var columns = try decode(#"{"today":["habits","tasks"]}"#)
        columns.move(.history, by: -1, in: .today)
        #expect(columns.chosen(in: .today) == [.habits, .tasks, .history, .focus])
    }

    @Test func movingBeforeNothingPutsTheColumnLast() {
        var columns = WideColumns()
        columns.move(.music, before: nil, in: .home)
        #expect(columns.chosen(in: .home) == [.clock, .upNext, .habitsAndFocus, .music])
    }

    @Test func changesThatMeanNothingChangeNothing() {
        var columns = WideColumns()
        columns.move(.clock, before: .clock, in: .home)
        columns.move(.clock, before: .quran, in: .home)
        columns.move(.quran, before: .clock, in: .home)
        columns.move(.quran, by: -1, in: .home)
        columns.move(.music, before: nil, in: .prayer)
        columns.move(.times, before: .music, in: .prayer)
        columns.move(.music, by: -1, in: .home)
        columns.add(.music)
        columns.remove(.quran)
        #expect(columns == WideColumns())
    }

    @Test func aRemovedColumnReturnsAtTheEnd() throws {
        var columns = try decode(#"{"home":["music","music","clock","weather"]}"#)
        columns.remove(.music)
        #expect(columns.chosen(in: .home) == [.clock])
        columns.add(.music)
        #expect(columns.chosen(in: .home) == [.clock, .music])
    }

    @Test func removingADefaultFromHomeThatShowsDefaultsKeepsTheRest() throws {
        var columns = try decode(#"{"home":["weather"]}"#)
        columns.remove(.music)
        #expect(columns.chosen(in: .home) == [.clock, .upNext, .habitsAndFocus])
    }

    @Test func aSavedOrderLoadsTheSame() throws {
        var columns = try decode(#"{"home":["music","weather"],"later":["weather"]}"#)
        columns.add(.quran)
        columns.move(.adhkar, by: -1, in: .prayer)
        let saved = try encode(columns)
        #expect(try decode(saved) == columns)
        #expect(saved.contains("later"))
        #expect(try decode(encode(WideColumns())) == WideColumns())
    }

    @Test(arguments: ["[1]", #""home""#, #"{"home":"music"}"#, #"{"home":[1]}"#, "not json"])
    func anotherShapeIsAnErrorSoTheDefaultsAreUsed(json: String) {
        #expect(throws: DecodingError.self) { try decode(json) }
    }

    @Test func onlyTheShelfAndTheClockCanBeOff() {
        func off(shelf: Bool, clock: Bool) -> [WideColumn] {
            WideColumn.allCases.filter { !$0.isAvailable(hasShelf: shelf, hasClock: clock) }
        }
        #expect(off(shelf: true, clock: true) == [])
        #expect(off(shelf: false, clock: true) == [.shelf])
        #expect(off(shelf: true, clock: false) == [.clock])
        #expect(off(shelf: false, clock: false) == [.clock, .shelf])
    }

    @Test func theOnlyHomeColumnThatIsOnStays() throws {
        var columns = try decode(#"{"home":["music","shelf"]}"#)
        let isAvailable: (WideColumn) -> Bool = { $0 != .shelf }
        #expect(!columns.canRemove(.music, isAvailable: isAvailable))
        #expect(columns.canRemove(.shelf, isAvailable: isAvailable))
        columns.remove(.music, isAvailable: isAvailable)
        #expect(columns.chosen(in: .home) == [.music, .shelf])
        columns.remove(.shelf, isAvailable: isAvailable)
        #expect(columns.chosen(in: .home) == [.music])
        #expect(!columns.canRemove(.music, isAvailable: isAvailable))
    }

    @Test func anyHomeColumnCanGoWhileAnotherIsOn() throws {
        let columns = try decode(#"{"home":["music","shelf","times"]}"#)
        #expect(columns.canRemove(.music) { $0 != .shelf })
        #expect(columns.canRemove(.times) { $0 != .shelf })
        #expect(!columns.canRemove(.quran) { $0 != .shelf })
    }

    @Test func removingTheLastColumnWhileItIsOffBringsTheDefaultsBack() throws {
        var columns = try decode(#"{"home":["shelf"]}"#)
        #expect(columns.canRemove(.shelf) { $0 != .shelf })
        columns.remove(.shelf) { $0 != .shelf }
        #expect(columns.chosen(in: .home) == WideTab.home.defaultColumns)
    }

    @Test func aDroppedColumnTakesThePlaceOfTheOneUnderIt() {
        var columns = WideColumns()
        columns.move(.music, to: .clock, in: .home)
        #expect(columns.chosen(in: .home) == [.clock, .music, .upNext, .habitsAndFocus])
        columns.move(.clock, to: .habitsAndFocus, in: .home)
        #expect(columns.chosen(in: .home) == [.music, .upNext, .habitsAndFocus, .clock])
        columns.move(.clock, to: .music, in: .home)
        #expect(columns.chosen(in: .home) == [.clock, .music, .upNext, .habitsAndFocus])
    }

    @Test func aColumnOfAnotherTabCannotBeDropped() {
        var columns = WideColumns()
        columns.move(.times, to: .music, in: .home)
        columns.move(.music, to: .times, in: .home)
        columns.move(.tasks, to: .times, in: .prayer)
        columns.move(.music, to: .music, in: .home)
        #expect(columns == WideColumns())
    }
}
