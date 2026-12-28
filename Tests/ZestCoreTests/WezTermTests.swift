import CoreGraphics
import Testing
@testable import ZestCore

/// Sizes and window frames measured in WezTerm 20260917 on a 2x screen.
@Suite struct WezTermTests {
    func pane(_ id: Int, tab: Int = 0, _ cols: Int, _ rows: Int, left: Int = 0, top: Int = 0, cell: (Int, Int) = (18, 40), zoomed: Bool = false) -> String {
        """
        {"window_id":0,"tab_id":\(tab),"pane_id":\(id),"left_col":\(left),"top_row":\(top),"is_zoomed":\(zoomed),
         "size":{"rows":\(rows),"cols":\(cols),"pixel_width":\(cols * cell.0),"pixel_height":\(rows * cell.1),"dpi":144}}
        """
    }

    func start(_ row: Int, _ column: Int, _ rows: Int, _ columns: Int) -> ShellProtocol.GridPosition {
        .init(row: row, column: column, rows: rows, columns: columns)
    }

    @Test func tabBarWithoutPadding() throws {
        let layout = try #require(WezTermLayout(json: "[\(pane(0, 100, 30))]", pane: 0))
        let rect = try #require(layout.caret(in: .init(x: 405, y: 176, width: 900, height: 620), scale: 2, start: start(2, 3, 30, 100), cursor: 1))
        // The row is at 176 + tab bar 20 + 20; the rectangle also covers the row above.
        #expect(rect == .init(x: 405 + 27, y: 196, width: 9, height: 40))
    }

    @Test func defaultPadding() throws {
        let layout = try #require(WezTermLayout(json: "[\(pane(0, 100, 30, cell: (14, 32)))]", pane: 0))
        let rect = try #require(layout.caret(in: .init(x: 0, y: 0, width: 714, height: 521), scale: 2, start: start(1, 1, 30, 100), cursor: 0))
        // One column of padding; the row is at tab bar 25 + padding 8.
        #expect(rect.minX == 7)
        #expect(rect.minY <= 33 && rect.maxY >= 49)
    }

    @Test func splitsAndOtherTabs() throws {
        let json = "[\(pane(0, 49, 14)),\(pane(2, 49, 15, top: 15)),\(pane(1, 50, 30, left: 50)),\(pane(9, tab: 1, 200, 90))]"
        let content = CGRect(x: 0, y: 0, width: 900, height: 620)
        let right = try #require(WezTermLayout(json: json, pane: 1)?.caret(in: content, scale: 2, start: start(1, 1, 30, 50), cursor: 0))
        #expect(right.minX == 450 && right.maxY == 40)
        let bottom = try #require(WezTermLayout(json: json, pane: 2)?.caret(in: content, scale: 2, start: start(1, 1, 15, 49), cursor: 0))
        #expect(bottom.minX == 0 && bottom.maxY == 340)
    }

    @Test func zoomedPaneFillsTheTab() throws {
        let layout = try #require(WezTermLayout(json: "[\(pane(0, 49, 30)),\(pane(1, 100, 30, left: 50, zoomed: true))]", pane: 1))
        #expect(layout.left == 0 && layout.tabColumns == 100)
    }

    @Test func rejectsOtherGridsAndPanes() throws {
        let json = "[\(pane(0, 100, 30))]"
        #expect(WezTermLayout(json: json, pane: 4) == nil)
        #expect(WezTermLayout(json: "", pane: 0) == nil)
        let layout = try #require(WezTermLayout(json: json, pane: 0))
        #expect(layout.caret(in: .init(x: 0, y: 0, width: 900, height: 620), scale: 2, start: start(1, 1, 10, 80), cursor: 0) == nil)
    }
}
