import SwiftUI
import UIKit

/// The share sheet entry point. iOS creates it when the person picks Quiblee in the share sheet
/// of Instagram, TikTok, YouTube or Safari. It hosts the SwiftUI card and closes the sheet.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        let card = ShareCard(model: model) { [weak self] in
            self?.finish()
        }
        let host = UIHostingController(rootView: card)
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        host.didMove(toParent: self)

        Task { await model.load(from: extensionContext) }
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: nil)
    }
}
