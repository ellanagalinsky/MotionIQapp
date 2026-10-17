// Usage: extract_frames <clip.mp4> <out_dir> <fraction> [<fraction> ...]
// Writes out_dir/frame0.jpg, frame1.jpg, … at the given fractions (0–1) of the clip.
import AVFoundation
import AppKit

let args = CommandLine.arguments
guard args.count >= 4 else {
    FileHandle.standardError.write("usage: extract_frames <clip> <out_dir> <fraction>...\n".data(using: .utf8)!)
    exit(2)
}
let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let generator = AVAssetImageGenerator(asset: asset)
generator.appliesPreferredTrackTransform = true
generator.requestedTimeToleranceBefore = .zero
generator.requestedTimeToleranceAfter = .zero
let duration = CMTimeGetSeconds(asset.duration)

for (i, fraction) in args[3...].enumerated() {
    guard let f = Double(fraction) else { exit(2) }
    let time = CMTime(seconds: max(0, min(duration - 0.05, duration * f)), preferredTimescale: 600)
    do {
        let cg = try generator.copyCGImage(at: time, actualTime: nil)
        let rep = NSBitmapImageRep(cgImage: cg)
        let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])!
        try data.write(to: URL(fileURLWithPath: "\(args[2])/frame\(i).jpg"))
    } catch {
        FileHandle.standardError.write("frame \(i) failed: \(error)\n".data(using: .utf8)!)
        exit(1)
    }
}
