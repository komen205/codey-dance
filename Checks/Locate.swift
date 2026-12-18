import Foundation

@main
struct Locate {
    static func main() {
        switch PetSettings.read() {
        case .unavailable: print("Pet settings unavailable.")
        case .hidden: print("Floating pet hidden.")
        case let .visible(anchor):
            guard let panel = PanelInfo.current(for: anchor) else {
                print("No unique matching panel.")
                return
            }
            print("One matching floating panel.", panel.frame.size, "Layer", panel.layer)
        }
    }
}
