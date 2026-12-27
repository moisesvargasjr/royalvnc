import Dispatch
import Testing
@testable import RoyalVNCKit

struct ClientMessageQueueTests {
    private func pointer(_ x: UInt16, buttons: VNCProtocol.MousePointerButton = []) -> VNCProtocol.PointerEvent {
        .init(buttons: buttons, position: .init(x: x, y: 0))
    }

    private func drain(_ queue: ClientMessageQueue) -> [VNCSendableMessage] {
        var messages = [VNCSendableMessage]()
        while let message = queue.dequeue() { messages.append(message) }
        return messages
    }

    private func positions(_ queue: ClientMessageQueue) -> [UInt16] {
        drain(queue).compactMap { ($0 as? VNCProtocol.PointerEvent)?.xPosition }
    }

    @Test func waitingMovesCollapseToTheLatest() {
        let queue = ClientMessageQueue()
        for x in 1...50 { queue.enqueue(pointer(UInt16(x))) }
        #expect(positions(queue) == [50])
    }

    @Test func pressAndReleaseKeepTheirPositions() {
        let queue = ClientMessageQueue()
        queue.enqueue(pointer(1))
        queue.enqueue(pointer(2, buttons: .left))   // press at 2
        queue.enqueue(pointer(3, buttons: .left))   // drag
        queue.enqueue(pointer(4, buttons: .left))   // drag
        queue.enqueue(pointer(4))                   // release at 4
        queue.enqueue(pointer(5))                   // move away
        #expect(positions(queue) == [1, 2, 4, 4, 5])
    }

    @Test func pressAfterAnEmptiedQueueIsStillAPress() {
        let queue = ClientMessageQueue()
        queue.enqueue(pointer(1))
        _ = queue.dequeue()
        queue.enqueue(pointer(2, buttons: .left))
        queue.enqueue(pointer(9, buttons: .left))
        #expect(positions(queue) == [2, 9])
    }

    @Test func movesNeverJumpOverAKey() {
        let queue = ClientMessageQueue()
        queue.enqueue(pointer(1))
        queue.enqueue(VNCProtocol.KeyEvent(isDown: true, key: 0x61))
        queue.enqueue(pointer(2))
        let messages = drain(queue)
        #expect(messages.count == 3)
        #expect(messages[1] is VNCProtocol.KeyEvent)
    }

    @Test func concurrentUseLosesNothing() {
        let queue = ClientMessageQueue()
        let total = 4000
        let received = ClientMessageQueue()
        DispatchQueue.concurrentPerform(iterations: total * 2) { i in
            if i.isMultiple(of: 2) {
                queue.enqueue(VNCProtocol.KeyEvent(isDown: true, key: UInt32(i)))
            } else if let message = queue.dequeue() {
                received.enqueue(message)
            }
        }
        #expect(drain(queue).count + drain(received).count == total)
    }
}
