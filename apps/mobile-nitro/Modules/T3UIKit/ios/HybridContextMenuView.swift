internal import NitroModules
internal import NitroUIRenderer
internal import UIKit

final class HybridContextMenuView: HybridContextMenuViewSpec {
  typealias AllowedChildrenType = any View

  let view = ContextMenuHostView()
  let layoutNode = LayoutNode()
  var parentReference: (any HybridViewSpec)?
  var gestureRecognizers: [any HybridGestureRecognizerSpec] = []

  var items: [MenuItem] = [] {
    didSet { view.items = items }
  }

  var menuTitle: String = "" {
    didSet { view.menuTitle = menuTitle }
  }

  var moveDestination = "" {
    didSet { view.moveDestination = moveDestination }
  }

  func setOnMove(listener: (any Callback<(String), Void>)?) throws {
    view.onMove = listener
  }

  func setItemProvider(provider: (any Callback<(), [MenuItem]>)?) throws {
    view.itemProvider = provider
  }

  func setOnSelect(listener: (any Callback<(String), Void>)?) throws {
    view.onSelect = listener
  }
}

/// Long press opens a context menu that lifts this view itself, like @react-native-menu/menu's
/// `shouldOpenOnLongPress`. The menu is built when it opens, from the items at that moment.
final class ContextMenuHostView: UIView, UIContextMenuInteractionDelegate {
  var items: [MenuItem] = [] {
    didSet { if items.isEmpty { interaction?.dismissMenu() } }
  }
  var menuTitle = ""
  var itemProvider: (any Callback<(), [MenuItem]>)?
  var onSelect: (any Callback<(String), Void>)?
  private var interaction: UIContextMenuInteraction?
  private lazy var drag = UIDragInteraction(delegate: self)
  private lazy var drop = UIDropInteraction(delegate: self)
  private lazy var highlight = CALayer()
  private var insertionAfter: Bool?

  private func clearDrop() {
    highlight.removeFromSuperlayer()
    guard insertionAfter != nil else { return }
    insertionAfter = nil
    UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
      self.subviews.first?.transform = .identity
    }
  }

  private func insertAfter(_ session: any UIDropSession) -> Bool {
    session.location(in: self).y >= bounds.midY
  }

  var onMove: (any Callback<(String), Void>)? {
    didSet {
      if onMove != nil && oldValue == nil {
        drag.isEnabled = true
        addInteraction(drag)
      } else if onMove == nil && oldValue != nil {
        removeInteraction(drag)
      }
    }
  }

  var moveDestination = "" {
    didSet {
      guard moveDestination != oldValue else { return }
      clearDrop()
      if moveDestination.isEmpty {
        removeInteraction(drop)
      } else if oldValue.isEmpty {
        addInteraction(drop)
      }
    }
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    let interaction = UIContextMenuInteraction(delegate: self)
    addInteraction(interaction)
    self.interaction = interaction
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction, configurationForMenuAtLocation location: CGPoint
  ) -> UIContextMenuConfiguration? {
    let items = (try? itemProvider?.callSync(())) ?? self.items
    guard !items.isEmpty else { return nil }
    return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
      guard let self else { return nil }
      return UIMenu(
        title: self.menuTitle,
        children: menuElements(items) { [weak self] id in self?.onSelect?.callAndForget(id) })
    }
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configuration: UIContextMenuConfiguration,
    highlightPreviewForItemWithIdentifier identifier: any NSCopying
  ) -> UITargetedPreview? {
    targetedPreview()
  }

  func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    configuration: UIContextMenuConfiguration,
    dismissalPreviewForItemWithIdentifier identifier: any NSCopying
  ) -> UITargetedPreview? {
    targetedPreview()
  }

  private func targetedPreview() -> UITargetedPreview? {
    guard window != nil else { return nil }
    let parameters = UIPreviewParameters()
    parameters.visiblePath = UIBezierPath(roundedRect: bounds, cornerRadius: 16)
    return UITargetedPreview(view: self, parameters: parameters)
  }
}

extension ContextMenuHostView: UIDragInteractionDelegate, UIDropInteractionDelegate {
  // Keep the source callback with the drag, even if scrolling recycles the original row.
  private struct Move {
    let source: String
    let perform: any Callback<(String), Void>
  }

