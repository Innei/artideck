import ArtideckKit
import UIKit

final class VerifyClaimView: UIView {
  private let evidenceStack = UIStackView()
  private let toggle = UIButton()
  private let evidence: () -> [UIView]
  private var shown = false

  init(claim: VerifyClaim, state: ClaimState, folded: Bool, footer: UIView? = nil, evidence: @escaping () -> [UIView]) {
    self.evidence = evidence
    super.init(frame: .zero)
    let column = VerifyCard.column(in: self)
    column.addArrangedSubview(VerifyBadge(VerifyBadge.Kind(state)))
    column.addArrangedSubview(VerifyText.label(claim.title, size: 16, weight: .semibold, color: Palette.text))
    if let result = claim.result, !result.isEmpty {
      column.addArrangedSubview(VerifyText.label(result, size: 15, color: Palette.textSecondary))
    }
    if state.evidenceUpdated {
      column.addArrangedSubview(VerifyText.label(String(localized: "verify.evidenceUpdated"), size: 13, color: .systemOrange))
    }
    evidenceStack.axis = .vertical
    evidenceStack.spacing = 10
    column.addArrangedSubview(evidenceStack)
    if folded {
      var configuration = UIButton.Configuration.plain()
      configuration.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 0, bottom: 0, trailing: 0)
      configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
        var next = attributes
        next.font = .scaled(14, .medium)
        return next
      }
      toggle.configuration = configuration
      toggle.followsTextSize()
      toggle.contentHorizontalAlignment = .leading
      toggle.addAction(UIAction { [weak self] _ in self?.flip() }, for: .primaryActionTriggered)
      toggle.accessibilityIdentifier = "verify.evidence.\(claim.id)"
      column.addArrangedSubview(toggle)
      evidenceStack.isHidden = true
      updateToggle()
    } else {
      fill()
    }
    if let footer {
      column.setCustomSpacing(14, after: column.arrangedSubviews.last ?? footer)
      column.addArrangedSubview(footer)
    }
  }

  required init?(coder: NSCoder) { nil }

  private func fill() {
    guard !shown else { return }
    shown = true
    evidence().forEach(evidenceStack.addArrangedSubview)
  }

  private func flip() {
    fill()
    evidenceStack.isHidden.toggle()
    updateToggle()
  }

  private func updateToggle() {
    toggle.configuration?.title = String(localized: evidenceStack.isHidden ? "verify.evidence.show" : "verify.evidence.hide")
  }
}

final class VerifyGapView: UIView {
  init(gap: VerifyGap, waived: Bool, footer: UIView? = nil) {
    super.init(frame: .zero)
    let column = VerifyCard.column(in: self)
    column.addArrangedSubview(VerifyBadge(waived ? .waived : .gap))
    column.addArrangedSubview(VerifyText.label(gap.title, size: 16, weight: .semibold, color: Palette.text))
    if !gap.why.isEmpty {
      column.addArrangedSubview(VerifyText.label(gap.why, size: 15, color: Palette.textSecondary))
    }
    if !gap.needs.isEmpty {
      column.addArrangedSubview(VerifyText.label(String(localized: "verify.needs \(gap.needs)"), size: 15, color: Palette.text))
    }
    if let footer {
      column.setCustomSpacing(14, after: column.arrangedSubviews.last ?? footer)
      column.addArrangedSubview(footer)
    }
  }

  required init?(coder: NSCoder) { nil }
}

@MainActor
enum VerifyCard {
  static func column(in card: UIView) -> UIStackView {
    card.backgroundColor = Palette.surface
    card.layer.cornerRadius = 14
    card.layer.cornerCurve = .continuous
    let column = UIStackView()
    column.axis = .vertical
    column.spacing = 8
    column.alignment = .fill
    column.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(column)
    NSLayoutConstraint.activate([
      column.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
      column.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
      column.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
      column.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
    ])
    return column
  }
}

final class VerifyBadge: UIStackView {
  enum Kind {
    case checked, pending, pass, reject, gap, waived

    init(_ state: ClaimState) {
      switch state.status {
      case .checked: self = .checked
      case .pending: self = .pending
      case .pass: self = .pass
      case .reject: self = .reject
      }
    }

    var symbol: String {
      switch self {
      case .checked: "checkmark.circle"
      case .pending: "questionmark.circle"
      case .pass: "checkmark.circle.fill"
      case .reject: "xmark.circle.fill"
      case .gap: "exclamationmark.circle"
      case .waived: "minus.circle"
      }
    }

    var color: UIColor {
      switch self {
      case .checked, .waived: Palette.textSecondary
      case .pending: Palette.accent
      case .pass: Palette.live
      case .reject: .systemRed
      case .gap: .systemOrange
      }
    }

    var title: String {
      switch self {
      case .checked: String(localized: "verify.state.checked")
      case .pending: String(localized: "verify.state.pending")
      case .pass: String(localized: "verify.state.pass")
      case .reject: String(localized: "verify.state.reject")
      case .gap: String(localized: "verify.state.gap")
      case .waived: String(localized: "verify.state.waived")
      }
    }
  }

  init(_ kind: Kind) {
    super.init(frame: .zero)
    spacing = 5
    alignment = .center
    let icon = UIImageView(image: UIImage(systemName: kind.symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))
    icon.tintColor = kind.color
    icon.setContentHuggingPriority(.required, for: .horizontal)
    let label = VerifyText.label(kind.title, size: 13, weight: .medium, color: kind.color)
    addArrangedSubview(icon)
    addArrangedSubview(label)
  }

  required init(coder: NSCoder) { fatalError() }
}
