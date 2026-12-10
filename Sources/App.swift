import SwiftUI
import SpriteKit

@main
struct GravityWellApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .ignoresSafeArea()
        }
    }
}

struct GameView: View {
    @State private var scene: GameScene = {
        let s = GameScene(size: CGSize(width: 402, height: 874))
        s.scaleMode = .resizeFill
        return s
    }()

    var body: some View {
        SpriteView(scene: scene, preferredFramesPerSecond: 60)
            .ignoresSafeArea()
    }
}