  func dragInteraction(
    _ interaction: UIDragInteraction, itemsForBeginning session: any UIDragSession
  ) -> [UIDragItem] {
    guard let onMove else { return [] }
    let item = UIDragItem(itemProvider: NSItemProvider())
    item.localObject = Move(source: moveDestination, perform: onMove)
    return [item]
  }

  func dragInteraction(
    _ interaction: UIDragInteraction, sessionIsRestrictedToDraggingApplication session: any UIDragSession
  ) -> Bool { true }

  func dropInteraction(_ interaction: UIDropInteraction, canHandle session: any UIDropSession) -> Bool {
    guard let move = session.items.first?.localObject as? Move else { return false }
    return !moveDestination.isEmpty && move.source != moveDestination
  }

  func dropInteraction(
    _ interaction: UIDropInteraction, sessionDidUpdate session: any UIDropSession
  ) -> UIDropProposal {
    guard dropInteraction(interaction, canHandle: session) else {
      clearDrop()
      return UIDropProposal(operation: .cancel)
    }
    if moveDestination.hasPrefix("thread:") {
      let after = insertAfter(session)
      if insertionAfter != after {
        insertionAfter = after
        UISelectionFeedbackGenerator().selectionChanged()
        let offset: CGFloat = UIAccessibility.isReduceMotionEnabled ? 0 : (after ? -9 : 9)
        UIView.animate(withDuration: 0.16, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
          self.subviews.first?.transform = CGAffineTransform(translationX: 0, y: offset)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        highlight.frame = CGRect(x: 18, y: after ? bounds.height - 4 : 1, width: max(0, bounds.width - 36), height: 3)
        highlight.cornerRadius = 1.5
        highlight.backgroundColor = tintColor.cgColor
        layer.addSublayer(highlight)
        CATransaction.commit()
      }
    } else if highlight.superlayer == nil {
      highlight.frame = bounds
      highlight.cornerRadius = 12
      highlight.backgroundColor = tintColor.withAlphaComponent(0.18).cgColor
      layer.addSublayer(highlight)
    }
    return UIDropProposal(operation: .move)
  }

  func dropInteraction(_ interaction: UIDropInteraction, sessionDidExit session: any UIDropSession) {
    clearDrop()
  }

  func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnd session: any UIDropSession) {
    clearDrop()
  }

  func dropInteraction(_ interaction: UIDropInteraction, performDrop session: any UIDropSession) {
    guard dropInteraction(interaction, canHandle: session),
      let move = session.items.first?.localObject as? Move
    else { return }
    let prefix = moveDestination.hasPrefix("thread:") ? (insertAfter(session) ? "after:" : "before:") : ""
    clearDrop()
    move.perform.callAndForget(prefix + moveDestination)
  }
}

/// UIKit menu elements for `items`: an item that others name as `parent` becomes a submenu.
func menuElements(
  _ items: [MenuItem], parent: String = "", select: @escaping (String) -> Void
) -> [UIMenuElement] {
  let parents = Set(items.map(\.parent))
  return items.filter { $0.parent == parent && $0.id != parent }.map { item in
    let image = item.systemImage.isEmpty ? nil : UIImage(systemName: item.systemImage)
    let subtitle = item.subtitle.isEmpty ? nil : item.subtitle
    if !item.id.isEmpty, parents.contains(item.id) {
      return UIMenu(
        title: item.title, subtitle: subtitle, image: image,
        children: menuElements(items, parent: item.id, select: select))
    }
    var attributes: UIMenuElement.Attributes = []
    if item.destructive { attributes.insert(.destructive) }
    if item.disabled { attributes.insert(.disabled) }
    if item.keepsMenuOpen == true { attributes.insert(.keepsMenuPresented) }
    return UIAction(
      title: item.title, subtitle: subtitle, image: image, attributes: attributes,
      state: item.on ? .on : .off
    ) { action in
      // A menu kept open shows the toggle at once; the next open reads it from the items.
      if item.keepsMenuOpen == true { action.state = action.state == .on ? .off : .on }
      select(item.id)
    }
  }
}
