#if canImport(AppKit) && !WINSHIM
import AppKit
#else
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#endif

// 不管点的是宠物自己，还是它正待着的窝、笼子、爬架，打开的都是同一张完整的面板
extension AppDelegate {
    /// 打开某只宠物的面板（猫、狗、蛇、老虎、小鸟、仓鼠）
    func openPetPanel(_ pet: any PlayGuest, near rect: CGRect) {
        closePetPanels()
        switch pet {
        case let cat as CatController:
            showPanel(for: cat, near: rect)
        case let dog as Dog:
            panelDogID = dog.id
            dogPanel.show(near: rect)
        case let snake as Snake:
            snakeKeeper.panelSnakeID = snake.id
            snakeKeeper.panel?.show(near: rect)
        case let tiger as Tiger:
            tigerKeeper.panelTigerID = tiger.id
            tigerKeeper.panel?.show(near: rect)
        case let critter as Critter:
            critterKeeper.panelID = critter.id
            critterKeeper.panel?.show(near: rect)
        default:
            break
        }
    }

    func closePetPanels() {
        infoPanel?.close()
        shop?.close()
        dogPanel?.close()
        snakeKeeper.panel?.close()
        tigerKeeper.panel?.close()
        critterKeeper.panel?.close()
        aquariumKeeper.panel?.close()
        aquariumKeeper.card?.close()
    }

    /// 正待在这块地方的宠物。狗窝里的狗、猫窝里的猫自己的窗口是藏起来的，只能从这里点到
    func petsInside(_ rect: CGRect) -> [any PlayGuest] {
        let area = rect.insetBy(dx: 0, dy: -4)              // 脚底正好踩在下边线上的也算
        let all = cats.filter { $0.onRightClick != nil } as [any PlayGuest]
            + dogs.filter { !$0.isOut && $0.onRightClick != nil } + room.snakes + room.tigers + room.critters
        return all.filter { !room.isTucked($0.guestID) && area.contains($0.pos) }
    }

    /// 右键窝、笼子、爬架时，小菜单最上面那几项：里面每只宠物一项，点了打开它的面板
    func insideMenuActions(_ rect: CGRect) -> [MenuAction] {
        petsInside(rect).map { pet in
            let name = petName(pet)
            return MenuAction(title: L10n.tr("See \(name)…", "看看\(name)…", "看看\(name)…"), symbol: "pawprint") { [unowned self] in
                self.openPetPanel(pet, near: rect)
            }
        }
    }

    private func petName(_ pet: any PlayGuest) -> String {
        switch pet {
        case let cat as CatController: return cat.name
        case let dog as Dog: return dog.name
        case let snake as Snake: return snake.name
        case let tiger as Tiger: return tiger.name
        case let critter as Critter: return critter.name
        default: return ""
        }
    }
}
