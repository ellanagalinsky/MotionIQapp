import SwiftUI
import AVKit

/// Muted, auto-looping demo clip. Uses AVPlayerLooper so short 5 s
/// exercise loops play seamlessly without the user touching controls.
struct LoopingVideoView: View {
    let url: URL
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                let item = AVPlayerItem(url: url)
                let queue = AVQueuePlayer()
                queue.isMuted = true
                looper = AVPlayerLooper(player: queue, templateItem: item)
                player = queue
                queue.play()
            }
            .onDisappear {
                player?.pause()
                looper = nil
                player = nil
            }
    }
}
