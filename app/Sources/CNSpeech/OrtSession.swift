import COrt
import Foundation

public struct EngineError: Error, CustomStringConvertible {
    public let description: String
    init(_ s: String) { description = s }
    static func check(_ p: UnsafeMutablePointer<CChar>?) throws {
        guard let p else { return }
        defer { cort_free(p) }
        throw EngineError(String(cString: p))
    }
}

final class OrtSession {
    enum Values { case float([Float]), int([Int64]) }
    struct Tensor { var shape: [Int]; var values: [Float] }
    private var handle: OpaquePointer?

    init(path: String, threads: Int) throws {
        try EngineError.check(cort_open(path, Int32(threads), &handle))
    }
    deinit { cort_close(handle) }

    func run(_ inputs: [(name: String, values: Values, shape: [Int])], outputs: [String]) throws -> [Tensor] {
        // Girdiler çağrı boyunca sabit adreste durmalı; bu yüzden elle ayrılıp en sonda bırakılıyor
        var cleanup: [() -> Void] = []
        defer { cleanup.forEach { $0() } }
        func keep<T>(_ a: [T]) -> UnsafeMutablePointer<T> {
            let p = UnsafeMutablePointer<T>.allocate(capacity: max(a.count, 1))
            p.initialize(from: a, count: a.count)
            cleanup.append { p.deallocate() }
            return p
        }
        func text(_ s: String) -> UnsafePointer<CChar> {
            let p = strdup(s)!
            cleanup.append { free(p) }
            return UnsafePointer(p)
        }
        let cin = inputs.map { input -> cort_input in
            let shape = keep(input.shape.map(Int64.init))
            switch input.values {
            case .float(let v): return cort_input(name: text(input.name), type: CORT_FLOAT, data: keep(v), shape: shape, rank: input.shape.count, count: v.count)
            case .int(let v): return cort_input(name: text(input.name), type: CORT_INT64, data: keep(v), shape: shape, rank: input.shape.count, count: v.count)
            }
        }
        let names: [UnsafePointer<CChar>?] = outputs.map(text)
        var cout = [cort_output](repeating: cort_output(), count: outputs.count)
        try EngineError.check(cort_run(handle, cin, cin.count, names, &cout, cout.count))
        return cout.map { o in
            defer { cort_free(o.data) }
            let shape = withUnsafeBytes(of: o.shape) { Array($0.bindMemory(to: Int64.self).prefix(o.rank)).map(Int.init) }
            return Tensor(shape: shape, values: Array(UnsafeBufferPointer(start: o.data, count: o.count)))
        }
    }
}
