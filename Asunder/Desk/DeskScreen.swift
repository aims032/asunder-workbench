import SwiftUI
import AsunderCore

/// THE SECOND SCREEN: the cord board with the printer beside it, feeding its
/// paper (Evan, Nov 23: both are visual story pieces, so they share a screen;
/// the look is the 1940s operator's cord board with the printer off to one
/// side). The board gets DeskTuning.switchboardShare of the width and the
/// printer the rest; DeskTuning.printerOnRight picks the side.
/// The tape deck runs along the bottom (Dec 22; its place is a placeholder).
struct DeskScreen: View {
    let bench: Bench

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                let boardWidth = geo.size.width * DeskTuning.switchboardShare
                HStack(spacing: 0) {
                    if DeskTuning.printerOnRight {
                        board.frame(width: boardWidth)
                        divider
                        printer
                    } else {
                        printer
                        divider
                        board.frame(width: boardWidth)
                    }
                }
            }
            Rectangle().fill(Color(hex: 0x2a2a2a)).frame(height: 1).padding(.horizontal, 12)
            TapeDeckPanel(model: bench.tapeDeck, haptics: bench.haptics)
        }
    }

    private var board: some View { CordBoardView(model: bench.switchboard, haptics: bench.haptics) }
    private var printer: some View { PrinterPanel(model: bench.printer, player: bench.player) }
    private var divider: some View {
        Rectangle().fill(Color(hex: 0x2a2a2a)).frame(width: 1).padding(.vertical, 12)
    }
}
