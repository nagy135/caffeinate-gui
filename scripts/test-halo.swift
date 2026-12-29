import Foundation

@main
struct HaloTests {
    static func main() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let end = start.addingTimeInterval(10800)
        let interval = start...end
        func countdown(_ remaining: TimeInterval) -> HaloCountdown {
            HaloCountdown(interval, at: end.addingTimeInterval(-remaining))
        }

        precondition(countdown(10800).label == "3:00")
        precondition(countdown(8280).label == "2:18")
        precondition(countdown(3601).label == "1:01")
        precondition(countdown(3600).label == "1:00")
        precondition(countdown(2520).label == "42m")
        precondition(countdown(60).label == "1m")
        precondition(countdown(59).label == "59s")
        precondition(countdown(0.1).label == "1s")
        precondition(countdown(0).label == "0s")
        precondition(countdown(10800).fraction == 1)
        precondition(countdown(5400).fraction == 0.5)
        precondition(countdown(-1).fraction == 0)
        precondition(Halo.size(for: nil) == CGSize(width: 26, height: 26))
        precondition(Halo.size(for: interval) == CGSize(width: 46, height: 46))
        print("Halo tests passed")
    }
}
