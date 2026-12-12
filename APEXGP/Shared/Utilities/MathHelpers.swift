<<<<<<< HEAD
import Foundation

// MARK: - small math helpers

func flowRand(_ seed: Int, _ k: Int) -> Double {
    let x = sin(Double(seed) * 12.9898 + Double(k) * 78.233) * 43758.5453
    return x - floor(x)
}
func flowClamp(_ x: Double) -> Double { min(max(x, 0), 1) }
func flowEase(_ x: Double) -> Double { let t = flowClamp(x); return t * t * (3 - 2 * t) }

func flowValue(_ arr: [Double], _ t: Double) -> Double {
    guard !arr.isEmpty else { return 0 }
    guard arr.count > 1 else { return arr[0] }
    let f = flowClamp(t) * Double(arr.count - 1)
    let i = Int(f)
    let j = min(i + 1, arr.count - 1)
    let r = f - Double(i)
    return arr[i] * (1 - r) + arr[j] * r
}
=======
import Foundation

// MARK: - small math helpers

func flowRand(_ seed: Int, _ k: Int) -> Double {
    let x = sin(Double(seed) * 12.9898 + Double(k) * 78.233) * 43758.5453
    return x - floor(x)
}
func flowClamp(_ x: Double) -> Double { min(max(x, 0), 1) }
func flowEase(_ x: Double) -> Double { let t = flowClamp(x); return t * t * (3 - 2 * t) }

func flowValue(_ arr: [Double], _ t: Double) -> Double {
    guard !arr.isEmpty else { return 0 }
    guard arr.count > 1 else { return arr[0] }
    let f = flowClamp(t) * Double(arr.count - 1)
    let i = Int(f)
    let j = min(i + 1, arr.count - 1)
    let r = f - Double(i)
    return arr[i] * (1 - r) + arr[j] * r
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
