#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

import Dispatch

/// Client → server messages waiting to be sent.
///
/// The UI thread enqueues while the send loop dequeues, so every access goes
/// through a serial queue. Pointer moves that are still waiting are replaced by
/// newer ones: on a slow link the server then jumps to where the pointer is now
/// instead of replaying every step (and delaying the keys queued behind them).
/// Presses and releases always keep their own position.
final class ClientMessageQueue: @unchecked Sendable {
	private struct Entry {
		let message: VNCSendableMessage
		/// A pointer event that changed no buttons.
		let isMove: Bool
	}

	private let access = DispatchQueue(label: "com.royalapps.royalvnc.clientmessagequeue")
	private var entries = [Entry]()
	private var lastButtonMask: UInt8 = 0

	func enqueue(_ message: VNCSendableMessage) {
		access.sync {
			guard let pointerEvent = message as? VNCProtocol.PointerEvent else {
				entries.append(.init(message: message, isMove: false))

				return
			}

			let isMove = pointerEvent.buttonMask == lastButtonMask
			lastButtonMask = pointerEvent.buttonMask

			if isMove, entries.last?.isMove == true {
				entries.removeLast()
			}

			entries.append(.init(message: message, isMove: isMove))
		}
	}

	func dequeue() -> VNCSendableMessage? {
		access.sync {
			entries.isEmpty ? nil : entries.removeFirst().message
		}
	}

	func clear() {
		access.sync {
			entries.removeAll()
			lastButtonMask = 0
		}
	}
}
