import Foundation

/// Finds a WezTerm pane inside its window. WezTerm shows macOS only the window, not the
/// terminal in it, but `wezterm cli list` knows the size of a cell and where each split is.
public struct WezTermLayout: Equatable, Sendable {
    /// Size of one cell in pixels.
    public var cellWidth: Double
    public var cellHeight: Double
    /// The pane's first cell on the tab's grid.
    public var left: Int
    public var top: Int
    /// The size of the pane, and of the whole tab with all its splits, in cells.
    public var rows: Int
    public var columns: Int
    public var tabRows: Int
    public var tabColumns: Int

    private struct Pane: Decodable {
        struct Size: Decodable { var rows, cols, pixel_width, pixel_height: Int }
        var tab_id, pane_id, left_col, top_row: Int
        var size: Size
        var is_zoomed: Bool
    }

    /// Reads the output of `wezterm cli list --format json`.
    public init?(json: String, pane id: Int) {
        guard let panes = try? JSONDecoder().decode([Pane].self, from: Data(json.utf8)),
              let pane = panes.first(where: { $0.pane_id == id }),
              pane.size.rows > 0, pane.size.cols > 0, pane.size.pixel_width > 0, pane.size.pixel_height > 0
        else { return nil }
        rows = pane.size.rows
        columns = pane.size.cols
        cellWidth = Double(pane.size.pixel_width) / Double(columns)
        cellHeight = Double(pane.size.pixel_height) / Double(rows)
        if pane.is_zoomed {
            // It fills the tab, but still reports where it was before.
            (left, top, tabRows, tabColumns) = (0, 0, rows, columns)
        } else {
            let tab = panes.filter { $0.tab_id == pane.tab_id }
            left = pane.left_col
            top = pane.top_row
            tabRows = tab.map { $0.top_row + $0.size.rows }.max() ?? rows
            tabColumns = tab.map { $0.left_col + $0.size.cols }.max() ?? columns
        }
    }

    /// The caret's rectangle in `content`, the window without its title bar, in points with
    /// the origin at the top left. `scale` is pixels per point.
    ///
    /// WezTerm doesn't say how the space around the grid is divided: tab bar and padding
    /// above, padding and less than one row below. So the rectangle is up to one row taller
    /// than the caret, to keep the popup off the line whether it opens below or above it.
    /// Returns nil when the shell's grid is not the pane's, e.g. in a terminal inside Neovim.
    public func caret(in content: CGRect, scale: Double, start: ShellProtocol.GridPosition, cursor: Int) -> CGRect? {
        guard start.rows == rows, start.columns == columns, scale > 0 else { return nil }
        let width = cellWidth / scale, height = cellHeight / scale
        let spareX = max(0, content.width - Double(tabColumns) * width)
        let spareY = max(0, content.height - Double(tabRows) * height)
        // Less than one column is left over at the right; the rest is padding on both sides.
        let padding = (spareX / width + 0.01).rounded(.down) * width / 2
        let slack = min(spareY, height)
        let cell = start.cell(at: cursor)
        return CGRect(
            x: content.minX + padding + Double(left + cell.column) * width,
            y: content.minY + spareY - slack + Double(top + cell.row) * height,
            width: width, height: height + slack)
    }
}
