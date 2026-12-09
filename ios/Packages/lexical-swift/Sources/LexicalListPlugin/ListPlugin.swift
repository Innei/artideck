/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

import Foundation
import Lexical
import UIKit

extension CommandType {
  public static let insertUnorderedList = CommandType(rawValue: "insertUnorderedList")
  public static let insertOrderedList = CommandType(rawValue: "insertOrderedList")
  public static let removeList = CommandType(rawValue: "removeList")
}

open class ListPlugin: Plugin {
  public init() {}

  weak var editor: Editor?

  public func setUp(editor: Editor) {
    self.editor = editor
    do {
      try editor.registerNode(nodeType: NodeType.list, class: ListNode.self)
      try editor.registerNode(nodeType: NodeType.listItem, class: ListItemNode.self)

      _ = editor.registerCommand(
        type: .insertUnorderedList,
        listener: { [weak editor] payload in
          guard let editor else { return false }
          try? insertList(editor: editor, listType: .bullet)
          return true
        })

      _ = editor.registerCommand(
        type: .insertOrderedList,
        listener: { [weak editor] payload in
          guard let editor else { return false }
          try? insertList(editor: editor, listType: .number)
          return true
        })

      try editor.registerCustomDrawing(customAttribute: .listItem, layer: .text, granularity: .contiguousParagraphs) {
        [weak editor] attributeKey, attributeValue, textStorage, characterRange, expandedCharRange, glyphRange, rect, firstLineFragment in

        guard let attributeValue = attributeValue as? ListItemAttribute, let textStorage = textStorage as? TextStorage else {
          return
        }

        // we only want to do the drawing if we're the first character in a paragraph.
        // We could optimise this in the future by either (1) hooking in to TextKit string normalisation, or (2) subclassing
        // NSParagraphStyle
        if characterRange.location != 0 && (textStorage.string as NSString).substring(with: NSRange(location: characterRange.location - 1, length: 1)) != "\n" {
          return
        }

        let isFirstLine = (glyphRange.location == 0)

        let theme = editor?.getTheme()
        var attributes = Self.markerAttributes(
          from: textStorage.attributes(at: characterRange.location, effectiveRange: nil),
          bodyFont: theme?.root?[.font] as? UIFont)
        if let marker = theme?.getValue(.listItem, withSubtype: ListItemThemeSubtype.marker) {
          attributes.merge(marker) { _, new in new }
        }

        var spacingBefore = 0.0
        if let paragraphStyle = attributes[.paragraphStyle] as? NSParagraphStyle, let mutableParagraphStyle = paragraphStyle.mutableCopy() as? NSMutableParagraphStyle {
          mutableParagraphStyle.headIndent = 0
          mutableParagraphStyle.firstLineHeadIndent = 0
          mutableParagraphStyle.tailIndent = 0
          spacingBefore = isFirstLine ? 0 : paragraphStyle.paragraphSpacingBefore
          mutableParagraphStyle.paragraphSpacingBefore = 0
          attributes[.paragraphStyle] = mutableParagraphStyle
        }
        attributes.removeValue(forKey: .underlineStyle)
        attributes.removeValue(forKey: .strikethroughStyle)
        let bulletDrawRect = firstLineFragment.inset(by: UIEdgeInsets(top: spacingBefore, left: attributeValue.characterIndentationPixels, bottom: 0, right: 0))

        if let checked = attributeValue.checked {
          let tint = checked
            ? theme?.getValue(.listItem, withSubtype: ListItemThemeSubtype.checkbox)?[.foregroundColor] as? UIColor ?? .tintColor
            : attributes[.foregroundColor] as? UIColor ?? .tertiaryLabel
          Self.drawCheckbox(checked: checked, tint: tint, font: attributes[.font] as? UIFont, in: bulletDrawRect)
          return
        }
        attributeValue.listItemCharacter.draw(in: bulletDrawRect, withAttributes: attributes)
      }
    } catch {
      print("\(error)")
    }
  }

  public func tearDown() {
  }

  static func drawCheckbox(checked: Bool, tint: UIColor, font: UIFont?, in rect: CGRect) {
    let font = font ?? .preferredFont(forTextStyle: .body)
    let configuration = UIImage.SymbolConfiguration(pointSize: font.pointSize * 1.1, weight: checked ? .semibold : .light)
    guard let image = UIImage(systemName: checked ? "checkmark.circle.fill" : "circle", withConfiguration: configuration)?
      .withTintColor(tint, renderingMode: .alwaysOriginal)
    else { return }
    let lineHeight = min(max(font.lineHeight, rect.height), font.lineHeight * 1.7)
    image.draw(at: CGPoint(x: rect.minX, y: rect.minY + lineHeight - (font.lineHeight + image.size.height) / 2))
  }

  // The marker is drawn with the attributes of the item's first character; inline code or a link there would restyle the bullet.
  static func markerAttributes(from first: [NSAttributedString.Key: Any], bodyFont: UIFont?) -> [NSAttributedString.Key: Any] {
    var attributes = first
    attributes.removeValue(forKey: .backgroundColor)
    attributes.removeValue(forKey: .link)
    if let bodyFont { attributes[.font] = bodyFont }
    return attributes
  }
}
